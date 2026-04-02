\name{run_lesson}
\alias{run_lesson}
\alias{learn_lesson}
\alias{run_task}
\alias{next_hint}
\alias{explain_feedback}
\alias{coach_respond}
\alias{session_summary}
\alias{submit_task}
\alias{check_task}
\alias{coach_config}
\title{Runtime helpers for lessons and tasks}
\usage{
run_lesson(x, student_id = NULL, mode = c("console", "shiny"))

learn_lesson(x, student_id = NULL, ai_feedback = FALSE, model = NULL)

run_task(session, task_id = NULL)

next_hint(session, task_id = NULL)

explain_feedback(session, task, answer, submission, model = NULL)

coach_respond(session, answer, task_id = NULL, env = parent.frame(),
  model = NULL)

session_summary(session)

submit_task(session, answer, task_id = NULL, env = parent.frame(),
  ai_feedback = FALSE, model = NULL)

check_task(task, answer, env = parent.frame())

coach_config(style = "socratic", direct_answer = FALSE,
  max_hint_level = 2L, model = NULL)
}
\arguments{
  \item{x}{A lesson path or parsed lesson object.}

  \item{student_id}{Optional student identifier recorded in the session.}

  \item{mode}{Runtime mode. The current phase focuses on \code{"console"}.}

  \item{session}{A session object returned by \code{run_lesson()}.}

  \item{task_id}{Task identifier to activate.}

  \item{task}{A parsed task object from a lesson.}

  \item{answer}{Student answer code or an already evaluated object.}

  \item{env}{Evaluation environment for expression, object, and output checks.}

  \item{submission}{A structured submission result returned by \code{submit_task()}.}

  \item{ai_feedback}{Whether \code{submit_task()} should generate AI explanation feedback.}

  \item{style}{Coaching style name.}

  \item{direct_answer}{Whether the coach may provide direct answers.}

  \item{max_hint_level}{Maximum hint level available to the coach.}

  \item{model}{Optional model identifier reserved for later \code{aisdk} integration.}
}
\value{
  A session object, an activated task object, a hint object, a submission
  result, a session summary, a check result, an AI explanation string, or a
  coach configuration object. \code{learn_lesson()} runs an interactive console
  loop and invisibly returns the final session object.
}
\description{
  These functions provide the first-phase runtime surface of \code{edify}.
  They start lessons, run an interactive console learning loop, activate tasks,
  automatically advance through lesson tasks, release hint levels, track
  retries, summarize session progress, evaluate expression, object, and output
  checks, and optionally generate explanation feedback through \code{aisdk}
  while keeping rule-based checking in control.
}
