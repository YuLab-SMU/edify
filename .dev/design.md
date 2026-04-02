# edify

`edify` 不是简单把大模型接到 `swirl` 或 `learnr` 上，而是把 **教学意图、练习结构、反馈规则、AI 介入边界** 一起做成一个可执行的教学运行时。

前面如果只从学生端想，很容易把问题想成“学生提问，AI 回答”。但教师端才是真正决定这个包有没有教学价值的地方。学生看到的是一个会陪练的界面，教师真正需要的是一套 **可编排、可复用、可控、可追踪** 的课程描述方式。

## 教师端要解决什么问题

教师端至少要能回答这几个问题：

- 这节课到底想让学生学会什么
- 哪些题是必做，哪些题可以跳过
- AI 可以提示到什么程度，什么时候只能追问不能直接给答案
- 学生答错以后，应该给哪一类反馈
- 什么算通过，什么算“会了一半”
- 一门课如何拆成多个 lesson，并且长期维护

所以，`edify` 的教师端不该只是“上传几道题”，而应该是一个 **lesson authoring system**。

## 设计判断

我倾向于把教师端设计成：

- **以 Markdown 作为入口**
- **用 YAML frontmatter 承载结构化设置**
- **用代码块/短 DSL 描述任务、检查器、提示策略**
- **由 `edify` 在运行时读取这些 lesson 文件**

这条路的好处很直接：

- 教师上手门槛低，Markdown 是最不吓人的格式
- 对 Git 友好，适合版本管理、评审、复用
- 可以自然兼容 Quarto / pkgdown / GitHub 文档流
- 内容和配置放在一起，lesson 本身就是课程资产
- 后续要接控制台、Shiny、网页前端，都可以共用同一份 lesson 源文件

所以答案基本是：**是的，完全可以以 `.md` 或 `.qmd` 作为教师端入口，而且我觉得这应该是第一优先级方案。**

## 教师端需要提供什么材料

一份合格的 lesson 文档，至少要有四层信息。

### 1. 课程元信息

这部分决定 lesson 是什么、给谁用、难度如何。

- lesson 标题
- 适用对象
- 先修知识
- 预计时长
- 学习目标
- 标签

### 2. 教学内容

这部分是学生真正会看到的内容。

- 场景导入
- 概念讲解
- 最小示例
- 分步练习
- 延伸练习
- 常见错误提醒

### 3. 评测与反馈规则

这部分是 `edify` 和普通 Markdown 教程拉开差距的地方。

- 每道题的判定方式
- 允许学生试错几次
- 提示是否分级释放
- 是否允许 AI 直接给答案
- 出错时优先给概念提醒，还是给代码骨架
- 通过标准是输出一致、对象结构一致，还是思路正确即可

### 4. AI 教练设置

这部分决定 AI 在课堂上扮演什么角色。

- coach persona：严谨、鼓励、苏格拉底式追问、考试模式
- hint policy：只提醒思路 / 给一行提示 / 给半成品 / 直接示范
- answer policy：禁止直接给完整答案，或者第 N 次失败后允许
- model routing：默认模型、是否允许覆盖
- tool access：是否允许读当前代码、运行测试、看报错
- memory scope：记住本题、记住本 lesson、还是整个课程会话

## 我建议的 lesson 文件形态

教师写一份 Markdown，但不是纯自由文本，而是“文档 + 结构化元信息”。

````md
---
title: 数据框筛选入门
lesson_id: dplyr-filter-001
audience: 生物信息学初学者
difficulty: beginner
prerequisites:
  - R 基础对象
  - data.frame
goals:
  - 理解行筛选
  - 会使用 filter()
  - 能组合多个条件
runtime:
  mode: console
  model: openai:gpt-4o-mini
  coach:
    style: socratic
    direct_answer: false
    max_hint_level: 2
assessment:
  pass_rule: all_required_tasks
  retries: 3
---

# 你会学到什么

这节课聚焦 `dplyr::filter()` 的最小用法。

## 示例

```r
library(dplyr)

mtcars |> filter(cyl == 4)
```

## task: single-condition

请筛选出 `mpg > 25` 的行。

```edify-check
type: expression
solution:
  mtcars |> dplyr::filter(mpg > 25)
compare:
  mode: data.frame_equal
```

