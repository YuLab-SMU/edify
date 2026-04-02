test_that("check_task evaluates expression checks", {
    path <- tempfile(fileext = ".md")
    new_lesson(path)

    lesson_obj <- read_lesson(path)
    task <- lesson_obj$tasks[[1]]
    result <- check_task(task, "subset(mtcars, mpg > 25)")

    expect_true(result$passed)
    expect_equal(result$mode, "data.frame_equal")
})

test_that("check_task evaluates object checks", {
    task <- structure(
        list(
            id = "object-task",
            label = "object-task",
            prompt = "Return a named list.",
            check = list(
                parsed = list(
                    type = "object",
                    solution = "list(a = 1, b = 2)",
                    compare = list(mode = "all_equal")
                )
            )
        ),
        class = "edify_task"
    )

    result <- check_task(task, "list(a = 1, b = 2)")

    expect_true(result$passed)
    expect_equal(result$type, "object")
    expect_equal(result$mode, "all_equal")
})

test_that("check_task evaluates output checks", {
    task <- structure(
        list(
            id = "output-task",
            label = "output-task",
            prompt = "Print a greeting.",
            check = list(
                parsed = list(
                    type = "output",
                    expected = "[1] \"hello\""
                )
            )
        ),
        class = "edify_task"
    )

    result <- check_task(task, 'print("hello")')

    expect_true(result$passed)
    expect_equal(result$type, "output")
    expect_equal(result$mode, "output_equal")
})

test_that("check_task captures learner execution errors without stopping", {
    path <- tempfile(fileext = ".md")
    new_lesson(path, template = "two_tasks")

    lesson_obj <- read_lesson(path)
    task <- lesson_obj$tasks[[2]]
    result <- check_task(task, "filter(mtcars, mpg > 25) |> filter(cly == 4)")

    expect_false(result$passed)
    expect_true(grepl("execution error:", result$message, fixed = TRUE))
    expect_true(nzchar(result$error))
    expect_true(length(.suggest_next_steps(result$error, task = task, submission = TRUE)) >= 2L)
})

test_that("run_lesson creates a session and activates the first task", {
    path <- tempfile(fileext = ".md")
    new_lesson(path)

    session <- run_lesson(path, student_id = "student-1")
    task <- run_task(session)

    expect_equal(session$student_id, "student-1")
    expect_identical(session$current_task_id, task$id)
    expect_identical(session$task_states[[task$id]], "active")
})

test_that("next_hint reveals progressive hint levels", {
    path <- tempfile(fileext = ".md")
    new_lesson(path)

    session <- run_lesson(path)
    hint1 <- next_hint(session)
    hint2 <- next_hint(session)
    hint3 <- next_hint(session)

    expect_equal(hint1$level, 1L)
    expect_equal(hint2$level, 2L)
    expect_equal(session$hint_levels[[session$current_task_id]], 2L)
    expect_null(hint3)
})

test_that("submit_task tracks retries and final task state", {
    path <- tempfile(fileext = ".md")
    new_lesson(path)

    session <- run_lesson(path)
    failed_once <- submit_task(session, "subset(mtcars, mpg > 30)")
    failed_twice <- submit_task(session, "subset(mtcars, mpg > 30)")
    failed_thrice <- submit_task(session, "subset(mtcars, mpg > 30)")

    expect_false(failed_once$passed)
    expect_equal(failed_once$attempt_n, 1L)
    expect_equal(failed_once$attempts_remaining, 2L)
    expect_identical(failed_once$status, "answered")

    expect_equal(failed_twice$attempt_n, 2L)
    expect_equal(failed_twice$attempts_remaining, 1L)
    expect_identical(failed_twice$status, "answered")

    expect_equal(failed_thrice$attempt_n, 3L)
    expect_equal(failed_thrice$attempts_remaining, 0L)
    expect_identical(failed_thrice$status, "failed")
    expect_identical(session$task_states[[session$current_task_id]], "failed")
})

test_that("submit_task marks passing submissions", {
    path <- tempfile(fileext = ".md")
    new_lesson(path)

    session <- run_lesson(path)
    result <- submit_task(session, "subset(mtcars, mpg > 25)")

    expect_true(result$passed)
    expect_identical(result$status, "passed")
    expect_equal(result$attempt_n, 1L)
    expect_true(result$lesson_completed)
    expect_null(session$current_task_id)
})

