print.edify_validation <- function(x, ...) {
    cat("edify validation\n")
    cat("  valid:", if (isTRUE(x$valid)) "yes" else "no", "\n")
    cat("  errors:", length(x$errors), "\n")
    cat("  warnings:", length(x$warnings), "\n")

    if (length(x$errors)) {
        cat("\nErrors\n")
        cat(paste0("- ", x$errors), sep = "\n")
        cat("\n")
    }

    if (length(x$warnings)) {
        cat("\nWarnings\n")
        cat(paste0("- ", x$warnings), sep = "\n")
        cat("\n")
    }

    invisible(x)
}

print.edify_preview <- function(x, ...) {
    cat("edify lesson preview\n")
    cat("  title:", x$title %||% "<unknown>", "\n")
    cat("  lesson_id:", x$lesson_id %||% "<unknown>", "\n")
    cat("  valid:", if (isTRUE(x$valid)) "yes" else "no", "\n")
    cat("  tasks:", x$task_count, "\n")

    if (length(x$check_types)) {
        cat("  check_types:", paste(x$check_types, collapse = ", "), "\n")
    }

    if (length(x$recommendations)) {
        cat("\nRecommendations\n")
        cat(paste0("- ", x$recommendations), sep = "\n")
        cat("\n")
    }

    invisible(x)
}

print.edify_session_summary <- function(x, ...) {
    cat("edify session summary\n")
    cat("  lesson_id:", x$lesson_id %||% "<unknown>", "\n")
    cat("  student_id:", x$student_id %||% "<anonymous>", "\n")
    cat("  completed:", if (isTRUE(x$completed)) "yes" else "no", "\n")
    cat("  current_task_id:", x$current_task_id %||% "<none>", "\n")
    cat("  tasks:", x$task_count, "\n")
    cat("  passed:", x$passed_n, "\n")
    cat("  failed:", x$failed_n, "\n")
    cat("  active:", x$active_n, "\n")
    cat("  answered:", x$answered_n, "\n")
    cat("  pending:", x$pending_n, "\n")
    cat("  transcript events:", x$transcript_n, "\n")
    invisible(x)
}

print.edify_lesson_report <- function(x, ...) {
    cat("edify lesson report\n")
    cat("  title:", x$title %||% "<unknown>", "\n")
    cat("  lesson_id:", x$lesson_id %||% "<unknown>", "\n")
    cat("  valid:", if (isTRUE(x$valid)) "yes" else "no", "\n")
    cat("  tasks:", x$coverage$task_n, "\n")
    cat("  check_types:", paste(x$coverage$check_types, collapse = ", "), "\n")
    cat("  hint coverage:", x$coverage$hint_covered_n, "/", x$coverage$task_n, "\n")
    cat("  rubric coverage:", x$coverage$rubric_covered_n, "/", x$coverage$task_n, "\n")
    cat("  remediation coverage:", x$coverage$remediation_covered_n, "/", x$coverage$task_n, "\n")
    cat("  errors:", x$coverage$error_n, "\n")
    cat("  warnings:", x$coverage$warning_n, "\n")

    if (length(x$risks)) {
        cat("\nRisks\n")
        cat(paste0("- ", x$risks), sep = "\n")
        cat("\n")
    }

    if (length(x$recommendations)) {
        cat("\nRecommendations\n")
        cat(paste0("- ", x$recommendations), sep = "\n")
        cat("\n")
    }

    invisible(x)
}

print.edify_hint <- function(x, ...) {
    cat("edify hint\n")
    cat("  task_id:", x$task_id %||% "<unknown>", "\n")
    cat("  level:", x$level %||% 0L, "\n")
    cat("  remaining:", x$remaining %||% 0L, "\n")
    cat("\n")
    cat(x$text %||% "", "\n")
    invisible(x)
}

print.edify_submission_result <- function(x, ...) {
    cat("edify submission\n")
    cat("  task_id:", x$task_id %||% "<unknown>", "\n")
    cat("  passed:", if (isTRUE(x$passed)) "yes" else "no", "\n")
    cat("  status:", x$status %||% "<unknown>", "\n")
    cat("  attempts used:", x$attempt_n %||% 0L, "\n")
    cat("  attempts remaining:", x$attempts_remaining %||% 0L, "\n")
    cat("  hint level:", x$hint_level %||% 0L, "\n")
    cat("  message:", x$message %||% "", "\n")

    if (!is.null(x$rubric)) {
        cat("  rubric:", x$rubric, "\n")
    }

    if (!is.null(x$remediation)) {
        cat("  remediation:", x$remediation, "\n")
    }

    if (!is.null(x$error)) {
        cat("  error:", x$error, "\n")
    }

    if (length(x$next_steps)) {
        cat("\nNext steps\n")
        cat(paste0("- ", x$next_steps), sep = "\n")
        cat("\n")
    }

    if (!is.null(x$ai_feedback)) {
        cat("\nAI feedback\n")
        cat(x$ai_feedback, "\n")
    }

    invisible(x)
}
