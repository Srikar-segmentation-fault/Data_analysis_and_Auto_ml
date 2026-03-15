# Hierarchical Clustering Pipeline

# Load dataset
data <- iris[,1:4]

# Distance calculation
dist_matrix <- dist(data)

# Train model
model <- hclust(dist_matrix)

# Testing (cut tree into clusters)
clusters <- cutree(model, k = 3)

# Evaluation
table(clusters)
plot(model)