\name{lesson}
\alias{lesson}
\alias{read_lesson}
\alias{lesson_report}
\alias{lesson_templates}
\alias{lesson_schema}
\alias{validate_lesson}
\alias{preview_lesson}
\alias{lint_lesson}
\alias{new_lesson}
\title{Lesson authoring and validation helpers}
\usage{
lesson(path)

read_lesson(path)

lesson_report(x)

lesson_templates()

lesson_schema()

validate_lesson(x)

preview_lesson(x, include_recommendations = TRUE)

lint_lesson(path)

new_lesson(path, template = "minimal", overwrite = FALSE)
}
\arguments{
  \item{path}{Path to a lesson Markdown file.}

  \item{x}{A lesson path or parsed lesson object.}

  \item{include_recommendations}{Whether preview output should include
  authoring recommendations.}

  \item{template}{Template name. The current phase supports \code{"minimal"}.}

  \item{overwrite}{Whether an existing file should be overwritten.}
}
\value{
  Parsed lesson objects, validation reports, preview summaries, schema lists,
  lesson reports, available template metadata, or an invisible normalized path
  for \code{new_lesson()}.
}
\description{
  These functions provide the lesson-first authoring surface of \code{edify}.
  They list built-in templates, create lesson templates, read lesson files,
  validate required fields, validate task-level check and hint blocks, preview
  task structure, generate teacher-facing lesson reports, and expose the
  current lesson schema.
}
