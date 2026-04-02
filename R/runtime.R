EdifySession <- R6::R6Class(
    "EdifySession",
    public = list(
        lesson = NULL,
        student_id = NULL,
        mode = NULL,
        coach = NULL,
        workspace = NULL,
        task_states = NULL,
        attempt_n = NULL,
        hint_levels = NULL,
        current_task_id = NULL,
        transcript = NULL,
        initialize = function(lesson, student_id = NULL, mode = "console", coach = NULL) {
            self$lesson <- lesson
            self$student_id <- student_id
            self$mode <- mode
            self$coach <- coach
            self$workspace <- new.env(parent = globalenv())
            self$task_states <- rep("pending", length(lesson$tasks))
            names(self$task_states) <- vapply(lesson$tasks, function(task) task$id, character(1))
            self$attempt_n <- rep.int(0L, length(lesson$tasks))
            names(self$attempt_n) <- names(self$task_states)
            self$hint_levels <- rep.int(0L, length(lesson$tasks))
            names(self$hint_levels) <- names(self$task_states)
            self$current_task_id <- if (length(lesson$tasks)) lesson$tasks[[1]]$id else NULL
            self$transcript <- list()
        },
        get_task = function(task_id = NULL) {
            task_id <- task_id %||% self$current_task_id
            task_ids <- vapply(self$lesson$tasks, function(task) task$id, character(1))
            index <- match(task_id, task_ids)

            if (is.na(index)) {
                stop("Unknown task id: ", task_id, call. = FALSE)
            }

            self$lesson$tasks[[index]]
        },
        get_task_ids = function() {
            vapply(self$lesson$tasks, function(task) task$id, character(1))
        },
        get_next_task_id = function(task_id = NULL) {
            task_id <- task_id %||% self$current_task_id
            task_ids <- self$get_task_ids()
            index <- match(task_id, task_ids)

            if (is.na(index) || index >= length(task_ids)) {
                return(NULL)
            }

            task_ids[[index + 1L]]
        },
        activate_task = function(task_id = NULL) {
            task <- self$get_task(task_id)
            self$current_task_id <- task$id
            self$task_states[[task$id]] <- "active"
            self$record_event("task_activated", list(task_id = task$id))
            task
        },
        complete_lesson = function() {
            self$current_task_id <- NULL
            self$record_event("lesson_completed", list(student_id = self$student_id))
            invisible(self)
        },
        set_task_status = function(task_id, status) {
            self$task_states[[task_id]] <- status
            self$record_event("task_status", list(task_id = task_id, status = status))
            invisible(self)
        },
        increment_attempt = function(task_id) {
            self$attempt_n[[task_id]] <- self$attempt_n[[task_id]] + 1L
            self$record_event("task_attempt", list(task_id = task_id, attempt_n = self$attempt_n[[task_id]]))
            self$attempt_n[[task_id]]
        },
        reveal_hint = function(task_id) {
            self$hint_levels[[task_id]] <- self$hint_levels[[task_id]] + 1L
            self$record_event("task_hint", list(task_id = task_id, hint_level = self$hint_levels[[task_id]]))
            self$hint_levels[[task_id]]
        },
        record_event = function(type, payload = list()) {
            self$transcript[[length(self$transcript) + 1L]] <- list(
                type = type,
                payload = payload,
                time = Sys.time()
            )
            invisible(self)
        }
    )
)

coach_config <- function(style = "socratic", direct_answer = FALSE, max_hint_level = 2L, model = NULL) {
    structure(
        list(
            style = style,
            direct_answer = isTRUE(direct_answer),
            max_hint_level = as.integer(max_hint_level),
            model = model
        ),
        class = "edify_coach_config"
    )
}

.require_aisdk <- function() {
    if (!requireNamespace("aisdk", quietly = TRUE)) {
        stop(
            "The `aisdk` package is required for AI feedback. Install it and configure a default model first.",
            call. = FALSE
        )
    }

    invisible(TRUE)
}

