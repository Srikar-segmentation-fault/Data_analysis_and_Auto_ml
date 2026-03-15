# ==============================================================================
# app.R — LLM-Guided AutoML Builder (Shiny Dashboard)
# ==============================================================================

# --- Package checks ---
required_pkgs <- c("shiny", "shinydashboard", "DT", "httr", "jsonlite",
                   "randomForest", "xgboost", "rpart", "ggplot2", "waiter", "shinyjs", "gridExtra")
missing_pkgs <- required_pkgs[!sapply(required_pkgs, requireNamespace, quietly = TRUE)]
if (length(missing_pkgs) > 0) {
  message("Installing missing packages: ", paste(missing_pkgs, collapse = ", "))
  install.packages(missing_pkgs, repos = "https://cran.r-project.org")
}

library(shiny)
library(shinydashboard)
library(DT)
library(ggplot2)
library(waiter)
library(shinyjs)

# --- Load .env file for API keys ---
env_file <- ".env"
if (file.exists(env_file)) {
  env_lines <- readLines(env_file, warn = FALSE)
  for (line in env_lines) {
    line <- trimws(line)
    if (nchar(line) == 0 || startsWith(line, "#")) next
    parts <- strsplit(line, "=", fixed = TRUE)
    if (length(parts[[1]]) >= 2) {
      key <- trimws(parts[[1]][1])
      value <- trimws(paste(parts[[1]][-1], collapse = "="))
      do.call(Sys.setenv, setNames(list(value), key))
    }
  }
  message("Loaded environment variables from .env")
}

# Source pipeline modules
source("R/data_loader.R")
source("R/eda.R")
source("R/metadata.R")
source("R/llm_api.R")
source("R/preprocess.R")
source("R/pipeline.R")
source("R/eda_engine.R")

# ==============================================================================
# UI
# ==============================================================================

