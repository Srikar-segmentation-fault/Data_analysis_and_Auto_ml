# ==============================================================================
# model_trainer.R — AutoML Training Engine (Track B)
# ==============================================================================
# Orchestrates model training with cross-validation and hyperparameter tuning
# via caret. Connects to algorithm_registry for train/predict function lookup.
#
# IMPORTANT: This file does NOT contain any algorithm-specific logic.
# All algorithm implementations live in R/algorithms/*.R
# ==============================================================================

# Dependencies
source("R/algorithm_registry.R")

# Utility operator for default values
`%||%` <- function(a, b) if (is.null(a)) b else a

#' Create a caret-compatible train control object
#'
#' @param method CV method: "cv", "repeatedcv", "boot", "none"
#' @param folds Number of folds for CV (default 5)
#' @param repeats Number of repeats for repeatedcv (default 1)
#' @param is_classification logical (default TRUE)
#' @param verbose Print training progress
#' @return caret::trainControl object
create_train_control <- function(method = "cv", folds = 5, repeats = 1, is_classification = TRUE, verbose = FALSE) {
  if (!requireNamespace("caret", quietly = TRUE)) {
    stop("Package 'caret' not installed. Run: install.packages('caret')")
  }

  kwargs <- list(
    method          = method,
    number          = folds,
    verboseIter     = verbose,
    savePredictions = "final",
    allowParallel   = TRUE
  )
  
  if (method == "repeatedcv") {
    kwargs$repeats <- repeats
  }
  
  if (is_classification) {
    kwargs$classProbs <- TRUE
  }
  
  do.call(caret::trainControl, kwargs)
}

#' Train a single model using caret with cross-validation and tuning
#'
#' @param train_data data.frame with features + target
#' @param target_col Name of the target column
#' @param algorithm_id Registry ID (e.g. "random_forest")
#' @param problem_type "classification" or "regression"
#' @param train_control caret trainControl object
#' @param search_type "grid" or "small" for hyperparameter search
#' @param progress_callback Optional function(msg) for reporting
#' @return List with: $caret_model, $algorithm_id, $algorithm_name, $training_time
train_single_model <- function(train_data, target_col, algorithm_id, problem_type,
                                train_control, search_type = "small",
                                progress_callback = NULL) {
  notify <- function(msg) {
    if (is.function(progress_callback)) progress_callback(msg)
  }

  # Look up algorithm in registry
  algo_entry <- algorithm_registry[[algorithm_id]]
  if (is.null(algo_entry)) {
    stop("Algorithm '", algorithm_id, "' not found in registry.")
  }

  # Validate problem type compatibility
  if (!tolower(problem_type) %in% algo_entry$type) {
    stop("Algorithm '", algo_entry$display_name,
         "' does not support problem type: ", problem_type)
  }

  # Prepare target variable
  is_classification <- tolower(problem_type) != "regression"
  if (is_classification) {
    train_data[[target_col]] <- as.factor(train_data[[target_col]])
    # Ensure valid level names for caret (no leading digits, spaces, etc.)
    levels(train_data[[target_col]]) <- make.names(levels(train_data[[target_col]]))
  }

  # For xgboost in caret, ensure strict standard numeric dataframe 
  # to avoid ALTREP pointer errors in modern R versions
  if (algorithm_id == "xgboost" || algo_entry$caret_method == "xgbTree") {
    feature_cols <- setdiff(names(train_data), target_col)
    for (col in feature_cols) {
      if (is.factor(train_data[[col]]) || is.character(train_data[[col]])) {
        train_data[[col]] <- as.numeric(as.factor(train_data[[col]]))
      } else {
        # Strip all ALTREP info explicitly
        train_data[[col]] <- as.vector(train_data[[col]]) 
      }
    }
    # Force pure data.frame without tibble subclasses that use ALTREP
    train_data <- as.data.frame(lapply(train_data, function(x) x))
  }

  # Get tuning grid
  tuning_grid <- get_hyperparameter_grid(algorithm_id, search_type)

  # Build formula
  formula <- as.formula(paste(target_col, "~ ."))

  # Train with caret
  notify(paste("Training", algo_entry$display_name, "with", train_control$method,
               "cross-validation..."))

  start_time <- Sys.time()

  caret_model <- NULL
  
  if (algorithm_id != "xgboost") {
      train_kwargs <- list(
        form      = formula,
        data      = train_data,
        method    = algo_entry$caret_method,
        trControl = train_control,
        metric    = if (is_classification) "Accuracy" else "RMSE"
      )
      
      if (!is.null(tuning_grid)) {
        train_kwargs$tuneGrid <- tuning_grid
      }
      
      # Explicitly cap Random Forest trees to prevent long training times
      if (algorithm_id == "random_forest") {
        train_kwargs$ntree <- 20
      }
      
      caret_model <- tryCatch({
        do.call(caret::train, train_kwargs)
      }, error = function(e) {
        notify(paste("  ⚠ Caret training failed for", algo_entry$display_name,
                     "- falling back to direct training:", e$message))
        return(NULL)
      })
  } else {
      notify("  i Bypassing caret for XGBoost to avoid ALTREP pointer bug...")
  }

  end_time <- Sys.time()
  training_time <- as.numeric(difftime(end_time, start_time, units = "secs"))

  # If caret failed, try direct training via the registry's train function
  if (is.null(caret_model)) {
    notify(paste("  Attempting direct training for", algo_entry$display_name, "..."))
    start_time <- Sys.time()

    features <- setdiff(names(train_data), target_col)
    direct_model <- tryCatch({
      algo_entry$train_fn(train_data, target_col, features, problem_type)
    }, error = function(e) {
      notify(paste("  ✗ Direct training also failed:", e$message))
      return(NULL)
    })

    end_time <- Sys.time()
    training_time <- as.numeric(difftime(end_time, start_time, units = "secs"))

    return(list(
      model          = direct_model,
      caret_model    = NULL,
      algorithm_id   = algorithm_id,
      algorithm_name = algo_entry$display_name,
      training_time  = round(training_time, 2),
      is_caret       = FALSE,
      best_tune      = NULL,
      cv_results     = NULL
    ))
  }

  notify(paste("  ✓", algo_entry$display_name, "trained in",
               round(training_time, 1), "seconds"))

  return(list(
    model          = caret_model$finalModel,
    caret_model    = caret_model,
    algorithm_id   = algorithm_id,
    algorithm_name = algo_entry$display_name,
    training_time  = round(training_time, 2),
    is_caret       = TRUE,
    best_tune      = caret_model$bestTune,
    cv_results     = caret_model$results
  ))
}

