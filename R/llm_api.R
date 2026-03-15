# ==============================================================================
# llm_api.R — LLM Integration (Groq API)
# ==============================================================================

# ==============================================================================
# Core LLM API Call
# ==============================================================================

#' Call the Groq LLM API
#'
#' @param prompt Character string: the full prompt
#' @param api_key Optional API key (if NULL, reads from GROQ_API_KEY env var)
#' @param model Model name (default: llama-3.3-70b-versatile)
#' @return Character string: the LLM response text
call_llm <- function(prompt, api_key = NULL, model = "llama-3.3-70b-versatile") {
  if (!requireNamespace("httr", quietly = TRUE)) {
    stop("Package 'httr' is required. Install with: install.packages('httr')")
  }
  if (!requireNamespace("jsonlite", quietly = TRUE)) {
    stop("Package 'jsonlite' is required. Install with: install.packages('jsonlite')")
  }

  if (is.null(api_key) || api_key == "") {
    api_key <- Sys.getenv("GROQ_API_KEY", unset = "")
  }
  if (api_key == "") {
    stop("No API key provided. Set GROQ_API_KEY environment variable or pass api_key argument.")
  }

  url <- "https://api.groq.com/openai/v1/chat/completions"

  body <- list(
    model = model,
    messages = list(
      list(role = "system", content = "You are a machine learning expert. Respond ONLY in valid JSON format as requested. No markdown, no extra text."),
      list(role = "user", content = prompt)
    ),
    temperature = 0.3,
    max_tokens = 1024L
  )

  response <- NULL
  last_error <- NULL

  for (attempt in 1:3) {
    tryCatch({
      response <- httr::POST(
        url,
        httr::add_headers(
          "Authorization" = paste("Bearer", api_key),
          "Content-Type"  = "application/json"
        ),
        body = jsonlite::toJSON(body, auto_unbox = TRUE),
        encode = "raw",
        httr::timeout(60 * attempt)
      )
      break  # success, exit loop
    }, error = function(e) {
      last_error <<- e
      if (attempt < 3) {
        message("LLM API attempt ", attempt, " failed: ", e$message, ". Retrying...")
        Sys.sleep(2)
      }
    })
  }

  if (is.null(response)) {
    stop("LLM API failed after 3 attempts. Last error: ", last_error$message,
         "\nThis may be caused by antivirus/firewall blocking the connection.")
  }

  if (httr::http_error(response)) {
    err_body <- httr::content(response, "text", encoding = "UTF-8")
    stop("LLM API error (", httr::status_code(response), "): ", err_body)
  }

  result <- jsonlite::fromJSON(httr::content(response, "text", encoding = "UTF-8"))
  return(result$choices$message$content[[1]])
}

# ==============================================================================
# Step 1: Dataset Analysis — Auto-detect target and problem type
# ==============================================================================

#' Build the analysis prompt from metadata
#'
#' @param metadata_text Character string from extract_metadata()
#' @return Character string: the complete analysis prompt
build_analysis_prompt <- function(metadata_text) {
  template_path <- "prompts/analysis_prompt.txt"
  if (!file.exists(template_path)) {
    stop("Analysis prompt template not found at: ", template_path)
  }
  template <- paste(readLines(template_path, warn = FALSE), collapse = "\n")
  gsub("\\{METADATA\\}", metadata_text, template)
}

#' Analyze dataset with LLM to determine target column and problem type
#'
#' @param metadata_text Character string from extract_metadata()
#' @param api_key Optional API key
#' @return List with: learning_type, target_column, problem_type, confidence, reasoning
analyze_dataset <- function(metadata_text, api_key = NULL) {
  prompt <- build_analysis_prompt(metadata_text)
  response_text <- call_llm(prompt, api_key = api_key)

  result <- parse_json_response(response_text)

  # Validate and set defaults
  analysis <- list(
    learning_type = tolower(result$learning_type %||% "supervised"),
    target_column = result$target_column %||% NA_character_,
    problem_type  = tolower(result$problem_type %||% "classification"),
    confidence    = tolower(result$confidence %||% "medium"),
    reasoning     = result$reasoning %||% "No reasoning provided."
  )

  return(analysis)
}

# ==============================================================================
# Step 2: Algorithm Recommendation
# ==============================================================================

#' Build the algorithm recommendation prompt
#'
#' @param metadata_text Character string from extract_metadata()
#' @param target_col Name of the target column
#' @param problem_type Problem type (classification/regression/clustering)
#' @return Character string: the complete prompt
build_prompt <- function(metadata_text, target_col, problem_type = "classification") {
  template_path <- "prompts/algo_prompt.txt"
  if (!file.exists(template_path)) {
    stop("Prompt template not found at: ", template_path)
  }
  template <- paste(readLines(template_path, warn = FALSE), collapse = "\n")
  prompt <- gsub("\\{METADATA\\}", metadata_text, template)
  prompt <- gsub("\\{TARGET_COL\\}", target_col, prompt)
  prompt <- gsub("\\{PROBLEM_TYPE\\}", problem_type, prompt)
  return(prompt)
}