.resolve_coach_model <- function(model = NULL, coach = NULL) {
    .require_aisdk()

    if (!is.null(model)) {
        return(model)
    }

    if (!is.null(coach$model)) {
        return(coach$model)
    }

    getExportedValue("aisdk", "get_model")()
}

.coach_system_prompt <- function(session, task, submission) {
    coach <- session$coach %||% list()
    style <- coach$style %||% "socratic"
    direct_answer <- isTRUE(coach$direct_answer)

    guidance <- c(
        "You are an R learning coach embedded in a lesson runtime.",
        paste0("Coaching style: ", style, "."),
        if (direct_answer) {
            "You may answer directly when it helps the learner move forward."
        } else {
            "Do not provide the full final solution. Explain what went wrong and suggest the next reasoning step."
        },
        "Keep the response concise, supportive, and specific to the current task.",
        "Use the rubric and remediation guidance when available."
    )

    paste(guidance, collapse = "\n")
}

.coach_prompt <- function(session, task, answer, submission) {
    paste(
        paste0("Lesson title: ", session$lesson$meta$title %||% "<unknown>"),
        paste0("Lesson id: ", session$lesson$meta$lesson_id %||% "<unknown>"),
        paste0("Task id: ", task$id),
        paste0("Task prompt:\n", task$prompt %||% ""),
        paste0("Student answer:\n", if (.is_string(answer)) answer else paste(utils::capture.output(utils::str(answer)), collapse = "\n")),
        paste0("Check result: ", if (isTRUE(submission$passed)) "passed" else "failed"),
        paste0("Check message: ", submission$message %||% ""),
        paste0("Attempts used: ", submission$attempt_n %||% 0L),
        paste0("Attempts remaining: ", submission$attempts_remaining %||% 0L),
        paste0("Hint level used: ", submission$hint_level %||% 0L),
        paste0("Rubric guidance: ", submission$rubric %||% "none"),
        paste0("Remediation guidance: ", submission$remediation %||% "none"),
        sep = "\n\n"
    )
}

.generate_coach_text <- function(model, prompt, system) {
    result <- getExportedValue("aisdk", "generate_text")(
        model = model,
        prompt = prompt,
        system = system
    )

    result$text %||% ""
}

.attach_ai_feedback <- function(result, ai_feedback = NULL) {
    structure(
        c(
            unclass(result),
            list(ai_feedback = ai_feedback)
        ),
        class = class(result)
    )
}

.coach_chat_system_prompt <- function(session) {
    coach <- session$coach %||% list()
    style <- coach$style %||% "socratic"
    direct_answer <- isTRUE(coach$direct_answer)

    paste(
        c(
            "You are an interactive R learning coach.",
            paste0("Coaching style: ", style, "."),
            if (direct_answer) {
                "You may answer directly when it helps the learner."
            } else {
                "Do not provide the final answer directly. Ask guiding questions or suggest the next concrete step."
            },
            "Keep the response concise and grounded in the current lesson task."
        ),
        collapse = "\n"
    )
}

.coach_chat_prompt <- function(session, message, task = NULL, code = NULL, error = NULL) {
    task <- task %||% session$get_task()

    paste(
        paste0("Lesson title: ", session$lesson$meta$title %||% "<unknown>"),
        paste0("Lesson id: ", session$lesson$meta$lesson_id %||% "<unknown>"),
        paste0("Current task id: ", task$id %||% "<unknown>"),
        paste0("Current task prompt:\n", task$prompt %||% ""),
        if (!is.null(code)) paste0("Learner executed code:\n", code) else NULL,
        if (!is.null(error)) paste0("Observed R error:\n", error) else NULL,
        paste0("Learner message:\n", message %||% ""),
        sep = "\n\n"
    )
}

.coach_chat <- function(session, message, task = NULL, model = NULL, code = NULL, error = NULL) {
    if (!inherits(session, "EdifySession")) {
        stop("`session` must be created by run_lesson()", call. = FALSE)
    }

    model <- .resolve_coach_model(model = model, coach = session$coach)
    system <- .coach_chat_system_prompt(session)
    prompt <- .coach_chat_prompt(
        session = session,
        message = message,
        task = task,
        code = code,
        error = error
    )

    .generate_coach_text(model = model, prompt = prompt, system = system)
}