#' Evaluate a trained model on test data
#'
#' @param trained_result List returned by train_single_model
#' @param test_data data.frame with features + target
#' @param target_col Name of the target column
#' @param problem_type "classification" or "regression"
#' @return List with all metrics from metrics_helpers.R
evaluate_trained_model <- function(trained_result, test_data, target_col, problem_type) {
  is_classification <- tolower(problem_type) != "regression"

  if (is_classification) {
    test_data[[target_col]] <- as.factor(test_data[[target_col]])
    levels(test_data[[target_col]]) <- make.names(levels(test_data[[target_col]]))
  }

  test_features <- test_data[, setdiff(names(test_data), target_col), drop = FALSE]
  actuals       <- test_data[[target_col]]

  # Predict using caret model if available, otherwise use registry predict_fn
  if (!is.null(trained_result$caret_model)) {
    predictions <- predict(trained_result$caret_model, newdata = test_features)
  } else if (!is.null(trained_result$model)) {
    algo_entry <- algorithm_registry[[trained_result$algorithm_id]]
    predictions <- tryCatch({
      # Call predict_fn with only model object and newdata (new signature)
      algo_entry$predict_fn(trained_result$model, test_features)
    }, error = function(e) {
      warning("Prediction failed for ", trained_result$algorithm_name, ": ", e$message)
      return(rep(NA, length(actuals)))
    })
  } else {
    return(list(
      accuracy = NA, precision = NA, recall = NA, f1_score = NA,
      rmse = NA, mae = NA, r_squared = NA,
      confusion_matrix = NULL,
      error = "No model available"
    ))
  }

  # Compute metrics
  metrics <- compute_all_metrics(predictions, actuals, is_classification)

  # Get feature importance if available
  importance <- tryCatch({
    algo_entry <- algorithm_registry[[trained_result$algorithm_id]]
    if (!is.null(trained_result$caret_model)) {
      imp <- caret::varImp(trained_result$caret_model, scale = TRUE)
      imp_df <- imp$importance
      scores <- imp_df[, 1]
      names(scores) <- rownames(imp_df)
      sort(scores, decreasing = TRUE)
    } else {
      algo_entry$importance_fn(trained_result$model)
    }
  }, error = function(e) {
    numeric(0)
  })

  metrics$feature_importance <- importance
  metrics$predictions <- predictions

  return(metrics)
}

