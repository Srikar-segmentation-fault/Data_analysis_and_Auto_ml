# ==============================================================================
# data_loader.R — Dataset loading and validation
# ==============================================================================

#' Load a dataset from a local file path (CSV)
#'
#' @param file_path Path to the CSV file
#' @return A data.frame if valid, stops with an error if not
load_dataset <- function(file_path) {
  if (is.null(file_path) || !file.exists(file_path)) {
    stop("File not found: ", file_path)
  }

  data <- tryCatch(
    read.csv(file_path, stringsAsFactors = FALSE, na.strings = c("", "NA", "N/A", "null")),
    error = function(e) stop("Failed to read CSV: ", conditionMessage(e))
  )

  validate_dataset(data)
  return(data)
}

#' Load a dataset from a URL
#'
#' @param url URL pointing to a CSV file
#' @return A data.frame if valid
load_dataset_from_url <- function(url) {
  if (!requireNamespace("httr", quietly = TRUE)) {
    stop("Package 'httr' is required to load from URL. Install it with: install.packages('httr')")
  }

  tmp_file <- tempfile(fileext = ".csv")

  tryCatch({
    resp <- httr::GET(url, httr::write_disk(tmp_file, overwrite = TRUE),
                      httr::timeout(30))
    if (httr::http_error(resp)) {
      stop("HTTP error ", httr::status_code(resp), " when downloading: ", url)
    }
  }, error = function(e) {
    stop("Failed to download dataset from URL: ", conditionMessage(e))
  })

  load_dataset(tmp_file)
}

#' Internal: validate a loaded data.frame
#'
#' @param data data.frame to validate
validate_dataset <- function(data) {
  if (!is.data.frame(data)) {
    stop("Loaded object is not a data.frame.")
  }
  if (nrow(data) == 0) {
    stop("Dataset is empty (0 rows).")
  }
  if (nrow(data) <= 10) {
    stop("Dataset must have more than 10 rows. Found: ", nrow(data))
  }
  if (ncol(data) <= 2) {
    stop("Dataset must have more than 2 columns. Found: ", ncol(data))
  }
  # Check if all columns are empty
  all_na_cols <- sapply(data, function(col) all(is.na(col)))
  if (all(all_na_cols)) {
    stop("All columns in the dataset are completely empty.")
  }
  invisible(TRUE)
}
