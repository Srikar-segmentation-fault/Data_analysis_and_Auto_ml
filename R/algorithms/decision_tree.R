# Decision Tree Algorithm Implementation
library(rpart)

train_model_dt <- function(data, target, features, problem_type = "classification") {
  # Handle missing values
  complete_data <- data[complete.cases(data[, c(features, target)]), ]
  
  if (nrow(complete_data) < 10) {
    stop("Insufficient complete cases for training")
  }
  
  formula_str <- paste(target, "~", paste(features, collapse = " + "))
  formula_obj <- as.formula(formula_str)
  
  if (problem_type == "classification") {
    complete_data[[target]] <- as.factor(complete_data[[target]])
    method <- "class"
  } else {
    complete_data[[target]] <- as.numeric(complete_data[[target]])
    method <- "anova"
  }
  
  # Advanced parameters for better performance
  control <- rpart.control(
    minsplit = 20,
    minbucket = 7,
    cp = 0.01,
    maxdepth = 10,
    xval = 10  # 10-fold cross-validation
  )
  
  model <- rpart(formula_obj, data = complete_data, method = method, control = control)
  
  # Prune the tree to optimal cp
  optimal_cp <- model$cptable[which.min(model$cptable[,"xerror"]),"CP"]
  model <- prune(model, cp = optimal_cp)
  
  return(list(model = model, features = features, problem_type = problem_type))
}

predict_model_dt <- function(model_obj, newdata) {
  pred_data <- newdata[, model_obj$features, drop = FALSE]
  
  # Impute missing values
  for (col in names(pred_data)) {
    if (any(is.na(pred_data[[col]]))) {
      pred_data[[col]][is.na(pred_data[[col]])] <- median(pred_data[[col]], na.rm = TRUE)
    }
  }
  
  if (model_obj$problem_type == "classification") {
    preds <- predict(model_obj$model, pred_data, type = "class")
    return(as.factor(preds))
  } else {
    return(predict(model_obj$model, pred_data))
  }
}

get_feature_importance_dt <- function(model_obj) {
  imp <- model_obj$model$variable.importance
  if (is.null(imp) || length(imp) == 0) {
    return(data.frame(Feature = character(0), Importance = numeric(0)))
  }
  data.frame(Feature = names(imp), Importance = as.numeric(imp))
}
