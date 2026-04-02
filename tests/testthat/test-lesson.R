test_that("new_lesson writes a valid minimal lesson", {
    path <- tempfile(fileext = ".md")
    new_lesson(path)

    report <- lint_lesson(path)

    expect_true(report$valid)
    expect_equal(length(report$lesson$tasks), 1L)
    expect_equal(report$lesson$meta$lesson_id, "dplyr-filter-001")
})

test_that("lesson_templates lists built-in authoring starting points", {
    templates <- lesson_templates()

    expect_true(is.data.frame(templates))
    expect_true(all(c("minimal", "two_tasks", "output_check") %in% templates$template))
})

test_that("preview_lesson summarizes task availability", {
    path <- tempfile(fileext = ".md")
    new_lesson(path)

    preview <- preview_lesson(path)

    expect_true(preview$valid)
    expect_equal(preview$task_count, 1L)
    expect_true(preview$tasks[[1]]$has_check)
    expect_true(preview$tasks[[1]]$has_hint)
    expect_equal(preview$tasks[[1]]$check_type, "expression")
    expect_equal(preview$tasks[[1]]$hint_levels, c("level1", "level2"))
    expect_true(length(preview$recommendations) >= 1L)
})

test_that("new_lesson supports multi-task and output templates", {
    two_task_path <- tempfile(fileext = ".md")
    new_lesson(two_task_path, template = "two_tasks")
    two_task_preview <- preview_lesson(two_task_path)

    output_path <- tempfile(fileext = ".md")
    new_lesson(output_path, template = "output_check")
    output_preview <- preview_lesson(output_path)

    expect_equal(two_task_preview$task_count, 2L)
    expect_true(all(vapply(two_task_preview$tasks, function(task) task$check_type, character(1)) == "expression"))
    expect_equal(output_preview$tasks[[1]]$check_type, "output")
    expect_equal(output_preview$check_types, "output")
})

test_that("validate_lesson detects duplicate task ids and unsupported checks", {
    path <- tempfile(fileext = ".md")
    writeLines(
        c(
            "---",
            "title: Duplicate tasks",
            "lesson_id: duplicate-001",
            "audience: test",
            "difficulty: beginner",
            "goals:",
            "  - test validation",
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
            "## task: repeated",
            "",
            "First prompt.",
            "",
            "```edify-check",
            "type: unknown",
            "solution: 1",
            "```",
            "",
            "## task: repeated",
            "",
            "Second prompt.",
            "",
            "```edify-check",
            "type: expression",
            "solution: 1",
            "```"
        ),
        con = path
    )

    report <- validate_lesson(path)

    expect_false(report$valid)
    expect_true(any(grepl("Duplicated task ids", report$errors)))
    expect_true(any(grepl("Unsupported check type: unknown", report$errors)))
})

test_that("print methods provide teacher-facing summaries", {
    path <- tempfile(fileext = ".md")
    new_lesson(path)

    preview_text <- utils::capture.output(print(preview_lesson(path)))
    validation_text <- utils::capture.output(print(lint_lesson(path)))

    expect_true(any(grepl("edify lesson preview", preview_text)))
    expect_true(any(grepl("edify validation", validation_text)))
})

test_that("lesson_report summarizes coverage and risks for teachers", {
    path <- tempfile(fileext = ".md")
    new_lesson(path)

    report <- lesson_report(path)
    printed <- utils::capture.output(print(report))

    expect_true(report$valid)
    expect_equal(report$coverage$task_n, 1L)
    expect_equal(report$coverage$hint_covered_n, 1L)
    expect_true(any(grepl("No rubric blocks are defined", report$risks)))
    expect_true(any(grepl("No remediation blocks are defined", report$risks)))
    expect_true(any(grepl("edify lesson report", printed)))
})

test_that("lesson_report captures multi-task coverage", {
    path <- tempfile(fileext = ".md")
    new_lesson(path, template = "two_tasks")

    report <- lesson_report(path)

    expect_equal(report$coverage$task_n, 2L)
    expect_equal(report$coverage$hint_covered_n, 2L)
    expect_equal(report$coverage$rubric_covered_n, 0L)
    expect_equal(report$coverage$remediation_covered_n, 0L)
    expect_true("expression" %in% report$coverage$check_types)
})

test_that("lesson_report captures rubric and remediation coverage", {
    path <- tempfile(fileext = ".md")
    writeLines(
        c(
            "---",
            "title: Guided task",
            "lesson_id: guided-001",
            "audience: test",
            "difficulty: beginner",
            "goals:",
            "  - test guidance",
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
            "```edify-hint",
            "level1: Think about the simplest numeric value",
            "```",
            "",
            "```edify-rubric",
            "pass: Correct and complete",
            "fail: Not yet correct",
            "```",
            "",
            "```edify-remediation",
            "retry: Re-read the prompt and try again",
            "exhausted: Review the worked example before retrying later",
            "```"
        ),
        con = path
    )

    report <- lesson_report(path)

    expect_equal(report$coverage$rubric_covered_n, 1L)
    expect_equal(report$coverage$remediation_covered_n, 1L)
    expect_equal(report$tasks[[1]]$rubric_fields, c("pass", "fail"))
    expect_equal(report$tasks[[1]]$remediation_fields, c("retry", "exhausted"))
})
