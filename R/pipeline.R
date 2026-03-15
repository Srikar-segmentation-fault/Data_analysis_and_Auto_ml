# ==============================================================================
# pipeline.R — ML Pipeline Controller (Upgraded)
# ==============================================================================
# Orchestrates the full AutoML pipeline:
#   1. EDA
#   2. Metadata extraction
#   3. LLM recommendation
#   4. LLM-driven preprocessing
#   5. Train/test split
#   6. Model training (via model_trainer.R + algorithm_registry.R)
#   7. Best model selection
# ==============================================================================

source("R/data_loader.R")
source("R/eda.R")
source("R/metadata.R")
source("R/llm_api.R")
source("R/preprocess.R")
source("R/pipeline_builder.R")
source("R/model_trainer.R")  # Sources algorithm_registry.R internally

#' Run the full AutoML pipeline
#'
#' @param data data.frame (the raw uploaded dataset)
#' @param target_col Name of the target column
#' @param problem_type Problem type (classification/regression/clustering)
#' @param api_key Groq API key
#' @param cv_folds Number of cross-validation folds (default 5)
#' @param search_type Hyperparameter search: "small" (fast) or "grid" (exhaustive)
#' @param use_parallel Enable parallel training (default FALSE)
#' @param progress_callback Optional function(message) for reporting progress
#' @return List with: eda_summary, metadata_text, llm_result, model_results,
#'         best_model, results_summary
run_pipeline <- function(data, target_col, problem_type = "classification",
                         api_key = NULL, cv_folds = 5, search_type = "small",
                         use_parallel = FALSE, progress_callback = NULL) {

  notify <- function(msg) {
    if (is.function(progress_callback)) progress_callback(msg)
  }

  results <- list()

  # Step 1: EDA
  notify("Running Exploratory Data Analysis...")
  results$eda_summary  <- dataset_summary(data)
  results$column_types <- column_types(data)
  results$missing_vals <- missing_values(data)

  # Step 2: Metadata extraction
  notify("Extracting dataset metadata...")
  results$metadata_text <- extract_metadata(data)

  # Step 3: LLM recommendation (using JSON-based prompt)
  notify("Calling LLM for algorithm recommendations...")
  llm_rec <- get_recommendations(results$metadata_text, target_col, problem_type, api_key)
  results$llm_raw <- llm_rec$reasoning
  results$llm_result <- list(
    problem_type  = problem_type,
    algorithms    = llm_rec$algorithms,
    preprocessing = llm_rec$preprocessing,
    reasoning     = llm_rec$reasoning
  )

  # Step 4: LLM-driven preprocessing pipeline
  notify("Building preprocessing pipeline from LLM suggestions...")
  pipeline_result <- build_pipeline(data, target_col, llm_rec$preprocessing, progress_callback)
  preprocessed_data <- pipeline_result$data
  results$preprocessing_steps <- pipeline_result$steps_applied

  # Step 5: Train/test split
  notify("Splitting data into train/test sets...")
  splits <- split_train_test(preprocessed_data, target_col)
  results$train <- splits$train
  results$test  <- splits$test

  # Step 6: Train models via the new training engine
  notify(paste("Training", length(results$llm_result$algorithms),
               "models with", cv_folds, "-fold cross-validation..."))
  results$model_results <- train_all_models(
    train_data        = splits$train,
    test_data         = splits$test,
    target_col        = target_col,
    algorithm_names   = results$llm_result$algorithms,
    problem_type      = problem_type,
    cv_folds          = cv_folds,
    search_type       = search_type,
    use_parallel      = use_parallel,
    progress_callback = progress_callback
  )

  # Step 7: Find best model using richer metrics
  results$best_model <- find_best_model(results$model_results, problem_type)

  # Step 8: Create a summary table for UI display
  results$results_summary <- create_results_summary(results$model_results, problem_type)

  notify("Pipeline complete!")
  return(results)
}

#' Find the best model from training results
#'
#' @param model_results List of model results from training
#' @param problem_type "classification" or "regression"
#' @return List with best model info
find_best_model <- function(model_results, problem_type) {
  if (length(model_results) == 0) return(NULL)
  
  is_classification <- tolower(problem_type) != "regression"
  
  best_name <- NULL
  best_score <- if (is_classification) -Inf else Inf
  
  for (name in names(model_results)) {
    m <- model_results[[name]]
    
    if (is_classification) {
      # For classification: HIGHER accuracy is better
      score <- m$accuracy
      if (!is.null(score) && !is.na(score) && is.numeric(score)) {
        if (score > best_score) {
          best_score <- score
          best_name <- name
        }
      }
    } else {
      # For regression: LOWER RMSE is better
      score <- m$rmse
      if (!is.null(score) && !is.na(score) && is.numeric(score) && score > 0) {
        if (score < best_score) {
          best_score <- score
          best_name <- name
        }
      }
    }
  }
  
  # Return the best model with all its metrics
  if (!is.null(best_name)) {
    best_model <- model_results[[best_name]]
    best_model$algorithm <- best_name
    return(best_model)
  }
  
  return(NULL)
}

#' Create a summary table of all model results
#'
#' @param model_results List of model results
#' @param problem_type "classification" or "regression"
#' @return data.frame with summary metrics
create_results_summary <- function(model_results, problem_type) {
  if (length(model_results) == 0) {
    return(data.frame())
  }
  
  is_classification <- tolower(problem_type) != "regression"
  
  rows <- lapply(names(model_results), function(name) {
    m <- model_results[[name]]
    
    if (is_classification) {
      data.frame(
        Algorithm = name,
        Accuracy = ifelse(is.null(m$accuracy), NA, round(m$accuracy, 4)),
        Precision = ifelse(is.null(m$precision), NA, round(m$precision, 4)),
        Recall = ifelse(is.null(m$recall), NA, round(m$recall, 4)),
        F1_Score = ifelse(is.null(m$f1_score), NA, round(m$f1_score, 4)),
        Training_Time = ifelse(is.null(m$training_time), NA, round(m$training_time, 2)),
        stringsAsFactors = FALSE
      )
    } else {
      data.frame(
        Algorithm = name,
        RMSE = ifelse(is.null(m$rmse), NA, round(m$rmse, 4)),
        MAE = ifelse(is.null(m$mae), NA, round(m$mae, 4)),
        R_Squared = ifelse(is.null(m$r_squared), NA, round(m$r_squared, 4)),
        Training_Time = ifelse(is.null(m$training_time), NA, round(m$training_time, 2)),
        stringsAsFactors = FALSE
      )
    }
  })
  
  do.call(rbind, rows)
}
