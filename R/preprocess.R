# ==============================================================================
# preprocess.R — Data Preprocessing
# ==============================================================================

#' Handle missing values: median for numeric, mode for categorical
#'
#' @param data data.frame
#' @return data.frame with missing values imputed
handle_missing_values <- function(data) {
  for (col in colnames(data)) {
    if (any(is.na(data[[col]]))) {
      if (is.numeric(data[[col]])) {
        # Median imputation for numeric
        med_val <- median(data[[col]], na.rm = TRUE)
        data[[col]][is.na(data[[col]])] <- med_val
      } else {
        # Mode imputation for categorical
        mode_val <- get_mode(data[[col]])
        data[[col]][is.na(data[[col]])] <- mode_val
      }
    }
  }
  return(data)
}

#' Helper: compute mode (most frequent value)
#' @param x vector
#' @return Most frequent non-NA value
get_mode <- function(x) {
  x_clean <- x[!is.na(x)]
  if (length(x_clean) == 0) return(NA)
  tbl <- table(x_clean)
  names(tbl)[which.max(tbl)]
}

#' One-hot encode categorical columns (excluding target)
#'
#' @param data data.frame
#' @param target_col Name of the target column to exclude from encoding
#' @return data.frame with categorical columns one-hot encoded
encode_categorical <- function(data, target_col) {
  cat_cols <- names(data)[sapply(data, function(x) is.character(x) || is.factor(x))]
  cat_cols <- setdiff(cat_cols, target_col)

  if (length(cat_cols) == 0) return(data)

  for (col in cat_cols) {
    # Replace NAs temporarily so they aren't dropped
    if (any(is.na(data[[col]]))) {
      data[[col]][is.na(data[[col]])] <- "Missing"
    }

    data[[col]] <- as.factor(data[[col]])
    
    # model.matrix drops rows with NAs by default if any exist in other columns
    # We use a safer manual dummy variable creation
    levels <- levels(data[[col]])
    for (lvl in levels) {
      dummy_col_name <- paste0(col, "_", gsub("[^a-zA-Z0-9_]", "_", lvl))
      data[[dummy_col_name]] <- as.numeric(data[[col]] == lvl)
    }
    data[[col]] <- NULL
  }

  return(data)
}

#' Split data into train and test sets (stratified for classification)
#'
#' @param data data.frame (preprocessed)
#' @param target_col Name of the target column
#' @param ratio Train ratio (default 0.8)
#' @return List with $train and $test data.frames
split_train_test <- function(data, target_col, ratio = 0.8) {
  set.seed(42)
  n <- nrow(data)

  target <- data[[target_col]]

  if (is.factor(target) || is.character(target)) {
    # Stratified split for classification
    data[[target_col]] <- as.factor(data[[target_col]])
    train_idx <- c()
    for (level in levels(data[[target_col]])) {
      level_idx <- which(data[[target_col]] == level)
      n_train   <- floor(length(level_idx) * ratio)
      sampled   <- sample(level_idx, n_train)
      train_idx <- c(train_idx, sampled)
    }
  } else {
    # Random split for regression
    train_idx <- sample(seq_len(n), size = floor(n * ratio))
  }

  list(
    train = data[train_idx, , drop = FALSE],
    test  = data[-train_idx, , drop = FALSE]
  )
}

#' Full preprocessing pipeline
#'
#' @param data data.frame (raw)
#' @param target_col Name of the target column
#' @return List: $train, $test (preprocessed)
preprocess_data <- function(data, target_col) {
  data <- handle_missing_values(data)
  data <- encode_categorical(data, target_col)
  splits <- split_train_test(data, target_col)
  return(splits)
}
