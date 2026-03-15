# K-Means Clustering Pipeline

# Load dataset
data <- iris[,1:4]

# Train model
set.seed(123)
model <- kmeans(data, centers = 3)

# Testing (assign clusters)
clusters <- model$cluster

# Evaluation using total within sum of squares
print(model$tot.withinss)

# View first results
head(clusters)