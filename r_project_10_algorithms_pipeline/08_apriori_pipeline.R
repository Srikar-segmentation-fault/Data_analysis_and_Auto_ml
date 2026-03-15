# Apriori Association Rule Pipeline

library(arules)

# Load dataset
data("Groceries")

# Train model
rules <- apriori(Groceries, parameter=list(support=0.01, confidence=0.5))

# Testing (top rules)
top_rules <- sort(rules, by="confidence")

# Evaluation
inspect(top_rules[1:5])