.run_console_code <- function(session, code) {
    value <- NULL

    result <- tryCatch(
        withVisible(
            utils::capture.output({
                value <- .evaluate_input(code, session$workspace)
            }, type = "output")
        ),
        error = function(err) err
    )

    if (inherits(result, "error")) {
        session$record_event("console_eval_error", list(code = code, message = conditionMessage(result)))
        return(list(
            ok = FALSE,
            code = code,
            error = conditionMessage(result),
            output = character()
        ))
    }

    output <- result$value

    if (isTRUE(result$visible) && length(output) == 0L && !is.null(value)) {
        output <- utils::capture.output(print(value))
    }

    session$record_event("console_eval", list(code = code, output_n = length(output)))

    list(
        ok = TRUE,
        code = code,
        output = output,
        value = value
    )
}

.safe_check_actual <- function(expr, env, type = c("value", "output")) {
    type <- match.arg(type)

    tryCatch(
        {
            if (identical(type, "value")) {
                .evaluate_input(expr, env)
            } else {
                .render_output(expr, env)
            }
        },
        error = function(err) {
            structure(
                list(message = conditionMessage(err)),
                class = "edify_student_error"
            )
        }
    )
}

.suggest_next_steps <- function(error_message = NULL, task = NULL, submission = FALSE, ai_feedback = FALSE) {
    steps <- character()

    if (.is_string(error_message) && nzchar(error_message)) {
        if (grepl("\\u627e\\u4e0d\\u5230\\u5bf9\\u8c61|object .* not found", error_message, ignore.case = TRUE)) {
            steps <- c(
                steps,
                "Check whether the object name or column name is spelled correctly.",
                "Use `names(...)`, `colnames(...)`, or `head(...)` to inspect the current data structure."
            )
        }

        if (grepl("could not find function|\\u627e\\u4e0d\\u5230\\u51fd\\u6570", error_message, ignore.case = TRUE)) {
            steps <- c(
                steps,
                "Check whether the function name is correct and whether you need to call `library(...)` first."
            )
        }

        if (grepl("unused argument|\\u53c2\\u6570\\u6ca1\\u6709\\u7528", error_message, ignore.case = TRUE)) {
            steps <- c(
                steps,
                "Make sure you are calling the intended function rather than a same-named function from another package."
            )
        }
    }

    if (inherits(task, "edify_task")) {
        steps <- c(steps, paste0("Go back to the task prompt and re-check the current task: ", task$id, "."))
    }

    if (isTRUE(submission)) {
        steps <- c(steps, "After fixing it, resubmit with `/submit <code>`.")
    }

    steps <- c(steps, "Use `/hint` when you want the next hint level.")

    if (isTRUE(ai_feedback)) {
        steps <- c(steps, "If you are still unsure, use `/ask <question>` to continue the coaching dialogue.")
    }

    unique(steps)
}

.task_guidance <- function(task, status, attempts_remaining) {
    rubric_spec <- if (is.null(task$rubric)) list() else .as_named_list(task$rubric$parsed)
    remediation_spec <- if (is.null(task$remediation)) list() else .as_named_list(task$remediation$parsed)

    rubric_text <- NULL
    remediation_text <- NULL

    if (identical(status, "passed")) {
        rubric_text <- rubric_spec$pass %||% NULL
        remediation_text <- remediation_spec$pass %||% NULL
    } else if (identical(status, "answered")) {
        rubric_text <- rubric_spec$partial %||% rubric_spec$fail %||% NULL
        remediation_text <- remediation_spec$retry %||% remediation_spec$fail %||% NULL
    } else if (identical(status, "failed")) {
        rubric_text <- rubric_spec$fail %||% rubric_spec$partial %||% NULL
        remediation_text <- remediation_spec$exhausted %||% remediation_spec$retry %||% NULL
    }

    list(
        rubric = rubric_text,
        remediation = remediation_text,
        attempts_remaining = attempts_remaining
    )
}

