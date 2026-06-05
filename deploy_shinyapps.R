# Deploy to shinyapps.io
# Run this script to deploy your app

# Install rsconnect if not already installed
if (!require(rsconnect)) {
  install.packages("rsconnect")
  library(rsconnect)
}

# Configure your shinyapps.io account (run once)
# Get your token and secret from https://www.shinyapps.io/admin/#/tokens
# rsconnect::setAccountInfo(name='your-account-name', 
#                          token='your-token', 
#                          secret='your-secret')

# Deploy the app
rsconnect::deployApp(
  appDir = ".",
  appName = "automl-builder",
  appTitle = "LLM-Guided AutoML Builder",
  launch.browser = TRUE,
  forceUpdate = TRUE
)

cat("App deployed successfully!\n")
cat("Visit: https://your-account.shinyapps.io/automl-builder/\n")