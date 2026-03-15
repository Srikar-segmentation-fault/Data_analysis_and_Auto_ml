# ==============================================================================
# pipeline_builder.R — LLM-Driven Preprocessing Pipeline Builder
# ==============================================================================
# Maps LLM preprocessing suggestions to actual data transformation functions.
# Uses base R instead of recipes for maximum compatibility.
# ==============================================================================

#' Build and apply a preprocessing pipeline based on LLM suggestions
#'
#' @param data data.frame (raw data)
#' @param target_col Name of the target column
#' @param preprocessing Character vector of preprocessing step names from LLM
#' @param progress_callback Optional function(msg) for progress reporting
#' @return List with: $data (preprocessed data.frame), $steps_applied (character vector)
build_pipeline <- function(data, target_col, preprocessing, progress_callback = NULL) {
  notify <- function(msg) {
    if (is.function(progress_callback)) progress_callback(msg)
  }

  steps_applied <- character(0)

  # Map LLM step names to functions
  step_map <- list(
    "impute_missing"     = step_impute_missing,
    "scale_numeric"      = step_scale_numeric,
    "encode_categorical" = step_encode_categorical,
    "log_transform"      = step_log_transform,
    "remove_correlated"  = step_remove_correlated,
    "balance_classes"    = step_balance_classes
  )

  # Always impute missing values first (even if not explicitly requested)
  if (any(is.na(data))) {
    if (!"impute_missing" %in% preprocessing) {
      preprocessing <- c("impute_missing", preprocessing)
    }
  }

  for (step_name in preprocessing) {
    step_fn <- step_map[[tolower(trimws(step_name))]]
    if (!is.null(step_fn)) {
      notify(paste("Preprocessing:", step_name))
      data <- tryCatch({
        step_fn(data, target_col)
      }, error = function(e) {
        message("Warning: preprocessing step '", step_name, "' failed: ", e$message)
        data  # return unchanged if step fails
      })
      steps_applied <- c(steps_applied, step_name)
    } else {
      message("Unknown preprocessing step: '", step_name, "' — skipping.")
    }
  }

  list(data = data, steps_applied = steps_applied)
}

# ==============================================================================
# Individual Preprocessing Steps
# ==============================================================================

#' Step: Impute missing values (median for numeric, mode for categorical)
step_impute_missing <- function(data, target_col) {
  for (col in colnames(data)) {
    if (any(is.na(data[[col]]))) {
      if (is.numeric(data[[col]])) {
        med_val <- median(data[[col]], na.rm = TRUE)
        data[[col]][is.na(data[[col]])] <- med_val
      } else {
        # Mode imputation
        x_clean <- data[[col]][!is.na(data[[col]])]
        if (length(x_clean) > 0) {
          mode_val <- names(sort(table(x_clean), decreasing = TRUE))[1]
          data[[col]][is.na(data[[col]])] <- mode_val
        }
      }
    }
  }
  return(data)
}

#' Step: Scale/normalize numeric features (z-score normalization, excludes target)
step_scale_numeric <- function(data, target_col) {
  numeric_cols <- setdiff(
    names(data)[sapply(data, is.numeric)],
    target_col
  )
  for (col in numeric_cols) {
    col_sd <- sd(data[[col]], na.rm = TRUE)
    if (!is.na(col_sd) && col_sd > 0) {
      data[[col]] <- scale(data[[col]])[, 1]
    }
  }
  return(data)
}

#' Step: One-hot encode categorical variables (excludes target)
step_encode_categorical <- function(data, target_col) {
  cat_cols <- names(data)[sapply(data, function(x) is.character(x) || is.factor(x))]
  cat_cols <- setdiff(cat_cols, target_col)

  if (length(cat_cols) == 0) return(data)

  for (col in cat_cols) {
    if (any(is.na(data[[col]]))) {
      data[[col]][is.na(data[[col]])] <- "Missing"
    }

    data[[col]] <- as.factor(data[[col]])
    col_levels <- levels(data[[col]])
    
    for (lvl in col_levels) {
      dummy_col_name <- paste0(col, "_", gsub("[^a-zA-Z0-9_]", "_", lvl))
      data[[dummy_col_name]] <- as.numeric(data[[col]] == lvl)
    }
    data[[col]] <- NULL
  }

  return(data)
}

#' Step: Log transform skewed numeric features (excludes target)
step_log_transform <- function(data, target_col) {
  numeric_cols <- setdiff(
    names(data)[sapply(data, is.numeric)],
    target_col
  )
  for (col in numeric_cols) {
    x <- data[[col]]
    x_clean <- x[!is.na(x)]
    if (length(x_clean) < 10) next

    # Check skewness: if |skew| > 1, apply log transform
    skew <- (mean(x_clean) - median(x_clean)) / sd(x_clean)
    if (!is.na(skew) && abs(skew) > 1 && min(x_clean) > 0) {
      data[[col]] <- log1p(x)
    }
  }
  return(data)
}

#' Step: Remove highly correlated features (|r| > 0.95, excludes target)
step_remove_correlated <- function(data, target_col) {
  numeric_cols <- setdiff(
    names(data)[sapply(data, is.numeric)],
    target_col
  )
  if (length(numeric_cols) < 2) return(data)

  cor_mat <- cor(data[, numeric_cols, drop = FALSE], use = "pairwise.complete.obs")
  cols_to_remove <- character(0)

  for (i in seq_len(ncol(cor_mat) - 1)) {
    for (j in (i + 1):ncol(cor_mat)) {
      if (!is.na(cor_mat[i, j]) && abs(cor_mat[i, j]) > 0.95) {
        # Remove the second column
        cols_to_remove <- c(cols_to_remove, colnames(cor_mat)[j])
      }
    }
  }

  cols_to_remove <- unique(cols_to_remove)
  if (length(cols_to_remove) > 0) {
    message("Removing highly correlated columns: ", paste(cols_to_remove, collapse = ", "))
    data <- data[, !colnames(data) %in% cols_to_remove, drop = FALSE]
  }

  return(data)
}

#' Step: Balance classes by oversampling minority class (for classification only)
step_balance_classes <- function(data, target_col) {
  target <- data[[target_col]]

  # Only applies to classification (factor or character targets)
  if (!is.character(target) && !is.factor(target)) return(data)

  target_factor <- as.factor(target)
  class_counts <- table(target_factor)

  if (length(class_counts) < 2) return(data)

  max_count <- max(class_counts)
  minority_classes <- names(class_counts[class_counts < max_count])

  balanced_data <- data

  for (cls in minority_classes) {
    cls_rows <- data[target_factor == cls, , drop = FALSE]
    n_needed <- max_count - nrow(cls_rows)
    if (n_needed > 0 && nrow(cls_rows) > 0) {
      oversampled <- cls_rows[sample(nrow(cls_rows), n_needed, replace = TRUE), , drop = FALSE]
      balanced_data <- rbind(balanced_data, oversampled)
    }
  }

  # Shuffle the rows
  balanced_data <- balanced_data[sample(nrow(balanced_data)), , drop = FALSE]
  rownames(balanced_data) <- NULL

  return(balanced_data)
}