explain_feedback <- function(session, task, answer, submission, model = NULL) {
    if (!inherits(session, "EdifySession")) {
        stop("`session` must be created by run_lesson()", call. = FALSE)
    }

    model <- .resolve_coach_model(model = model, coach = session$coach)
    system <- .coach_system_prompt(session, task, submission)
    prompt <- .coach_prompt(session, task, answer, submission)

    .generate_coach_text(model = model, prompt = prompt, system = system)
}

coach_respond <- function(session, answer, task_id = NULL, env = parent.frame(), model = NULL) {
    submit_task(
        session = session,
        answer = answer,
        task_id = task_id,
        env = env,
        ai_feedback = TRUE,
        model = model
    )
}

.console_help_text <- function(ai_feedback = FALSE) {
    commands <- c(
        "/task  show the current task again",
        "/hint  reveal the next hint",
        "/submit <code>  submit code as the learner answer",
        "/ask <message>  ask the coach about the current task",
        "/status  show the current session summary",
        "/quit  exit the interactive lesson"
    )

    if (isTRUE(ai_feedback)) {
        commands <- c(commands, "/ai  show whether AI explanation feedback is enabled")
    }

    paste(
        c(
            "Interactive commands:",
            paste0("  ", commands),
            "Any non-command input is executed as exploratory R code in the lesson workspace."
        ),
        collapse = "\n"
    )
}

.print_console_task <- function(task) {
    cat("\n")
    cat("Task ", task$id, "\n", sep = "")
    cat(task$prompt %||% "", "\n")
}

.read_console_line <- function(prompt = "edify> ") {
    readline(prompt)
}

.print_console_eval <- function(result) {
    if (!length(result$output)) {
        cat("Code ran without printed output.\n")
        return(invisible(result))
    }

    cat(paste(result$output, collapse = "\n"), "\n")
    invisible(result)
}

.handle_console_input <- function(session, input, ai_feedback = FALSE, model = NULL, env = parent.frame()) {
    command <- trimws(input %||% "")

    if (!nzchar(command)) {
        return(list(type = "empty", value = NULL))
    }

    if (identical(command, "/help")) {
        return(list(type = "help", value = .console_help_text(ai_feedback = ai_feedback)))
    }

    if (identical(command, "/task")) {
        return(list(type = "task", value = session$get_task()))
    }

    if (identical(command, "/hint")) {
        return(list(type = "hint", value = next_hint(session)))
    }

    if (identical(command, "/status")) {
        return(list(type = "status", value = session_summary(session)))
    }

    if (startsWith(command, "/submit ")) {
        answer <- trimws(sub("^/submit\\s+", "", command))

        return(list(
            type = "submission",
            value = if (isTRUE(ai_feedback)) {
                coach_respond(session, answer, env = session$workspace, model = model)
            } else {
                submit_task(session, answer, env = session$workspace)
            }
        ))
    }

    if (identical(command, "/submit")) {
        return(list(type = "message", value = "Use `/submit <code>` to submit an answer."))
    }

    if (startsWith(command, "/ask ")) {
        message <- trimws(sub("^/ask\\s+", "", command))

        if (!isTRUE(ai_feedback)) {
            return(list(type = "message", value = "AI feedback is disabled. Restart with `ai_feedback = TRUE` to talk with the coach."))
        }

        reply <- .coach_chat(session = session, message = message, model = model)
        session$record_event("coach_chat", list(message = message))
        return(list(type = "chat", value = reply))
    }

    if (identical(command, "/ask")) {
        return(list(type = "message", value = "Use `/ask <message>` to talk with the coach."))
    }

    if (identical(command, "/ai")) {
        return(list(
            type = "ai",
            value = if (isTRUE(ai_feedback)) "AI explanation feedback is enabled." else "AI explanation feedback is disabled."
        ))
    }

    if (command %in% c("/quit", "/exit")) {
        session$record_event("lesson_quit", list(student_id = session$student_id))
        return(list(type = "quit", value = session_summary(session)))
    }

    parsed <- tryCatch(parse(text = command), error = function(err) NULL)

    if (is.null(parsed)) {
        if (isTRUE(ai_feedback)) {
            reply <- .coach_chat(session = session, message = command, model = model)
            session$record_event("coach_chat", list(message = command))
            return(list(type = "chat", value = reply))
        }

        return(list(type = "message", value = "Input is not valid R code. Use `/submit <code>` for answers or restart with `ai_feedback = TRUE` to chat with the coach."))
    }

    eval_result <- .run_console_code(session = session, code = command)

    if (isTRUE(eval_result$ok)) {
        return(list(type = "explore", value = eval_result))
    }

    eval_result$next_steps <- .suggest_next_steps(
        error_message = eval_result$error %||% NULL,
        task = session$get_task(),
        submission = FALSE,
        ai_feedback = isTRUE(ai_feedback)
    )

    if (!isTRUE(ai_feedback)) {
        return(list(type = "error", value = eval_result))
    }

    ai_reply <- .coach_chat(
        session = session,
        message = "Explain this error and suggest the next step.",
        model = model,
        code = command,
        error = eval_result$error
    )

    list(
        type = "error",
        value = eval_result,
        ai_feedback = ai_reply
    )
}

