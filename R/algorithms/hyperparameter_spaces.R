# Hyperparameter Spaces for Algorithm Tuning

get_hyperparameter_space <- function(algorithm_id) {
  spaces <- list(
    random_forest = list(
      mtry = c(2, 5, 10),
      ntree = c(100, 500)
    ),
    xgboost = list(
      max_depth = c(3, 6, 9),
      eta = c(0.01, 0.1, 0.3),
      nrounds = c(50, 100, 200)
    ),
    decision_tree = list(
      cp = c(0.001, 0.01, 0.1)
    ),
    svm = list(
      cost = c(0.1, 1, 10),
      gamma = c(0.01, 0.1, 1)
    ),
    knn = list(
      k = c(3, 5, 7, 9)
    )
  )
  
  spaces[[algorithm_id]] %||% list()
}


#' Get hyperparameter grid for caret training
#'
#' @param algorithm_id Algorithm registry ID
#' @param search_type "small" for quick search, "grid" for exhaustive
#' @return data.frame with hyperparameter combinations, or NULL
get_hyperparameter_grid <- function(algorithm_id, search_type = "small") {
  space <- get_hyperparameter_space(algorithm_id)
  
  if (length(space) == 0) return(NULL)
  
  if (search_type == "small") {
    # Take only first value of each parameter for quick training
    grid <- lapply(space, function(x) x[1])
  } else {
    # Full grid search
    grid <- space
  }
  
  # Convert to data.frame for caret
  expand.grid(grid, stringsAsFactors = FALSE)
}
