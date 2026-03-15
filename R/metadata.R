# ==============================================================================
# metadata.R — Dataset metadata extraction for LLM context
# ==============================================================================

source("R/eda.R")

#' Extract human-readable metadata from a dataset for use in LLM prompts
#'
#' @param data data.frame
#' @return A character string describing the dataset schema and statistics
extract_metadata <- function(data) {
  summary_info <- dataset_summary(data)
  col_type_vec <- column_types(data)
  missing_pct  <- missing_values(data)

  lines <- c()

  # Basic info block
  lines <- c(lines,
    paste0("Dataset rows: ", summary_info$n_rows),
    paste0("Dataset columns: ", summary_info$n_cols),
    paste0("Numeric columns: ", summary_info$n_numeric),
    paste0("Categorical columns: ", summary_info$n_categorical),
    ""
  )

  # Column detail block
  lines <- c(lines, "Column Details:")
  for (col in names(col_type_vec)) {
    type  <- col_type_vec[[col]]
    miss  <- missing_pct[[col]]
    detail <- paste0("  - ", col, " [", type, "]")

    if (type == "numeric") {
      stats <- tryCatch(
        numeric_stats(data, col),
        error = function(e) NULL
      )
      if (!is.null(stats)) {
        detail <- paste0(detail,
          " | min=", stats["min"],
          ", max=", stats["max"],
          ", mean=", stats["mean"],
          ", sd=", stats["sd"]
        )
      }
    } else {
      # Show top unique values for categorical
      vals <- tryCatch({
        top5 <- names(head(sort(table(data[[col]], useNA = "no"), decreasing = TRUE), 5))
        n_unique <- length(unique(na.omit(data[[col]])))
        paste0(" | unique_values=", n_unique, ", top5: [", paste(top5, collapse = ", "), "]")
      }, error = function(e) "")
      detail <- paste0(detail, vals)
    }

    if (miss > 0) {
      detail <- paste0(detail, " | missing=", miss, "%")
    }

    lines <- c(lines, detail)
  }

  lines <- c(lines, "")

  # Missing value summary
  high_missing <- missing_pct[missing_pct > 0]
  if (length(high_missing) > 0) {
    lines <- c(lines, "Columns with missing values:")
    for (nm in names(high_missing)) {
      lines <- c(lines, paste0("  - ", nm, ": ", high_missing[[nm]], "% missing"))
    }
    lines <- c(lines, "")
  }

  paste(lines, collapse = "\n")
}
