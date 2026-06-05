FROM rocker/shiny:latest

# Install system dependencies
RUN apt-get update && apt-get install -y \
    libcurl4-gnutls-dev \
    libssl-dev \
    libxml2-dev \
    libgit2-dev \
    && rm -rf /var/lib/apt/lists/*

# Install R packages
RUN R -e "install.packages(c( \
    'shiny', 'shinydashboard', 'DT', 'ggplot2', 'waiter', 'shinyjs', \
    'randomForest', 'xgboost', 'rpart', 'e1071', 'class', 'caret', \
    'httr', 'jsonlite', 'gridExtra' \
), repos='https://cran.rstudio.com/')"

# Remove default shiny apps
RUN rm -rf /srv/shiny-server/*

# Copy app to shiny server directory
COPY . /srv/shiny-server/

# Make sure the app is executable
RUN chmod -R 755 /srv/shiny-server/

# Expose port
EXPOSE 3838

# Run shiny server
CMD ["/usr/bin/shiny-server"]