# edify：包结构、核心 API 与开发路线

这份文档不是重复 `design.md` 里“为什么要做”的部分，而是把那个总体判断继续往前推一步，落到 **这个 R 包到底要怎么组织、先做什么、哪些 API 先定下来**。

一句话先定调：`edify` 不是 AI 聊天壳，而是一个以 lesson 为中心、以教师编排为起点、以运行时状态机驱动的交互学习框架。

## 产品边界

`edify` 负责的是教学运行时：

- 解析 lesson 文档
- 组织任务与状态流转
- 判题与反馈
- 协调 AI 提示
- 记录学习轨迹
- 为教师提供预览、调试、发布入口

`aisdk` 负责的是模型能力基础设施：

- provider 与 model 抽象
- 聊天会话
- 工具调用
- 流式输出
- 结构化结果

所以 `edify` 的设计原则应该很明确：**AI 能力从 `aisdk` 借，教学约束在 `edify` 实现。**

## 设计原则

整个包我建议坚持六条原则。

### 1. lesson-first

一切运行都从 lesson 出发，而不是从 chat 出发。

- 教师先写 lesson
- 运行时再从 lesson 派生 task、coach、assessment
- 学生与 AI 的交互必须附着在具体 task 上

### 2. 文档即规范

lesson 文件既是教学内容，也是程序输入。

- 人可以读
- Git 可以管
- 包可以解析
- 前端可以渲染

### 3. AI 不替代判题器

AI 擅长提示、解释、追问、个性化反馈；判题规则、通过标准、状态切换，尽量由显式规则控制。

### 4. 教师优先于学生端炫技

第一版先把教师写课、预览、调试、修课的链路打通，再谈 fancy 前端。

### 5. 控制台优先于 Shiny

控制台版更容易把 lesson 结构、状态机和 API 打实。Shiny 应该是第二层适配，不该倒过来绑架核心设计。

### 6. 先单课，后课程

先把单个 lesson 跑通，再做 course、班级、统计与平台能力。

## 逻辑模型

我建议 `edify` 的核心对象关系是下面这一套：

- `Lesson`
- `Task`
- `Check`
- `Hint`
- `Coach`
- `Session`
- `Course`
- `RunResult`

它们的关系可以理解成：

- `Lesson` 是静态教学规范
- `Task` 是 lesson 中的原子练习单元
- `Check` 是 task 的验证规则
- `Hint` 是 task 的分层提示
- `Coach` 是 AI 在该 lesson 中的行为设定
- `Session` 是学生一次真实学习过程
- `Course` 是多个 lesson 的编排容器
- `RunResult` 是一次运行或预览后的结果对象

## 建议的包目录结构

R 包层面，我建议一开始就把“解析”“运行”“判题”“AI”“前端适配”拆开，不要全部塞进一个文件夹里。

```text
edify/
├─ DESCRIPTION
├─ NAMESPACE
├─ R/
│  ├─ lesson-read.R
│  ├─ lesson-parse-frontmatter.R
│  ├─ lesson-parse-blocks.R
│  ├─ lesson-validate.R
│  ├─ task-class.R
│  ├─ lesson-class.R
│  ├─ course-class.R
│  ├─ session-class.R
│  ├─ coach-config.R
│  ├─ coach-runtime.R
│  ├─ check-expression.R
│  ├─ check-output.R
│  ├─ check-object.R
│  ├─ check-custom.R
│  ├─ run-lesson.R
│  ├─ run-task.R
│  ├─ preview-lesson.R
│  ├─ transcript.R
│  ├─ analytics.R
│  └─ utils-*.R
├─ inst/
│  ├─ lessons/
│  │  ├─ minimal-lesson.md
│  │  └─ dplyr-filter.md
│  └─ schemas/
│     └─ lesson-schema.yml
├─ tests/
│  └─ testthat/
│     ├─ test-lesson-parse.R
│     ├─ test-lesson-validate.R
│     ├─ test-check-expression.R
│     ├─ test-run-lesson.R
│     └─ test-coach-policy.R
├─ vignettes/
│  ├─ author-a-lesson.Rmd
│  ├─ run-a-lesson.Rmd
│  └─ integrate-aisdk.Rmd
└─ .dev/
   ├─ design.md
   └─ package-architecture-api-roadmap.md
```

这里面最关键的是 `R/` 目录的分层：

- `lesson-*` 负责把 Markdown 解析成结构化对象
- `*-class.R` 负责对象模型
- `check-*` 负责判题器
- `run-*` 负责运行时
- `coach-*` 负责 AI 行为约束
- `analytics.R` 负责学习轨迹汇总

## lesson 文件约定

lesson 是整个包的输入中心，所以约定需要尽早稳定。

### frontmatter 级字段

第一版我建议固定这些字段：

- `title`
- `lesson_id`
- `audience`
- `difficulty`
- `prerequisites`
- `goals`
- `runtime`
- `assessment`
- `tags`

