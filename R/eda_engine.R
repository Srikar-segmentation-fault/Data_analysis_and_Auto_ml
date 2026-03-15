# ==============================================================================
# eda_engine.R — Advanced Exploratory Data Analysis Engine
# ==============================================================================

source("R/eda.R")

# ==============================================================================
# Numeric Distribution Plots
# ==============================================================================

#' Generate histogram + density plots for all numeric columns
#'
#' @param data data.frame
#' @param max_cols Maximum number of columns to plot (to avoid overload)
#' @return A list of ggplot objects, one per numeric column
generate_numeric_distributions <- function(data, max_cols = 12) {
  numeric_cols <- names(data)[sapply(data, is.numeric)]
  if (length(numeric_cols) == 0) return(list())

  numeric_cols <- head(numeric_cols, max_cols)

  plots <- lapply(numeric_cols, function(col_name) {
    col_data <- data[[col_name]][!is.na(data[[col_name]])]
    if (length(col_data) < 2) return(NULL)

    df <- data.frame(value = col_data)

    ggplot2::ggplot(df, ggplot2::aes(x = value)) +
      ggplot2::geom_histogram(
        ggplot2::aes(y = ggplot2::after_stat(density)),
        bins = 30, fill = "#8e44ad", alpha = 0.7, color = "#2d1b69"
      ) +
      ggplot2::geom_density(color = "#3498db", linewidth = 1.2) +
      ggplot2::labs(title = col_name, x = NULL, y = "Density") +
      ggplot2::theme_minimal(base_size = 12) +
      ggplot2::theme(
        plot.background  = ggplot2::element_rect(fill = "transparent", color = NA),
        panel.background = ggplot2::element_rect(fill = "transparent", color = NA),
        text             = ggplot2::element_text(color = "#ecf0f1"),
        axis.text        = ggplot2::element_text(color = "#bdc3c7"),
        axis.title       = ggplot2::element_text(color = "#95a5a6"),
        plot.title       = ggplot2::element_text(color = "#ecf0f1", face = "bold", hjust = 0.5, size = 14),
        panel.grid.major = ggplot2::element_line(color = "grey30"),
        panel.grid.minor = ggplot2::element_blank()
      )
  })

  names(plots) <- numeric_cols
  Filter(Negate(is.null), plots)
}

# ==============================================================================
# Correlation Matrix
# ==============================================================================

#' Generate a correlation matrix for numeric columns
#'
#' @param data data.frame
#' @return A correlation matrix (numeric matrix)
compute_correlation_matrix <- function(data) {
  numeric_data <- data[, sapply(data, is.numeric), drop = FALSE]
  if (ncol(numeric_data) < 2) return(NULL)

  cor(numeric_data, use = "pairwise.complete.obs")
}

#' Plot correlation heatmap using ggplot2 (no corrplot dependency for rendering)
#'
#' @param cor_matrix Correlation matrix from compute_correlation_matrix()
#' @return A ggplot object
plot_correlation_heatmap <- function(cor_matrix) {
  if (is.null(cor_matrix)) return(NULL)

  # Melt the correlation matrix
  vars <- rownames(cor_matrix)
  melted <- expand.grid(Var1 = vars, Var2 = vars, stringsAsFactors = FALSE)
  melted$value <- as.vector(cor_matrix)

  # Order by original variable order
  melted$Var1 <- factor(melted$Var1, levels = rev(vars))
  melted$Var2 <- factor(melted$Var2, levels = vars)

  ggplot2::ggplot(melted, ggplot2::aes(x = Var2, y = Var1, fill = value)) +
    ggplot2::geom_tile(color = "#1a1a2e", linewidth = 0.5) +
    ggplot2::geom_text(
      ggplot2::aes(label = round(value, 2)),
      color = "white", size = 3.5
    ) +
    ggplot2::scale_fill_gradient2(
      low = "#e74c3c", mid = "#1a1a2e", high = "#2ecc71",
      midpoint = 0, limit = c(-1, 1), name = "Correlation"
    ) +
    ggplot2::labs(title = "Feature Correlation Matrix", x = NULL, y = NULL) +
    ggplot2::theme_minimal(base_size = 12) +
    ggplot2::theme(
      plot.background  = ggplot2::element_rect(fill = "transparent", color = NA),
      panel.background = ggplot2::element_rect(fill = "transparent", color = NA),
      text             = ggplot2::element_text(color = "#ecf0f1"),
      axis.text.x      = ggplot2::element_text(color = "#bdc3c7", angle = 45, hjust = 1, size = 11),
      axis.text.y      = ggplot2::element_text(color = "#bdc3c7", size = 11),
      plot.title       = ggplot2::element_text(color = "#ecf0f1", face = "bold", hjust = 0.5),
      legend.text      = ggplot2::element_text(color = "#bdc3c7"),
      legend.title     = ggplot2::element_text(color = "#ecf0f1"),
      panel.grid       = ggplot2::element_blank()
    )
}

