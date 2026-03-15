# Logistic/Linear Regression Algorithm Implementation

train_model_lr <- function(data, target, features, problem_type = "classification") {
  # Handle missing values by removing rows with NA
  complete_data <- data[complete.cases(data[, c(features, target)]), ]
  
  if (nrow(complete_data) == 0) {
    stop("No complete cases available after removing missing values")
  }
  
  formula_str <- paste(target, "~", paste(features, collapse = " + "))
  formula_obj <- as.formula(formula_str)
  
  if (problem_type == "classification") {
    complete_data[[target]] <- as.factor(complete_data[[target]])
    model <- glm(formula_obj, data = complete_data, family = binomial())
  } else {
    complete_data[[target]] <- as.numeric(complete_data[[target]])
    model <- lm(formula_obj, data = complete_data)
  }
  
  return(list(model = model, features = features, problem_type = problem_type))
}

predict_model_lr <- function(model_obj, newdata) {
  # Handle missing values in prediction
  pred_data <- newdata[, model_obj$features, drop = FALSE]
  
  # Impute missing values with column means
  for (col in names(pred_data)) {
    if (any(is.na(pred_data[[col]]))) {
      pred_data[[col]][is.na(pred_data[[col]])] <- mean(pred_data[[col]], na.rm = TRUE)
    }
  }
  
  if (model_obj$problem_type == "classification") {
    probs <- predict(model_obj$model, pred_data, type = "response")
    return(as.factor(ifelse(probs > 0.5, 1, 0)))
  } else {
    return(predict(model_obj$model, pred_data))
  }
}

get_feature_importance_lr <- function(model_obj) {
  coefs <- abs(coef(model_obj$model))
  coefs <- coefs[names(coefs) != "(Intercept)"]
  data.frame(Feature = names(coefs), Importance = as.numeric(coefs))
}
