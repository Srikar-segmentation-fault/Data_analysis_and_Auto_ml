# LLM-Guided AutoML Builder

An interactive, end-to-end Machine Learning web application built using R and Shiny framework. This application acts as an automated data scientist, helping users go from raw dataset to trained and evaluated models with the help of artificial intelligence.

## Features

- **Interactive Shiny Dashboard**: Modern UI with glass-panel effects and responsive design
- **LLM-Powered Analysis**: Uses Groq API to analyze datasets and recommend algorithms
- **Automated EDA**: Generates rich visualizations and statistical summaries
- **Multiple ML Algorithms**: XGBoost, Random Forest, Logistic Regression, Decision Trees, SVM, KNN, Naive Bayes
- **Advanced Model Training**: Cross-validation, hyperparameter tuning, missing value handling
- **Model Evaluation**: Comprehensive metrics, comparison charts, confusion matrices

## Quick Start

### Prerequisites

- R (version 4.0 or higher)
- Required R packages (will be installed automatically):
  - shiny, shinydashboard, DT, ggplot2, waiter, shinyjs
  - randomForest, xgboost, rpart, e1071, class, caret
  - httr, jsonlite

### Installation

1. Clone this repository:
```bash
git clone <your-repo-url>
cd automl-prototype
```

2. Set up your Groq API key:
```bash
# Create .env file
echo "GROQ_API_KEY=your_groq_api_key_here" > .env
```

3. Run the application:
```r
# In R or RStudio
shiny::runApp('app.R', launch.browser = TRUE)
```

Or from command line:
```bash
Rscript -e "shiny::runApp('app.R', launch.browser = TRUE)"
```

## Usage

1. **Upload Dataset**: Upload a CSV file using the file input
2. **Analyze Dataset**: Click "Analyze Dataset" to get LLM recommendations
3. **Run Pipeline**: Click "Run Pipeline" to train multiple models
4. **View Results**: Navigate through tabs to see EDA, training progress, and evaluation results

## Project Structure

```
automl-prototype/
├── app.R                          # Main Shiny application
├── R/                             # R modules
│   ├── algorithms/                # ML algorithm implementations
│   │   ├── xgboost.R
│   │   ├── random_forest.R
│   │   ├── logistic_regression.R
│   │   ├── decision_tree.R
│   │   ├── svm.R
│   │   ├── knn.R
│   │   ├── naive_bayes.R
│   │   ├── hyperparameter_spaces.R
│   │   └── metrics_helpers.R
│   ├── algorithm_registry.R       # Algorithm registry and lookup
│   ├── data_loader.R             # Data loading utilities
│   ├── eda.R                     # Exploratory data analysis
│   ├── eda_engine.R              # EDA visualization engine
│   ├── llm_api.R                 # LLM API integration
│   ├── metadata.R                # Dataset metadata extraction
│   ├── model_trainer.R           # Model training orchestration
│   ├── pipeline.R                # ML pipeline controller
│   ├── pipeline_builder.R        # Preprocessing pipeline
│   └── preprocess.R              # Data preprocessing
├── config/
│   └── algorithm_metadata.json   # Algorithm configuration
├── prompts/                      # LLM prompts
│   ├── algo_prompt.txt
│   └── analysis_prompt.txt
├── sample_data/                  # Example datasets
└── tests/                        # Test files
```

## Deployment

### Shinyapps.io (Recommended)

1. Install rsconnect:
```r
install.packages("rsconnect")
```

2. Configure your account:
```r
rsconnect::setAccountInfo(name='your-account', token='your-token', secret='your-secret')
```

3. Deploy:
```r
rsconnect::deployApp(appDir = ".", appName = "automl-builder")
```

### Docker Deployment

```dockerfile
FROM rocker/shiny:latest

# Install system dependencies
RUN apt-get update && apt-get install -y \
    libcurl4-gnutls-dev \
    libssl-dev \
    libxml2-dev

# Install R packages
RUN R -e "install.packages(c('shiny', 'shinydashboard', 'DT', 'ggplot2', 'waiter', 'shinyjs', 'randomForest', 'xgboost', 'rpart', 'e1071', 'class', 'caret', 'httr', 'jsonlite', 'gridExtra'))"

# Copy app
COPY . /srv/shiny-server/automl-builder/

# Expose port
EXPOSE 3838

# Run app
CMD ["/usr/bin/shiny-server"]
```

## Configuration

### Environment Variables

- `GROQ_API_KEY`: Your Groq API key for LLM integration

### Algorithm Configuration

Modify `config/algorithm_metadata.json` to add or configure algorithms.

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests if applicable
5. Submit a pull request

## License

MIT License - see LICENSE file for details.

## Support

For issues and questions, please open a GitHub issue or contact the maintainers.