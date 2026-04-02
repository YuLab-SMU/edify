`%||%` <- function(x, y) {
    if (is.null(x) || length(x) == 0) {
        return(y)
    }

    x
}

.is_string <- function(x) {
    is.character(x) && length(x) == 1 && !is.na(x)
}

.trim_lines <- function(lines) {
    if (!length(lines)) {
        return(character())
    }

    start <- 1L
    end <- length(lines)

    while (start <= end && !nzchar(trimws(lines[start]))) {
        start <- start + 1L
    }

    while (end >= start && !nzchar(trimws(lines[end]))) {
        end <- end - 1L
    }

    if (start > end) {
        return(character())
    }

    lines[start:end]
}

.collapse_lines <- function(lines) {
    lines <- .trim_lines(lines)

    if (!length(lines)) {
        return("")
    }

    paste(lines, collapse = "\n")
}

.slugify <- function(x) {
    x <- tolower(trimws(x))
    x <- gsub("[^a-z0-9]+", "-", x)
    x <- gsub("(^-+)|(-+$)", "", x)
    x <- gsub("-{2,}", "-", x)

    if (!nzchar(x)) {
        return("task")
    }

    x
}

.as_named_list <- function(x) {
    if (is.null(x)) {
        return(list())
    }

    if (is.list(x)) {
        return(x)
    }

    list(value = x)
}

.evaluate_input <- function(x, env) {
    if (is.expression(x) || is.call(x) || is.name(x)) {
        return(eval(x, envir = env))
    }

    if (.is_string(x)) {
        expr <- parse(text = x)
        return(eval(expr, envir = env))
    }

    x
}

.render_output <- function(x, env) {
    if (.is_string(x)) {
        return(paste(utils::capture.output(eval(parse(text = x), envir = env)), collapse = "\n"))
    }

    if (is.expression(x) || is.call(x) || is.name(x)) {
        return(paste(utils::capture.output(eval(x, envir = env)), collapse = "\n"))
    }

    if (is.character(x)) {
        return(paste(x, collapse = "\n"))
    }

    paste(utils::capture.output(print(x)), collapse = "\n")
}

.compare_values <- function(actual, expected, mode = "identical") {
    if (identical(mode, "identical")) {
        return(identical(actual, expected))
    }

    if (identical(mode, "all_equal")) {
        return(isTRUE(all.equal(actual, expected, check.attributes = FALSE)))
    }

    if (identical(mode, "data.frame_equal")) {
        if (!is.data.frame(actual) || !is.data.frame(expected)) {
            return(FALSE)
        }

        return(isTRUE(all.equal(actual, expected, check.attributes = FALSE)))
    }

    stop("Unsupported compare mode: ", mode, call. = FALSE)
}

.normalize_output <- function(x, trim = TRUE) {
    if (!.is_string(x)) {
        x <- paste(as.character(x), collapse = "\n")
    }

    if (isTRUE(trim)) {
        return(trimws(x))
    }

    x
}
