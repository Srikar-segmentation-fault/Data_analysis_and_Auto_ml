# ==============================================================================
# eda.R — Exploratory Data Analysis (Lightweight)
# ==============================================================================

#' Get a high-level summary of the dataset
#'
#' @param data data.frame
#' @return Named list with row count, column count, numeric count, categorical count
dataset_summary <- function(data) {
  col_type_vec <- column_types(data)
  n_numeric    <- sum(col_type_vec == "numeric")
  n_categorical <- sum(col_type_vec == "categorical")

  list(
    n_rows        = nrow(data),
    n_cols        = ncol(data),
    n_numeric     = n_numeric,
    n_categorical = n_categorical,
    col_names     = colnames(data)
  )
}

#' Classify each column as numeric or categorical
#'
#' @param data data.frame
#' @return Named character vector: "numeric" or "categorical" per column
column_types <- function(data) {
  sapply(data, function(col) {
    if (is.numeric(col) || is.integer(col)) {
      "numeric"
    } else {
      "categorical"
    }
  })
}

#' Calculate the percentage of missing values per column
#'
#' @param data data.frame
#' @return Named numeric vector: % missing per column (0-100), sorted descending
missing_values <- function(data) {
  pct_missing <- sapply(data, function(col) {
    round(100 * sum(is.na(col)) / length(col), 2)
  })
  sort(pct_missing, decreasing = TRUE)
}

#' Get value counts for a categorical column (top N)
#'
#' @param data data.frame
#' @param col_name Column name (character)
#' @param top_n Number of top values to return
#' @return Named integer vector
value_counts <- function(data, col_name, top_n = 10) {
  if (!col_name %in% colnames(data)) {
    stop("Column '", col_name, "' not found in dataset.")
  }
  tbl <- sort(table(data[[col_name]], useNA = "no"), decreasing = TRUE)
  head(tbl, top_n)
}

#' Get basic numeric statistics for a single column
#'
#' @param data data.frame
#' @param col_name Column name (character)
#' @return Named numeric vector (min, max, mean, median, sd)
numeric_stats <- function(data, col_name) {
  x <- data[[col_name]]
  if (!is.numeric(x)) stop("Column '", col_name, "' is not numeric.")
  c(
    min    = min(x, na.rm = TRUE),
    max    = max(x, na.rm = TRUE),
    mean   = round(mean(x, na.rm = TRUE), 4),
    median = median(x, na.rm = TRUE),
    sd     = round(sd(x, na.rm = TRUE), 4)
  )
}
