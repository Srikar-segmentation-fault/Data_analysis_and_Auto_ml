# Naive Bayes Algorithm Implementation
library(e1071)

train_model_nb <- function(data, target, features, problem_type = "classification") {
  # Handle missing values
  complete_data <- data[complete.cases(data[, c(features, target)]), ]
  
  if (nrow(complete_data) < 10) {
    stop("Insufficient complete cases for training")
  }
  
  formula_str <- paste(target, "~", paste(features, collapse = " + "))
  formula_obj <- as.formula(formula_str)
  complete_data[[target]] <- as.factor(complete_data[[target]])
  
  # Advanced Naive Bayes with Laplace smoothing
  model <- naiveBayes(
    formula_obj, 
    data = complete_data,
    laplace = 1  # Laplace smoothing to handle zero probabilities
  )
  
  return(list(model = model, features = features, problem_type = problem_type))
}

predict_model_nb <- function(model_obj, newdata) {
  pred_data <- newdata[, model_obj$features, drop = FALSE]
  
  # Impute missing values
  for (col in names(pred_data)) {
    if (any(is.na(pred_data[[col]]))) {
      if (is.numeric(pred_data[[col]])) {
        pred_data[[col]][is.na(pred_data[[col]])] <- mean(pred_data[[col]], na.rm = TRUE)
      } else {
        # For categorical, use mode
        mode_val <- names(sort(table(pred_data[[col]]), decreasing = TRUE))[1]
        pred_data[[col]][is.na(pred_data[[col]])] <- mode_val
      }
    }
  }
  
  pred <- predict(model_obj$model, pred_data, type = "class")
  return(as.factor(pred))
}

get_feature_importance_nb <- function(model_obj) {
  # Naive Bayes doesn't provide direct feature importance
  data.frame(
    Feature = model_obj$features, 
    Importance = rep(1 / length(model_obj$features), length(model_obj$features))
  )
}
