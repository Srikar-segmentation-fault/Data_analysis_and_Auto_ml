# Testing Framework Setup
# Sets up testthat and quickcheck for the model export and deployment features

# Install required testing packages if not available
required_packages <- c("testthat", "quickcheck")

for (pkg in required_packages) {
  if (!require(pkg, character.only = TRUE, quietly = TRUE)) {
    message(paste("Installing", pkg, "package..."))
    install.packages(pkg)
    library(pkg, character.only = TRUE)
  }
}

# Load testing libraries
library(testthat)
library(quickcheck)

# Set up testing configuration
options(testthat.progress.max_fails = 10)

# Configure quickcheck for property-based testing
# Set minimum iterations to 100 as specified in design document
quickcheck_config <- list(
  iterations = 100,
  max_size = 100,
  verbose = TRUE
)

# Helper function to run property-based tests with consistent configuration
run_property_test <- function(property_function, description, iterations = 100) {
  test_that(description, {
    result <- quickcheck(property_function, iterations = iterations)
    expect_true(result$success, info = result$message)
  })
}

message("Testing framework setup complete. testthat and quickcheck are ready for use.")