ui <- dashboardPage(
  skin = "purple",

  dashboardHeader(
    title = span(
      icon("robot"), " AutoML Builder",
      style = "font-weight: 700; font-size: 18px;"
    ),
    titleWidth = 280
  ),

  dashboardSidebar(
    width = 280,
    useWaiter(),
    useShinyjs(),
    sidebarMenu(
      id = "sidebar_menu",

      # --- Upload Section ---
      div(style = "padding: 15px;",
        h4(icon("upload"), " Dataset", style = "color: #ecf0f1; margin-bottom: 12px;"),
        fileInput("file_upload", "Upload CSV File",
                  accept = c(".csv", "text/csv"),
                  width = "100%"),
        hr(style = "border-color: #4a4a6a;"),

        # --- Analyze Button ---
        uiOutput("analyze_section"),

        # --- LLM Analysis Results ---
        uiOutput("analysis_result_ui"),

        # --- Target Column (shown after analysis) ---
        uiOutput("target_col_ui"),

        # --- Run Button ---
        actionButton("run_pipeline_btn",
                     label = tagList(icon("play"), " Run Pipeline"),
                     class = "btn-lg btn-block",
                     style = "background: linear-gradient(135deg, #8e44ad, #3498db);
                              color: white; border: none; font-weight: 600;
                              border-radius: 8px; padding: 12px; font-size: 16px;"),
        br(),

        # --- Status ---
        uiOutput("pipeline_status")
      ),

      hr(style = "border-color: #4a4a6a;"),

      menuItem("Dataset Overview", tabName = "tab_overview", icon = icon("table")),
      menuItem("EDA Explorer", tabName = "tab_eda", icon = icon("chart-area")),
      menuItem("LLM Recommendations", tabName = "tab_llm", icon = icon("brain")),
      menuItem("Model Training", tabName = "tab_training", icon = icon("cogs")),
      menuItem("Model Evaluation", tabName = "tab_evaluation", icon = icon("chart-bar"))
    )
  ),

  dashboardBody(
    # --- Custom CSS ---
    tags$head(tags$style(HTML("
      /* Global */
      .content-wrapper, .right-side { background-color: #1a1a2e; }
      .skin-purple .main-header .navbar { background: linear-gradient(135deg, #2d1b69, #1a1a2e); }
      .skin-purple .main-header .logo { background: linear-gradient(135deg, #2d1b69, #1a1a2e);
                                         color: #ecf0f1; font-weight: 700; }
      .skin-purple .main-sidebar { background: linear-gradient(180deg, #16213e, #0f3460); }
      .skin-purple .sidebar-menu > li.active > a { background-color: rgba(142, 68, 173, 0.3);
                                                    border-left-color: #9b59b6; }
      /* Cards */
      .info-box { background: linear-gradient(135deg, #1e1e3f, #2a2a4a);
                  border-radius: 12px; border: 1px solid rgba(155, 89, 182, 0.2);
                  box-shadow: 0 4px 15px rgba(0,0,0,0.3); color: #ecf0f1; }
      .info-box .info-box-icon { background: transparent !important; color: #9b59b6; }
      .info-box .info-box-text { color: #95a5a6; font-size: 13px; text-transform: uppercase; }
      .info-box .info-box-number { color: #ecf0f1; font-size: 24px; font-weight: 700; }

      /* Custom stat card */
      .stat-card { background: linear-gradient(135deg, #1e1e3f, #2a2a4a);
                   border-radius: 12px; padding: 20px; margin-bottom: 15px;
                   border: 1px solid rgba(155, 89, 182, 0.2);
                   box-shadow: 0 4px 15px rgba(0,0,0,0.3); }
      .stat-card h3 { color: #ecf0f1; margin: 0 0 5px 0; font-size: 28px; font-weight: 700; }
      .stat-card p { color: #95a5a6; margin: 0; font-size: 13px; text-transform: uppercase; }

      /* Glass panel */
      .glass-panel { background: rgba(30, 30, 63, 0.8); backdrop-filter: blur(10px);
                     border-radius: 16px; padding: 25px; border: 1px solid rgba(155, 89, 182, 0.15);
                     box-shadow: 0 8px 32px rgba(0,0,0,0.3); margin-bottom: 20px; }
      .glass-panel h3 { color: #ecf0f1; margin-top: 0; }
      .glass-panel p, .glass-panel li { color: #bdc3c7; }
      .glass-panel .badge-algo { display: inline-block; background: linear-gradient(135deg, #8e44ad, #3498db);
                                  color: white; padding: 8px 16px; border-radius: 20px;
                                  margin: 4px; font-size: 14px; font-weight: 600; }
      .badge-algo { display: inline-block; background: linear-gradient(135deg, #8e44ad, #3498db);
                    color: white; padding: 8px 16px; border-radius: 20px;
                    margin: 4px; font-size: 14px; font-weight: 600; }
      .badge-problem { display: inline-block; background: linear-gradient(135deg, #e74c3c, #e67e22);
                       color: white; padding: 6px 14px; border-radius: 15px;
                       font-size: 13px; font-weight: 600; text-transform: uppercase; }
      .badge-preprocess { display: inline-block; background: rgba(46, 204, 113, 0.15);
                          color: #2ecc71; padding: 6px 12px; border-radius: 10px;
                          margin: 3px; font-size: 13px; border: 1px solid rgba(46, 204, 113, 0.3); }

      /* Animations and loading states */
      .fade-in { animation: fadeIn 0.8s ease-in; }
      @keyframes fadeIn { from { opacity: 0; transform: translateY(10px); } to { opacity: 1; transform: translateY(0); } }
      .loading-blur { opacity: 0.5; filter: grayscale(100%); transition: opacity 0.5s; text-align: center; padding: 40px !important; }
      .loading-blur h3 { font-size: 20px; color: #7f8c8d; }
      .loading-blur p { font-size: 18px; margin-top: 15px; color: #bdc3c7; }

      /* Best model highlight */
      .best-model-card { background: linear-gradient(135deg, rgba(46, 204, 113, 0.1), rgba(52, 152, 219, 0.1));
                         border: 2px solid #2ecc71; border-radius: 16px; padding: 25px;
                         text-align: center; margin-bottom: 20px; }
      .best-model-card h2 { color: #2ecc71; margin: 0; font-size: 20px; }
      .best-model-card .score { color: #ecf0f1; font-size: 48px; font-weight: 800; margin: 10px 0; }
      .best-model-card .label-text { color: #95a5a6; font-size: 13px; text-transform: uppercase; }

      /* Tables */
      .dataTables_wrapper { color: #ecf0f1; }
      table.dataTable { color: #ecf0f1; }
      table.dataTable thead th { background: #2a2a4a; color: #ecf0f1; border-bottom: 2px solid #9b59b6; }
      table.dataTable tbody tr { background: #1e1e3f; }
      table.dataTable tbody tr:hover { background: rgba(155, 89, 182, 0.15); }
      .dataTables_info, .dataTables_length, .dataTables_filter { color: #95a5a6 !important; }
      .dataTables_length select, .dataTables_filter input { background: #2a2a4a;
                                                             color: #ecf0f1; border: 1px solid #4a4a6a; }
      .dataTables_paginate .paginate_button { color: #ecf0f1 !important; }
      .dataTables_paginate .paginate_button.current { background: #9b59b6 !important;
                                                       color: white !important; }

      /* Tab content */
      .tab-content { padding: 15px 0; }
      .box { background: transparent; border: none; }
      .nav-tabs-custom { background: transparent; }

      /* Welcome */
      .welcome-banner { text-align: center; padding: 60px 20px;
                        background: linear-gradient(135deg, rgba(142, 68, 173, 0.15), rgba(52, 152, 219, 0.15));
                        border-radius: 20px; border: 1px solid rgba(155, 89, 182, 0.2); margin: 20px 0; }
      .welcome-banner h1 { color: #ecf0f1; font-size: 32px; font-weight: 800; margin-bottom: 10px; }
      .welcome-banner p { color: #95a5a6; font-size: 16px; margin-bottom: 30px; }
      .welcome-banner .step { display: inline-block; vertical-align: top; background: rgba(155, 89, 182, 0.15);
                               border: 1px solid rgba(155, 89, 182, 0.3); border-radius: 12px;
                               padding: 20px 25px; margin: 10px; text-align: center; min-width: 180px; 
                               transition: all 0.3s ease; }
      .welcome-banner .step:hover { background: rgba(155, 89, 182, 0.25); transform: translateY(-3px); 
                                     box-shadow: 0 5px 20px rgba(155, 89, 182, 0.3); }
      .welcome-banner .step .num { color: #9b59b6; font-size: 36px; font-weight: 800; display: block; 
                                    margin-bottom: 8px; }
      .welcome-banner .step .desc { color: #bdc3c7; font-size: 14px; margin-top: 4px; display: block; 
                                     font-weight: 500; }

      /* Buttons & inputs in sidebar */
      .btn-block:hover { transform: translateY(-1px); box-shadow: 0 4px 20px rgba(142, 68, 173, 0.4); }
      .form-control { background: #1e1e3f; color: #ecf0f1; border: 1px solid #4a4a6a; border-radius: 8px; }
      .form-control:focus { border-color: #9b59b6; box-shadow: 0 0 5px rgba(155, 89, 182, 0.5); }
      .selectize-input { background: #1e1e3f !important; color: #ecf0f1 !important;
                          border: 1px solid #4a4a6a !important; border-radius: 8px !important; }
      .selectize-dropdown { background: #2a2a4a !important; color: #ecf0f1 !important; }
      .selectize-dropdown .active { background: rgba(155, 89, 182, 0.3) !important; }

      /* ggplot dark */
      .ggplot-output { border-radius: 12px; overflow: hidden; }

      /* Spinner */
      .pipeline-running { color: #f39c12; font-size: 13px; padding: 10px;
                          word-wrap: break-word; overflow-wrap: break-word; }
      .pipeline-done { color: #2ecc71; font-size: 13px; padding: 10px; }
      .pipeline-error { color: #e74c3c; font-size: 12px; padding: 10px;
                        word-wrap: break-word; overflow-wrap: break-word;
                        max-height: 80px; overflow-y: auto; }

      /* Analysis result card */
      .analysis-card { background: rgba(46, 204, 113, 0.08); border: 1px solid rgba(46, 204, 113, 0.3);
                       border-radius: 10px; padding: 12px; margin: 10px 0;
                       word-break: break-all; word-wrap: break-word; overflow-wrap: break-word; white-space: normal; }
      .analysis-card p { word-break: break-word; overflow-wrap: break-word; white-space: normal; }
      .analysis-card .label-title { color: #95a5a6; font-size: 11px; text-transform: uppercase;
                                    letter-spacing: 0.5px; margin-bottom: 4px; }
      .analysis-card .value { color: #ecf0f1; font-size: 14px; font-weight: 600; }
      .confidence-high { color: #2ecc71; } .confidence-medium { color: #f39c12; } .confidence-low { color: #e74c3c; }
    "))),

    tabItems(
      # ===== TAB: OVERVIEW =====
      tabItem(tabName = "tab_overview",
        uiOutput("overview_content")
      ),

      # ===== TAB: EDA EXPLORER =====
      tabItem(tabName = "tab_eda",
        uiOutput("eda_content")
      ),

      # ===== TAB: LLM RECOMMENDATIONS =====
      tabItem(tabName = "tab_llm",
        uiOutput("llm_content")
      ),

      # ===== TAB: MODEL TRAINING =====
      tabItem(tabName = "tab_training",
        uiOutput("training_content")
      ),

      # ===== TAB: MODEL EVALUATION =====
      tabItem(tabName = "tab_evaluation",
        uiOutput("evaluation_content")
      )
    )
  )
)

# ==============================================================================
# SERVER
# ==============================================================================

server <- function(input, output, session) {

  # Reactive values
  rv <- reactiveValues(
    raw_data        = NULL,
    pipeline_result = NULL,  # Stores the final output of run_pipeline()
    
    # Add state for progressive rendering
    eda_render_step = 0,
    model_training_step = 0,
    algorithms_to_train = NULL,
    current_training_algorithm = NULL,
    current_algorithm_index = 1,
    status_msg      = NULL,
    is_running      = FALSE,
    analysis        = NULL,
    is_analyzing    = FALSE
  )

  # --- Load uploaded file ---
  observeEvent(input$file_upload, {
    req(input$file_upload)
    tryCatch({
      rv$raw_data <- load_dataset(input$file_upload$datapath)
      rv$pipeline_result <- NULL
      rv$status_msg <- NULL
      rv$analysis <- NULL
    }, error = function(e) {
      showNotification(paste("Error loading file:", e$message), type = "error", duration = 8)
      rv$raw_data <- NULL
    })
  })

  # --- Analyze Dataset Button ---
  output$analyze_section <- renderUI({
    req(rv$raw_data)
    if (is.null(rv$analysis)) {
      actionButton("analyze_btn",
                   label = tagList(icon("brain"), " Analyze Dataset"),
                   class = "btn-block",
                   style = "background: linear-gradient(135deg, #2ecc71, #27ae60);
                            color: white; border: none; font-weight: 600;
                            border-radius: 8px; padding: 10px; font-size: 14px; margin-bottom: 10px;")
    }
  })

  # --- LLM Analysis Execution ---
  observeEvent(input$analyze_btn, {
    req(rv$raw_data)
    api_key <- Sys.getenv("GROQ_API_KEY", unset = "")
    if (nchar(trimws(api_key)) == 0) {
      showNotification("Groq API key not found. Please add GROQ_API_KEY to your .env file.", type = "error")
      return()
    }

    rv$is_analyzing <- TRUE
    rv$status_msg <- "Analyzing dataset with LLM..."
    
    waiter_show(
      html = tagList(
        spin_flower(),
        h4("Analyzing Dataset with LLM...", style = "color: white; margin-top: 20px;")
      ),
      color = "rgba(44, 62, 80, 0.9)"
    )

    tryCatch({
      metadata <- extract_metadata(rv$raw_data)
      rv$analysis <- analyze_dataset(metadata, api_key = api_key)
      
      # Fetch algorithm and preprocessing recommendations based on detected metadata
      target_col <- rv$analysis$target_column
      if (is.na(target_col) || is.null(target_col) || !target_col %in% colnames(rv$raw_data)) {
          target_col <- colnames(rv$raw_data)[length(colnames(rv$raw_data))]
      }
      
      recs <- get_recommendations(metadata, target_col, rv$analysis$problem_type, api_key = api_key)
      
      # Merge recommendations into analysis state
      rv$analysis$algorithms <- recs$algorithms
      rv$analysis$preprocessing <- recs$preprocessing
      rv$analysis$reasoning <- paste0(rv$analysis$reasoning, "\n\nRecommendation Reasoning: ", recs$reasoning)
      
      rv$status_msg <- "Analysis complete!"
      rv$is_analyzing <- FALSE
      waiter_hide()
      showNotification("Dataset analysis complete!", type = "message", duration = 3)
      # Automatically navigate to LLM Recommendations tab to show the results
      updateTabItems(session, "sidebar_menu", "tab_llm")
    }, error = function(e) {
      rv$is_analyzing <- FALSE
      waiter_hide()
      rv$status_msg <- paste("Analysis error:", e$message)
      showNotification(paste("Analysis error:", e$message), type = "error", duration = 10)
    })
  })

  # --- LLM Analysis Results Display ---
  output$analysis_result_ui <- renderUI({
    req(rv$analysis)
    a <- rv$analysis
    conf_class <- paste0("confidence-", a$confidence)

    div(class = "analysis-card",
      div(class = "label-title", "LLM Analysis"),
      div(class = "value",
        icon("lightbulb"), " ",
        toupper(a$learning_type), " — ", toupper(a$problem_type)
      ),
      if (!is.na(a$target_column) && !is.null(a$target_column)) {
        div(style = "margin-top: 6px;",
          div(class = "label-title", "Suggested Target"),
          div(class = "value", icon("bullseye"), " ", a$target_column)
        )
      },
      div(style = "margin-top: 6px;",
        div(class = "label-title", "Confidence"),
        span(class = conf_class, style = "font-weight: 600;",
             icon("signal"), " ", toupper(a$confidence))
      ),
      tags$details(style = "margin-top: 8px; color: #95a5a6; font-size: 12px;",
        tags$summary(style = "cursor: pointer; color: #bdc3c7;", "View reasoning"),
        p(style = "margin-top: 5px; word-wrap: break-word; overflow-wrap: break-word; white-space: normal; width: 100%; display: block;", a$reasoning)
      )
    )
  })

  # --- Dynamic target column selector (shown after analysis) ---
  output$target_col_ui <- renderUI({
    req(rv$raw_data, rv$analysis)
    cols <- colnames(rv$raw_data)
    suggested <- rv$analysis$target_column
    selected <- if (!is.null(suggested) && !is.na(suggested) && suggested %in% cols) suggested else cols[length(cols)]
    tagList(
      selectInput("target_col", label = tagList(icon("bullseye"), " Target Column (override)"),
                  choices = cols, selected = selected, width = "100%"),
      tags$small(style = "color: #95a5a6;", "LLM suggested: ", tags$b(style = "color: #2ecc71;", suggested)),
      br(), br()
    )
  })

  # ===== TAB: DATASET OVERVIEW =====
  output$overview_content <- renderUI({
    if (is.null(rv$raw_data)) {
      div(class = "welcome-banner",
        h1(icon("table"), " Dataset Overview"),
        p("Upload a dataset from the sidebar to view it here.")
      )
    } else {
      fluidRow(
        column(12, div(class = "glass-panel fade-in",
          h3(icon("table"), " Raw Dataset Preview"),
          DTOutput("raw_data_table")
        ))
      )
    }
  })

  output$raw_data_table <- renderDT({
    req(rv$raw_data)
    datatable(rv$raw_data,
              options = list(pageLength = 15, scrollX = TRUE),
              class = "compact stripe hover", rownames = FALSE)
  })

  # ===== TAB: EDA EXPLORER =====
  output$eda_content <- renderUI({
    req(rv$raw_data)
    
    if (rv$eda_render_step == 0) {
      return(div(class = "welcome-banner",
        h2(icon("chart-area"), " Preparing EDA..."),
        p("Upload your dataset and click on the EDA tab to begin analysis.")
      ))
    }
    
    ui_list <- list()
    
    if (rv$eda_render_step >= 1) {
      ui_list[[1]] <- fluidRow(
        column(12, div(class = "glass-panel fade-in",
          h3(icon("list-ol"), " Summary Statistics"),
          DTOutput("eda_summary_stats")
        ))
      )
    }
    
    if (rv$eda_render_step >= 2) {
      ui_list[[2]] <- fluidRow(
        column(12, div(class = "glass-panel fade-in",
          h3(icon("chart-bar"), " Numeric Distributions"),
          plotOutput("eda_distributions_plot", height = "400px")
        ))
      )
    }
    
    if (rv$eda_render_step >= 3) {
      ui_list[[3]] <- fluidRow(
        column(12, div(class = "glass-panel fade-in",
          h3(icon("project-diagram"), " Correlation Matrix"),
          plotOutput("eda_correlation_plot", height = "400px")
        ))
      )
    }
    
    if (rv$eda_render_step >= 4) {
      ui_list[[4]] <- fluidRow(
        column(12, div(class = "glass-panel fade-in",
          h3(icon("exclamation-triangle"), " Outlier Detection"),
          plotOutput("eda_outliers_plot", height = "400px")
        ))
      )
    }
    
    if (rv$eda_render_step >= 5) {
      ui_list[[5]] <- fluidRow(
        column(12, div(class = "glass-panel fade-in",
          h3(icon("bullseye"), " Target Variable Analysis"),
          div(style="color: #95a5a6; margin-bottom: 10px;", "Select a target column in the sidebar to view this analysis."),
          plotOutput("eda_target_analysis", height = "300px")
        ))
      )
    }
    
    do.call(tagList, ui_list)
  })

  output$eda_summary_stats <- renderDT({
    req(rv$raw_data)
    df <- generate_summary_stats(rv$raw_data)
    if (nrow(df) > 0) {
      datatable(df, options = list(pageLength = 10, dom = 't', scrollX = TRUE), class = "compact stripe", rownames = FALSE)
    } else { NULL }
  })
  
  output$eda_distributions_plot <- renderPlot({
    req(rv$raw_data)
    plots <- generate_numeric_distributions(rv$raw_data)
    if (length(plots) > 0) {
        gridExtra::grid.arrange(grobs = plots, ncol = min(3, length(plots)))
    }
  }, bg = "transparent")
  
  output$eda_correlation_plot <- renderPlot({
    req(rv$raw_data)
    cmat <- compute_correlation_matrix(rv$raw_data)
    plot_correlation_heatmap(cmat)
  }, bg = "transparent")
  
  output$eda_outliers_plot <- renderPlot({
    req(rv$raw_data)
    plots <- generate_outlier_boxplots(rv$raw_data)
    if (length(plots) > 0) {
        gridExtra::grid.arrange(grobs = plots, ncol = min(3, length(plots)))
    }
  }, bg = "transparent")

  # --- Pipeline execution trigger ---
  observeEvent(input$run_pipeline_btn, {
    req(rv$raw_data, input$target_col, rv$analysis)

    api_key <- Sys.getenv("GROQ_API_KEY", unset = "")
    if (nchar(trimws(api_key)) == 0) {
      showNotification("Groq API key not found. Please add GROQ_API_KEY to your .env file.", type = "error")
      return()
    }
    if (!input$target_col %in% colnames(rv$raw_data)) {
      showNotification("Selected target column not found in dataset.", type = "error")
      return()
    }

    # Initialize progressive training state
    rv$is_running <- TRUE
    rv$status_msg <- "Initializing pipeline..."
    rv$pipeline_result <- list() # Clear old results
    rv$pipeline_result$model_results <- list()
    rv$pipeline_result$api_key <- api_key
    rv$pipeline_result$target_col <- input$target_col
    rv$pipeline_result$problem_type <- rv$analysis$problem_type
    
    # Reset step states
    rv$model_training_trigger <- 0
    rv$algorithms_to_train <- rv$analysis$algorithms
    rv$current_algorithm_index <- 1
    
    # 1. Pipeline Builder and Data Prep
    tryCatch({
      rv$status_msg <- "Building preprocessing pipeline..."
      
      # We replicate early steps of run_pipeline here so we can hold the state and loop models
      pipeline_res <- build_pipeline(rv$raw_data, input$target_col, rv$analysis$preprocessing, function(msg) rv$status_msg <- msg)
      
      rv$pipeline_result$preprocessing_steps <- pipeline_res$steps_applied
      
      rv$status_msg <- "Splitting train/test sets..."
      splits <- split_train_test(pipeline_res$data, input$target_col)
      
      rv$pipeline_result$train <- splits$train
      rv$pipeline_result$test <- splits$test
      
    }, error = function(e) {
      rv$is_running <- FALSE
      rv$status_msg <- paste("Error in prep:", e$message)
      showNotification(paste("Pipeline initialization error:", e$message), type = "error", duration = 10)
    })
    
    # Switch tab to Training view once prep is done and we are rolling
    if (rv$is_running) {
       updateTabItems(session, "sidebar_menu", "tab_training")
       # Let the UI update, then proceed to model training loop via the observer below.
       shinyjs::delay(1000, { rv$model_training_trigger <- runif(1) })
    }
  })

  # --- Step-by-Step Model Training Loop ---
  observeEvent(rv$model_training_trigger, {
    if (!rv$is_running || rv$model_training_trigger == 0) return()

    # Get algorithm to train
    idx <- rv$current_algorithm_index
    total_algos <- length(rv$algorithms_to_train)
    
    if (idx > total_algos) {
      # All done! Move to evaluation phase
      rv$status_msg <- "All models trained. Finalizing results..."
      
      # Select best model and summarize metrics
      rv$pipeline_result$best_model <- find_best_model(rv$pipeline_result$model_results, rv$pipeline_result$problem_type)
      rv$pipeline_result$results_summary <- create_results_summary(rv$pipeline_result$model_results, rv$pipeline_result$problem_type)
      
      # Complete
      rv$is_running <- FALSE
      rv$status_msg <- "Pipeline Complete!"
      shinyjs::delay(1500, { updateTabItems(session, "sidebar_menu", "tab_evaluation") })
      return()
    }

    algo_name <- rv$algorithms_to_train[idx]
    rv$current_training_algorithm <- algo_name
    rv$status_msg <- paste0("Training ", algo_name, " (", idx, "/", total_algos, ")...")

    # Train this single model in an isolate block to prevent infinite loops
    isolate({
      algo_id <- resolve_algorithm_name(algo_name)
      if (is.null(algo_id)) {
        rv$status_msg <- paste("Unknown algorithm skipped:", algo_name)
        rv$current_algorithm_index <- rv$current_algorithm_index + 1
        shinyjs::delay(500, { if (rv$is_running) rv$model_training_trigger <- runif(1) })
        return()
      }
      
      # Create train control
      is_class <- tolower(rv$pipeline_result$problem_type) != "regression"
      trControl <- create_train_control(method = "cv", folds = 3, is_classification = is_class)
      
      tryCatch({
          trained <- train_single_model(
              train_data        = rv$pipeline_result$train,
              target_col        = rv$pipeline_result$target_col,
              algorithm_id      = algo_id,
              problem_type      = rv$pipeline_result$problem_type,
              train_control     = trControl,
              search_type       = "small",
              progress_callback = function(msg) { rv$status_msg <- msg }
          )
          
          if (!is.null(trained$model) || !is.null(trained$caret_model)) {
              metrics <- evaluate_trained_model(trained, rv$pipeline_result$test, rv$pipeline_result$target_col, rv$pipeline_result$problem_type)
          } else {
             metrics <- list(error = if(!is.null(trained$error)) trained$error else "Training failed")
          }
          
          # Safely extract metrics
          safe_extract <- function(lst, name) { if(!is.null(lst) && name %in% names(lst)) lst[[name]] else NULL }
          
          # Save result piece
          result_list <- list(
            algorithm      = algo_name,
            algorithm_id   = algo_id,
            model          = safe_extract(trained, "model"),
            caret_model    = safe_extract(trained, "caret_model"),
            is_caret       = safe_extract(trained, "is_caret"),
            best_tune      = safe_extract(trained, "best_tune"),
            cv_results     = safe_extract(trained, "cv_results"),
            training_time  = safe_extract(trained, "training_time"),
            accuracy       = safe_extract(metrics, "accuracy"),
            precision      = safe_extract(metrics, "precision"),
            recall         = safe_extract(metrics, "recall"),
            f1_score       = safe_extract(metrics, "f1_score"),
            rmse           = safe_extract(metrics, "rmse"),
            mae            = safe_extract(metrics, "mae"),
            r_squared      = safe_extract(metrics, "r_squared"),
            confusion_matrix    = safe_extract(metrics, "confusion_matrix"),
            feature_importance  = safe_extract(metrics, "feature_importance"),
            error               = safe_extract(metrics, "error")
          )
          
          rv$pipeline_result$model_results[[algo_name]] <- result_list
          
      }, error = function(e) {
          rv$status_msg <- paste("Error training", algo_name, "-", e$message)
      })
      
      # Increment index and re-trigger
      rv$current_algorithm_index <- rv$current_algorithm_index + 1
      # Delay before next model to let UI update
      shinyjs::delay(800, { if (rv$is_running) rv$model_training_trigger <- runif(1) })
    })
  })

  # EDA Progression Trigger
  observeEvent(input$sidebar_menu, {
    if (input$sidebar_menu == "tab_eda" && !is.null(rv$raw_data) && rv$eda_render_step == 0) {
      rv$eda_render_step <- 1
      
      # Schedule subsequent steps
      shinyjs::delay(1000, { if (rv$eda_render_step == 1) rv$eda_render_step <- 2 })
      shinyjs::delay(2500, { if (rv$eda_render_step == 2) rv$eda_render_step <- 3 })
      shinyjs::delay(4000, { if (rv$eda_render_step == 3) rv$eda_render_step <- 4 })
      shinyjs::delay(5500, { if (rv$eda_render_step == 4) rv$eda_render_step <- 5 })
    }
  })

  # EDA: Target Variable Analysis
  output$eda_target_analysis <- renderPlot({
    req(rv$raw_data, input$target_col)
    if (!input$target_col %in% colnames(rv$raw_data)) return(NULL)
    result <- analyze_target_variable(rv$raw_data, input$target_col)
    result$plot
  }, bg = "transparent")

  # ===== TAB: MODEL TRAINING =====
  output$training_content <- renderUI({
    if (is.null(rv$pipeline_result) || length(rv$pipeline_result) == 0) {
      return(div(class = "welcome-banner",
        h1(icon("cogs"), " Model Training"),
        p("Configure and run the pipeline from the sidebar to start training models.")
      ))
    }
    
    # Render steps dynamically based on state
    ui_elements <- list()
    
    # Preparation Step is always visible once pipeline_result exists
    ui_elements[[1]] <- div(class = "glass-panel fade-in",
      h3(icon("tools"), " Pipeline Preparation"),
      p("Preprocessing applied: ", tags$b(paste(rv$pipeline_result$preprocessing_steps %||% "None", collapse=", "))),
      if (!is.null(rv$pipeline_result$train)) {
         p("Train / Test Split: ", tags$b(nrow(rv$pipeline_result$train)), " train rows, ", tags$b(nrow(rv$pipeline_result$test)), " test rows")
      }
    )
    
    # Models loop
    if (!is.null(rv$algorithms_to_train) && length(rv$algorithms_to_train) > 0) {
      algos <- rv$algorithms_to_train
      curr_idx <- rv$current_algorithm_index
      
      model_uis <- lapply(seq_along(algos), function(i) {
        algo <- algos[i]
        is_done <- i < curr_idx
        is_active <- i == curr_idx && rv$is_running
        
        status_icon <- if (is_done) icon("check-circle", style="color:#2ecc71;") 
                       else if (is_active) icon("spinner", class="fa-spin", style="color:#3498db;") 
                       else icon("circle", style="color:#7f8c8d;")
                       
        status_text <- if (is_done) "Completed" else if (is_active) "Training..." else "Pending"
        
        res_text <- NULL
        if (is_done && !is.null(rv$pipeline_result$model_results[[algo]])) {
           res <- rv$pipeline_result$model_results[[algo]]
           
           if (!is.null(res$error)) {
             res_text <- p(style="margin-bottom:0; color:#e74c3c; font-size: 12px;", "Error: ", res$error)
           } else {
             acc_text <- if("accuracy" %in% names(res) && !is.null(res$accuracy) && !is.na(res$accuracy)) paste("Acc:", round(res$accuracy,3)) else paste("RMSE:", if(!is.null(res$rmse)) round(res$rmse,3) else "N/A")
             res_text <- p(style="margin-bottom:0; color:#95a5a6; font-size: 12px;", 
                           "Time: ", res$training_time %||% "0.0", "s | ", acc_text)
           }
        }
        
        div(style = "padding: 10px; margin-bottom: 8px; border-left: 4px solid #3498db; background: rgba(0,0,0,0.2); border-radius: 5px;",
          h4(status_icon, " ", algo, style="margin-top:0; color:#ecf0f1;"),
          p(style="margin-bottom:0; color:#bdc3c7;", "Status: ", tags$b(status_text)),
          res_text
        )
      })
      
      ui_elements[[2]] <- div(class = "glass-panel fade-in", style="margin-top: 20px;",
        h3(icon("layer-group"), " Training Progress"),
        do.call(tagList, model_uis)
      )
    }

    do.call(tagList, ui_elements)
  })

  # ===== TAB: MODEL EVALUATION =====
  output$evaluation_content <- renderUI({
    res <- rv$pipeline_result
    
    # Show loading screen if pipeline is running
    if (rv$is_running) {
      return(div(class = "glass-panel", style = "text-align: center; padding: 60px 20px;",
        div(style = "font-size: 48px; color: #9b59b6; margin-bottom: 20px;",
          icon("cogs", class = "fa-spin")
        ),
        h2(style = "color: #ecf0f1; margin-bottom: 10px;", "Training Models in Progress..."),
        p(style = "color: #95a5a6; font-size: 16px; margin-bottom: 20px;", 
          if (!is.null(rv$status_msg)) rv$status_msg else "Please wait while models are being trained and evaluated."),
        if (!is.null(rv$current_training_algorithm)) {
          div(style = "margin-top: 20px;",
            div(class = "badge-algo", 
              icon("brain"), " Currently Training: ", rv$current_training_algorithm
            ),
            if (!is.null(rv$algorithms_to_train) && !is.null(rv$current_algorithm_index)) {
              p(style = "color: #bdc3c7; margin-top: 15px; font-size: 14px;",
                sprintf("Progress: %d / %d models completed", 
                        rv$current_algorithm_index - 1, 
                        length(rv$algorithms_to_train))
              )
            }
          )
        }
      ))
    }
    
    # Show welcome message if no results yet
    if (is.null(res) || length(res$model_results) == 0) {
      return(div(class = "welcome-banner",
        h1(icon("chart-bar"), " Model Evaluation"),
        p("Train models first to see evaluation metrics here."),
        div(style = "margin-top: 30px;",
          div(class = "step",
            div(class = "num", "1"),
            div(class = "desc", "Upload Dataset")
          ),
          div(class = "step",
            div(class = "num", "2"),
            div(class = "desc", "Analyze with LLM")
          ),
          div(class = "step",
            div(class = "num", "3"),
            div(class = "desc", "Run Pipeline")
          ),
          div(class = "step",
            div(class = "num", "4"),
            div(class = "desc", "View Results")
          )
        )
      ))
    }
    
    mr <- rv$pipeline_result$model_results
    best <- rv$pipeline_result$best_model
    problem_type <- tolower(rv$pipeline_result$problem_type)
    is_classification <- problem_type != "regression"

    # Build comparison data frame for chart
    comp_df_chart <- do.call(rbind, lapply(names(mr), function(nm) {
      m <- mr[[nm]]
      score <- if (is_classification) {
        acc <- m$accuracy
        if (is.null(acc) || is.na(acc)) 0 else round(as.numeric(acc) * 100, 2)
      } else {
        rmse <- m$rmse
        if (is.null(rmse) || is.na(rmse)) 0 else as.numeric(rmse)
      }
      
      data.frame(
        Algorithm = nm,
        Score = score,
        stringsAsFactors = FALSE
      )
    }))

    tagList(
      # Best model card
      if (!is.null(best)) {
        best_score <- if (is_classification) {
          acc <- best$accuracy %||% 0
          if (is.numeric(acc) && !is.na(acc)) paste0(round(acc * 100, 2), "%") else "N/A"
        } else {
          rmse <- best$rmse %||% NA
          if (is.numeric(rmse) && !is.na(rmse)) paste0("RMSE: ", round(rmse, 4)) else "N/A"
        }
        
        fluidRow(
          column(12, div(class = "best-model-card",
            div(class = "label-text", icon("trophy"), " Best Model"),
            h2(best$algorithm %||% "Unknown"),
            div(class = "score", best_score),
            div(class = "label-text",
              if (is_classification) "ACCURACY" else "ROOT MEAN SQUARED ERROR")
          ))
        )
      },

      # Comparison chart
      fluidRow(
        column(12, div(class = "glass-panel",
          h3(icon("chart-bar"), " Model Comparison"),
          plotOutput("comparison_chart", height = "350px")
        ))
      ),

      # Comparison table
      fluidRow(
        column(12, div(class = "glass-panel",
          h3(icon("table"), " Detailed Results"),
          DTOutput("results_summary_table")
        ))
      ),

      # Confusion matrices (classification only)
      if (is_classification) {
        fluidRow(
          column(12, div(class = "glass-panel",
            h3(icon("th"), " Confusion Matrices"),
            uiOutput("confusion_matrices")
          ))
        )
      }
    )
  })

  # ===== TAB: LLM RECOMMENDATIONS =====
  output$llm_content <- renderUI({
    if (is.null(rv$analysis)) {
      div(class = "welcome-banner",
        h1(icon("brain"), " LLM Recommendations"),
        p("Upload a dataset and click 'Analyze Dataset' to see AI suggestions.")
      )
    } else {
      a <- rv$analysis
      conf_class <- paste0("confidence-", a$confidence)

      tagList(
        fluidRow(
          column(12, div(class = "glass-panel",
            h3(icon("lightbulb"), " AI Analysis Summary"),
            fluidRow(
              column(4, p("Learning Type"), h4(toupper(a$learning_type), style = "color: #3498db; font-weight: 600;")),
              column(4, p("Problem Type"), h4(toupper(a$problem_type), style = "color: #e74c3c; font-weight: 600;")),
              column(4, p("Confidence"), h4(toupper(a$confidence), class = conf_class, style = "font-weight: 600;"))
            ),
            hr(style = "border-color: rgba(155, 89, 182, 0.2);"),
            h4("Reasoning", style = "color: #ecf0f1; margin-top: 15px;"),
            p(a$reasoning, style = "color: #bdc3c7; line-height: 1.6; font-size: 15px;")
          ))
        ),

        fluidRow(
          column(6, div(class = "glass-panel",
            h3(icon("cogs"), " Recommended Algorithms"),
            lapply(a$algorithms, function(algo) span(class = "badge-algo", icon("project-diagram"), " ", algo)),
            p(style = "margin-top: 15px; color: #95a5a6; font-size: 13px;",
              icon("info-circle"), " These algorithms will be trained and compared automatically if you run the pipeline.")
          )),
          column(6, div(class = "glass-panel",
            h3(icon("magic"), " Preprocessing Steps"),
            if (length(a$preprocessing) > 0) {
              lapply(a$preprocessing, function(step) span(class = "badge-preprocess", icon("wrench"), " ", step))
            } else {
              p("No special preprocessing recommended.")
            }
          ))
        )
      )
    }
  })

  # ===== MODEL EVALUATION HELPER OUTPUTS =====
  
  # Results table
  output$results_summary_table <- renderDT({
    req(rv$pipeline_result$results_summary)
    datatable(rv$pipeline_result$results_summary,
              options = list(pageLength = 10, dom = 't',
                             initComplete = JS(
                               "function(settings, json) {",
                               "$(this.api().table().header()).css({'background-color': '#2a2a4a', 'color': '#ecf0f1'});",
                               "}")),
              class = "compact stripe hover", rownames = FALSE, selection = 'single')
  })

  # Comparison chart
  output$comparison_chart <- renderPlot({
    req(rv$pipeline_result)
    mr <- rv$pipeline_result$model_results
    problem_type <- tolower(rv$pipeline_result$problem_type)
    is_classification <- problem_type != "regression"

    comp_df <- do.call(rbind, lapply(names(mr), function(nm) {
      m <- mr[[nm]]
      data.frame(
        Algorithm = nm,
        Score     = if (is_classification) ifelse(is.null(m$accuracy) || is.na(m$accuracy), 0, round(m$accuracy * 100, 2))
                    else ifelse(is.null(m$rmse) || is.na(m$rmse), 0, m$rmse),
        stringsAsFactors = FALSE
      )
    }))

    if (is_classification) {
      comp_df <- comp_df[order(comp_df$Score, decreasing = TRUE), ]
      comp_df$Algorithm <- factor(comp_df$Algorithm, levels = comp_df$Algorithm)

      ggplot(comp_df, aes(x = Algorithm, y = Score, fill = Score)) +
        geom_col(width = 0.6, show.legend = FALSE) +
        geom_text(aes(label = paste0(Score, "%")), vjust = -0.5, color = "white", size = 5, fontface = "bold") +
        scale_fill_gradient(low = "#e74c3c", high = "#2ecc71") +
        labs(x = NULL, y = "Accuracy (%)", title = "Model Accuracy Comparison") +
        ylim(0, max(comp_df$Score, na.rm = TRUE) * 1.15) +
        theme_minimal(base_size = 14) +
        theme(
          plot.background  = element_rect(fill = "transparent", color = NA),
          panel.background = element_rect(fill = "transparent", color = NA),
          text             = element_text(color = "#ecf0f1"),
          axis.text        = element_text(color = "#bdc3c7", size = 12),
          axis.title       = element_text(color = "#95a5a6"),
          plot.title       = element_text(color = "#ecf0f1", face = "bold", hjust = 0.5),
          panel.grid.major.x = element_blank(),
          panel.grid.minor   = element_blank(),
          panel.grid.major.y = element_line(color = "grey30")
        )
    } else {
      comp_df <- comp_df[order(comp_df$Score), ]
      comp_df$Algorithm <- factor(comp_df$Algorithm, levels = comp_df$Algorithm)

      ggplot(comp_df, aes(x = Algorithm, y = Score, fill = Score)) +
        geom_col(width = 0.6, show.legend = FALSE) +
        geom_text(aes(label = round(Score, 4)), vjust = -0.5, color = "white", size = 5, fontface = "bold") +
        scale_fill_gradient(high = "#e74c3c", low = "#2ecc71") +
        labs(x = NULL, y = "RMSE", title = "Model RMSE Comparison (Lower is Better)") +
        ylim(0, max(comp_df$Score, na.rm = TRUE) * 1.2) +
        theme_minimal(base_size = 14) +
        theme(
          plot.background  = element_rect(fill = "transparent", color = NA),
          panel.background = element_rect(fill = "transparent", color = NA),
          text             = element_text(color = "#ecf0f1"),
          axis.text        = element_text(color = "#bdc3c7", size = 12),
          axis.title       = element_text(color = "#95a5a6"),
          plot.title       = element_text(color = "#ecf0f1", face = "bold", hjust = 0.5),
          panel.grid.major.x = element_blank(),
          panel.grid.minor   = element_blank(),
          panel.grid.major.y = element_line(color = "grey30")
        )
    }
  }, bg = "transparent")

  # Confusion matrices
  output$confusion_matrices <- renderUI({
    req(rv$pipeline_result)
    mr <- rv$pipeline_result$model_results

    cms <- lapply(names(mr), function(nm) {
      m <- mr[[nm]]
      if (!is.null(m$confusion_matrix)) {
        cm <- m$confusion_matrix
        cm_df <- as.data.frame.matrix(cm)
        div(style = "display: inline-block; vertical-align: top; margin: 10px 15px;",
          h4(style = "color: #ecf0f1; text-align: center;", nm),
          tags$table(
            style = "border-collapse: collapse; margin: auto;",
            tags$tr(
              tags$th(style = "padding: 8px; background: #2a2a4a; color: #95a5a6;", ""),
              lapply(colnames(cm_df), function(cn) {
                tags$th(style = "padding: 8px 14px; background: #2a2a4a; color: #ecf0f1;", cn)
              })
            ),
            lapply(rownames(cm_df), function(rn) {
              tags$tr(
                tags$td(style = "padding: 8px 14px; background: #2a2a4a; color: #ecf0f1; font-weight: 600;", rn),
                lapply(cm_df[rn, ], function(val) {
                  bg <- if (rn == names(cm_df)[match(rn, rownames(cm_df))]) "rgba(46, 204, 113, 0.2)" else "rgba(231, 76, 60, 0.1)"
                  tags$td(style = paste0("padding: 8px 14px; text-align: center; color: #ecf0f1; background:", bg, ";"), val)
                })
              )
            })
          )
        )
      }
    })

    div(style = "text-align: center; overflow-x: auto;", cms)
  })
}

# ==============================================================================
# Run the app
# ==============================================================================

shinyApp(ui = ui, server = server)
