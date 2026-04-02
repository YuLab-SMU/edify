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
  - 会使用 subset() 或 filter()
runtime:
  mode: console
  coach:
    style: socratic
    direct_answer: false
    max_hint_level: 2
assessment:
  pass_rule: all_required_tasks
  retries: 3
---

# 你会学到什么

这节课聚焦最基础的数据框行筛选。

## task: single-condition

请筛选出 `mpg > 25` 的行。

```edify-check
type: expression
solution: subset(mtcars, mpg > 25)
compare:
  mode: data.frame_equal
```

```edify-hint
level1: 先想按条件保留行
level2: 可以试试 subset(mtcars, mpg > 25)
```
