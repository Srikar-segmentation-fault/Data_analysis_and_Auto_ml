# Gaussian Mixture Model Pipeline

library(mclust)

# Load dataset
data <- iris[,1:4]

# Train model
model <- Mclust(data)

# Testing
clusters <- model$classification

# Evaluation
summary(model)
table(clusters)