```edify-hint
level1: 先想“按行保留”
level2: 用 `filter()`，条件写在第二个参数位置
level3: 试试 `mtcars |> dplyr::filter(mpg > 25)`
```

## task: multi-condition

请筛选出 `cyl == 4` 且 `mpg > 25` 的行。
````

这类格式有一个很大的好处：**教师写的还是“文档”，但运行时读到的是“课程对象”。**

## 为什么教师端不能只靠自由问答

如果教师端只有一个系统提示词，比如“你现在是 R 助教”，那基本会遇到几个问题：

- 课程目标不稳定，不同轮次输出容易漂
- 同一题不同学生拿到的提示深浅不一致
- 很难做自动判分
- 很难做课程复盘
- 教师积累不下来真正可复用的 lesson 资产

所以 `edify` 的重点不是让 AI 更能说，而是让教师 **先把教学结构写出来**，然后 AI 只能在这个结构里发挥。

## 教师端可以暴露哪些设置

我建议把设置分成三层，不要一上来就把所有旋钮都暴露出来。

### 基础层

给大多数老师，尽量少参数。

- lesson 标题与目标
- 题目内容
- 标准答案
- 通过规则
- 提示语
- 是否允许直接答案

### 进阶层

给愿意精细调教的人。

- 分级提示
- 多种检查器
- 错误分类反馈
- 追问策略
- 失败后补救路径
- 题间依赖关系

### 平台层

给课程负责人或系统管理员。

- 默认模型
- 供应商配置
- 会话日志
- 学习分析字段
- 班级级别策略
- 隐私与数据保留策略

## 我对教师工作流的建议

教师端工作流最好是这样的：

1. 新建一个 `lesson.md`
2. 在 frontmatter 里写清 lesson 元信息和 AI 策略
3. 在正文里写讲解、示例和任务
4. 用结构化代码块写 `check`、`hint`、`rubric`
5. 本地运行 `edify::run_lesson("lesson.md")`
6. 在控制台或 Shiny 里试跑
7. 调整提示深度、通过规则和反馈语气
8. 把多个 lesson 组织成 course

也就是说，教师写课件的过程，最好丝滑地变成“写文档 + 跑 lesson”。

## 包里可以怎么体现

如果后面要正式做包，我会建议先有下面几类对象或函数：

- `lesson()`：把 Markdown 解析成 lesson 对象
- `course()`：组织多个 lesson
- `run_lesson()`：运行单节课
- `preview_lesson()`：给教师预览题目、提示和检查规则
- `check_task()`：执行判题
- `coach()`：定义 AI 教练行为
- `lesson_schema()`：输出 lesson frontmatter/代码块需要的字段约定

然后把教师端和学生端明确拆开：

- 教师端负责 **编写 lesson、设置规则、预览运行**
- 学生端负责 **学习、作答、请求提示、接收反馈**

## 一个很关键的边界

`aisdk` 负责的是：

- 模型连接
- provider 抽象
- 会话
- 工具调用
- 结构化输出

`edify` 应该负责的是：

- lesson 结构
- 教学状态机
- 任务判定
- 提示分层
- 教师控制面板
- 学习轨迹

也就是说，`edify` 不应该重复造一个 AI SDK，而应该站在 `aisdk` 之上，把“教学”这件事做出来。

## MVP 建议

如果先做第一版，我会果断收缩范围，只做教师端最刚需的一条链路：

- 支持单个 `lesson.md`
- 支持 YAML frontmatter
- 支持 `task/check/hint` 三种结构块
- 支持控制台运行
- 支持 AI 作为提示教练，不直接替代判题器

先把这个链路跑通，`edify` 就已经和 `swirl`、`learnr` 拉开差异了。后面再补：

- Shiny 前端
- course 级组织
- 学习分析
- 班级管理
- 教师可视化配置器

## 一句话结论

教师端不能只是一个后台设置页，而应该是 `edify` 的核心。我的建议是：**以 Markdown/Quarto 文档作为 lesson 入口，用 frontmatter + 结构化代码块表达教学目标、任务、判题规则和 AI 介入边界。** 这样教师写出来的不只是“说明文档”，而是可以直接运行的课程规范。