learn_lesson <- function(x, student_id = NULL, ai_feedback = FALSE, model = NULL) {
    session <- run_lesson(x, student_id = student_id, mode = "console")

    cat("edify interactive lesson\n")
    cat(.console_help_text(ai_feedback = ai_feedback), "\n")

    repeat {
        if (is.null(session$current_task_id)) {
            cat("\nLesson complete.\n")
            print(session_summary(session))
            return(invisible(session))
        }

        task <- session$get_task()
        .print_console_task(task)

        repeat {
            input <- .read_console_line("edify> ")
            handled <- .handle_console_input(
                session = session,
                input = input,
                ai_feedback = ai_feedback,
                model = model,
                env = session$workspace
            )

            if (identical(handled$type, "empty")) {
                next
            }

            if (identical(handled$type, "help")) {
                cat(handled$value, "\n")
                next
            }

            if (identical(handled$type, "task")) {
                .print_console_task(handled$value)
                next
            }

            if (identical(handled$type, "hint")) {
                if (is.null(handled$value)) {
                    cat("No more hints available.\n")
                } else {
                    print(handled$value)
                }
                next
            }

            if (identical(handled$type, "status")) {
                print(handled$value)
                next
            }

            if (identical(handled$type, "ai")) {
                cat(handled$value, "\n")
                next
            }

            if (identical(handled$type, "message")) {
                cat(handled$value, "\n")
                next
            }

            if (identical(handled$type, "chat")) {
                cat("\nCoach\n")
                cat(handled$value, "\n")
                next
            }

            if (identical(handled$type, "explore")) {
                .print_console_eval(handled$value)
                next
            }

            if (identical(handled$type, "error")) {
                cat("R error: ", handled$value$error, "\n", sep = "")

                if (length(handled$value$next_steps)) {
                    cat("\nNext steps\n")
                    cat(paste0("- ", handled$value$next_steps), sep = "\n")
                    cat("\n")
                }

                if (!is.null(handled$ai_feedback)) {
                    cat("\nCoach\n")
                    cat(handled$ai_feedback, "\n")
                }
                next
            }

            if (identical(handled$type, "quit")) {
                cat("\nLesson ended.\n")
                print(handled$value)
                return(invisible(session))
            }

            if (identical(handled$type, "submission")) {
                print(handled$value)

                if (is.null(session$current_task_id)) {
                    cat("\nLesson complete.\n")
                    print(session_summary(session))
                    return(invisible(session))
                }

                if (isTRUE(handled$value$passed) && !identical(handled$value$task_id, session$current_task_id)) {
                    break
                }

                if (identical(handled$value$status, "failed")) {
                    cat("Retries exhausted for this task. You can review hints, explore the workspace, ask the coach, or quit.\n")
                }

                next
            }
        }
    }
}

