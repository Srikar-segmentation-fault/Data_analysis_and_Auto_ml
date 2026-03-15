# ==============================================================================
# test_algorithms.R — Automated tests for the Algorithm Module System
# ==============================================================================
# Run with:
#   Rscript tests/test_algorithms.R
# ==============================================================================

cat("═══════════════════════════════════════════════════════════════\n")
cat("  Algorithm Module System — Automated Tests\n")
cat("═══════════════════════════════════════════════════════════════\n\n")

# Source all modules
source("R/algorithm_registry.R")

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
# Test 1: Registry Structure
# ==============================================================================
cat("\n── Registry Tests ──\n")

test("Registry has 8 entries", {
  stopifnot(length(algorithm_registry) == 8)
})

test("All entries have required fields", {
  for (id in names(algorithm_registry)) {
    entry <- algorithm_registry[[id]]
    stopifnot(!is.null(entry$display_name))
    stopifnot(!is.null(entry$type))
    stopifnot(!is.null(entry$train_fn))
    stopifnot(!is.null(entry$predict_fn))
    stopifnot(!is.null(entry$importance_fn))
    stopifnot(!is.null(entry$caret_method))
  }
})

test("resolve_algorithm_name works for common names", {
  stopifnot(resolve_algorithm_name("Random Forest") == "random_forest")
  stopifnot(resolve_algorithm_name("XGBoost") == "xgboost")
  stopifnot(resolve_algorithm_name("Gradient Boosting") == "xgboost")
  stopifnot(resolve_algorithm_name("Support Vector Machine") == "svm")
  stopifnot(resolve_algorithm_name("K-Nearest Neighbors") == "knn")
  stopifnot(resolve_algorithm_name("Naive Bayes") == "naive_bayes")
  stopifnot(resolve_algorithm_name("Decision Tree") == "decision_tree")
  stopifnot(resolve_algorithm_name("Logistic Regression") == "logistic_regression")
})

test("list_algorithms filters by problem type", {
  class_algos <- list_algorithms("classification")
  reg_algos   <- list_algorithms("regression")
  stopifnot(length(class_algos) >= 6)
  stopifnot(length(reg_algos) >= 5)
  stopifnot(!"naive_bayes" %in% names(reg_algos))
})

# ==============================================================================
# Test 2: Classification — using iris dataset
# ==============================================================================
cat("\n── Classification Tests (iris) ──\n")

data(iris)
set.seed(42)
train_idx <- sample(nrow(iris), 100)
iris_train <- iris[train_idx, ]
iris_test  <- iris[-train_idx, ]
iris_test_features <- iris_test[, -5]

# Random Forest
test("RF trains on iris", {
  model <- train_model_rf(iris_train, "Species", TRUE)
  stopifnot(!is.null(model))
})
test("RF predicts on iris", {
  model <- train_model_rf(iris_train, "Species", TRUE)
  preds <- predict_model_rf(model, iris_test_features, TRUE)
  stopifnot(length(preds) == nrow(iris_test))
  stopifnot(is.factor(preds))
})
test("RF feature importance", {
  model <- train_model_rf(iris_train, "Species", TRUE)
  imp <- get_feature_importance_rf(model)
  stopifnot(length(imp) > 0)
  stopifnot(is.numeric(imp))
})

# Decision Tree
test("DT trains on iris", {
  model <- train_model_dt(iris_train, "Species", TRUE)
  stopifnot(!is.null(model))
})
test("DT predicts on iris", {
  model <- train_model_dt(iris_train, "Species", TRUE)
  preds <- predict_model_dt(model, iris_test_features, TRUE)
  stopifnot(length(preds) == nrow(iris_test))
})

# Naive Bayes
test("NB trains on iris", {
  model <- train_model_nb(iris_train, "Species", TRUE)
  stopifnot(!is.null(model))
})
test("NB predicts on iris", {
  model <- train_model_nb(iris_train, "Species", TRUE)
  preds <- predict_model_nb(model, iris_test_features, TRUE)
  stopifnot(length(preds) == nrow(iris_test))
})

# SVM
test("SVM trains on iris", {
  model <- train_model_svm(iris_train, "Species", TRUE)
  stopifnot(!is.null(model))
})
test("SVM predicts on iris", {
  model <- train_model_svm(iris_train, "Species", TRUE)
  preds <- predict_model_svm(model, iris_test_features, TRUE)
  stopifnot(length(preds) == nrow(iris_test))
})

