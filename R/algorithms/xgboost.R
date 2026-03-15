# XGBoost Algorithm Implementation
library(xgboost)

train_model_xgb <- function(data, target, features, problem_type = "classification") {
  # Handle missing values by imputation
  X <- data[, features, drop = FALSE]
  
  # Convert to numeric matrix and handle missing values
  X_numeric <- as.data.frame(lapply(X, function(col) {
    if (is.factor(col) || is.character(col)) {
      as.numeric(as.factor(col))
    } else {
      as.numeric(col)
    }
  }))
  
  # Impute missing values with column means
  for (i in 1:ncol(X_numeric)) {
    if (any(is.na(X_numeric[, i]))) {
      X_numeric[is.na(X_numeric[, i]), i] <- mean(X_numeric[, i], na.rm = TRUE)
    }
  }
  
  X_matrix <- as.matrix(X_numeric)
  y <- data[[target]]
  
  if (problem_type == "classification") {
    # Convert target to factor and then to numeric (0-indexed)
    y_factor <- as.factor(y)
    original_levels <- levels(y_factor)
    y_numeric <- as.numeric(y_factor) - 1
    
    nclass <- length(original_levels)
    
    if (nclass == 2) {
      params <- list(
        objective = "binary:logistic",
        max_depth = 6,
        eta = 0.3,
        nthread = 1,
        verbosity = 0
      )
    } else {
      params <- list(
        objective = "multi:softmax",
        num_class = nclass,
        max_depth = 6,
        eta = 0.3,
        nthread = 1,
        verbosity = 0
      )
    }
  } else {
    y_numeric <- as.numeric(y)
    original_levels <- NULL
    params <- list(
      objective = "reg:squarederror", 
      max_depth = 6, 
      eta = 0.3,
      nthread = 1,
      verbosity = 0
    )
  }
  
  # Create DMatrix and train
  dtrain <- xgb.DMatrix(data = X_matrix, label = y_numeric)
  model <- xgb.train(
    params = params, 
    data = dtrain, 
    nrounds = 50,  # Reduced for faster training
    verbose = 0
  )
  
  return(list(
    model = model, 
    features = features, 
    problem_type = problem_type,
    original_levels = original_levels
  ))
}

predict_model_xgb <- function(model_obj, newdata) {
  X <- newdata[, model_obj$features, drop = FALSE]
  
  # Convert to numeric matrix and handle missing values
  X_numeric <- as.data.frame(lapply(X, function(col) {
    if (is.factor(col) || is.character(col)) {
      as.numeric(as.factor(col))
    } else {
      as.numeric(col)
    }
  }))
  
  # Impute missing values with column means
  for (i in 1:ncol(X_numeric)) {
    if (any(is.na(X_numeric[, i]))) {
      X_numeric[is.na(X_numeric[, i]), i] <- mean(X_numeric[, i], na.rm = TRUE)
    }
  }
  
  X_matrix <- as.matrix(X_numeric)
  dtest <- xgb.DMatrix(data = X_matrix)
  preds <- predict(model_obj$model, dtest)
  
  if (model_obj$problem_type == "classification") {
    if (!is.null(model_obj$original_levels)) {
      # Binary classification
      if (length(model_obj$original_levels) == 2) {
        class_preds <- ifelse(preds > 0.5, 1, 0)
        return(factor(model_obj$original_levels[class_preds + 1], levels = model_obj$original_levels))
      } else {
        # Multi-class
        class_preds <- as.integer(preds)
        return(factor(model_obj$original_levels[class_preds + 1], levels = model_obj$original_levels))
      }
    } else {
      # Fallback
      return(factor(ifelse(preds > 0.5, 1, 0)))
    }
  }
  
  return(as.numeric(preds))
}

get_feature_importance_xgb <- function(model_obj) {
  tryCatch({
    imp <- xgb.importance(model = model_obj$model, feature_names = model_obj$features)
    data.frame(Feature = imp$Feature, Importance = imp$Gain)
  }, error = function(e) {
    data.frame(Feature = model_obj$features, Importance = rep(1, length(model_obj$features)))
  })
}