其中 `runtime` 至少包含：

- `mode`
- `model`
- `coach.style`
- `coach.direct_answer`
- `coach.max_hint_level`

其中 `assessment` 至少包含：

- `pass_rule`
- `retries`
- `required_tasks`

### 正文级语义块

正文里不要只认标题文本，而应该支持显式语义块。第一版就保留三类最关键的块：

- `edify-check`
- `edify-hint`
- `edify-rubric`

未来可以扩展：

- `edify-context`
- `edify-solution`
- `edify-remediation`
- `edify-metadata`

### task 的识别方式

建议第一版允许下面两种 task 标记：

- 标题驱动：`## task: xxx`
- fenced block 驱动：```edify-task`

但正式 API 层面，应优先把 block 视为稳定规范，因为它更容易解析，也更少依赖作者写标题时的手感。

## 对外核心 API

我建议第一版把 API 压到最少，但要让人一看就知道你想怎么用。

### lesson 读取与解析

```r
lesson(path)
read_lesson(path)
validate_lesson(x)
lesson_schema()
```

职责建议：

- `lesson(path)`：高层入口，返回 `Lesson`
- `read_lesson(path)`：读取并解析 Markdown
- `validate_lesson(x)`：检查字段、task、判题器配置是否完整
- `lesson_schema()`：返回 lesson 文档规范，给教师和 IDE 插件使用

### 运行与预览

```r
run_lesson(x, student_id = NULL, mode = c("console", "shiny"))
preview_lesson(x)
run_task(session, task_id)
resume_session(path)
```

职责建议：

- `run_lesson()`：运行整节课
- `preview_lesson()`：教师视角预览 lesson 结构与规则
- `run_task()`：运行一个 task，便于调试
- `resume_session()`：从会话记录恢复

### 判题

```r
check_task(task, answer, env = parent.frame())
compare_output(actual, expected, method = "identical")
compare_object(actual, expected, method = "all_equal")
```

职责建议：

- `check_task()`：统一调度不同 check 类型
- `compare_output()`：输出文本或打印结果比较
- `compare_object()`：对象结构、值或数据框比较

### AI 教练

```r
coach_config(...)
coach_respond(session, task, student_input, hint_level = NULL)
next_hint(session, task)
explain_feedback(session, task, check_result)
```

职责建议：

- `coach_config()`：构造 lesson 级 AI 策略对象
- `coach_respond()`：根据当前 task 和策略生成反馈
- `next_hint()`：按 hint policy 释放下一层提示
- `explain_feedback()`：把规则判题结果转成自然语言反馈

### 课程编排

```r
course(...)
add_lesson(course, lesson)
run_course(course, student_id = NULL)
```

这个部分不必在第一阶段做完，但 API 命名最好早点占住，避免后面重构时连用户心智也一起推倒。

## 内部 API 与运行时状态

包的真正难点，其实不是把 Markdown 读进来，而是运行时状态管得住。

### Session 我建议至少记录

- `session_id`
- `student_id`
- `lesson_id`
- `task_id`
- `status`
- `attempt_n`
- `hint_level`
- `messages`
- `check_results`
- `artifacts`
- `started_at`
- `updated_at`

### task 状态机

第一版先别搞太复杂，状态压到六个就够：

- `pending`
- `active`
- `answered`
- `passed`
- `failed`
- `skipped`

### 关键内部函数

```r
parse_frontmatter(text)
parse_lesson_blocks(text)
build_task_index(blocks)
resolve_check_engine(task)
advance_task_state(session, event)
record_transcript(session, event)
```

这些函数不是拿给用户秀的，但它们决定后面会不会越写越乱。

## S3、R6 还是 list

我倾向于：

- `Lesson` / `Task` / `Course` 用 S3
- `Session` 用 R6

理由很现实：

- lesson、task、course 更像静态数据对象，S3 已经够用，也更贴 R 社区习惯
- session 是有状态、会不断变化的运行对象，用 R6 更顺手

所以可以形成这样的组合：

- 解析结果是 S3 对象
- 运行会话是 R6 对象
- 对外 API 还是尽量函数式

这会比“全 R6”更轻，也比“全 list”更稳。

## 与 aisdk 的集成方式

这一块最容易写歪，所以边界要提前定死。

### `edify` 不应该做的事

- 不重复实现 model provider
- 不重新发明聊天会话抽象
- 不自己管理 API key 协议
- 不把 lesson 逻辑绑死在某一家模型供应商上

### `edify` 应该做的事

- 接受 lesson 中的 `runtime$model`
- 若未设置，则使用 `aisdk` 当前默认模型
- 构造教学场景下的 system prompt
- 决定什么时候允许 AI 回答、什么时候只能提示
- 必要时把判题结果喂给 AI，用于生成解释型反馈

### 建议的集成层

```r
resolve_model <- function(model = NULL) {}
build_coach_prompt <- function(lesson, task, policy) {}
call_coach_model <- function(prompt, model = NULL, tools = NULL) {}
```