# KNN
test("KNN trains on iris", {
  model <- train_model_knn(iris_train, "Species", TRUE)
  stopifnot(inherits(model, "knn_model"))
})
test("KNN predicts on iris", {
  model <- train_model_knn(iris_train, "Species", TRUE)
  preds <- predict_model_knn(model, iris_test_features, TRUE)
  stopifnot(length(preds) == nrow(iris_test))
})

# Logistic Regression (binary only — use 2-class subset)
test("LR trains on binary iris", {
  binary_iris <- iris_train[iris_train$Species %in% c("setosa", "versicolor"), ]
  binary_iris$Species <- factor(binary_iris$Species)
  model <- train_model_lr(binary_iris, "Species", TRUE)
  stopifnot(!is.null(model))
})

# ==============================================================================
# Test 3: Regression — using mtcars dataset
# ==============================================================================
cat("\n── Regression Tests (mtcars) ──\n")

data(mtcars)
set.seed(42)
train_idx <- sample(nrow(mtcars), 22)
mt_train <- mtcars[train_idx, ]
mt_test  <- mtcars[-train_idx, ]
mt_test_features <- mt_test[, -1]

test("RF regression on mtcars", {
  model <- train_model_rf(mt_train, "mpg", FALSE)
  preds <- predict_model_rf(model, mt_test_features, FALSE)
  stopifnot(is.numeric(preds))
  stopifnot(length(preds) == nrow(mt_test))
})

test("DT regression on mtcars", {
  model <- train_model_dt(mt_train, "mpg", FALSE)
  preds <- predict_model_dt(model, mt_test_features, FALSE)
  stopifnot(is.numeric(preds))
})

test("LR (linear) regression on mtcars", {
  model <- train_model_lr(mt_train, "mpg", FALSE)
  preds <- predict_model_lr(model, mt_test_features, FALSE)
  stopifnot(is.numeric(preds))
})

test("SVM regression on mtcars", {
  model <- train_model_svm(mt_train, "mpg", FALSE)
  preds <- predict_model_svm(model, mt_test_features, FALSE)
  stopifnot(is.numeric(preds))
})

test("KNN regression on mtcars", {
  model <- train_model_knn(mt_train, "mpg", FALSE)
  preds <- predict_model_knn(model, mt_test_features, FALSE)
  stopifnot(is.numeric(preds))
})

# ==============================================================================
# Test 4: Metrics Helpers
# ==============================================================================
cat("\n── Metrics Tests ──\n")

test("Classification metrics compute correctly", {
  preds   <- factor(c("a", "a", "b", "b"), levels = c("a", "b"))
  actuals <- factor(c("a", "b", "b", "b"), levels = c("a", "b"))
  m <- compute_classification_metrics(preds, actuals)
  stopifnot(!is.na(m$accuracy))
  stopifnot(!is.na(m$precision))
  stopifnot(!is.na(m$recall))
  stopifnot(!is.na(m$f1_score))
  stopifnot(m$accuracy == round(3/4, 4))
})

test("Regression metrics compute correctly", {
  preds   <- c(1.0, 2.0, 3.0, 4.0)
  actuals <- c(1.1, 2.2, 2.8, 4.1)
  m <- compute_regression_metrics(preds, actuals)
  stopifnot(!is.na(m$rmse))
  stopifnot(!is.na(m$mae))
  stopifnot(!is.na(m$r_squared))
  stopifnot(m$rmse > 0)
  stopifnot(m$r_squared > 0)
})

# ==============================================================================
# Test 5: Hyperparameter Spaces
# ==============================================================================
cat("\n── Hyperparameter Space Tests ──\n")

test("RF has a tuning grid", {
  grid <- get_hyperparameter_grid("random_forest", "grid")
  stopifnot(!is.null(grid))
  stopifnot(nrow(grid) > 0)
  stopifnot("mtry" %in% colnames(grid))
})

test("XGBoost has a tuning grid", {
  grid <- get_hyperparameter_grid("xgboost", "grid")
  stopifnot(!is.null(grid))
  stopifnot("nrounds" %in% colnames(grid))
  stopifnot("max_depth" %in% colnames(grid))
})

test("SVM has a tuning grid", {
  grid <- get_hyperparameter_grid("svm", "grid")
  stopifnot(!is.null(grid))
  stopifnot("C" %in% colnames(grid))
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