test_that("submit_task auto-advances to the next task", {
    path <- tempfile(fileext = ".md")
    new_lesson(path, template = "two_tasks")

    session <- run_lesson(path)
    result <- submit_task(session, "subset(mtcars, mpg > 25)")

    expect_true(result$passed)
    expect_false(result$lesson_completed)
    expect_identical(result$next_task_id, "combined-condition")
    expect_identical(session$current_task_id, "combined-condition")
    expect_identical(session$task_states[["single-condition"]], "passed")
    expect_identical(session$task_states[["combined-condition"]], "active")
})

test_that("session_summary reports overall lesson progress", {
    path <- tempfile(fileext = ".md")
    new_lesson(path, template = "two_tasks")

    session <- run_lesson(path, student_id = "student-2")
    submit_task(session, "subset(mtcars, mpg > 25)")
    summary1 <- session_summary(session)

    expect_false(summary1$completed)
    expect_identical(summary1$current_task_id, "combined-condition")
    expect_equal(summary1$passed_n, 1L)
    expect_equal(summary1$active_n, 1L)

    submit_task(session, "subset(mtcars, mpg > 25 & cyl == 4)")
    summary2 <- session_summary(session)

    expect_true(summary2$completed)
    expect_null(summary2$current_task_id)
    expect_equal(summary2$passed_n, 2L)
    expect_equal(summary2$pending_n, 0L)
    expect_equal(summary2$transcript_n > 0, TRUE)
})

test_that("session_summary print method gives a readable summary", {
    path <- tempfile(fileext = ".md")
    new_lesson(path)

    session <- run_lesson(path)
    summary <- session_summary(session)
    printed <- utils::capture.output(print(summary))

    expect_true(any(grepl("edify session summary", printed)))
})

test_that("submit_task returns rubric and remediation guidance when defined", {
    path <- tempfile(fileext = ".md")
    writeLines(
        c(
            "---",
            "title: Guided runtime",
            "lesson_id: guided-runtime-001",
            "audience: test",
            "difficulty: beginner",
            "goals:",
            "  - test runtime guidance",
            "runtime:",
            "  mode: console",
            "  coach:",
            "    style: socratic",
            "    direct_answer: false",
            "    max_hint_level: 2",
            "assessment:",
            "  pass_rule: all_required_tasks",
            "  retries: 2",
            "---",
            "",
            "## task: guided",
            "",
            "Return 1.",
            "",
            "```edify-check",
            "type: expression",
            "solution: 1",
            "```",
            "",
            "```edify-rubric",
            "pass: Correct and complete",
            "partial: Close, but revise the expression",
            "fail: The answer is still incorrect",
            "```",
            "",
            "```edify-remediation",
            "retry: Check the expected value and try again",
            "exhausted: Stop and review the lesson note before retrying later",
            "pass: You can move to the next task",
            "```"
        ),
        con = path
    )

    session <- run_lesson(path)
    failed <- submit_task(session, "2")

    expect_equal(failed$rubric, "Close, but revise the expression")
    expect_equal(failed$remediation, "Check the expected value and try again")

    session <- run_lesson(path)
    passed <- submit_task(session, "1")

    expect_equal(passed$rubric, "Correct and complete")
    expect_equal(passed$remediation, "You can move to the next task")
})

test_that("submit_task keeps AI feedback disabled by default", {
    path <- tempfile(fileext = ".md")
    new_lesson(path)

    session <- run_lesson(path)
    result <- submit_task(session, "subset(mtcars, mpg > 25)")

    expect_true(is.null(result$ai_feedback))
})

test_that("explain_feedback uses coach model resolution and prompt generation", {
    path <- tempfile(fileext = ".md")
    new_lesson(path)

    captured <- new.env(parent = emptyenv())

    local_mocked_bindings(
        .resolve_coach_model = function(model = NULL, coach = NULL) {
            captured$model_request <- if (is.null(model)) coach$model else model
            "mock:model"
        },
        .generate_coach_text = function(model, prompt, system) {
            captured$model <- model
            captured$prompt <- prompt
            captured$system <- system
            "Mock AI explanation"
        },
        .package = "edify"
    )

    session <- run_lesson(path)
    submission <- submit_task(session, "subset(mtcars, mpg > 30)")
    feedback <- explain_feedback(
        session = session,
        task = read_lesson(path)$tasks[[1]],
        answer = "subset(mtcars, mpg > 30)",
        submission = submission
    )

    expect_equal(feedback, "Mock AI explanation")
    expect_equal(captured$model, "mock:model")
    expect_true(grepl("Task prompt", captured$prompt, fixed = TRUE))
    expect_true(grepl("Coaching style", captured$system, fixed = TRUE))
})

