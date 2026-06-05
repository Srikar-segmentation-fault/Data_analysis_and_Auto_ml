# LLM-Guided AutoML Builder

An interactive, end-to-end machine learning web application built with R and Shiny. It acts as an automated data scientist — guiding users from raw CSV upload through LLM-powered dataset analysis, automated EDA, multi-algorithm training, and model evaluation in a single unified dashboard.

---

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Supported Algorithms](#supported-algorithms)
- [Prerequisites](#prerequisites)
- [Installation](#installation)
- [Running the Application](#running-the-application)
- [Workflow Guide](#workflow-guide)
- [Project Structure](#project-structure)
- [Module Reference](#module-reference)
- [Configuration](#configuration)
- [Testing](#testing)
- [Deployment](#deployment)
  - [Shinyapps.io](#shinyappsio)
  - [Docker](#docker)
  - [Local Server](#local-server)
- [Export & Deployment Feature](#export--deployment-feature)
- [Environment Variables](#environment-variables)
- [Contributing](#contributing)
- [License](#license)

---

## Overview

The AutoML Builder removes the friction of building ML pipelines manually. Upload any tabular CSV dataset, let the Groq-hosted LLM analyze it and recommend the best algorithms and preprocessing steps, then click **Run Pipeline** to train, cross-validate, and evaluate every recommended model — all without writing a single line of code.

---

## Features

| Feature | Description |
|---|---|
| **LLM-Powered Analysis** | Uses the Groq API (Llama 3) to classify the problem type, suggest a target column, and recommend algorithms and preprocessing steps |
| **Automated EDA** | Summary statistics, numeric distributions, correlation heatmap, outlier boxplots, and target variable analysis |
| **Multi-Algorithm Training** | Trains all recommended algorithms in sequence with 3-fold cross-validation and hyperparameter search |
| **Real-Time Progress** | Step-by-step training loop with live sidebar status updates |
| **Model Evaluation** | Per-model accuracy, precision, recall, F1, RMSE, MAE, R², confusion matrices, and feature importance charts |
| **Best Model Selection** | Automatically identifies and highlights the best-performing model |
| **Modern Dark UI** | Glass-panel Shiny dashboard with purple gradient theme, animations, and responsive layout |
| **Missing Value Handling** | Automatic imputation strategies as part of the preprocessing pipeline |
| **Model Export** *(in progress)* | Export trained models in RDS format with metadata and auto-generated usage guides |
| **Multi-Platform Deployment** *(in progress)* | Deployment helpers for shinyapps.io, Docker, and local R server |

---

## Supported Algorithms

| Algorithm | Type | Notes |
|---|---|---|
| **XGBoost** | Classification / Regression | Handles missing values natively; requires numeric encoding |
| **Random Forest** | Classification / Regression | Robust to outliers; no scaling required |
| **Logistic Regression** | Classification | Benefits from feature scaling; binary classification |
| **Decision Tree** | Classification / Regression | Invariant to scaling; prone to overfitting without pruning |
| **SVM** | Classification / Regression | Requires feature scaling; slow on large datasets |
| **KNN** | Classification / Regression | Very sensitive to scaling and high dimensionality |
| **Naive Bayes** | Classification | Assumes feature independence; classification only |

Algorithm-specific metadata (scaling requirements, missing value handling, etc.) is managed in [`config/algorithm_metadata.json`](config/algorithm_metadata.json).

---

## Prerequisites

- **R 4.0 or higher** — [Download R](https://cran.r-project.org/)
- **RStudio** (optional but recommended) — [Download RStudio](https://posit.co/download/rstudio-desktop/)
- A **Groq API key** — [Get one free at console.groq.com](https://console.groq.com/)

Required R packages are installed automatically on first run:

```
shiny, shinydashboard, DT, ggplot2, waiter, shinyjs, gridExtra
randomForest, xgboost, rpart, e1071, class, caret
httr, jsonlite
```

---

## Installation

```bash
# 1. Clone the repository
git clone https://github.com/your-username/automl-prototype.git
cd automl-prototype

# 2. Create the .env file with your Groq API key
echo "GROQ_API_KEY=your_groq_api_key_here" > .env
```

---

## Running the Application

**From RStudio:**
```r
shiny::runApp('app.R', launch.browser = TRUE)
```

**From the R console or command line:**

On Windows (R 4.5.2 default path):
```powershell
& "C:\Program Files\R\R-4.5.2\bin\Rscript.exe" run_app.R
```

On macOS / Linux:
```bash
Rscript -e "shiny::runApp('app.R', launch.browser = TRUE)"
```

The app will open at **http://127.0.0.1:7654** (or another available port).

---

## Workflow Guide

```
1. Upload CSV  →  2. Analyze Dataset  →  3. Confirm Target Column
       ↓
4. Run Pipeline  →  5. Watch Training  →  6. Evaluate Models
```

### Step-by-step

1. **Upload Dataset** — Use the sidebar file input to upload any CSV. The dataset preview appears in the *Dataset Overview* tab.

2. **Analyze Dataset** — Click the green **Analyze Dataset** button. The Groq LLM reads dataset metadata (shape, column types, sample values) and returns:
   - Problem type (classification / regression)
   - Learning type (supervised)
   - Suggested target column
   - Recommended algorithms and preprocessing steps
   - Reasoning summary

3. **Confirm Target Column** — Review the LLM-suggested target column in the sidebar dropdown and change it if needed.

4. **Run Pipeline** — Click **Run Pipeline**. The app will:
   - Build the preprocessing pipeline (imputation, encoding, scaling as needed)
   - Split data into train/test sets
   - Train each recommended algorithm with 3-fold CV
   - Evaluate each model on the test set

5. **Monitor Training** — The *Model Training* tab shows a live card for each algorithm as it trains, with elapsed time and current status.

6. **Evaluate Results** — The *Model Evaluation* tab shows:
   - Best model card with top metric score
   - Metrics comparison table for all models
   - Confusion matrix (classification) or residual plot (regression)
   - Feature importance chart for tree-based models

---

## Project Structure

```
automl-prototype/
├── app.R                              # Main Shiny application (UI + Server)
├── run_app.R                          # Convenience launcher script
├── deploy.R                           # Manual shinyapps.io deployment script
├── deploy_shinyapps.R                 # Automated shinyapps.io helper
├── Dockerfile                         # Docker container definition
├── docker-compose.yml                 # Docker Compose configuration
├── .env                               # Environment variables (not committed)
│
├── R/                                 # Application modules
│   ├── algorithms/                    # Individual ML algorithm implementations
│   │   ├── xgboost.R
│   │   ├── random_forest.R
│   │   ├── logistic_regression.R
│   │   ├── decision_tree.R
│   │   ├── svm.R
│   │   ├── knn.R
│   │   ├── naive_bayes.R
│   │   ├── hyperparameter_spaces.R    # Hyperparameter grids per algorithm
│   │   └── metrics_helpers.R         # Shared evaluation metric utilities
│   │
│   ├── export/                        # Model export module (in progress)
│   │   └── model_export.R
│   ├── deployment/                    # Deployment helpers (in progress)
│   │   └── deployment.R
│   ├── documentation/                 # Documentation generator (in progress)
│   │   └── doc_generator.R
│   ├── status/                        # Pipeline status tracking (in progress)
│   │   └── pipeline_status.R
│   │
│   ├── algorithm_registry.R           # Algorithm name resolution & registry
│   ├── data_loader.R                  # CSV loading & validation
│   ├── eda.R                          # EDA summary statistics & target analysis
│   ├── eda_engine.R                   # EDA plot generation (distributions, heatmap, outliers)
│   ├── llm_api.R                      # Groq API integration (analysis + recommendations)
│   ├── metadata.R                     # Dataset metadata extraction
│   ├── model_export_deployment.R      # Module loader for export/deployment features
│   ├── model_trainer.R                # Single-model training & evaluation
│   ├── pipeline.R                     # Pipeline orchestration (best model, summary)
│   ├── pipeline_builder.R             # Preprocessing pipeline builder
│   └── preprocess.R                   # Data preprocessing transformations
│
├── config/
│   └── algorithm_metadata.json        # Per-algorithm capability flags & notes
│
├── prompts/
│   ├── algo_prompt.txt                # LLM prompt for algorithm recommendations
│   └── analysis_prompt.txt           # LLM prompt for dataset analysis
│
├── sample_data/
│   └── example_dataset.csv           # Example loan default classification dataset
│
├── tests/
│   ├── setup_testing.R               # Testing framework setup (testthat + quickcheck)
│   ├── test_algorithms.R             # Algorithm unit tests
│   ├── test_model_trainer.R          # Model trainer unit tests
│   ├── test_export.R                 # Export module tests
│   ├── test_deployment.R             # Deployment module tests
│   ├── test_documentation.R          # Documentation generator tests
│   ├── test_pipeline_status.R        # Pipeline status tests
│   └── test_module_structure.R       # Module structure verification
│
└── r_project_10_algorithms_pipeline/  # Standalone unsupervised algorithm pipelines
    ├── 01_kmeans_pipeline.R
    ├── 02_hierarchical_pipeline.R
    ├── 03_dbscan_pipeline.R
    ├── 04_pca_pipeline.R
    ├── 05_fuzzy_cmeans_pipeline.R
    ├── 06_gaussian_mixture_pipeline.R
    ├── 07_self_organizing_map_pipeline.R
    ├── 08_apriori_pipeline.R
    ├── 09_spectral_clustering_pipeline.R
    └── 10_meanshift_pipeline.R
```

---

## Module Reference

### `R/llm_api.R`
Handles all communication with the Groq API.
- `analyze_dataset(metadata, api_key)` — classifies problem type, detects target column, returns confidence and reasoning
- `get_recommendations(metadata, target_col, problem_type, api_key)` — returns algorithm list and preprocessing recommendations

### `R/pipeline_builder.R`
Builds the preprocessing pipeline from LLM recommendations.
- `build_pipeline(data, target_col, preprocessing_steps, callback)` — applies imputation, encoding, and scaling; returns processed data and list of applied steps

### `R/model_trainer.R`
Handles individual model training and evaluation.
- `train_single_model(train_data, target_col, algorithm_id, problem_type, ...)` — trains one algorithm with caret or native R implementation
- `evaluate_trained_model(trained, test_data, target_col, problem_type)` — computes all evaluation metrics

### `R/pipeline.R`
Orchestrates post-training logic.
- `find_best_model(model_results, problem_type)` — selects best model by primary metric
- `create_results_summary(model_results, problem_type)` — builds comparison summary table

### `R/eda_engine.R`
Generates all EDA visualizations.
- `generate_summary_stats(data)` — returns data frame of column statistics
- `generate_numeric_distributions(data)` — histogram list for numeric columns
- `compute_correlation_matrix(data)` / `plot_correlation_heatmap(cmat)` — correlation analysis
- `generate_outlier_boxplots(data)` — boxplot list for outlier detection
- `analyze_target_variable(data, target_col)` — target distribution plot

---

## Configuration

### Environment Variables

Create a `.env` file in the project root:

```env
GROQ_API_KEY=gsk_your_api_key_here
```

The app loads this file automatically on startup. Never commit `.env` to version control — it is listed in `.gitignore`.

### Algorithm Metadata

`config/algorithm_metadata.json` controls per-algorithm behavior flags:

```json
{
  "random_forest": {
    "requires_scaling": false,
    "handles_missing": false,
    "handles_categorical": true,
    "notes": "Robust to outliers. Does not require feature scaling."
  }
}
```

Add new algorithms here and register them in `R/algorithm_registry.R`.

### LLM Prompts

The prompts in `prompts/` are plain text templates sent to the Groq API. Edit them to adjust the LLM's analysis style or add domain-specific instructions without touching R code.

---

## Testing

The project uses `testthat` for unit tests and `quickcheck` for property-based testing.

**Run all tests:**
```r
# From R console in the project root
source("tests/setup_testing.R")
testthat::test_dir("tests/")
```

**Run a specific test file:**
```r
testthat::test_file("tests/test_algorithms.R")
```

**Install testing packages if missing:**
```r
install.packages(c("testthat", "quickcheck"))
```

Property-based tests (tagged with `**Feature: model-export-deployment, Property N**`) are located in the export, deployment, documentation, and status test files and run a minimum of 100 iterations each.

---

## Deployment

### Shinyapps.io

The fastest way to share the app publicly.

```r
# 1. Install rsconnect
install.packages("rsconnect")

# 2. Authenticate (run once)
rsconnect::setAccountInfo(
  name   = "your-shinyapps-username",
  token  = "your-token",
  secret = "your-secret"
)

# 3. Deploy
rsconnect::deployApp(appDir = ".", appName = "automl-builder")
```

Credentials are found at [shinyapps.io → Account → Tokens](https://www.shinyapps.io/admin/#/tokens).

> **Note**: Add `GROQ_API_KEY` as an environment variable in the shinyapps.io app settings after deployment so the key is not embedded in code.

### Docker

A `Dockerfile` and `docker-compose.yml` are included for containerized deployment.

**Build and run:**
```bash
docker-compose up --build
```

The app will be available at **http://localhost:3838/automl-builder/**.

**Pass your API key at runtime:**
```bash
docker run -e GROQ_API_KEY=your_key_here -p 3838:3838 automl-builder
```

**Dockerfile summary:**
```dockerfile
FROM rocker/shiny:latest

RUN apt-get update && apt-get install -y libcurl4-gnutls-dev libssl-dev libxml2-dev

RUN R -e "install.packages(c('shiny','shinydashboard','DT','ggplot2','waiter','shinyjs',\
  'randomForest','xgboost','rpart','e1071','class','caret','httr','jsonlite','gridExtra'))"

COPY . /srv/shiny-server/automl-builder/
EXPOSE 3838
CMD ["/usr/bin/shiny-server"]
```

### Local Server

To run on a local or on-premise R server:

```r
# Install all dependencies
source("tests/setup_testing.R")  # installs testthat + quickcheck
install.packages(c(
  "shiny", "shinydashboard", "DT", "ggplot2", "waiter", "shinyjs",
  "randomForest", "xgboost", "rpart", "e1071", "class", "caret",
  "httr", "jsonlite", "gridExtra"
))

# Run on a specific host/port
shiny::runApp("app.R", host = "0.0.0.0", port = 3838)
```

---

## Export & Deployment Feature

An in-progress feature set (tracked in `.kiro/specs/model-export-deployment/`) adds:

- **Model Export**: Save any trained model as an RDS package with preprocessing metadata, feature names, and an auto-generated usage guide
- **Download Links**: One-click download of exported model artifacts from the UI
- **Pipeline Export**: Serialize the full preprocessing pipeline for reproducibility and application to new data
- **Deployment Helpers**: Platform-specific configuration generators for shinyapps.io, Docker, and local deployments
- **Documentation Generator**: Automatic markdown usage guides with code examples and troubleshooting sections
- **Enhanced Pipeline Status**: Real-time sidebar status with progress percentages, time estimates, error messages, and completion summaries

Module interfaces are defined in:
- `R/export/model_export.R`
- `R/deployment/deployment.R`
- `R/documentation/doc_generator.R`
- `R/status/pipeline_status.R`

---

## Environment Variables

| Variable | Required | Description |
|---|---|---|
| `GROQ_API_KEY` | Yes | API key for Groq LLM service (Llama 3 models) |

---

## Contributing

1. Fork the repository
2. Create a feature branch: `git checkout -b feature/my-feature`
3. Make your changes and add tests where applicable
4. Verify tests pass: `testthat::test_dir("tests/")`
5. Commit: `git commit -m "Add my feature"`
6. Push: `git push -u origin feature/my-feature`
7. Open a pull request

Please keep PRs focused on a single concern and reference any related spec files in `.kiro/specs/`.

---

## License

MIT License — see `LICENSE` file for details.

---

## Support

Open a GitHub issue or contact the maintainers for questions and bug reports.