lesson <- function(path) {
    read_lesson(path)
}

read_lesson <- function(path) {
    .read_lesson(path)
}

lesson_templates <- function() {
    structure(
        data.frame(
            template = c("minimal", "two_tasks", "output_check"),
            description = c(
                "One expression-based task for the fastest authoring start",
                "Two tasks that show multi-step lesson progression",
                "One output-based task for print or console output lessons"
            ),
            stringsAsFactors = FALSE
        ),
        class = c("edify_templates", "data.frame")
    )
}

lesson_schema <- function() {
    list(
        frontmatter = list(
            required = c(
                "title",
                "lesson_id",
                "audience",
                "difficulty",
                "goals",
                "runtime",
                "assessment"
            ),
            optional = c("prerequisites", "tags")
        ),
        runtime = list(
            required = c("mode", "coach"),
            coach_required = c("style", "direct_answer", "max_hint_level")
        ),
        assessment = list(
            required = c("pass_rule", "retries")
        ),
        task = list(
            required = c("prompt", "edify-check"),
            check_types = c("expression", "object", "output")
        ),
        blocks = list(
            edify_check = list(
                required = c("type"),
                by_type = list(
                    expression = c("solution"),
                    object = c("solution"),
                    output = c("expected")
                )
            ),
            edify_hint = list(
                level_prefix = "level"
            ),
            edify_rubric = list(
                optional = c("pass", "partial", "fail")
            ),
            edify_remediation = list(
                optional = c("retry", "exhausted", "pass")
            )
        )
    )
}

validate_lesson <- function(x) {
    lesson_obj <- if (inherits(x, "edify_lesson")) x else read_lesson(x)
    schema <- lesson_schema()
    meta <- lesson_obj$meta %||% list()
    errors <- character()
    warnings <- character()

    missing_fields <- setdiff(schema$frontmatter$required, names(meta))

    if (length(missing_fields)) {
        errors <- c(
            errors,
            paste0("Missing frontmatter fields: ", paste(missing_fields, collapse = ", "))
        )
    }

    runtime <- .as_named_list(meta$runtime)
    runtime_missing <- setdiff(schema$runtime$required, names(runtime))

    if (length(runtime_missing)) {
        errors <- c(
            errors,
            paste0("Missing runtime fields: ", paste(runtime_missing, collapse = ", "))
        )
    }

    coach <- .as_named_list(runtime$coach)
    coach_missing <- setdiff(schema$runtime$coach_required, names(coach))

    if (length(coach_missing)) {
        errors <- c(
            errors,
            paste0("Missing coach fields: ", paste(coach_missing, collapse = ", "))
        )
    }

    assessment <- .as_named_list(meta$assessment)
    assessment_missing <- setdiff(schema$assessment$required, names(assessment))

    if (length(assessment_missing)) {
        errors <- c(
            errors,
            paste0("Missing assessment fields: ", paste(assessment_missing, collapse = ", "))
        )
    }

    if (!length(lesson_obj$tasks)) {
        errors <- c(errors, "Lesson must contain at least one task")
    }

    task_ids <- vapply(lesson_obj$tasks, function(task) task$id, character(1))
    duplicated_ids <- unique(task_ids[duplicated(task_ids)])

    if (length(duplicated_ids)) {
        errors <- c(
            errors,
            paste0("Duplicated task ids: ", paste(duplicated_ids, collapse = ", "))
        )
    }

    task_reports <- stats::setNames(
        vector("list", length(lesson_obj$tasks)),
        task_ids
    )

    for (task in lesson_obj$tasks) {
        task_errors <- character()
        task_warnings <- character()

        if (!nzchar(task$prompt)) {
            task_warnings <- c(task_warnings, "Task has no prompt")
        }

        if (is.null(task$check)) {
            task_errors <- c(task_errors, "Task is missing an edify-check block")
        }

        if (is.null(task$hint)) {
            task_warnings <- c(task_warnings, "Task has no edify-hint block")
        }

        if (!is.null(task$check)) {
            check_spec <- .as_named_list(task$check$parsed)
            check_type <- check_spec$type %||% NULL

            if (is.null(check_type)) {
                task_errors <- c(task_errors, "edify-check block is missing `type`")
            } else if (!(check_type %in% schema$task$check_types)) {
                task_errors <- c(
                    task_errors,
                    paste0("Unsupported check type: ", check_type)
                )
            } else {
                required_check_fields <- schema$blocks$edify_check$by_type[[check_type]]
                missing_check_fields <- setdiff(required_check_fields, names(check_spec))

                if (length(missing_check_fields)) {
                    task_errors <- c(
                        task_errors,
                        paste0(
                            "edify-check block is missing fields for type `",
                            check_type,
                            "`: ",
                            paste(missing_check_fields, collapse = ", ")
                        )
                    )
                }
            }
        }

        if (!is.null(task$hint)) {
            hint_spec <- .as_named_list(task$hint$parsed)
            hint_levels <- grep(
                paste0("^", schema$blocks$edify_hint$level_prefix, "[0-9]+$"),
                names(hint_spec),
                value = TRUE
            )

            if (!length(hint_levels)) {
                task_warnings <- c(task_warnings, "edify-hint block has no explicit hint levels")
            }
        }

        if (!is.null(task$rubric)) {
            rubric_spec <- .as_named_list(task$rubric$parsed)
            rubric_keys <- intersect(
                names(rubric_spec),
                schema$blocks$edify_rubric$optional
            )

            if (!length(rubric_keys)) {
                task_warnings <- c(task_warnings, "edify-rubric block has no recognized rubric fields")
            }
        }

        if (!is.null(task$remediation)) {
            remediation_spec <- .as_named_list(task$remediation$parsed)
            remediation_keys <- intersect(
                names(remediation_spec),
                schema$blocks$edify_remediation$optional
            )

            if (!length(remediation_keys)) {
                task_warnings <- c(task_warnings, "edify-remediation block has no recognized remediation fields")
            }
        }

        task_reports[[task$id]] <- list(
            id = task$id,
            label = task$label,
            errors = unique(task_errors),
            warnings = unique(task_warnings)
        )

        if (length(task_errors)) {
            errors <- c(errors, paste0("Task `", task$id, "`: ", task_errors))
        }

        if (length(task_warnings)) {
            warnings <- c(warnings, paste0("Task `", task$id, "`: ", task_warnings))
        }
    }

    structure(
        list(
            valid = !length(errors),
            errors = unique(errors),
            warnings = unique(warnings),
            tasks = task_reports,
            lesson = lesson_obj
        ),
        class = "edify_validation"
    )
}

