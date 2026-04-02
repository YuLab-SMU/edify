.parse_frontmatter <- function(lines) {
    if (length(lines) < 3L || !identical(trimws(lines[1]), "---")) {
        return(list(meta = list(), body = lines))
    }

    end <- which(trimws(lines[-1]) == "---")

    if (!length(end)) {
        stop("Lesson frontmatter is not closed with ---", call. = FALSE)
    }

    end <- end[1] + 1L
    meta_text <- paste(lines[2:(end - 1L)], collapse = "\n")
    meta <- yaml::yaml.load(meta_text)
    body <- if (end < length(lines)) lines[(end + 1L):length(lines)] else character()

    if (!length(body)) {
        body <- character()
    }

    list(meta = .as_named_list(meta), body = body)
}

.parse_task_blocks <- function(lines) {
    n <- length(lines)
    i <- 1L
    prose <- character()
    blocks <- list()

    while (i <= n) {
        line <- lines[i]
        open <- regmatches(line, regexec("^```([A-Za-z0-9_-]+)\\s*$", line))[[1]]

        if (!length(open)) {
            prose <- c(prose, line)
            i <- i + 1L
            next
        }

        block_name <- open[2]
        j <- i + 1L

        while (j <= n && trimws(lines[j]) != "```") {
            j <- j + 1L
        }

        if (j > n) {
            stop("Code fence for ", block_name, " is not closed", call. = FALSE)
        }

        body <- if (i + 1L <= j - 1L) lines[(i + 1L):(j - 1L)] else character()
        parsed <- NULL

        if (startsWith(block_name, "edify-")) {
            body_text <- .collapse_lines(body)

            if (nzchar(body_text)) {
                parsed <- tryCatch(
                    yaml::yaml.load(body_text),
                    error = function(e) {
                        list(value = body_text)
                    }
                )
            } else {
                parsed <- list()
            }

            blocks[[block_name]] <- list(
                type = block_name,
                raw = body,
                parsed = .as_named_list(parsed)
            )
        }

        i <- j + 1L
    }

    list(
        prose = .trim_lines(prose),
        blocks = blocks
    )
}

.build_task <- function(heading, lines, index) {
    parsed <- .parse_task_blocks(lines)
    label <- trimws(sub("^##\\s+task:\\s*", "", heading, ignore.case = TRUE))
    task_id <- .slugify(label)

    if (!nzchar(task_id)) {
        task_id <- paste0("task-", index)
    }

    structure(
        list(
            id = task_id,
            label = label %||% task_id,
            prompt = .collapse_lines(parsed$prose),
            check = parsed$blocks[["edify-check"]] %||% NULL,
            hint = parsed$blocks[["edify-hint"]] %||% NULL,
            rubric = parsed$blocks[["edify-rubric"]] %||% NULL,
            remediation = parsed$blocks[["edify-remediation"]] %||% NULL,
            blocks = parsed$blocks,
            raw = lines
        ),
        class = "edify_task"
    )
}

.parse_tasks <- function(lines) {
    if (!length(lines)) {
        return(list(introduction = character(), tasks = list()))
    }

    task_idx <- grep("^##\\s+task:\\s*", lines, ignore.case = TRUE)

    if (!length(task_idx)) {
        return(list(introduction = lines, tasks = list()))
    }

    introduction <- .trim_lines(lines[seq_len(task_idx[1] - 1L)])
    tasks <- vector("list", length(task_idx))

    for (i in seq_along(task_idx)) {
        start <- task_idx[i]
        end <- if (i < length(task_idx)) task_idx[i + 1L] - 1L else length(lines)
        heading <- lines[start]
        body <- if (start < end) lines[(start + 1L):end] else character()
        tasks[[i]] <- .build_task(heading, body, i)
    }

    list(
        introduction = introduction,
        tasks = tasks
    )
}

.read_lesson <- function(path) {
    if (!file.exists(path)) {
        stop("Lesson file does not exist: ", path, call. = FALSE)
    }

    lines <- readLines(path, warn = FALSE, encoding = "UTF-8")
    frontmatter <- .parse_frontmatter(lines)
    content <- .parse_tasks(frontmatter$body)

    structure(
        list(
            path = normalizePath(path, winslash = "/", mustWork = FALSE),
            meta = frontmatter$meta,
            introduction = .collapse_lines(content$introduction),
            tasks = content$tasks,
            raw = lines
        ),
        class = "edify_lesson"
    )
}