run_lesson <- function(x, student_id = NULL, mode = c("console", "shiny")) {
    lesson_obj <- if (inherits(x, "edify_lesson")) x else read_lesson(x)
    report <- validate_lesson(lesson_obj)

    if (!report$valid) {
        stop(paste(report$errors, collapse = "\n"), call. = FALSE)
    }

    mode <- match.arg(mode)
    runtime <- .as_named_list(lesson_obj$meta$runtime)
    coach <- .as_named_list(runtime$coach)

    session <- EdifySession$new(
        lesson = lesson_obj,
        student_id = student_id,
        mode = mode,
        coach = do.call(coach_config, coach)
    )

    session$record_event("lesson_started", list(lesson_id = lesson_obj$meta$lesson_id %||% NULL))
    if (length(lesson_obj$tasks)) {
        session$activate_task(lesson_obj$tasks[[1]]$id)
    }

    session
}

run_task <- function(session, task_id = NULL) {
    if (!inherits(session, "EdifySession")) {
        stop("`session` must be created by run_lesson()", call. = FALSE)
    }

    session$activate_task(task_id)
}

session_summary <- function(session) {
    if (!inherits(session, "EdifySession")) {
        stop("`session` must be created by run_lesson()", call. = FALSE)
    }

    task_ids <- session$get_task_ids()
    completed_n <- sum(session$task_states %in% c("passed", "failed"))
    passed_n <- sum(session$task_states == "passed")
    failed_n <- sum(session$task_states == "failed")
    active_n <- sum(session$task_states == "active")
    answered_n <- sum(session$task_states == "answered")
    pending_n <- sum(session$task_states == "pending")

    structure(
        list(
            lesson_id = session$lesson$meta$lesson_id %||% NULL,
            student_id = session$student_id,
            current_task_id = session$current_task_id,
            task_count = length(task_ids),
            completed_n = completed_n,
            passed_n = passed_n,
            failed_n = failed_n,
            active_n = active_n,
            answered_n = answered_n,
            pending_n = pending_n,
            completed = passed_n == length(task_ids) && length(task_ids) > 0,
            task_states = unclass(session$task_states),
            attempts = unclass(session$attempt_n),
            hint_levels = unclass(session$hint_levels),
            transcript_n = length(session$transcript)
        ),
        class = "edify_session_summary"
    )
}

next_hint <- function(session, task_id = NULL) {
    if (!inherits(session, "EdifySession")) {
        stop("`session` must be created by run_lesson()", call. = FALSE)
    }

    task <- session$get_task(task_id)
    hint_spec <- if (is.null(task$hint)) list() else .as_named_list(task$hint$parsed)
    hint_keys <- grep("^level[0-9]+$", names(hint_spec), value = TRUE)

    if (!length(hint_keys)) {
        return(NULL)
    }

    hint_order <- order(as.integer(sub("^level", "", hint_keys)))
    hint_keys <- hint_keys[hint_order]
    max_hint_level <- min(length(hint_keys), session$coach$max_hint_level %||% length(hint_keys))
    current_level <- session$hint_levels[[task$id]]

    if (current_level >= max_hint_level) {
        session$record_event("task_hint_exhausted", list(task_id = task$id, hint_level = current_level))
        return(NULL)
    }

    next_level <- session$reveal_hint(task$id)
    key <- hint_keys[[next_level]]

    structure(
        list(
            task_id = task$id,
            level = next_level,
            text = hint_spec[[key]],
            remaining = max_hint_level - next_level
        ),
        class = "edify_hint"
    )
}