preview_lesson <- function(x, include_recommendations = TRUE) {
    report <- validate_lesson(x)
    lesson_obj <- report$lesson
    frontmatter_fields <- sort(names(lesson_obj$meta))
    check_types <- unname(stats::na.omit(vapply(
        lesson_obj$tasks,
        function(task) {
            if (is.null(task$check)) {
                return(NA_character_)
            }

            .as_named_list(task$check$parsed)$type %||% NA_character_
        },
        character(1)
    )))

    task_summary <- lapply(
        lesson_obj$tasks,
        function(task) {
            check_spec <- if (is.null(task$check)) list() else .as_named_list(task$check$parsed)
            hint_spec <- if (is.null(task$hint)) list() else .as_named_list(task$hint$parsed)
            task_report <- report$tasks[[task$id]] %||% list(errors = character(), warnings = character())

            list(
                id = task$id,
                label = task$label,
                has_check = !is.null(task$check),
                has_hint = !is.null(task$hint),
                has_rubric = !is.null(task$rubric),
                has_remediation = !is.null(task$remediation),
                check_type = check_spec$type %||% NULL,
                compare_mode = .as_named_list(check_spec$compare)$mode %||% NULL,
                hint_levels = grep("^level[0-9]+$", names(hint_spec), value = TRUE),
                errors = task_report$errors %||% character(),
                warnings = task_report$warnings %||% character()
            )
        }
    )

    recommendations <- character()

    if (isTRUE(include_recommendations)) {
        if (!report$valid) {
            recommendations <- c(
                recommendations,
                "Resolve validation errors before running the lesson."
            )
        }

        if (length(report$warnings)) {
            recommendations <- c(
                recommendations,
                "Review task warnings to tighten prompts, hints, or check blocks."
            )
        }

        if (length(unique(check_types)) < 2L && length(lesson_obj$tasks) > 1L) {
            recommendations <- c(
                recommendations,
                "Consider mixing check types when a lesson contains multiple tasks."
            )
        }

        if (length(lesson_obj$tasks) == 1L) {
            recommendations <- c(
                recommendations,
                "Add a second task when you want to demonstrate progression or remediation."
            )
        }
    }

    structure(
        list(
            title = lesson_obj$meta$title %||% NULL,
            lesson_id = lesson_obj$meta$lesson_id %||% NULL,
            path = lesson_obj$path,
            valid = report$valid,
            errors = report$errors,
            warnings = report$warnings,
            frontmatter_fields = frontmatter_fields,
            task_count = length(lesson_obj$tasks),
            check_types = unique(check_types),
            recommendations = unique(recommendations),
            tasks = task_summary
        ),
        class = "edify_preview"
    )
}

