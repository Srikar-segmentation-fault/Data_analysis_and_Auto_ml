# Support Vector Machine Algorithm Implementation
library(e1071)

train_model_svm <- function(data, target, features, problem_type = "classification") {
  # Handle missing values
  complete_data <- data[complete.cases(data[, c(features, target)]), ]
  
  if (nrow(complete_data) < 10) {
    stop("Insufficient complete cases for training")
  }
  
  # Scale features for better SVM performance
  X <- complete_data[, features, drop = FALSE]
  X_scaled <- scale(X)
  scaling_params <- list(
    center = attr(X_scaled, "scaled:center"),
    scale = attr(X_scaled, "scaled:scale")
  )
  
  complete_data[, features] <- X_scaled
  
  formula_str <- paste(target, "~", paste(features, collapse = " + "))
  formula_obj <- as.formula(formula_str)
  
  if (problem_type == "classification") {
    complete_data[[target]] <- as.factor(complete_data[[target]])
    type <- "C-classification"
  } else {
    complete_data[[target]] <- as.numeric(complete_data[[target]])
    type <- "eps-regression"
  }
  
  # Advanced SVM with tuned parameters
  model <- svm(
    formula_obj, 
    data = complete_data, 
    type = type, 
    kernel = "radial",
    cost = 10,
    gamma = 0.1,
    probability = TRUE,
    cross = 5  # 5-fold cross-validation
  )
  
  return(list(
    model = model, 
    features = features, 
    problem_type = problem_type,
    scaling_params = scaling_params
  ))
}

predict_model_svm <- function(model_obj, newdata) {
  pred_data <- newdata[, model_obj$features, drop = FALSE]
  
  # Impute missing values
  for (col in names(pred_data)) {
    if (any(is.na(pred_data[[col]]))) {
      pred_data[[col]][is.na(pred_data[[col]])] <- mean(pred_data[[col]], na.rm = TRUE)
    }
  }
  
  # Apply same scaling as training
  for (i in seq_along(model_obj$features)) {
    feat <- model_obj$features[i]
    pred_data[[feat]] <- (pred_data[[feat]] - model_obj$scaling_params$center[i]) / 
                          model_obj$scaling_params$scale[i]
  }
  
  if (model_obj$problem_type == "classification") {
    preds <- predict(model_obj$model, pred_data)
    return(as.factor(preds))
  } else {
    return(predict(model_obj$model, pred_data))
  }
}

get_feature_importance_svm <- function(model_obj) {
  # SVM doesn't provide direct feature importance, return uniform weights
  data.frame(
    Feature = model_obj$features, 
    Importance = rep(1 / length(model_obj$features), length(model_obj$features))
  )
}