test_that("coach_respond attaches AI feedback to submissions", {
    path <- tempfile(fileext = ".md")
    new_lesson(path)

    local_mocked_bindings(
        .resolve_coach_model = function(model = NULL, coach = NULL) "mock:model",
        .generate_coach_text = function(model, prompt, system) "AI says revise the condition.",
        .package = "edify"
    )

    session <- run_lesson(path)
    result <- coach_respond(session, "subset(mtcars, mpg > 30)")

    expect_false(result$passed)
    expect_equal(result$ai_feedback, "AI says revise the condition.")
})

test_that("print methods cover hint and submission summaries", {
    path <- tempfile(fileext = ".md")
    new_lesson(path)

    session <- run_lesson(path)
    hint_text <- utils::capture.output(print(next_hint(session)))
    submission_text <- utils::capture.output(print(submit_task(session, "subset(mtcars, mpg > 30)")))

    expect_true(any(grepl("edify hint", hint_text)))
    expect_true(any(grepl("edify submission", submission_text)))
})

test_that("console input handler supports runtime commands", {
    path <- tempfile(fileext = ".md")
    new_lesson(path)

    session <- run_lesson(path)
    handled_hint <- .handle_console_input(session, "/hint")
    handled_status <- .handle_console_input(session, "/status")
    handled_explore <- .handle_console_input(session, "head(mtcars)")
    handled_submission <- .handle_console_input(session, "/submit subset(mtcars, mpg > 25)")

    expect_identical(handled_hint$type, "hint")
    expect_identical(handled_status$type, "status")
    expect_identical(handled_explore$type, "explore")
    expect_true(length(handled_explore$value$output) > 0L)
    expect_identical(handled_submission$type, "submission")
    expect_true(handled_submission$value$passed)
})

test_that("learn_lesson runs an interactive console flow", {
    path <- tempfile(fileext = ".md")
    new_lesson(path, template = "two_tasks")

    inputs <- c("/hint", "head(mtcars)", "/submit subset(mtcars, mpg > 25)", "/submit subset(mtcars, mpg > 25 & cyl == 4)")
    i <- 0L

    local_mocked_bindings(
        .read_console_line = function(prompt = "") {
            i <<- i + 1L
            inputs[[i]]
        },
        .package = "edify"
    )

    session <- learn_lesson(path, student_id = "interactive-user")
    summary <- session_summary(session)

    expect_true(summary$completed)
    expect_equal(summary$passed_n, 2L)
    expect_equal(summary$student_id, "interactive-user")
})

test_that("console errors do not terminate interaction and can trigger coach help", {
    path <- tempfile(fileext = ".md")
    new_lesson(path)

    local_mocked_bindings(
        .coach_chat = function(session, message, task = NULL, model = NULL, code = NULL, error = NULL) {
            paste("AI coach:", error)
        },
        .package = "edify"
    )

    session <- run_lesson(path)
    handled <- .handle_console_input(session, "filter(mtcars, mpg > 25)", ai_feedback = TRUE)

    expect_identical(handled$type, "error")
    expect_true(grepl("找不到对象|could not find function|object", handled$value$error))
    expect_true(grepl("AI coach:", handled$ai_feedback, fixed = TRUE))
})

test_that("console can chat with coach without submitting an answer", {
    path <- tempfile(fileext = ".md")
    new_lesson(path)

    local_mocked_bindings(
        .coach_chat = function(session, message, task = NULL, model = NULL, code = NULL, error = NULL) {
            paste("Coach reply:", message)
        },
        .package = "edify"
    )

    session <- run_lesson(path)
    handled <- .handle_console_input(session, "/ask 我应该先看哪些列？", ai_feedback = TRUE)

    expect_identical(handled$type, "chat")
    expect_equal(handled$value, "Coach reply: 我应该先看哪些列？")
    expect_identical(session$task_states[[session$current_task_id]], "active")
})

test_that("submit errors stay in the lesson loop and can trigger AI guidance", {
    path <- tempfile(fileext = ".md")
    new_lesson(path, template = "two_tasks")

    local_mocked_bindings(
        .resolve_coach_model = function(model = NULL, coach = NULL) "mock:model",
        .generate_coach_text = function(model, prompt, system) "AI coach: check the column name `cyl`.",
        .package = "edify"
    )

    session <- run_lesson(path)
    handled <- .handle_console_input(
        session,
        "/submit filter(mtcars, mpg > 25) |> filter(cly == 4)",
        ai_feedback = TRUE
    )

    expect_identical(handled$type, "submission")
    expect_false(handled$value$passed)
    expect_true(grepl("execution error:", handled$value$message, fixed = TRUE))
    expect_true(nzchar(handled$value$error))
    expect_true(length(handled$value$next_steps) >= 2L)
    expect_true(grepl("AI coach:", handled$value$ai_feedback, fixed = TRUE))
})
