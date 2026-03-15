# Self Organizing Map Pipeline

library(kohonen)

# Load dataset
data <- scale(iris[,1:4])

# Train model
som_model <- som(data, grid=somgrid(3,3,"hexagonal"))

# Testing
mapping <- som_model$unit.classif

# Evaluation
print(table(mapping))

plot(som_model)