# ==============================================================================
# Outlier Detection
# ==============================================================================

#' Detect outliers using the IQR method for all numeric columns
#'
#' @param data data.frame
#' @return A data.frame with columns: Column, N_Outliers, Pct_Outliers, Lower_Bound, Upper_Bound
detect_outliers <- function(data) {
  numeric_cols <- names(data)[sapply(data, is.numeric)]
  if (length(numeric_cols) == 0) {
    return(data.frame(
      Column = character(0), N_Outliers = integer(0),
      Pct_Outliers = numeric(0), Lower_Bound = numeric(0),
      Upper_Bound = numeric(0), stringsAsFactors = FALSE
    ))
  }

  results <- lapply(numeric_cols, function(col_name) {
    x <- data[[col_name]]
    x_clean <- x[!is.na(x)]
    if (length(x_clean) < 4) {
      return(data.frame(
        Column = col_name, N_Outliers = 0, Pct_Outliers = 0,
        Lower_Bound = NA, Upper_Bound = NA, stringsAsFactors = FALSE
      ))
    }
    q1 <- quantile(x_clean, 0.25)
    q3 <- quantile(x_clean, 0.75)
    iqr <- q3 - q1
    lower <- q1 - 1.5 * iqr
    upper <- q3 + 1.5 * iqr
    n_outliers <- sum(x_clean < lower | x_clean > upper)
    data.frame(
      Column = col_name,
      N_Outliers = n_outliers,
      Pct_Outliers = round(100 * n_outliers / length(x_clean), 2),
      Lower_Bound = round(lower, 2),
      Upper_Bound = round(upper, 2),
      stringsAsFactors = FALSE
    )
  })

  do.call(rbind, results)
}

#' Generate boxplots for numeric columns to visualize outliers
#'
#' @param data data.frame
#' @param max_cols Maximum number of columns to plot
#' @return A list of ggplot objects
generate_outlier_boxplots <- function(data, max_cols = 12) {
  numeric_cols <- names(data)[sapply(data, is.numeric)]
  if (length(numeric_cols) == 0) return(list())

  numeric_cols <- head(numeric_cols, max_cols)

  plots <- lapply(numeric_cols, function(col_name) {
    col_data <- data[[col_name]][!is.na(data[[col_name]])]
    if (length(col_data) < 4) return(NULL)

    df <- data.frame(value = col_data)

    ggplot2::ggplot(df, ggplot2::aes(x = "", y = value)) +
      ggplot2::geom_boxplot(
        fill = "#8e44ad", alpha = 0.6, color = "#bdc3c7",
        outlier.colour = "#e74c3c", outlier.size = 2, outlier.alpha = 0.7
      ) +
      ggplot2::labs(title = col_name, x = NULL, y = NULL) +
      ggplot2::coord_flip() +
      ggplot2::theme_minimal(base_size = 12) +
      ggplot2::theme(
        plot.background  = ggplot2::element_rect(fill = "transparent", color = NA),
        panel.background = ggplot2::element_rect(fill = "transparent", color = NA),
        text             = ggplot2::element_text(color = "#ecf0f1"),
        axis.text        = ggplot2::element_text(color = "#bdc3c7"),
        plot.title       = ggplot2::element_text(color = "#ecf0f1", face = "bold", hjust = 0.5, size = 14),
        panel.grid.major = ggplot2::element_line(color = "grey30"),
        panel.grid.minor = ggplot2::element_blank()
      )
  })

  names(plots) <- numeric_cols
  Filter(Negate(is.null), plots)
}

# ==============================================================================
# Target Variable Analysis
# ==============================================================================

