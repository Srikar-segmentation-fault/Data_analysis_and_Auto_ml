# K-Nearest Neighbors Algorithm Implementation
library(class)

train_model_knn <- function(data, target, features, problem_type = "classification") {
  # Handle missing values
  complete_data <- data[complete.cases(data[, c(features, target)]), ]
  
  if (nrow(complete_data) < 10) {
    stop("Insufficient complete cases for training")
  }
  
  X <- complete_data[, features, drop = FALSE]
  
  # Scale features for KNN (distance-based algorithm)
  X_scaled <- scale(X)
  scaling_params <- list(
    center = attr(X_scaled, "scaled:center"),
    scale = attr(X_scaled, "scaled:scale")
  )
  
  # Optimal k selection: sqrt(n) rule of thumb
  optimal_k <- max(3, min(15, floor(sqrt(nrow(complete_data)))))
  
  return(list(
    train_data = as.data.frame(X_scaled),
    train_labels = complete_data[[target]],
    features = features,
    problem_type = problem_type,
    k = optimal_k,
    scaling_params = scaling_params
  ))
}

predict_model_knn <- function(model_obj, newdata) {
  test_data <- newdata[, model_obj$features, drop = FALSE]
  
  # Impute missing values
  for (col in names(test_data)) {
    if (any(is.na(test_data[[col]]))) {
      test_data[[col]][is.na(test_data[[col]])] <- mean(test_data[[col]], na.rm = TRUE)
    }
  }
  
  # Apply same scaling as training
  for (i in seq_along(model_obj$features)) {
    feat <- model_obj$features[i]
    test_data[[feat]] <- (test_data[[feat]] - model_obj$scaling_params$center[i]) / 
                          model_obj$scaling_params$scale[i]
  }
  
  if (model_obj$problem_type == "classification") {
    pred <- knn(
      train = model_obj$train_data,
      test = test_data,
      cl = as.factor(model_obj$train_labels),
      k = model_obj$k
    )
    return(as.factor(pred))
  } else {
    # For regression, use weighted average of k nearest neighbors
    pred <- knn(
      train = model_obj$train_data,
      test = test_data,
      cl = model_obj$train_labels,
      k = model_obj$k
    )
    return(as.numeric(as.character(pred)))
  }
}

get_feature_importance_knn <- function(model_obj) {
  # KNN doesn't provide feature importance, return uniform weights
  data.frame(
    Feature = model_obj$features, 
    Importance = rep(1 / length(model_obj$features), length(model_obj$features))
  )
}
