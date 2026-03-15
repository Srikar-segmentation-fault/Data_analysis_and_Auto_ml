# Spectral Clustering Pipeline

library(kernlab)

# Load dataset
data <- iris[,1:4]

# Train model
model <- specc(as.matrix(data), centers=3)

# Testing
clusters <- model@.Data

# Evaluation
table(clusters)

plot(data[,1:2], col=clusters, pch=19)