#' Get algorithm recommendations from LLM
#'
#' @param metadata_text Character string from extract_metadata()
#' @param target_col Name of the target column
#' @param problem_type Problem type
#' @param api_key Optional API key
#' @return List with: algorithms, preprocessing, reasoning
get_recommendations <- function(metadata_text, target_col, problem_type, api_key = NULL) {
  prompt <- build_prompt(metadata_text, target_col, problem_type)
  response_text <- call_llm(prompt, api_key = api_key)

  result <- parse_json_response(response_text)

  recommendations <- list(
    algorithms    = result$algorithms %||% character(0),
    preprocessing = result$preprocessing %||% character(0),
    reasoning     = result$reasoning %||% "No reasoning provided."
  )

  # Fallback: if no algorithms found, try text extraction
  if (length(recommendations$algorithms) == 0) {
    known_algos <- c("Random Forest", "Logistic Regression", "Linear Regression",
                     "Gradient Boosting", "XGBoost", "Support Vector Machine",
                     "K-Nearest Neighbors", "Decision Tree", "Ridge Regression",
                     "Lasso Regression", "Naive Bayes")
    found <- known_algos[sapply(known_algos, function(a) grepl(a, response_text, ignore.case = TRUE))]
    if (length(found) > 0) recommendations$algorithms <- found
  }

  return(recommendations)
}

# ==============================================================================
# JSON Parsing Helpers
# ==============================================================================

#' Parse a JSON response from the LLM, with fallback for markdown-wrapped JSON
#'
#' @param response_text Raw LLM response text
#' @return Parsed list
parse_json_response <- function(response_text) {
  # Try direct JSON parse first
  result <- tryCatch(
    jsonlite::fromJSON(response_text, simplifyVector = TRUE),
    error = function(e) NULL
  )

  if (!is.null(result)) return(result)

  # Try extracting JSON from markdown code blocks (```json ... ```)
  json_match <- regmatches(response_text,
    regexpr("\\{[^{}]*(?:\\{[^{}]*\\}[^{}]*)*\\}", response_text, perl = TRUE))

  if (length(json_match) > 0) {
    result <- tryCatch(
      jsonlite::fromJSON(json_match[1], simplifyVector = TRUE),
      error = function(e) NULL
    )
    if (!is.null(result)) return(result)
  }

  # Final fallback: try to extract JSON between first { and last }
  first_brace <- regexpr("\\{", response_text)
  last_brace <- max(gregexpr("\\}", response_text)[[1]])

  if (first_brace > 0 && last_brace > first_brace) {
    json_str <- substr(response_text, first_brace, last_brace)
    result <- tryCatch(
      jsonlite::fromJSON(json_str, simplifyVector = TRUE),
      error = function(e) NULL
    )
    if (!is.null(result)) return(result)
  }

  # Could not parse — return empty list
  warning("Failed to parse LLM response as JSON. Raw response:\n", response_text)
  return(list())
}

#' Legacy parse_response for backward compatibility
#'
#' @param response_text Character string from call_llm()
#' @return List with problem_type, algorithms, preprocessing, reasoning
parse_response <- function(response_text) {
  result <- parse_json_response(response_text)

  # If JSON parsing worked, map fields
  if (length(result) > 0 && !is.null(result$algorithms)) {
    return(list(
      problem_type  = result$problem_type %||% NA_character_,
      algorithms    = result$algorithms %||% character(0),
      preprocessing = result$preprocessing %||% character(0),
      reasoning     = result$reasoning %||% NA_character_
    ))
  }

  # Fallback: old-style text parsing for backward compatibility
  parsed <- list(
    problem_type   = NA_character_,
    algorithms     = character(0),
    preprocessing  = character(0),
    reasoning      = NA_character_
  )

  pt_match <- regmatches(response_text,
    regexpr("PROBLEM_TYPE:\\s*(classification|regression|clustering)", response_text, ignore.case = TRUE))
  if (length(pt_match) > 0) {
    parsed$problem_type <- trimws(sub("PROBLEM_TYPE:\\s*", "", pt_match, ignore.case = TRUE))
  }

  algo_section <- regmatches(response_text,
    regexpr("ALGORITHMS:\\s*\\n((?:-\\s*.+\\n?)+)", response_text, perl = TRUE))
  if (length(algo_section) > 0) {
    algo_lines <- strsplit(algo_section, "\\n")[[1]]
    algo_lines <- grep("^\\s*-", algo_lines, value = TRUE)
    parsed$algorithms <- trimws(gsub("^\\s*-\\s*", "", algo_lines))
  }

  pre_section <- regmatches(response_text,
    regexpr("PREPROCESSING:\\s*\\n((?:-\\s*.+\\n?)+)", response_text, perl = TRUE))
  if (length(pre_section) > 0) {
    pre_lines <- strsplit(pre_section, "\\n")[[1]]
    pre_lines <- grep("^\\s*-", pre_lines, value = TRUE)
    parsed$preprocessing <- trimws(gsub("^\\s*-\\s*", "", pre_lines))
  }

  reason_match <- regmatches(response_text,
    regexpr("REASONING:\\s*(.+)", response_text, perl = TRUE))
  if (length(reason_match) > 0) {
    parsed$reasoning <- trimws(sub("REASONING:\\s*", "", reason_match))
  }

  if (length(parsed$algorithms) == 0) {
    known_algos <- c("Random Forest", "Logistic Regression", "Linear Regression",
                     "Gradient Boosting", "XGBoost", "Support Vector Machine",
                     "K-Nearest Neighbors", "Decision Tree", "Ridge Regression",
                     "Lasso Regression", "Naive Bayes")
    found <- known_algos[sapply(known_algos, function(a) grepl(a, response_text, ignore.case = TRUE))]
    if (length(found) > 0) parsed$algorithms <- found
  }

  return(parsed)
}

#' Null-coalescing operator
`%||%` <- function(x, y) if (is.null(x) || length(x) == 0) y else x
