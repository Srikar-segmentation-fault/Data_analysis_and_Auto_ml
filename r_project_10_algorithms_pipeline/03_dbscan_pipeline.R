# DBSCAN Clustering Pipeline

library(dbscan)

# Load dataset
data <- iris[,1:4]

# Train model
model <- dbscan(data, eps = 0.5, minPts = 5)

# Testing
clusters <- model$cluster

# Evaluation
print(table(clusters))

plot(data[,1:2], col=clusters, pch=19)