#' Train all selected algorithms and evaluate on test data
#'
#' This is the main entry point called by pipeline.R
#'
#' @param train_data data.frame (preprocessed, with target)
#' @param test_data data.frame (preprocessed, with target)
#' @param target_col Name of the target column
#' @param algorithm_names Character vector of algorithm names (from LLM)
#' @param problem_type "classification" or "regression"
#' @param cv_folds Number of CV folds (default 5)
#' @param search_type "grid" or "small" for hyperparameter search
#' @param use_parallel Use parallel processing (default FALSE)
#' @param progress_callback Optional function(msg)
#' @return Named list of results, one per algorithm
train_all_models <- function(train_data, test_data, target_col, algorithm_names,
                              problem_type, cv_folds = 5, search_type = "small",
                              use_parallel = FALSE, progress_callback = NULL) {
  notify <- function(msg) {
    if (is.function(progress_callback)) progress_callback(msg)
  }

  is_classification <- tolower(problem_type) != "regression"

  # Set up parallel processing if requested
  if (use_parallel) {
    setup_parallel()
  }

  # Create train control
  trControl <- create_train_control(method = "cv", folds = cv_folds, is_classification = is_classification)

  # Resolve algorithm names to registry IDs
  resolved_algos <- list()
  for (algo_name in algorithm_names) {
    algo_id <- resolve_algorithm_name(algo_name)
    if (!is.null(algo_id)) {
      resolved_algos[[algo_name]] <- algo_id
    } else {
      notify(paste("⚠ Unknown algorithm skipped:", algo_name))
    }
  }

  if (length(resolved_algos) == 0) {
    notify("No valid algorithms found. Using defaults: Random Forest, Decision Tree")
    resolved_algos <- list("Random Forest" = "random_forest",
                           "Decision Tree" = "decision_tree")
  }

  # Train and evaluate each algorithm
  all_results <- list()

  for (i in seq_along(resolved_algos)) {
    algo_name <- names(resolved_algos)[i]
    algo_id   <- resolved_algos[[i]]

    notify(paste0("━━━ [", i, "/", length(resolved_algos), "] Training: ",
                  algo_name, " ━━━"))

    # Train
    trained <- tryCatch({
      train_single_model(
        train_data        = train_data,
        target_col        = target_col,
        algorithm_id      = algo_id,
        problem_type      = problem_type,
        train_control     = trControl,
        search_type       = search_type,
        progress_callback = progress_callback
      )
    }, error = function(e) {
      notify(paste("  ✗ Training failed for", algo_name, ":", e$message))
      list(
        model          = NULL,
        caret_model    = NULL,
        algorithm_id   = algo_id,
        algorithm_name = algo_name,
        training_time  = 0,
        is_caret       = FALSE,
        best_tune      = NULL,
        cv_results     = NULL,
        error          = e$message
      )
    })

    # Evaluate on test set
    if (!is.null(trained$model) || !is.null(trained$caret_model)) {
      metrics <- evaluate_trained_model(trained, test_data, target_col, problem_type)
    } else {
      metrics <- list(
        accuracy = NA, precision = NA, recall = NA, f1_score = NA,
        rmse = NA, mae = NA, r_squared = NA,
        confusion_matrix = NULL,
        error = trained$error %||% "Training failed"
      )
    }

    # Combine trained model + metrics into one result
    result <- list(
      algorithm      = algo_name,
      algorithm_id   = algo_id,
      model          = trained$model,
      caret_model    = trained$caret_model,
      is_caret       = trained$is_caret,
      best_tune      = trained$best_tune,
      cv_results     = trained$cv_results,
      training_time  = trained$training_time,
      accuracy       = metrics$accuracy,
      precision      = metrics$precision,
      recall         = metrics$recall,
      f1_score       = metrics$f1_score,
      rmse           = metrics$rmse,
      mae            = metrics$mae,
      r_squared      = metrics$r_squared,
      confusion_matrix    = metrics$confusion_matrix,
      feature_importance  = metrics$feature_importance,
      error               = metrics$error %||% trained$error
    )

    all_results[[algo_name]] <- result
  }

  # Stop parallel cluster if started
  if (use_parallel) {
    teardown_parallel()
  }

  notify(paste("━━━ Training complete:", length(all_results), "models trained ━━━"))
  return(all_results)
}