lesson_report <- function(x) {
    report <- validate_lesson(x)
    lesson_obj <- report$lesson
    preview <- preview_lesson(lesson_obj)
    task_details <- lapply(
        lesson_obj$tasks,
        function(task) {
            check_spec <- if (is.null(task$check)) list() else .as_named_list(task$check$parsed)
            hint_spec <- if (is.null(task$hint)) list() else .as_named_list(task$hint$parsed)
            hint_levels <- grep("^level[0-9]+$", names(hint_spec), value = TRUE)
            task_report <- report$tasks[[task$id]] %||% list(errors = character(), warnings = character())
            rubric_spec <- if (is.null(task$rubric)) list() else .as_named_list(task$rubric$parsed)
            remediation_spec <- if (is.null(task$remediation)) list() else .as_named_list(task$remediation$parsed)

            list(
                id = task$id,
                label = task$label,
                prompt_nchar = nchar(task$prompt %||% ""),
                check_type = check_spec$type %||% NULL,
                compare_mode = .as_named_list(check_spec$compare)$mode %||% NULL,
                hint_n = length(hint_levels),
                has_rubric = !is.null(task$rubric),
                rubric_fields = intersect(names(rubric_spec), c("pass", "partial", "fail")),
                has_remediation = !is.null(task$remediation),
                remediation_fields = intersect(names(remediation_spec), c("retry", "exhausted", "pass")),
                errors = task_report$errors %||% character(),
                warnings = task_report$warnings %||% character()
            )
        }
    )

    check_types <- vapply(
        task_details,
        function(task) task$check_type %||% NA_character_,
        character(1)
    )
    hint_counts <- vapply(task_details, function(task) task$hint_n, integer(1))
    rubric_count <- sum(vapply(task_details, function(task) isTRUE(task$has_rubric), logical(1)))
    remediation_count <- sum(vapply(task_details, function(task) isTRUE(task$has_remediation), logical(1)))

    risks <- character()

    if (!report$valid) {
        risks <- c(risks, "Lesson has validation errors and is not ready for runtime use.")
    }

    if (any(hint_counts == 0L)) {
        risks <- c(risks, "Some tasks have no hint levels, which weakens guided remediation.")
    }

    if (length(task_details) > 1L && length(unique(stats::na.omit(check_types))) == 1L) {
        risks <- c(risks, "All tasks use the same check type, so assessment variety is limited.")
    }

    if (rubric_count == 0L) {
        risks <- c(risks, "No rubric blocks are defined, so partial-credit guidance is absent.")
    }

    if (remediation_count == 0L) {
        risks <- c(risks, "No remediation blocks are defined, so post-error guidance is absent.")
    }

    coverage <- list(
        task_n = length(task_details),
        check_types = unique(stats::na.omit(check_types)),
        hint_covered_n = sum(hint_counts > 0L),
        rubric_covered_n = rubric_count,
        remediation_covered_n = remediation_count,
        warning_n = length(report$warnings),
        error_n = length(report$errors)
    )

    structure(
        list(
            title = lesson_obj$meta$title %||% NULL,
            lesson_id = lesson_obj$meta$lesson_id %||% NULL,
            valid = report$valid,
            coverage = coverage,
            recommendations = preview$recommendations,
            risks = unique(risks),
            tasks = task_details,
            validation = report
        ),
        class = "edify_lesson_report"
    )
}

lint_lesson <- function(path) {
    validate_lesson(read_lesson(path))
}

