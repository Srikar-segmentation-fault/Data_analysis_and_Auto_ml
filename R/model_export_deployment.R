# Main module loader for Model Export and Deployment functionality
# This file loads all the new modules and provides a unified interface

# Load all export, deployment, and documentation modules
source("R/export/model_export.R")
source("R/deployment/deployment.R")
source("R/documentation/doc_generator.R")
source("R/status/pipeline_status.R")

# Module information
MODEL_EXPORT_DEPLOYMENT_VERSION <- "1.0.0"

#' Get information about the model export and deployment modules
#'
#' @return List containing module information and available functions
get_module_info <- function() {
  list(
    version = MODEL_EXPORT_DEPLOYMENT_VERSION,
    modules = list(
      export = c("export_model", "serialize_model_with_metadata", 
                "generate_model_usage_guide", "create_export_package"),
      deployment = c("deploy_application", "validate_deployment_requirements",
                    "generate_deployment_files", "execute_deployment"),
      documentation = c("generate_usage_documentation", "create_model_usage_examples",
                       "build_deployment_guide", "generate_troubleshooting_guide"),
      status = c("update_pipeline_status", "create_pipeline_status",
                "format_status_message", "calculate_progress")
    ),
    description = "Model Export and Deployment functionality for LLM-Guided AutoML Builder"
  )
}

message("Model Export and Deployment modules loaded successfully.")