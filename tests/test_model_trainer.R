# ==============================================================================
# test_model_trainer.R — Automated tests for the Model Training Engine
# ==============================================================================
# Run with:
#   Rscript tests/test_model_trainer.R
# ==============================================================================

cat("═══════════════════════════════════════════════════════════════\n")
cat("  Model Training Engine — Automated Tests\n")
cat("═══════════════════════════════════════════════════════════════\n\n")

# Source training engine (which sources algorithm_registry internally)
source("R/model_trainer.R")

passed <- 0
failed <- 0
errors <- character(0)

test <- function(name, expr) {
  result <- tryCatch({
    eval(expr)
    cat("  ✓ ", name, "\n")
    passed <<- passed + 1
    TRUE
  }, error = function(e) {
    cat("  ✗ ", name, ": ", e$message, "\n")
    failed <<- failed + 1
    errors <<- c(errors, paste(name, ":", e$message))
    FALSE
  })
}

# ==============================================================================
# Test 1: Train Control
# ==============================================================================
cat("\n── Train Control Tests ──\n")

test("create_train_control returns valid object", {
  tc <- create_train_control(method = "cv", folds = 3)
  stopifnot(inherits(tc, "list"))
  stopifnot(tc$method == "cv")
  stopifnot(tc$number == 3)
})

# ==============================================================================
# Test 2: Classification Training Loop
# ==============================================================================
cat("\n── Classification Training Loop (iris) ──\n")

data(iris)
set.seed(42)
train_idx <- sample(nrow(iris), 100)
iris_train <- iris[train_idx, ]
iris_test  <- iris[-train_idx, ]

test("train_all_models works for classification", {
  results <- train_all_models(
    train_data      = iris_train,
    test_data       = iris_test,
    target_col      = "Species",
    algorithm_names = c("Random Forest", "Decision Tree"),
    problem_type    = "classification",
    cv_folds        = 3,
    search_type     = "small"
  )
  stopifnot(length(results) == 2)
  stopifnot(!is.null(results[["Random Forest"]]))
  stopifnot(!is.null(results[["Decision Tree"]]))
})

test("Classification results have metrics", {
  results <- train_all_models(
    train_data      = iris_train,
    test_data       = iris_test,
    target_col      = "Species",
    algorithm_names = c("Random Forest"),
    problem_type    = "classification",
    cv_folds        = 3,
    search_type     = "small"
  )
  r <- results[["Random Forest"]]
  stopifnot(!is.na(r$accuracy))
  stopifnot(!is.na(r$f1_score))
  stopifnot(r$accuracy > 0)
  stopifnot(r$training_time > 0)
})

test("find_best_model works for classification", {
  results <- train_all_models(
    train_data      = iris_train,
    test_data       = iris_test,
    target_col      = "Species",
    algorithm_names = c("Random Forest", "Decision Tree"),
    problem_type    = "classification",
    cv_folds        = 3,
    search_type     = "small"
  )
  best <- find_best_model(results, "classification")
  stopifnot(!is.null(best))
  stopifnot(!is.null(best$algorithm))
})

# ==============================================================================
# Test 3: Regression Training Loop
# ==============================================================================
cat("\n── Regression Training Loop (mtcars) ──\n")

data(mtcars)
set.seed(42)
train_idx <- sample(nrow(mtcars), 22)
mt_train <- mtcars[train_idx, ]
mt_test  <- mtcars[-train_idx, ]

test("train_all_models works for regression", {
  results <- train_all_models(
    train_data      = mt_train,
    test_data       = mt_test,
    target_col      = "mpg",
    algorithm_names = c("Random Forest", "Linear Regression"),
    problem_type    = "regression",
    cv_folds        = 3,
    search_type     = "small"
  )
  stopifnot(length(results) >= 1)
})

test("Regression results have metrics", {
  results <- train_all_models(
    train_data      = mt_train,
    test_data       = mt_test,
    target_col      = "mpg",
    algorithm_names = c("Random Forest"),
    problem_type    = "regression",
    cv_folds        = 3,
    search_type     = "small"
  )
  r <- results[["Random Forest"]]
  stopifnot(!is.na(r$rmse))
  stopifnot(r$rmse > 0)
})

# ==============================================================================
# Test 4: Results Summary
# ==============================================================================
cat("\n── Results Summary Tests ──\n")

test("create_results_summary produces a data.frame", {
  results <- train_all_models(
    train_data      = iris_train,
    test_data       = iris_test,
    target_col      = "Species",
    algorithm_names = c("Random Forest", "Decision Tree"),
    problem_type    = "classification",
    cv_folds        = 3,
    search_type     = "small"
  )
  summary_df <- create_results_summary(results, "classification")
  stopifnot(is.data.frame(summary_df))
  stopifnot(nrow(summary_df) == 2)
  stopifnot("Algorithm" %in% colnames(summary_df))
  stopifnot("Accuracy" %in% colnames(summary_df))
})

# ==============================================================================
# Test 5: Unknown Algorithm Handling
# ==============================================================================
cat("\n── Edge Case Tests ──\n")

test("Unknown algorithms are handled gracefully", {
  results <- train_all_models(
    train_data      = iris_train,
    test_data       = iris_test,
    target_col      = "Species",
    algorithm_names = c("Random Forest", "Imaginary Algorithm"),
    problem_type    = "classification",
    cv_folds        = 3,
    search_type     = "small"
  )
  stopifnot(length(results) >= 1)
  stopifnot("Random Forest" %in% names(results))
})

# ==============================================================================
# Summary
# ==============================================================================
cat("\n═══════════════════════════════════════════════════════════════\n")
cat("  Results: ", passed, " passed, ", failed, " failed\n")
if (length(errors) > 0) {
  cat("\n  Errors:\n")
  for (e in errors) cat("    - ", e, "\n")
}
cat("═══════════════════════════════════════════════════════════════\n")

if (failed > 0) quit(status = 1)