#' Find the best model from training results
#'
#' @param model_results List from train_all_models()
#' @param problem_type "classification" or "regression"
#' @return The best result entry
find_best_model <- function(model_results, problem_type) {
  if (length(model_results) == 0) return(NULL)

  is_classification <- tolower(problem_type) != "regression"

  if (is_classification) {
    scores <- sapply(model_results, function(r) {
      if (!is.na(r$f1_score)) r$f1_score
      else if (!is.na(r$accuracy)) r$accuracy
      else 0
    })
    best_idx <- which.max(scores)
  } else {
    scores <- sapply(model_results, function(r) {
      if (!is.na(r$rmse)) r$rmse
      else Inf
    })
    best_idx <- which.min(scores)
  }

  return(model_results[[best_idx]])
}

# ==============================================================================
# Parallel Processing Helpers
# ==============================================================================

#' Set up parallel processing cluster
setup_parallel <- function(n_cores = NULL) {
  if (!requireNamespace("doParallel", quietly = TRUE)) {
    message("Package 'doParallel' not installed. Running sequentially.")
    return(invisible(NULL))
  }

  if (is.null(n_cores)) {
    n_cores <- max(1, parallel::detectCores() - 1)
  }

  cl <- parallel::makeCluster(n_cores)
  doParallel::registerDoParallel(cl)
  message("Parallel processing enabled with ", n_cores, " cores.")
  assign(".automl_cluster", cl, envir = .GlobalEnv)
  invisible(cl)
}

#' Tear down parallel processing cluster
teardown_parallel <- function() {
  if (exists(".automl_cluster", envir = .GlobalEnv)) {
    cl <- get(".automl_cluster", envir = .GlobalEnv)
    parallel::stopCluster(cl)
    rm(".automl_cluster", envir = .GlobalEnv)
    message("Parallel processing cluster stopped.")
  }
  invisible(NULL)
}

# ==============================================================================
# Training Summary Helper
# ==============================================================================

#' Create a summary data.frame of all model results (for display in the UI)
#'
#' @param model_results List from train_all_models()
#' @param problem_type "classification" or "regression"
#' @return data.frame with one row per algorithm
create_results_summary <- function(model_results, problem_type) {
  is_classification <- tolower(problem_type) != "regression"

  rows <- lapply(model_results, function(r) {
    if (is_classification) {
      data.frame(
        Algorithm     = r$algorithm,
        Accuracy      = if (!is.na(r$accuracy)) paste0(round(r$accuracy * 100, 2), "%") else "N/A",
        Precision     = if (!is.na(r$precision)) round(r$precision, 4) else NA,
        Recall        = if (!is.na(r$recall)) round(r$recall, 4) else NA,
        F1_Score      = if (!is.na(r$f1_score)) round(r$f1_score, 4) else NA,
        Training_Time = paste0(r$training_time, "s"),
        CV            = if (!is.null(r$cv_results)) "Yes" else "No",
        stringsAsFactors = FALSE
      )
    } else {
      data.frame(
        Algorithm     = r$algorithm,
        RMSE          = if (!is.na(r$rmse)) round(r$rmse, 4) else NA,
        MAE           = if (!is.na(r$mae)) round(r$mae, 4) else NA,
        R_Squared     = if (!is.na(r$r_squared)) round(r$r_squared, 4) else NA,
        Training_Time = paste0(r$training_time, "s"),
        CV            = if (!is.null(r$cv_results)) "Yes" else "No",
        stringsAsFactors = FALSE
      )
    }
  })

  do.call(rbind, rows)
}
