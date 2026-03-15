# PCA Dimensionality Reduction Pipeline

# Load dataset
data <- iris[,1:4]

# Train model
model <- prcomp(data, scale = TRUE)

# Testing (transform data)
pca_data <- model$x

# Evaluation (variance explained)
print(summary(model))

plot(pca_data[,1:2])