submit_task <- function(session, answer, task_id = NULL, env = parent.frame(), ai_feedback = FALSE, model = NULL) {
    if (!inherits(session, "EdifySession")) {
        stop("`session` must be created by run_lesson()", call. = FALSE)
    }

    task <- session$get_task(task_id)
    session$activate_task(task$id)
    attempt_n <- session$increment_attempt(task$id)
    result <- check_task(task, answer, env = env)
    retries <- .as_named_list(session$lesson$meta$assessment)$retries %||% 1L
    retries <- as.integer(retries)
    attempts_remaining <- max(retries - attempt_n, 0L)

    if (isTRUE(result$passed)) {
        session$set_task_status(task$id, "passed")
        next_task_id <- session$get_next_task_id(task$id)

        if (is.null(next_task_id)) {
            session$complete_lesson()
        } else {
            session$activate_task(next_task_id)
        }
    } else if (attempts_remaining == 0L) {
        session$set_task_status(task$id, "failed")
    } else {
        session$set_task_status(task$id, "answered")
    }

    guidance <- .task_guidance(
        task = task,
        status = session$task_states[[task$id]],
        attempts_remaining = attempts_remaining
    )
    next_steps <- .suggest_next_steps(
        error_message = result$error %||% NULL,
        task = task,
        submission = TRUE,
        ai_feedback = isTRUE(ai_feedback)
    )

    session$record_event(
        "task_submission",
        list(
            task_id = task$id,
            passed = result$passed,
            attempt_n = attempt_n,
            attempts_remaining = attempts_remaining
        )
    )

    submission <- structure(
        c(
            result,
            list(
                task_id = task$id,
                attempt_n = attempt_n,
                attempts_remaining = attempts_remaining,
                status = session$task_states[[task$id]],
                hint_level = session$hint_levels[[task$id]],
                next_task_id = session$current_task_id,
                lesson_completed = is.null(session$current_task_id),
                rubric = guidance$rubric,
                remediation = guidance$remediation,
                next_steps = next_steps
            )
        ),
        class = c("edify_submission_result", class(result))
    )

    if (!isTRUE(ai_feedback)) {
        return(.attach_ai_feedback(submission, ai_feedback = NULL))
    }

    feedback <- explain_feedback(
        session = session,
        task = task,
        answer = answer,
        submission = submission,
        model = model
    )

    .attach_ai_feedback(submission, ai_feedback = feedback)
}

check_task <- function(task, answer, env = parent.frame()) {
    if (!inherits(task, "edify_task")) {
        stop("`task` must be an edify task object", call. = FALSE)
    }

    if (is.null(task$check)) {
        stop("Task does not contain an edify-check block", call. = FALSE)
    }

    spec <- .as_named_list(task$check$parsed)
    check_type <- spec$type %||% "expression"
    compare <- .as_named_list(spec$compare)
    compare_mode <- compare$mode %||% if (check_type %in% c("expression", "object")) "all_equal" else "identical"

    if (check_type %in% c("expression", "object")) {
        expected <- .evaluate_input(spec$solution, env)
        actual <- .safe_check_actual(answer, env, type = "value")

        if (inherits(actual, "edify_student_error")) {
            passed <- FALSE
            error_message <- actual$message
            actual <- NULL
        } else {
            passed <- .compare_values(actual, expected, compare_mode)
            error_message <- NULL
        }
    } else if (identical(check_type, "output")) {
        expected <- .normalize_output(spec$expected %||% "", trim = TRUE)
        actual <- .safe_check_actual(answer, env, type = "output")
        compare_mode <- "output_equal"

        if (inherits(actual, "edify_student_error")) {
            passed <- FALSE
            error_message <- actual$message
            actual <- NULL
        } else {
            actual <- .normalize_output(actual, trim = TRUE)
            passed <- identical(actual, expected)
            error_message <- NULL
        }
    } else {
        stop("Unsupported check type: ", check_type, call. = FALSE)
    }

    structure(
        list(
            passed = passed,
            message = if (passed) {
                "check passed"
            } else if (!is.null(error_message)) {
                paste0("execution error: ", error_message)
            } else {
                paste0("check failed using ", compare_mode)
            },
            type = check_type,
            mode = compare_mode,
            actual = actual,
            expected = expected,
            error = error_message %||% NULL
        ),
        class = "edify_check_result"
    )
}