这样以后即便换 `aisdk` 内部细节，`edify` 自己的教学层也不会塌。

## 教师端工作流设计

教师端不是“后台设置页”，而是一条连续工作流。第一版我建议明确成下面五步：

1. `edify::new_lesson()` 生成模板
2. 教师编辑 `lesson.md`
3. `edify::validate_lesson()` 检查结构
4. `edify::preview_lesson()` 预览题目、提示和判题
5. `edify::run_lesson()` 试跑

所以我建议再补两个很实用的作者工具 API：

```r
new_lesson(path, template = "minimal")
lint_lesson(path)
```

这样教师端会顺很多：

- `new_lesson()` 负责起手
- `lint_lesson()` 负责快速找错
- `preview_lesson()` 负责从教师视角检查运行效果

## 最小可行版本

MVP 不要贪多，应该只交付一条能闭环的链路：

- 读取一个 `lesson.md`
- 解析 frontmatter
- 识别 `task/check/hint`
- 在控制台逐题运行
- 支持表达式级判题
- 支持分级提示
- 若配置了模型，则允许 AI 输出解释型反馈
- 保存会话记录

也就是说，第一版连 course 都可以先不做，Shiny 更可以晚一点。

## 开发路线

我建议分四个阶段推进，而不是一口气全做。

### Phase 0：规范冻结

目标是把输入规范和对象边界定住。

- 敲定 lesson frontmatter 字段
- 敲定 task/check/hint 语法
- 写 `lesson-schema.yml`
- 确定 S3 + R6 的对象策略

交付物：

- `design.md`
- 本文档
- 一个最小 lesson 示例

### Phase 1：解析与校验

目标是把“文档即规范”真正跑起来。

- 实现 `read_lesson()`
- 实现 `validate_lesson()`
- 实现 `lesson_schema()`
- 实现 `new_lesson()` / `lint_lesson()`
- 写解析测试

交付物：

- 能稳定读入一个 `.md` lesson
- 能报出结构错误
- 教师能从模板开始写课

### Phase 2：控制台运行时

目标是跑通最小教学闭环。

- 实现 `Session`
- 实现 `run_lesson()` / `run_task()`
- 实现 `check_task()`
- 实现 transcript 保存
- 接入分级 hint

交付物：

- 控制台里能真实做题
- 能判题
- 能给提示
- 能恢复会话

### Phase 3：AI 教练层

目标是让 AI 真正“被 lesson 约束地工作”。

- 接入 `aisdk`
- 实现 `coach_config()`
- 实现 `coach_respond()`
- 支持根据策略控制直接答案、追问与解释
- 支持把判题结果转成个性化反馈

交付物：

- AI 不再是裸聊
- 同一 lesson 能稳定表现出教师预设风格

### Phase 4：课程与前端

目标是从单节课走向更完整的教学系统。

- 实现 `course()`
- 实现 `run_course()`
- 加 Shiny 适配层
- 增加学习分析
- 增加教师可视化调试面板

交付物：

- 多 lesson 组织
- Web 端运行
- 教学数据汇总

## 测试策略

`edify` 这种包，测试重点不是数值计算，而是“规范解析 + 状态流转 + 规则稳定”。

所以测试我建议优先覆盖：

- lesson frontmatter 缺字段时是否正确报错
- task block 解析是否稳定
- 判题器对常见对象是否稳定
- hint level 是否按策略释放
- direct_answer 为 `false` 时 AI 是否越界
- session 恢复后状态是否一致

测试层次大概分三类：

- 单元测试：解析器、判题器、策略函数
- 集成测试：`run_lesson()` 闭环
- 黄金文件测试：给固定 lesson，检查 transcript 或结构输出不漂

## 风险点

有几个坑最好一开始就绕开。

### 1. lesson 规范太松

如果 title、task、check 都允许作者“随便写”，后面解析会非常痛苦。

### 2. AI 介入太深

如果判题也交给 AI，系统会变得不可重复、不可测试、不可解释。

### 3. 第一版就上 Shiny

很容易 UI 写得很热闹，核心运行时反而没定型。

### 4. 把 course 当成起点

多课编排会把状态、权限、统计复杂度全部提前引进来，容易一上来就失控。

## 推荐的第一批函数

如果现在就开始建包，我建议第一批只实现下面这些：

```r
new_lesson()
read_lesson()
validate_lesson()
lesson_schema()
preview_lesson()
run_lesson()
run_task()
check_task()
lint_lesson()
coach_config()
```

这 10 个函数一旦稳住，`edify` 的骨架就出来了。

## 一句话收束

`edify` 最值得做的地方，不是“让 AI 教 R”，而是**让教师把课程、练习、判题与提示规则写成一份可运行的 lesson 规范，再由运行时和 AI 去严格执行**。所以包结构、API 和路线图都应该围绕这一点收拢：先 lesson，后界面；先规则，后花活；先教师编排，后学生体验放大。
