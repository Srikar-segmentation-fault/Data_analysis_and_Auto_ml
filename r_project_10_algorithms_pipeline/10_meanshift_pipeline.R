# Mean Shift Clustering Pipeline

library(LPCM)

# Load dataset
data <- iris[,1:4]

# Train model
model <- ms(data)

# Testing
print(model)

# Evaluation (cluster count)
print(length(unique(model$cluster)))