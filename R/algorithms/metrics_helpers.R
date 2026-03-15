# Metrics Helper Functions

calculate_accuracy <- function(actual, predicted) {
  mean(actual == predicted)
}

calculate_precision <- function(actual, predicted, positive_class = NULL) {
  if (is.null(positive_class)) positive_class <- levels(as.factor(actual))[2]
  tp <- sum(actual == positive_class & predicted == positive_class)
  fp <- sum(actual != positive_class & predicted == positive_class)
  if (tp + fp == 0) return(0)
  tp / (tp + fp)
}

calculate_recall <- function(actual, predicted, positive_class = NULL) {
  if (is.null(positive_class)) positive_class <- levels(as.factor(actual))[2]
  tp <- sum(actual == positive_class & predicted == positive_class)
  fn <- sum(actual == positive_class & predicted != positive_class)
  if (tp + fn == 0) return(0)
  tp / (tp + fn)
}

calculate_f1 <- function(actual, predicted, positive_class = NULL) {
  prec <- calculate_precision(actual, predicted, positive_class)
  rec <- calculate_recall(actual, predicted, positive_class)
  if (prec + rec == 0) return(0)
  2 * (prec * rec) / (prec + rec)
}

calculate_rmse <- function(actual, predicted) {
  sqrt(mean((actual - predicted)^2))
}

calculate_mae <- function(actual, predicted) {
  mean(abs(actual - predicted))
}

calculate_r_squared <- function(actual, predicted) {
  ss_res <- sum((actual - predicted)^2)
  ss_tot <- sum((actual - mean(actual))^2)
  1 - (ss_res / ss_tot)
}


#' Compute all metrics for classification or regression
#'
#' @param predictions Predicted values
#' @param actuals Actual values
#' @param is_classification Boolean indicating if it's a classification problem
#' @return List with all relevant metrics
compute_all_metrics <- function(predictions, actuals, is_classification = TRUE) {
  # Handle NA predictions
  if (all(is.na(predictions))) {
    return(list(
      accuracy = NA, precision = NA, recall = NA, f1_score = NA,
      rmse = NA, mae = NA, r_squared = NA, confusion_matrix = NULL,
      error = "All predictions are NA"
    ))
  }
  
  if (is_classification) {
    # Ensure both are factors
    actuals <- as.factor(actuals)
    predictions <- as.factor(predictions)
    
    # Get unique levels from both
    actual_levels <- levels(actuals)
    pred_levels <- levels(predictions)
    
    # If predictions have different levels, try to map them
    if (!all(pred_levels %in% actual_levels)) {
      # Try to convert predictions to match actual levels
      pred_values <- as.character(predictions)
      
      # If predictions are 0/1 but actuals are different, map them
      if (all(pred_values %in% c("0", "1")) && length(actual_levels) == 2) {
        # Map 0 to first level, 1 to second level
        pred_values[pred_values == "0"] <- actual_levels[1]
        pred_values[pred_values == "1"] <- actual_levels[2]
        predictions <- factor(pred_values, levels = actual_levels)
      } else {
        # Align levels
        all_levels <- union(actual_levels, pred_levels)
        actuals <- factor(actuals, levels = all_levels)
        predictions <- factor(predictions, levels = all_levels)
      }
    } else {
      # Ensure same levels
      predictions <- factor(predictions, levels = actual_levels)
    }
    
    # Calculate metrics with error handling
    accuracy <- tryCatch(calculate_accuracy(actuals, predictions), error = function(e) NA)
    precision <- tryCatch(calculate_precision(actuals, predictions), error = function(e) NA)
    recall <- tryCatch(calculate_recall(actuals, predictions), error = function(e) NA)
    f1 <- tryCatch(calculate_f1(actuals, predictions), error = function(e) NA)
    
    # Confusion matrix
    cm <- tryCatch(table(Actual = actuals, Predicted = predictions), error = function(e) NULL)
    
    return(list(
      accuracy = accuracy,
      precision = precision,
      recall = recall,
      f1_score = f1,
      rmse = NA,
      mae = NA,
      r_squared = NA,
      confusion_matrix = cm
    ))
  } else {
    # Regression metrics
    predictions <- as.numeric(predictions)
    actuals <- as.numeric(actuals)
    
    rmse <- tryCatch(calculate_rmse(actuals, predictions), error = function(e) NA)
    mae <- tryCatch(calculate_mae(actuals, predictions), error = function(e) NA)
    r2 <- tryCatch(calculate_r_squared(actuals, predictions), error = function(e) NA)
    
    return(list(
      accuracy = NA,
      precision = NA,
      recall = NA,
      f1_score = NA,
      rmse = rmse,
      mae = mae,
      r_squared = r2,
      confusion_matrix = NULL
    ))
  }
}