new_lesson <- function(path, template = "minimal", overwrite = FALSE) {
    templates <- lesson_templates()$template
    template <- match.arg(template, templates)

    if (!template %in% templates) {
        stop("Unknown lesson template: ", template, call. = FALSE)
    }

    if (file.exists(path) && !isTRUE(overwrite)) {
        stop("File already exists: ", path, call. = FALSE)
    }

    dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
    writeLines(.lesson_template_text(template), con = path, useBytes = TRUE)
    invisible(normalizePath(path, winslash = "/", mustWork = FALSE))
}

.lesson_template_text <- function(template = "minimal") {
    switch(
        template,
        minimal = c(
            "---",
            "title: Data frame filtering basics",
            "lesson_id: dplyr-filter-001",
            "audience: Beginner R learners",
            "difficulty: beginner",
            "prerequisites:",
            "  - Basic R objects",
            "  - data.frame",
            "goals:",
            "  - Understand row filtering",
            "  - Use subset() or filter()",
            "runtime:",
            "  mode: console",
            "  coach:",
            "    style: socratic",
            "    direct_answer: false",
            "    max_hint_level: 2",
            "assessment:",
            "  pass_rule: all_required_tasks",
            "  retries: 3",
            "---",
            "",
            "# What you will learn",
            "",
            "This lesson focuses on the most basic row filtering workflow.",
            "",
            "## task: single-condition",
            "",
            "Filter rows where `mpg > 25`.",
            "",
            "```edify-check",
            "type: expression",
            "solution: subset(mtcars, mpg > 25)",
            "compare:",
            "  mode: data.frame_equal",
            "```",
            "",
            "```edify-hint",
            "level1: Think about keeping rows by a condition",
            "level2: You can try subset(mtcars, mpg > 25)",
            "```"
        ),
        two_tasks = c(
            "---",
            "title: Sequential data frame filtering",
            "lesson_id: dplyr-filter-002",
            "audience: Beginner R learners",
            "difficulty: beginner",
            "prerequisites:",
            "  - Basic R objects",
            "  - data.frame",
            "goals:",
            "  - Filter rows with one condition",
            "  - Filter rows with combined conditions",
            "runtime:",
            "  mode: console",
            "  coach:",
            "    style: socratic",
            "    direct_answer: false",
            "    max_hint_level: 3",
            "assessment:",
            "  pass_rule: all_required_tasks",
            "  retries: 3",
            "---",
            "",
            "# What you will learn",
            "",
            "This lesson introduces progression across two filtering tasks.",
            "",
            "## task: single-condition",
            "",
            "Filter rows where `mpg > 25`.",
            "",
            "```edify-check",
            "type: expression",
            "solution: subset(mtcars, mpg > 25)",
            "compare:",
            "  mode: data.frame_equal",
            "```",
            "",
            "```edify-hint",
            "level1: Start with one logical condition",
            "level2: Use subset(mtcars, mpg > 25)",
            "```",
            "",
            "## task: combined-condition",
            "",
            "Filter rows where `mpg > 25` and `cyl == 4`.",
            "",
            "```edify-check",
            "type: expression",
            "solution: subset(mtcars, mpg > 25 & cyl == 4)",
            "compare:",
            "  mode: data.frame_equal",
            "```",
            "",
            "```edify-hint",
            "level1: Combine two logical conditions with `&`",
            "level2: Use subset(mtcars, mpg > 25 & cyl == 4)",
            "```"
        ),
        output_check = c(
            "---",
            "title: Printing simple summaries",
            "lesson_id: print-output-001",
            "audience: Beginner R learners",
            "difficulty: beginner",
            "goals:",
            "  - Print a simple message",
            "runtime:",
            "  mode: console",
            "  coach:",
            "    style: supportive",
            "    direct_answer: false",
            "    max_hint_level: 2",
            "assessment:",
            "  pass_rule: all_required_tasks",
            "  retries: 2",
            "---",
            "",
            "# What you will learn",
            "",
            "This lesson checks printed console output.",
            "",
            "## task: print-summary",
            "",
            "Print the word hello.",
            "",
            "```edify-check",
            "type: output",
            "expected: \"[1] \\\"hello\\\"\"",
            "```",
            "",
            "```edify-hint",
            "level1: Use print() to show a value",
            "level2: Try print(\"hello\")",
            "```"
        ),
        stop("Unknown lesson template: ", template, call. = FALSE)
    )
}
