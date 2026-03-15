# ==============================================================================
# algorithm_registry.R — Central Algorithm Registry
# ==============================================================================
# Single source of truth for all available algorithms. Maps algorithm IDs to
# their train/predict/importance functions and metadata.
# ==============================================================================

# Source all algorithm modules
source("R/algorithms/random_forest.R")
source("R/algorithms/xgboost.R")
source("R/algorithms/logistic_regression.R")
source("R/algorithms/decision_tree.R")
source("R/algorithms/svm.R")
source("R/algorithms/knn.R")
source("R/algorithms/naive_bayes.R")
source("R/algorithms/hyperparameter_spaces.R")
source("R/algorithms/metrics_helpers.R")

# ==============================================================================
# Registry Definition
# ==============================================================================

#' The algorithm registry — named list of all supported algorithms
#'
#' Each entry contains:
#'   - display_name: Human-readable name
#'   - type: Character vector of supported problem types ("classification", "regression")
#'   - train_fn: Function reference for training
#'   - predict_fn: Function reference for prediction
#'   - importance_fn: Function reference for feature importance
#'   - caret_method: Caret method string (used by model_trainer.R for CV/tuning)
algorithm_registry <- list(

  random_forest = list(
    display_name  = "Random Forest",
    type          = c("classification", "regression"),
    train_fn      = train_model_rf,
    predict_fn    = predict_model_rf,
    importance_fn = get_feature_importance_rf,
    caret_method  = "rf"
  ),

  xgboost = list(
    display_name  = "XGBoost",
    type          = c("classification", "regression"),
    train_fn      = train_model_xgb,
    predict_fn    = predict_model_xgb,
    importance_fn = get_feature_importance_xgb,
    caret_method  = "xgbTree"
  ),

  logistic_regression = list(
    display_name  = "Logistic Regression",
    type          = c("classification"),
    train_fn      = train_model_lr,
    predict_fn    = predict_model_lr,
    importance_fn = get_feature_importance_lr,
    caret_method  = "glm"
  ),

  linear_regression = list(
    display_name  = "Linear Regression",
    type          = c("regression"),
    train_fn      = train_model_lr,
    predict_fn    = predict_model_lr,
    importance_fn = get_feature_importance_lr,
    caret_method  = "lm"
  ),

  decision_tree = list(
    display_name  = "Decision Tree",
    type          = c("classification", "regression"),
    train_fn      = train_model_dt,
    predict_fn    = predict_model_dt,
    importance_fn = get_feature_importance_dt,
    caret_method  = "rpart"
  ),

  svm = list(
    display_name  = "Support Vector Machine",
    type          = c("classification", "regression"),
    train_fn      = train_model_svm,
    predict_fn    = predict_model_svm,
    importance_fn = get_feature_importance_svm,
    caret_method  = "svmRadial"
  ),

  knn = list(
    display_name  = "K-Nearest Neighbors",
    type          = c("classification", "regression"),
    train_fn      = train_model_knn,
    predict_fn    = predict_model_knn,
    importance_fn = get_feature_importance_knn,
    caret_method  = "knn"
  ),

  naive_bayes = list(
    display_name  = "Naive Bayes",
    type          = c("classification"),
    train_fn      = train_model_nb,
    predict_fn    = predict_model_nb,
    importance_fn = get_feature_importance_nb,
    caret_method  = "naive_bayes"
  )
)

# ==============================================================================
# Registry Lookup Functions
# ==============================================================================

#' Fuzzy name lookup: convert LLM algorithm names to registry IDs
#'
#' @param name Character string (e.g. "Random Forest", "xgboost", "K-Nearest Neighbors")
#' @return Character string: the registry ID, or NULL if not found
resolve_algorithm_name <- function(name) {
  name_lower <- tolower(trimws(name))

  # Direct ID match
  if (name_lower %in% names(algorithm_registry)) {
    return(name_lower)
  }

  # Display name match
  for (id in names(algorithm_registry)) {
    if (tolower(algorithm_registry[[id]]$display_name) == name_lower) {
      return(id)
    }
  }

  # Fuzzy matching table — maps common LLM output names to registry IDs
  alias_map <- list(
    "random forest"                = "random_forest",
    "randomforest"                 = "random_forest",
    "rf"                           = "random_forest",
    "xgboost"                      = "xgboost",
    "gradient boosting"            = "xgboost",
    "gradient boosting (xgboost)"  = "xgboost",
    "gbm"                          = "xgboost",
    "logistic regression"          = "logistic_regression",
    "logistic"                     = "logistic_regression",
    "linear regression"            = "linear_regression",
    "linear"                       = "linear_regression",
    "lm"                           = "linear_regression",
    "decision tree"                = "decision_tree",
    "decisiontree"                 = "decision_tree",
    "rpart"                        = "decision_tree",
    "support vector machine"       = "svm",
    "svm"                          = "svm",
    "k-nearest neighbors"          = "knn",
    "k nearest neighbors"          = "knn",
    "knn"                          = "knn",
    "naive bayes"                  = "naive_bayes",
    "naivebayes"                   = "naive_bayes",
    "nb"                           = "naive_bayes",
    "ridge regression"             = "linear_regression",
    "lasso regression"             = "linear_regression"
  )

  matched_id <- alias_map[[name_lower]]
  if (!is.null(matched_id)) return(matched_id)

  # Partial match fallback
  for (id in names(algorithm_registry)) {
    if (grepl(id, name_lower, fixed = TRUE) ||
        grepl(name_lower, tolower(algorithm_registry[[id]]$display_name), fixed = TRUE)) {
      return(id)
    }
  }

  return(NULL)
}

#' Get an algorithm entry by name (with fuzzy matching)
#'
#' @param name Character string
#' @return List: the algorithm registry entry, or NULL if not found
get_algorithm <- function(name) {
  id <- resolve_algorithm_name(name)
  if (is.null(id)) return(NULL)
  entry <- algorithm_registry[[id]]
  entry$id <- id
  return(entry)
}

#' List all algorithms that support a given problem type
#'
#' @param problem_type Character: "classification" or "regression" (or NULL for all)
#' @return Named list of algorithm entries
list_algorithms <- function(problem_type = NULL) {
  if (is.null(problem_type)) {
    return(algorithm_registry)
  }

  pt <- tolower(problem_type)
  filtered <- Filter(function(entry) {
    pt %in% entry$type
  }, algorithm_registry)

  return(filtered)
}

#' Get display names of all registered algorithms
#'
#' @param problem_type Optional filter
#' @return Character vector of display names
list_algorithm_names <- function(problem_type = NULL) {
  algos <- list_algorithms(problem_type)
  sapply(algos, function(entry) entry$display_name)
}
