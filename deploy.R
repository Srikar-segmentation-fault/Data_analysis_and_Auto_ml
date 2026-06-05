# Deployment script for Shinyapps.io
# Replace the values below with your actual shinyapps.io credentials

library(rsconnect)

# STEP 1: Configure your account (run this once)
# Get these values from https://www.shinyapps.io/admin/#/tokens
# Uncomment and fill in your details:

# rsconnect::setAccountInfo(
#   name = "YOUR_ACCOUNT_NAME",    # Your shinyapps.io username
#   token = "YOUR_TOKEN",          # Your token from the website
#   secret = "YOUR_SECRET"         # Your secret from the website
# )

# STEP 2: Deploy the app
cat("Deploying AutoML Builder to shinyapps.io...\n")

rsconnect::deployApp(
  appDir = ".",
  appName = "automl-builder",
  appTitle = "LLM-Guided AutoML Builder",
  launch.browser = TRUE,
  forceUpdate = TRUE
)

cat("Deployment complete!\n")
cat("Your app will be available at: https://YOUR_ACCOUNT_NAME.shinyapps.io/automl-builder/\n")