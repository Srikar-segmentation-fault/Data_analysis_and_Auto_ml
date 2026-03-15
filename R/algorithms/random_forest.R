# ==============================================================================
# algorithms/random_forest.R — Random Forest Implementation
# ==============================================================================

#' Train a Random Forest model
train_model_rf <- function(data, target, features, problem_type = "classification") {
  if (!requireNamespace("randomForest", quietly = TRUE)) {
    stop("Package 'randomForest' is required. Install with: install.packages('randomForest')")
  }
  
  X <- data[, features, drop = FALSE]
  y <- data[[target]]
  
  # Handle missing values with na.roughfix
  X <- randomForest::na.roughfix(X)
  
  if (problem_type == "classification") {
    y <- as.factor(y)
  } else {
    y <- as.numeric(y)
  }
  
  model <- randomForest::randomForest(x = X, y = y, ntree = 100, importance = TRUE)
  return(list(model = model, features = features, problem_type = problem_type))
}

#' Predict with a Random Forest model
predict_model_rf <- function(model_obj, newdata) {
  X <- newdata[, model_obj$features, drop = FALSE]
  
  # Handle missing values
  X <- randomForest::na.roughfix(X)
  
  preds <- predict(model_obj$model, newdata = X)
  
  # Ensure proper format for classification
  if (model_obj$problem_type == "classification") {
    return(as.factor(preds))
  }
  
  return(as.numeric(preds))
}

#' Get feature importance for Random Forest
get_feature_importance_rf <- function(model_obj) {
  imp <- randomForest::importance(model_obj$model)
  # Use the first column of importance (MeanDecreaseAccuracy or IncNodePurity)
  imp_values <- if (ncol(imp) > 1) imp[, 1] else imp[, 1]
  data.frame(Feature = rownames(imp), Importance = imp_values)
}
