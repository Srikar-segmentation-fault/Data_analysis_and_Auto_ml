# Fuzzy C-Means Pipeline

library(e1071)

# Load dataset
data <- iris[,1:4]

# Train model
model <- cmeans(data, centers = 3)

# Testing
clusters <- model$cluster

# Evaluation
print(table(clusters))

plot(data[,1:2], col=clusters, pch=19)