#' Analyze the target variable: distribution for classification, histogram for regression
#'
#' @param data data.frame
#' @param target_col Name of the target column
#' @return A list with: type ("classification" or "regression"), plot (ggplot), stats (list)
analyze_target_variable <- function(data, target_col) {
  if (!target_col %in% colnames(data)) {
    stop("Target column '", target_col, "' not found in dataset.")
  }

  target <- data[[target_col]]
  n_unique <- length(unique(na.omit(target)))

  # Heuristic: if factor/character or few unique numeric values → classification
  is_classification <- is.character(target) || is.factor(target) || n_unique <= 15

  if (is_classification) {
    target_factor <- as.factor(target)
    freq <- as.data.frame(table(Class = target_factor))
    freq$Pct <- round(100 * freq$Freq / sum(freq$Freq), 1)

    plot <- ggplot2::ggplot(freq, ggplot2::aes(x = reorder(Class, -Freq), y = Freq, fill = Class)) +
      ggplot2::geom_col(show.legend = FALSE, alpha = 0.85) +
      ggplot2::geom_text(
        ggplot2::aes(label = paste0(Freq, " (", Pct, "%)")),
        vjust = -0.5, color = "white", size = 4, fontface = "bold"
      ) +
      ggplot2::scale_fill_manual(values = colorRampPalette(c("#8e44ad", "#3498db", "#2ecc71", "#e74c3c"))(n_unique)) +
      ggplot2::labs(title = paste("Target:", target_col, "— Class Distribution"),
                    x = NULL, y = "Count") +
      ggplot2::ylim(0, max(freq$Freq) * 1.15) +
      ggplot2::theme_minimal(base_size = 14) +
      ggplot2::theme(
        plot.background  = ggplot2::element_rect(fill = "transparent", color = NA),
        panel.background = ggplot2::element_rect(fill = "transparent", color = NA),
        text             = ggplot2::element_text(color = "#ecf0f1"),
        axis.text        = ggplot2::element_text(color = "#bdc3c7", size = 12),
        axis.title       = ggplot2::element_text(color = "#95a5a6"),
        plot.title       = ggplot2::element_text(color = "#ecf0f1", face = "bold", hjust = 0.5),
        panel.grid.major.x = ggplot2::element_blank(),
        panel.grid.minor   = ggplot2::element_blank(),
        panel.grid.major.y = ggplot2::element_line(color = "grey30")
      )

    stats <- list(
      type = "classification",
      n_classes = n_unique,
      class_counts = freq,
      is_imbalanced = max(freq$Freq) / min(freq$Freq) > 3
    )
  } else {
    # Regression target
    target_clean <- target[!is.na(target)]
    df <- data.frame(value = target_clean)

    plot <- ggplot2::ggplot(df, ggplot2::aes(x = value)) +
      ggplot2::geom_histogram(
        ggplot2::aes(y = ggplot2::after_stat(density)),
        bins = 40, fill = "#2ecc71", alpha = 0.7, color = "#1a1a2e"
      ) +
      ggplot2::geom_density(color = "#e74c3c", linewidth = 1.2) +
      ggplot2::labs(title = paste("Target:", target_col, "— Distribution"),
                    x = target_col, y = "Density") +
      ggplot2::theme_minimal(base_size = 14) +
      ggplot2::theme(
        plot.background  = ggplot2::element_rect(fill = "transparent", color = NA),
        panel.background = ggplot2::element_rect(fill = "transparent", color = NA),
        text             = ggplot2::element_text(color = "#ecf0f1"),
        axis.text        = ggplot2::element_text(color = "#bdc3c7", size = 12),
        axis.title       = ggplot2::element_text(color = "#95a5a6"),
        plot.title       = ggplot2::element_text(color = "#ecf0f1", face = "bold", hjust = 0.5),
        panel.grid.major = ggplot2::element_line(color = "grey30"),
        panel.grid.minor = ggplot2::element_blank()
      )

    stats <- list(
      type = "regression",
      mean = round(mean(target_clean), 4),
      median = median(target_clean),
      sd = round(sd(target_clean), 4),
      skewness = round((mean(target_clean) - median(target_clean)) / sd(target_clean), 4)
    )
  }

  list(type = stats$type, plot = plot, stats = stats)
}

# ==============================================================================
# Summary Statistics Table
# ==============================================================================

#' Generate a detailed summary statistics table for all numeric columns
#'
#' @param data data.frame
#' @return A data.frame with statistics per numeric column
generate_summary_stats <- function(data) {
  numeric_cols <- names(data)[sapply(data, is.numeric)]
  if (length(numeric_cols) == 0) return(data.frame())

  stats_list <- lapply(numeric_cols, function(col_name) {
    x <- data[[col_name]]
    x_clean <- x[!is.na(x)]
    data.frame(
      Column  = col_name,
      Count   = length(x_clean),
      Missing = sum(is.na(x)),
      Mean    = round(mean(x_clean), 2),
      Median  = round(median(x_clean), 2),
      SD      = round(sd(x_clean), 2),
      Min     = round(min(x_clean), 2),
      Max     = round(max(x_clean), 2),
      Q1      = round(quantile(x_clean, 0.25), 2),
      Q3      = round(quantile(x_clean, 0.75), 2),
      stringsAsFactors = FALSE,
      check.names = FALSE
    )
  })

  do.call(rbind, stats_list)
}
