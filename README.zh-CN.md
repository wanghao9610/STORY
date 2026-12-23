<div align="center">
  <img src="docs/srcs/story-project-icon.png" alt="STORY 项目图标" width="128">
  <h1>STORY</h1>
  <p><strong>Systematic Toolchain for Organizing Research over Years</strong></p>
  <p><em>STAR takes the STAGE to tell a STORY.</em></p>
  <p><a href="https://wanghao9610.github.io/STORY/index_zh.html"><strong>文档网站</strong></a></p>
</div>

**语言：** [English](README.md) | 简体中文

STORY 把学术研究与工程实践成果组织成一部连贯、可答辩、可归档的本科毕业论文（或本科毕业设计）、硕士学位论文或博士学位论文。它把手稿、研究证据、出版物复用、学位要求、章节计划、贡献与论断记录、委员会反馈、答辩材料、修改过程及归档历史放在可预测的位置。研究者和 AI 写作 agent 依据同一套由仓库拥有的指令协作，因此即使一次对话早已结束，学位论文仍可在后续会话中继续推进并接受复核。

这套系统的核心契约是来源可追溯。论文中的每项定量或比较性陈述，都必须追溯到 `mates/` 下带指纹的文件，否则就以 `\todo{...}` 显式保留为未解决项；关于引用文献的每项断言，都必须能由阅读笔记或已导入材料核验；每项学位贡献都要记录对应的证据、章节、出版物和归属边界。因此，STORY 把学位论文视为对研究的综合，而不是把若干论文简单拼接在一起。

STORY 有两层：本仓库是**模板**；一部学位论文对应一个**实例**，可以克隆模板创建，也可以用 `execs/update.sh --adopt` 把骨架装入已有学位论文仓库。一个实例可以导入任意数量的 [STAR](https://github.com/wanghao9610/STAR) 研究仓库、[STAGE](https://github.com/wanghao9610/STAGE) 论文仓库、其他 STORY 学位论文仓库和人工登记来源。这种配套关系并非强制——STORY 也可以作为独立的学位论文仓库使用。

## 目录

- [目录](#目录)
- [STAR · STAGE · STORY](#star--stage--story)
- [STORY 提供什么](#story-提供什么)
- [项目结构](#项目结构)
- [学位论文模板](#学位论文模板)
  - [英文与简体中文](#英文与简体中文)
  - [学位档案与学校格式](#学位档案与学校格式)
  - [高校模板分支](#高校模板分支)
- [快速开始](#快速开始)
  - [1. 创建学位论文仓库](#1-创建学位论文仓库)
  - [1b. 或者接入已有学位论文仓库](#1b-或者接入已有学位论文仓库)
  - [2. 配置本地运行环境和学位档案](#2-配置本地运行环境和学位档案)
  - [3. 路径 A：导入已有研究](#3-路径-a导入已有研究)
  - [4. 路径 B：登记独立证据](#4-路径-b登记独立证据)
  - [5. 构建与检查](#5-构建与检查)
  - [6. 启动学位论文工作流](#6-启动学位论文工作流)
- [写作工作流](#写作工作流)
- [从研究到归档的路径](#从研究到归档的路径)
- [证据、归属与论断记录表](#证据归属与论断记录表)
- [学位里程碑](#学位里程碑)
- [Agent harness](#agent-harness)
  - [Hook 与权限](#hook-与权限)
- [项目记忆](#项目记忆)
- [更新 STORY 的 skill 与工作流文档](#更新-story-的-skill-与工作流文档)
- [项目约定](#项目约定)
- [把 STORY 适配到实际学位论文](#把-story-适配到实际学位论文)
- [环境要求](#环境要求)
- [更新日志](#更新日志)
- [引用](#引用)
- [许可证](#许可证)

## STAR · STAGE · STORY

三个项目覆盖研究者工作中相继递进的尺度。它们可以各自独立使用，也可以通过带指纹的证据彼此衔接。

| 项目 | 范围 | 链接 |
| --- | --- | --- |
| **STAR** — Systematic Toolchain for AI Research | 推进一个研究项目：从想法出发，经可复现实验，产出可直接用于论文的证据。 | [官网](https://wanghao9610.github.io/STAR/index_zh.html) · [GitHub](https://github.com/wanghao9610/STAR) |
| **STAGE** — Systematic Toolchain for Authoring, Guiding, and Editing | 把一项研究贡献写成可追溯的论文，贯穿评审、回复与投稿打包。 | [官网](https://wanghao9610.github.io/STAGE/index_zh.html) · [GitHub](https://github.com/wanghao9610/STAGE) |
| **STORY** — Systematic Toolchain for Organizing Research over Years | 把学术研究或毕业设计成果组织成可答辩、可归档的本科毕业论文（或毕业设计）、硕士或博士学位论文。 | **当前项目** · [官网](https://wanghao9610.github.io/STORY/index_zh.html) · [GitHub](https://github.com/wanghao9610/STORY) |

三者之间的交接是单向且可审计的：STAR 产出研究记录与实验结果；STAGE 把一项贡献写成论文并保存其评审历史；STORY 把相关材料快照为只读证据，并在学位尺度上进行综合。上游数值有误时，应在来源处修正后重新导入，绝不能直接修改快照。

## STORY 提供什么

- **完整的学位论文工作区**：前置部分、章节、附录、图、表、参考文献、学校记录、里程碑和持久化待办各归其位。
- **通用且可构建的 LaTeX 模板——并附带 13 个高校模板分支**：`main` 分支同时支持英文与简体中文的本科毕业论文（含毕业设计）、硕士与博士学位论文，把可复用 class、写作宏和参考文献样式与论文内容分离；另有 13 个已预适配的[高校模板分支](#高校模板分支)，将手稿层对接到各高校 LaTeX 文档类，同时完整保留与 `main` 一致的 STORY 工作流。
- **带指纹的证据层**：`mates/` 可以从多个 STAR、STAGE、STORY 或结构化通用仓库导入指定材料，并保留来源路径、commit、导入日期和 SHA-256 指纹。
- **学位论文层面的事实源**：`notes/` 下的中心论点、研究主线、贡献映射、出版与复用映射、章节结构、符号表、风格、阅读笔记和论断记录表由各自负责的工作流按需创建。
- **学位层级感知标准**：`degree/profile.tex` 选择 `bachelor`（学术研究型本科毕业论文或工程/毕业设计）、`master` 或 `doctoral`；该事实未知时，层级相关的综合、评审与答辩要求不会启用，而归档关口 1–8 及证据与归属标准在三个层级上保持一致。
- **学校事实与猜测分离**：正式要求、标题页措辞、委员会记录、模板、限制、批准和截止日期只能来自作者确认过的来源，并放在 `degree/` 与 `miles/` 下。
- **由十六个 skill 覆盖完整生命周期**：接入、证据整理、综合、提纲、章节起草、图、表、参考文献、文字润色、审计、模拟评审、反馈处理、答辩、归档和状态汇报。
- **确定性的构建、检查与机械辅助脚本**：`execs/run.sh` 在源目录外构建；`lint.sh` 检查引用、todo、学位档案一致性、页数限制、格式，并通过 `--deposit` 核验全部确定性归档门控；`fmt.sh` 让英文正文保持一句一行并支持仅加锚点的等价校验（`--check-equiv`）；`import.sh` 支持漂移对比（`--diff`）、完整性校验（`--check`）、人工登记（`--register`）与论断影响反查（`--impact`）；`.agents/scripts/{rekey,refs}.sh` 自动化章节/资源重编键与文献引用同步。
- **九个 agent harness 共用一套工作流**：Antigravity、Codex、Claude Code、Cursor、Devin、DeepSeek Harness、Kimi Code、Pi 与 Qwen Code 共享中立 skill 和请求分流器。
- **属于项目的跨会话记忆**：`.story/memory/` 保存那些没有被证据、学位档案、笔记、里程碑或任务文件认领的持久知识。
- **用英文或简体中文回复并撰写笔记**：`STORY_LANG` 决定一次运行用哪种语言回复和写作；README 与 skill 指南同时提供英文和简体中文版，而路径、ID、状态、命令和机器可读字段始终保持英文稳定值。

[写作工作流](#写作工作流)列出每个 skill 的职责与产物；[STORY 工作流 Skill 指南](docs/mds/story-workflow/writing-workflow-skills.zh-CN.md)给出紧凑流程图；[写作工作流规范](docs/mds/story-workflow/writing-workflow-conventions.md)（英文）定义所有 skill 共同遵守的证据、学位、里程碑、语言与验证契约。

## 项目结构

```text
STORY/
├── manus/                         # 学位论文源文件
│   ├── main.tex                   # 英文入口
│   ├── main-zh.tex                # 可构建的简体中文起始模板
│   ├── fronts/                    # 摘要、致谢、声明等前置部分
│   ├── chaps/                     # 编号章节：<nn>_<slug>.tex
│   ├── backs/                     # 附录等后置部分：<letter>_<slug>.tex
│   ├── figs/                      # 图文件 <owner>_<slug>.tex；figs/srcs/ 保存 PDF 与可编辑源文件（.html/.py/...）
│   ├── tabs/                      # 有证据支持的 LaTeX 表格：<owner>_<slug>.tex
│   ├── bibs/                      # reference.bib（首次使用时创建）
│   └── stys/                      # story.cls、story.sty、story.bst
├── mates/                         # 导入的证据快照，只读
│   ├── <source-slug>/             # 一个具有独立命名空间的来源仓库
│   ├── manual/                    # 人工提供的研究材料
│   └── MANIFEST.md                # 来源与 SHA-256 台账
├── degree/                        # 经作者确认的学校事实
│   ├── profile.tex                # 学位层级、论文语言、标题页元数据
│   ├── requirements.md            # 带来源的学位与归档检查表
│   └── committee.md               # 经确认的导师与委员会记录
├── notes/                         # 学位论文叙事与写作元数据
│   ├── story.md                   # 中心论点与学位研究主线
│   ├── contributions.md           # 贡献 → 证据/出版物/章节
│   ├── publications.md            # 作者署名、复用、许可、重叠
│   ├── outline.md                 # 章节简报与视觉计划
│   ├── claims.md                  # 论断记录表
│   ├── notation.md                # 全文符号约定
│   ├── style.md                   # 可衡量的文字风格约定与 ## Visual 视觉体系（按节共管）
│   └── refs/                      # 阅读笔记与参考文献索引
├── miles/                         # 开题、考核、外审、答辩、归档
│   └── <slug>/                    # milestone.yml、feedback/、simulations/、response/、materials/、template/、RECORD_*.md
├── tasks/                         # 持久化未解决工作与反馈承诺
├── wkdrs/                         # 构建产物、可再生成报告与临时 figs_studio/，git 忽略
├── execs/
│   ├── run.sh                     # 学位论文构建入口
│   ├── update.sh                  # 同步上游工作流；--adopt 安装骨架
│   └── scpts/                     # import.sh、lint.sh、fmt.sh、inputs.sh
├── docs/                          # 项目文档
│   ├── index.html                 # GitHub Pages 文档入口（→ htmls/story.html）
│   ├── exmps/                     # 自述式双语 LaTeX 示例学位论文及预构建中英文 PDF
│   ├── htmls/                     # 落地页：story.html + story_zh.html
│   ├── mds/story-workflow/        # 工作流规约与 skill 指南（由上游管理）
│   └── srcs/                      # 文档图片及其他静态资源
├── .story/memory/                 # 项目记忆；local/ 被 git 忽略
├── .agents/                       # 中立 skill（含 references/ 与 7 个 Perl 工具）、/story、/story-auto、8 核 scripts/ 与 rekey/refs
├── .codex/                        # Codex hook、manifest 与 $story / $story-auto 插件
├── .claude/ .cursor/ .dsh/        # 各 harness 的入口与 hook
├── .kimi-code/ .pi/ .qwen/        # 各 harness 的入口与 hook
├── .agy/ .devin/                  # Antigravity 与 Devin 的包装与 hook；二者直接读取 .agents/skills
├── .env.example                   # 本地配置示例
├── AGENTS.md                      # AI 写作 agent 的共享规则
└── README.md
```

这些缩写目录沿用 STAR 与 STAGE 的约定：

| 目录 | 全称 | 内容 |
| --- | --- | --- |
| `manus/` | Manuscript | 学位论文的 LaTeX 源文件 |
| `fronts/` | Front matter | 摘要、致谢、声明等前置材料 |
| `chaps/` | Chapters | 每章一个 `<nn>_<slug>.tex` 文件，按大纲顺序编键 |
| `backs/` | Back matter | 正文章节后的附录及其他材料，`<letter>_<slug>.tex` |
| `figs/` | Figures | 图文件 `<owner>_<slug>.tex`；`srcs/` 保存成图与可编辑源文件（PDF、HTML/SVG、`.py`、PPTX 等） |
| `tabs/` | Tables | 有证据支持的表格 `<owner>_<slug>.tex` |
| `bibs/` | Bibliographies | 学位论文参考文献 |
| `stys/` | Styles | 可复用 class、package 与参考文献样式 |
| `mates/` | Materials | 带指纹的只读证据快照 |
| `miles/` | Milestones | 每次开题、考核、答辩、修改轮或归档尝试一个目录 |
| `execs/` | Executions | 构建与更新入口；`scpts/` 保存工具脚本 |
| `wkdrs/` | Work directories | 构建产物与临时报告，不是持久项目状态 |
| `exmps/` | Examples | 自述式双语 LaTeX 学位论文模板示例与预构建 PDF |
| `mds/` | Markdowns | 按主题组织的 Markdown 文档 |
| `srcs/` | Static sources | 文档图片与可编辑视觉源文件 |

`chaps/`、`backs/`、`figs/`、`figs/srcs/` 与 `tabs/` 下的文件一律命名为 `<key>_<slug>.<ext>`：只有一个下划线，其后是小写 slug，词与词之间用 `-` 连接，中文对照版以 `-zh` 结尾。章节的键是两位数编号，附录的键是字母；图文件、其成图或源文件与表格取 `<owner>`，即引用它的那一个章节或附录文件的键（前置部分用 `00`，保留一位数章节键的论文用 `0`），自身不带序号；`fronts/` 保持无前缀。这样命名后，同一目录在 git 与终端中的排列顺序与在 VS Code、Overleaf、Finder 中一致；文件名不合该方案时，`lint.sh` 会发出警告（[规约 §5](docs/mds/story-workflow/writing-workflow-conventions.md#manuscript-file-names)，英文）。

有三条规则比目录名称更重要。`mates/` 除 `execs/scpts/import.sh` 与 `story-evid-curator` 外一律只读；`wkdrs/` 可以重新生成，因此持久结果应写入 `notes/`、`miles/` 或 `tasks/`；新克隆有意只包含 `notes/.gitkeep` 与 `notes/refs/.gitkeep`。各工作流在第一次使用时创建自己拥有的 `notes/*.md`——文件缺席表示“尚未初始化”，而不是“模板里缺了它”。

## 学位论文模板

模板把可复用排版、作者拥有的内容和学校事实分成不同层：

| 层 | 文件 | 负责内容 |
| --- | --- | --- |
| 学位论文入口 | `manus/main.tex` 或 `manus/main-zh.tex` | 前置/章节/后置顺序、全文宏、参考文献启用 |
| 外观层 | `manus/stys/story.cls` | 极简全衬线出版级 book 版式、页面尺寸、专著式封面、页眉页脚、标题层级、图表标题、算法排版、本地化、链接与引用 |
| 写作层 | `manus/stys/story.sty` | `\todo`、纯黑 `\cmark`/`\xmark`、双语交叉引用辅助、受保护表格宏（`\tablestyle`、`x`/`y`/`z`/`P`/`Y`、`Light*` 高亮色）、`\graphicspath` 及换类兜底宏 |
| 参考文献样式 | `manus/stys/story.bst` | 参考文献条目的排版方式 |
| 学位事实 | `degree/profile.tex` | 学位层级、论文语言、正式标题页字段、经确认页数上限 |

项目专属命令，例如 `\newcommand{\method}{...}`，应写在入口文件中，而不是写入 `story.cls` 或 `story.sty`。这种分层便于审查学校格式适配；实例拥有整个 `manus/` 树，`execs/update.sh` 永远不会替换它。

**`story.cls`（v0.8）——选项与出版级字体排印。** class 接受常规 `book` 选项（`10pt|11pt|12pt`、`oneside|twoside`、`openany|openright`、`letterpaper`、`b5paper` 及 `geometry` 的 `paper=` 选项），以及 `draft|final`、`en|english|zh|chinese`、`cjk`、`fontset=<name>`（`ctex` 自带 `yinshui` 时默认用它，否则用 `fandol`）、中文模式下的 `zihao=<value>` 透传、`nobib|biblatex`（跳过 `natbib`）与 `authoryear|numbers`。默认模式为英文正式版（final mode），采用 A4 纸张、`oneside`、`openany`、`margin=2.5cm` 与 `bindingoffset=0.6cm` 装订偏移；正文字号与行距默认英文 `11pt`（`1.25` 倍行距）、中文 `zihao=-4`（可用 `zihao=` 覆盖，`1.38` 倍行距）。字体采用极简全衬线出版级组合——`XCharter` + `newtxmath`（pdfLaTeX 下）+ `zi4`/`Inconsolatazi4`（缺失时自动回退至 `lmodern`/`cmvtt`）——并在 `zh` 与 `en+cjk` 模式下衔接 `ctexbook`/`ctex` 中文字体（新版 TeX Live 已移除 `fandol`，默认用 `yinshui`；旧版默认用 `fandol`；均可通过 `fontset=` 覆盖）。`cjk` 让英文学位论文也能排印中文：在 XeLaTeX 或 LuaLaTeX 下，它以 `scheme=plain` 加载 `ctex`，英文标题与版式保持不变；在 pdfLaTeX 下，class 报错停止，并提示改用 `% !TeX program = xelatex`；与 `zh` 同用时不起作用。

**专著式版面、页眉、标题与算法。** 正文、标题与封面均采用纯黑出版墨色；可选的 `\thesiscolor{black|blue|green}`（默认 `black`）仅用于超链接与文献引用着色。`\maketitle` 排版居中的极简专著式封面，支持可选的 `\thesislogo[height]{file}` 与 `\shorttitle{...}`（供页眉短标题使用，缺省时回退到 `\title`）。页眉基于 `fancyhdr` 单顶细线样式（`oneside` 为左短标题 + 右章名；`twoside` 为偶数页章名 + 奇数页节名；章首页 `plain` 样式仅保留页码、无顶线），搭配极简眉标式章标题（英文用 `titlesec`，中文用原生 `\ctexset`）。`caption`/`subcaption` 采用竖线分隔符（`|`）并将表题置于表上方；`algorithm`/`algpseudocode` 按章编号，行号标签为 `<algorithm>.<line>` 并提供双语 `\algref`（`Algorithm` / `算法`）。class 还在 `\begin{document}` 自动填充 PDF 的 `pdftitle`/`pdfauthor` 元数据（尊重手动 `\hypersetup` 覆盖），内置中文 `cleveref` 交叉引用格式（`第...章`、`第 ... 节`、`算法 ...` 及中文连接词 `和`/`、`/`至`），并在前置环境中尊重 `\if@openright`。

**`story.sty`（v0.5）、`story.bst` 与起始模板。** `manus/stys/story.sty` 提供 `\todo{...}`、纯黑墨色 `pifont` `\cmark`/`\xmark`（兼容三线表，宏包缺失时优雅回退）、`\parahead`/`\headbf`、双语 `\chapref`/`\figref`/`\tabref`/`\eqnref`/`\appref`/`\algref`、受保护表格宏（`\tablestyle`、`x`/`y`/`z`/`P`/`Y` 列型、`Light*` 高亮色）、`\graphicspath{{figs/srcs/}}`，以及 `degree/profile.tex` 元数据宏和 `\thesiscolor`/`\thesislogo`/`\shorttitle` 的 `\providecommand` 兜底——配合宏包冲突保护，确保将 `story.cls` 替换为学校官方模板类或编译 `beamer` 答辩演示文稿时均不崩溃。`manus/stys/story.bst` 在无 `eprint` 的 `@misc` 条目中保留 URL，并在 `@misc`、`@unpublished`、`@article` 中规范输出去重后的 `eprint`。英文入口使用 `\documentclass[oneside]{stys/story}`，中文起始模板使用 `\documentclass[oneside,zh]{stys/story}` 并包含 `% !TeX program = xelatex` 指令；两者均附有字号/`twoside,openright` 选项及 `\thesiscolor`/`\shorttitle`/`\thesislogo` 的注释示例，且默认注释掉空的附录 A（避免新克隆直接触发归档门控 7 失败）；`manus/main-zh.tex` 还提供 `fontset=` 覆盖及 `nobib` + `biblatex` + `biber` + `gb7714-2015` 的注释切换示例。

**模板示例。** [`docs/exmps/main.tex`](docs/exmps/main.tex)（英文，`pdflatex`）与 [`docs/exmps/main-zh.tex`](docs/exmps/main-zh.tex)（简体中文、含中英双摘要，`xelatex`）是两份自述式双语示例学位论文，共用同一份 [`docs/exmps/profile.tex`](docs/exmps/profile.tex) 并沿用相同的模块化布局（`fronts/`、`chaps/`、`backs/`、`figs/`、`tabs/`、`bibs/`，通过 `execs/run.sh` 与 `docs/exmps/.latexmkrc` 解析 `manus/stys/`），完整展示专著式封面、眉标式章标题、公式、按章编号算法、本地化矢量插图、正文色带表与附录开放表、参考文献排版以及一处演示用 `\todo{}` 标记。仓库已内置两个版本的预构建 PDF——[英文 PDF](docs/exmps/story-en.pdf)（[网页预览](https://wanghao9610.github.io/STORY/exmps/story-en.pdf)）与[简体中文 PDF](docs/exmps/story-zh.pdf)（[网页预览](https://wanghao9610.github.io/STORY/exmps/story-zh.pdf)）——也可以随时用 `execs/run.sh` 在本地以默认 `oneside` 或双面印刷 `twoside,openright` 版式重新编译：

```bash
# 默认 oneside 单面版式（英文由 pdflatex 编译，简体中文由 xelatex 编译）
bash execs/run.sh --main docs/exmps/main.tex --outdir wkdrs/builds/exmps_en
bash execs/run.sh --main docs/exmps/main-zh.tex --outdir wkdrs/builds/exmps_zh

# 双面印刷版式（twoside,openright，无需修改 main.tex / main-zh.tex）
bash execs/run.sh --main docs/exmps/main.tex --outdir wkdrs/builds/exmps_en_twoside \
  -usepretex='\PassOptionsToClass{twoside,openright}{stys/story}'
bash execs/run.sh --main docs/exmps/main-zh.tex --outdir wkdrs/builds/exmps_zh_twoside \
  -usepretex='\PassOptionsToClass{twoside,openright}{stys/story}'
```

### 英文与简体中文

`manus/main.tex` 和 `manus/main-zh.tex` 共用 `story.cls`、`story.sty` 和唯一一份 `degree/profile.tex`。标题页字段采用 `\storylocalized{English}{中文}`，两个入口各自选择对应形式，无需复制学校元数据。

本地试用中文起始模板：

```dotenv
STORY_MAIN=manus/main-zh.tex
LATEX_ENGINE=
```

```bash
bash execs/run.sh
bash execs/scpts/lint.sh
```

当 `LATEX_ENGINE` 为空时，`run.sh` 遵循入口文件中的 TeX program 指令，因此会为 `main-zh.tex` 选择 XeLaTeX；显式引擎可以是 `pdflatex`、`xelatex` 或 `lualatex`。把中文设为正式论文语言前，应先确认学校规则，并在 `degree/profile.tex` 中设置 `% dissertation_language: zh`。class 只负责本地化结构，不会翻译论文内容，也不会虚构学位元数据。

当 `degree/requirements.md` 要求两种语言的摘要时，每份摘要写明自己的语言：`fronts/abstract.tex` 中是 `\begin{storyabstract}[en]` 与 `\storykeywords[en]{...}`，`fronts/abstract-zh.tex` 中是 `[zh]`。该参数默认取 class 语言，决定标题、目录条目和关键词标签：`en` 为 `Abstract` 与 `Keywords:`，`zh` 为 `摘要` 与 `关键词：`。`main-zh.tex` 带有一行注释掉的 `% \input{fronts/abstract}`，用于英文摘要，无需其他设置。`main.tex` 带有一行注释掉的 `% \input{fronts/abstract-zh}`；在这里加入中文摘要，还需要 `cjk` class 选项和 XeLaTeX：把 class 写成 `\documentclass[oneside,cjk]{stys/story}`，并把前两行改为 `% !TeX program = xelatex` 与 `% !LW recipe = XeLaTeX`。不带 `cjk` 用 XeLaTeX 构建时，中文会排成空白而构建照常成功，因此构建日志报告缺失字符时 lint 会警告。

### 学位档案与学校格式

在 `degree/profile.tex` 中只设置一个经作者确认的学位模式：

```tex
% degree_level: bachelor
% 或：degree_level: master
% 或：degree_level: doctoral
```

学位层级特意不做成 `.env` 选项，因为它是持久的学校事实。缺失值保持未知；非法值，以及 `\degree` 字段中与所选层级冲突的措辞（在本科/学士、硕士、博士三者间双向互斥检查），会使 lint 失败；题名不参与检查，因此经批准的题名可以含有“Bachelor”、“Master”或“Doctor”这样的学科用词。`% dissertation_language` 取 `en` 或 `zh`：留空时 lint 发出警告，其他任何值都会使 lint 失败。STORY 只应用已选层级的贡献标准——在本科层级同时覆盖学术研究型毕业论文与工程/毕业设计（`% thesis_type:` 常见值包括 `monograph`、`publication-based`、`hybrid`、`research-thesis`、`capstone-design`）——并只应用学校实际要求的里程碑。归档关口 1–8 以及证据、引用与归属标准在三个层级上完全一致；没有复用或相关出版物时，`notes/publications.md` 支持写明带日期的确认缺席行，而 `degree/committee.md` 只需保留培养项目实际要求的 confirmed 角色行（适用时可仅为导师，或导师 + 评阅教师）。

仓库自带的 class 有意保持通用。学校正式模板、标题页措辞、页边距、前置部分顺序、页数限制、截止日期、提交门户、延迟公开选择和审批规则，都必须来自作者确认过的正式材料。规范档案写在 `degree/profile.tex`，带来源的检查表写在 `degree/requirements.md`，里程碑专属规则写在 `miles/<slug>/milestone.yml`。标题页上印在学位名称上方的提交说明也是学位档案字段之一：把 `\submissionstatement{...}` 设为正式模板中的原文；模板不印此说明时写 `\submissionstatement{}`，该行随之省去。在此之前，标题页印出占位文字 `Submission Statement`（中文为 `提交说明`），lint 会把它与其他标题页占位符一起报告；学位档案中根本没有 `\submissionstatement` 行时，lint 也会警告。你拿到的正式模板原样保存在 `miles/<slug>/template/` 下，`fmt.sh` 从不重排它；论文实际用来构建的 class 放在 `manus/stys/`。不得凭记忆静默改写 STORY 的通用源文件树。

### 高校模板分支

`main` 分支提供通用、无学校绑定的中英文双语模板（`story.cls`）。此外，STORY 目前维护了 **13 个高校学位论文模板分支**。各高校分支保留与 `main` 完全一致的 STORY 工作流 skill、agent harness、hook、来源台账与 `execs/` 脚本，仅适配手稿层（`manus/`）、`degree/profile.tex`、分支根目录的 `TEMPLATE.md` 使用指南以及必要的 `latexmkrc`。全部 13 个分支均声明 `% !TeX program = xelatex`，可直接运行 `bash execs/run.sh` 构建。

| 分支 | 高校 | 上游模板 | 引入方式 | 支持学位层级 | 说明 |
| --- | --- | --- | --- | --- | --- |
| [`fdu`](https://github.com/wanghao9610/STORY/tree/fdu) | 复旦大学（FDU） | [`fduthesis`](https://github.com/stone-zeng/fduthesis) | TeX Live 内置 | 博士（默认）、硕士、本科 | 英文论文可切换 `fduthesis-en` |
| [`hit`](https://github.com/wanghao9610/STORY/tree/hit) | 哈尔滨工业大学（HIT） | [`hithesis`](https://github.com/dustincys/hithesis) | TeX Live 内置 | 博士（默认）、硕士、本科 | 本科模板需从 TeX Live 复制 2 个封面 EPS 图（详见 `TEMPLATE.md`） |
| [`hust`](https://github.com/wanghao9610/STORY/tree/hust) | 华中科技大学（HUST） | [`hustthesis`](https://github.com/hust-latex/hustthesis) v2 | TeX Live 内置 | 博士（默认）、硕士 | 仅研究生（上游 v2 不含本科模板） |
| [`nju`](https://github.com/wanghao9610/STORY/tree/nju) | 南京大学（NJU） | [`njuthesis`](https://github.com/nju-lug/NJUThesis) | TeX Live 内置 | 博士（默认）、硕士、本科、博士后 | 需在 TeX Live 中安装 `njuthesis` 与 `njuvisual` |
| [`pku`](https://github.com/wanghao9610/STORY/tree/pku) | 北京大学（PKU） | [`pkuthss`](https://github.com/CasperVector/pkuthss) | TeX Live 内置 | 博士（默认）、硕士 | 仅研究生（上游 `pkuthss` 不含本科模板） |
| [`sjtu`](https://github.com/wanghao9610/STORY/tree/sjtu) | 上海交通大学（SJTU） | [`sjtuthesis`](https://github.com/sjtug/SJTUThesis)（`sjtutex`） | TeX Live 内置 | 博士（默认）、硕士、本科 | 需在 TeX Live 中安装 `sjtutex`；支持中文与英文 |
| [`sysu`](https://github.com/wanghao9610/STORY/tree/sysu) | 中山大学（SYSU） | [`sysuthesis`](https://github.com/SYSU-SCC/sysu-thesis) v2.1.1 | 仓库内置（`manus/stys/sysuthesis/`） | 博士（默认）、硕士、本科 | 支持中文与英文；GPL-3.0-or-later / LPPL-1.3c+ |
| [`thu`](https://github.com/wanghao9610/STORY/tree/thu) | 清华大学（THU） | [`thuthesis`](https://github.com/tuna/thuthesis) | TeX Live 内置 | 博士（默认）、硕士、本科、博士后 | 支持中文与英文 |
| [`ucas`](https://github.com/wanghao9610/STORY/tree/ucas) | 中国科学院大学（UCAS） | [`ucasthesis`](https://github.com/mohuangrui/ucasthesis) | 仓库内置（`manus/stys/ucasthesis/`） | 博士（默认）、硕士、本科、博士后 | 在 `degree/profile.tex` 中通过 `degree-mode` 切换学位层级 |
| [`ustc`](https://github.com/wanghao9610/STORY/tree/ustc) | 中国科学技术大学（USTC） | [`ustcthesis`](https://github.com/ustctug/ustcthesis) v5.1.1 | 仓库内置（`manus/stys/ustcthesis/`） | 博士（默认）、硕士、本科 | 支持中文、英文与盲审模式 |
| [`whu`](https://github.com/wanghao9610/STORY/tree/whu) | 武汉大学（WHU） | [`whu-thesis`](https://github.com/whutug/whu-thesis) v2.4.0 | 仓库内置（`manus/stys/whuthesis/`） | 博士（默认）、硕士、本科 | 支持学术学位与专业学位研究生类型 |
| [`xjtu`](https://github.com/wanghao9610/STORY/tree/xjtu) | 西安交通大学（XJTU） | [`XJTU-thesis`](https://github.com/obster-y/XJTU-thesis) v1.2.4 | 仓库内置（`manus/stys/xjtuthesis/`） | 博士（默认）、硕士、本科* | *上游本科支持尚不完整；使用前请核对 `TEMPLATE.md` 与最新校方规范 |
| [`zju`](https://github.com/wanghao9610/STORY/tree/zju) | 浙江大学（ZJU） | [`zjuthesis`](https://github.com/TheNetAdmin/zjuthesis) v10.0.1 | 仓库内置（`manus/stys/zjuthesis/`） | 博士（默认）、硕士、本科 | 支持中文、英文、毕业设计与盲审模式 |

**方式一：直接克隆指定高校分支（推荐用于新建学位论文）。** 把 `<branch>` 替换为上表中的分支名（例如 `thu`、`pku`、`sjtu`、`zju`），再按同样步骤脱离上游成为你自己的学位论文仓库：

```bash
git clone -b <branch> --single-branch https://github.com/wanghao9610/STORY
cd STORY
rm -rf .git
rm -rf .github        # 上游维护者 CI；除非维护 STORY fork，否则删除。
cd ..
mv STORY YOUR_THESIS_NAME
cd YOUR_THESIS_NAME
git init
git add .
git commit -m "First commit."
```

在 GitHub 网页端，也可以直接通过左上角分支下拉菜单浏览或下载对应高校分支；若使用 GitHub 的 **Use this template** 创建仓库，勾选 **Include all branches** 后即可在本地执行 `git switch <branch>` 切换到对应高校分支。

**方式二：在已克隆的 STORY 仓库中切换分支（脱离 `.git` 之前）。** 如果你已经克隆了 `main` 分支，想切换到某个高校分支或在不同高校之间切换：

```bash
# 已拉取全部分支时，直接切换
git switch <branch>            # 例如：git switch thu（旧版 Git 可用 git checkout thu）

# 若本地尚未拉取目标分支（例如之前用了 --single-branch）
git fetch origin <branch>:<branch>
git switch <branch>

# 切回通用无学校绑定模板
git switch main
```

**切换分支后的配置、构建与更新说明：**

- **先阅读该分支根目录的 `TEMPLATE.md`：** 每个高校分支都配有专属 `TEMPLATE.md`，说明学位层级切换（13 个分支均默认博士，切换后请同步更新 `degree/profile.tex` 中的 `% degree_level:`）、中英文/盲审/字体/参考文献切换、学校专属 `\storyunivsetup{...}` 字段以及 TeX Live 依赖。其中 7 个 TeX Live 内置分支需确保已安装对应宏包（`scheme-full` 或 `tlmgr install <宏包名>`），6 个仓库内置分支已将上游模板收编在 `manus/stys/` 下。
- **构建与检查：** 与 `main` 完全相同，直接运行 `bash execs/run.sh` 和 `bash execs/scpts/lint.sh`；`manus/main.tex` 首行的 `% !TeX program = xelatex` 会自动选用 XeLaTeX。
- **安全同步后续 STORY 工作流更新：** 基于任意高校分支创建的学位论文实例，日后仍可随时运行 `bash execs/update.sh` 从 `main` 同步工作流、skill、hook 与脚本更新，更新器绝不会覆盖 `manus/`、`degree/` 或 `TEMPLATE.md`。（注意：`execs/update.sh --adopt` 用于把 STORY 工作流骨架装入*已有的*学位论文仓库并保留其原有模板；如需从零使用上表中的高校模板，请直接克隆或切换到对应高校分支。）
- **归档前核对最新校方规范：** 社区维护的上游 LaTeX 模板可能滞后于学校最新格式修订，定稿归档前请务必以学校/研究生院正式文件为准核对并记录到 `degree/requirements.md`。

## 快速开始

### 1. 创建学位论文仓库

使用 GitHub 模板功能，或克隆后让副本脱离上游——一部学位论文，一个仓库：

```bash
git clone https://github.com/wanghao9610/STORY
cd STORY
rm -rf .git
rm -rf .github        # 上游维护者 CI；它检查 STORY 生成的 harness 镜像。
cd ..
mv STORY YOUR_THESIS_NAME
cd YOUR_THESIS_NAME
git init
git add .
git commit -m "First commit."
```

如需直接使用 13 个已适配的高校模板分支而非通用 `main` 分支，请在克隆时加上 `-b <branch>`（例如 `git clone -b thu --single-branch https://github.com/wanghao9610/STORY`），或在使用 **Use this template** 时勾选 **Include all branches** 后切换分支；完整高校列表与切换命令见[高校模板分支](#高校模板分支)。

如果使用 GitHub 的 **Use this template** 功能，新仓库已经有自己的 Git 历史；除非你打算维护 STORY fork，否则应删除 `.github/`。上游 workflow 检查的是 STORY 的共享 skill 源、六棵生成 skill 树、harness 集成和文档，而不是一部具体学位论文的内容。

### 1b. 或者接入已有学位论文仓库

如果草稿已经开工——例如 Overleaf 导出、可工作的 LaTeX 树、多年积累的章节，或正文里已有结果——应把 STORY 骨架装进现有仓库，而不是把已有内容搬进全新克隆。在现有仓库根目录运行：

```bash
curl -fsSL https://raw.githubusercontent.com/wanghao9610/STORY/main/execs/update.sh -o /tmp/story-update.sh
bash /tmp/story-update.sh --adopt
```

接入不会覆盖任何已有路径：它只复制缺失文件，并报告保留了什么。加上 `--harnesses claude`——或从 `agy`（Antigravity）、`claude`、`codex`、`cursor`、`devin`、`dsh`、`kimi`、`pi`、`qwen` 中任选多个并用逗号分隔——即可只安装实际使用的 agent 树。随后调用 `story-proj-adopt`；它会盘点草稿，在映射层级相关材料前请你确认学位层级，请你先提交一次并记录该 commit，在文件映射或入口文件改变前征求确认，复制而不是移动原始源文件，把已有但无来源的陈述记录为审计工作，并验证接入后的构建。它不会填写 `degree/requirements.md` 或学位档案的其余部分：这些由你填写。基于学校 class 的草稿会把该 class 保留在 `manus/stys/`；只有当入口文件加载 STORY 的 class 时，lint 才检查 `zh` class 选项与 `% dissertation_language` 是否一致；换用其他 class 时，它只在日志中说明未检查该 class 的语言选项，不给出警告。

### 2. 配置本地运行环境和学位档案

复制本地配置：

```bash
cp .env.example .env
```

```dotenv
# 可选的默认证据仓库；额外仓库通过 --source 导入。
RESEARCH_HOME=

# 默认学位论文入口，相对于仓库根目录。
STORY_MAIN=manus/main.tex

# pdflatex | xelatex | lualatex；留空先遵循入口文件，再回退到 pdflatex。
LATEX_ENGINE=

# execs/update.sh 维护的上游模板与 harness 树。
STORY_REPOSITORY=https://github.com/wanghao9610/STORY.git
STORY_HARNESSES=all

# 工作流交互程度，以及 Markdown/回复语言。
INVOLVE=medium
STORY_LANG=

# 可选的无头 Chrome 路径与自定义图字体目录（.ttf/.otf）。
CHROME=
FIG_FONTS_DIR=
```

`.env` 已被 Git 忽略：

- **`CHROME` 与 `FIG_FONTS_DIR`：** `story-figs-designer` 中 `fig_render.pl` 的可选覆写项（`CHROME` 指定用于 HTML/SVG 矢量 PDF 渲染和接触表的 Chrome/Chromium 可执行路径；`FIG_FONTS_DIR` 提供由纯 Perl 自动注入 `@font-face` 的自定义 `.ttf`/`.otf` 字体目录，切勿在 `manus/figs/srcs/` 下直接放置 `fonts/` 目录）。

- **`STORY_MAIN` 与 `LATEX_ENGINE`：** `STORY_MAIN` 为构建与 lint 选择默认入口（单次命令中的 `--main` 优先）。`LATEX_ENGINE` 留空时遵循入口文件的 `% !TeX program` 行；当 `--main` 显式指向非默认入口（例如答辩演示文稿）时，该文件的 `% !TeX program` 优先于 `.env` 中的 `LATEX_ENGINE`（`--engine` 优先级最高）。
- **`INVOLVE=low|medium|high`：** 决定 skill 在你已给出的授权范围内，对尚未决定的裁量事项询问多少（`low` 采用推荐稳妥选项并说明；`medium` 按各 skill 写明的方式询问；`high` 对每个有影响的选择单独询问）。已有批准在其范围内持续有效；状态、审计或模拟评审请求绝不接着启动写入型 skill。任何参与度都不会跳过确认点（[规约 §7](docs/mds/story-workflow/writing-workflow-conventions.md#7-interaction-language-and-provenance)，英文）或 `AGENTS.md` §1 规定须先询问的选择（论文整体论证、章节边界、归属、出版物复用或学位要求）。
- **单次 `involve=<level>` 与 hook：** 单次调用中的 `involve=<level>` token 覆盖该次运行的参与度；在 Claude Code、Antigravity、Codex 与 Qwen Code 中，权限 hook 也会从会话 transcript 读取最近一次输入的 `/story*`、`/swarm` 或 `/teamwork` token（含单前置包装如 `/swarm /story-auto ...`），Devin 则通过 `UserPromptSubmit`（`story_involve_record.sh`）记录，并在后续不带 `involve=` 的命令时回落到 `.env`。在 `low` 下，hook 自动放行安全的项目内编辑（以及 Claude Code 与 Devin 中红线之外的 shell 命令），而写入 `mates/`、`degree/`、`miles/*/feedback/`、`.env`、`.git/`、根目录点目录或仓库根外路径在任何参与度下都保留提示（见 [Hook 与权限](#hook-与权限)）。
- **`STORY_LANG=en|zh`：** 控制回复与新写入 Markdown 的语言，除非对话中另有明确要求；留空时跟随你自己消息所用语言，已有文件从不静默翻译。面向评阅人、委员会或学校的文本遵循里程碑或 `degree/requirements.md` 记录的语言，否则使用手稿语言。

随后，只依据正式且经作者确认的记录填写 `degree/profile.tex`、`degree/requirements.md` 和 `degree/committee.md`（`% degree_level:` 与 `% dissertation_language:` 出厂均留空，待确认后填写）。你可以直接编辑，也可以在对话中提供已确认的事实与来源，让 `/story` 或上游 skill 展示精确改动并在你确认后代为写入。未知值保持为空；不得根据论文题名或学位名称推断学位层级。

### 3. 路径 A：导入已有研究

为每个来源选择一个稳定 slug 后分别导入：

```bash
bash execs/scpts/import.sh --source ../my-star-project --slug project-a
bash execs/scpts/import.sh --source ../my-stage-paper --slug paper-a
bash execs/scpts/import.sh --source ../earlier-story --slug prior-thesis
```

`import.sh` 能识别 STAR、STAGE、STORY 和结构化通用仓库；它以原子方式将与写作相关的材料（含数据、表格、图表与摘要结果）复制到 `mates/<slug>/`，在 `mates/MANIFEST.md` 中记录来源类型、来源路径（位于 `RESEARCH_HOME` 下时以可移植的 `$RESEARCH_HOME/<rel>` 保存）、来源 commit、SHA-256 指纹、导入日期和覆盖范围，并在刷新时输出逐文件 `added` / `updated` / `unchanged` 变更清单，同时保留整理过的 `covers:` 与作者确认的 `pinned: <commit>` 行。省略 `--source` 时使用 `RESEARCH_HOME`。检查漂移、核验完整性、登记人工材料或反查论断影响：

```bash
bash execs/scpts/import.sh --diff --source ../my-star-project --slug project-a
bash execs/scpts/import.sh --check
bash execs/scpts/import.sh --impact mates/project-a/wkdrs/results/results.md
```

- `--diff` 逐文件报告 `stale`（来源已变化）、`new upstream`（尚未快照）与 `removed upstream`（来源已删除）；存在 `stale` 或 `new upstream` 时以 `2` 退出，否则以 `0` 退出，出错时以 `1` 退出。
- `--check` 校验 `mates/MANIFEST.md` 中的全部 SHA-256（`ok`/`tampered`/`missing`/`unregistered`），区分本地篡改与上游陈旧，并在上游前进时把作者确认的 `- pinned: <commit>` 条目标记为 `pinned (upstream diverged)`。
- `--register --path <file>...` 以原子方式把人工材料登记到 `mates/manual/` 与 `mates/MANIFEST.md`；`--impact <mates-path>...` 反查所有引用这些文件的 `notes/claims.md` 行与 `manus/` 中的 `% src:` 锚点；`--force` 用于在明确确认后覆写本地修改过的快照。
- 导入证据只能单向流动：在上游修正后重新导入，绝不就地修改快照。

### 4. 路径 B：登记独立证据

如果学位论文没有 STAR 或 STAGE 来源仓库，先把已提供的结果、报告、表格或其他研究材料保留在其来源路径，再调用 `story-evid-curator register path=<file>`；一次运行可以登记一批文件。curator 会先记录来源、所有者、日期和覆盖范围，再把材料复制到 `mates/manual/`，并在 `mates/MANIFEST.md` 中登记指纹。没有 manifest 条目的文件不是证据。修正后的材料应成为新的登记记录，绝不能在原位置静默修改。

两条路径可以混用。只要每个来源都有独立命名空间，并且作者署名边界保持清楚，同一部学位论文可以同时接入多个研究项目、已发表论文、协作记录和人工证据。

### 5. 构建与检查

```bash
bash execs/run.sh
bash execs/scpts/lint.sh
bash execs/scpts/fmt.sh --check
```

- **`execs/run.sh`** 调用 `latexmk` 在 `wkdrs/builds/` 中源目录外构建（`manus/` 之外的入口文件，如答辩演示文稿，构建到其旁被 git 忽略的 `.build/`），自动为 `stys//` 配置递归 `TEXINPUTS`/`BSTINPUTS`，支持 `--main`、`--outdir` 与 `--engine`，并在 `pdfinfo` 可用时打印 PDF 路径与页数。
- **`execs/scpts/lint.sh`** 默认先构建（`--no-build` 复用上次构建；`--outdir` 指定构建目录；`--deposit` 执行完整的确定性归档门控预检）。每次运行都以 `Result:` 行结尾：
  - **硬失败：** 构建失败、未定义或重复定义的标签/引用、BibTeX/Biber 错误、可见 `\todo` 标记（按 TeX 规则读取，跳过 verbatim 环境与未接线的 `retired` 章节）、`manus/` 下不可读/UTF-16/UTF-32 `.tex` 文件或坏软链、不可读的 `degree/profile.tex`、非法或冲突的学位元数据、非法的 `milestone.yml` 或台账状态值、篡改/缺失/未登记的 `mates/` 条目，以及超出已确认的 `max_pages` 上限（取非 supervision 的 `status: active` 里程碑，否则取 `degree/profile.tex`）。
  - **警告：** 标题页占位符、STORY class 下未设置或不一致的 `dissertation_language`、未设置的 `degree_level`、`degree/requirements.md` 未勾选条目、未接线或顺序错位的章节 `\input`、不合 §5 的文件名、PDF 过期（活跃输入比 PDF 更新）、overfull box、缺失字符、格式漂移（英文），以及建议性公式化正文模式（即使在 `LC_ALL=C` 下仍按 UTF-8 检查中文，且绝不作为 AI 创作的证明）。
- **全新克隆首次运行的正常告警（Day 1）：** 在全新克隆上运行 `bash execs/scpts/lint.sh` 会以 `0` 退出（`Result: pass with ... warning(s)`）。在确认学校事实前，以下四类警告属于正常开局状态：未设置的 `degree_level`、未设置的 `dissertation_language`、`degree/profile.tex` 中的标题页占位符，以及 `degree/requirements.md` 中 18 条未解决项。起草期间因 `\todo{...}` 导致的 lint 报红同样是预期状态，只阻塞归档，不阻塞起草。
- **`execs/scpts/fmt.sh`** 使用 `.latexindent.yaml` 在不改变排版文本的前提下让英文正文保持一句一行：逐字节保留 `verbatim`/`Verbatim`/`lstlisting`/`minted`/`alltt` 环境、保护手动断行的中文段落、跳过 `manus/stys/`、`manus/figs/srcs/` 与 `miles/*/template/`，并拒绝任何会改变排版文本的改写（以 `2` 退出且不改文件）。可用 `fmt.sh --check-equiv <orig> <new>` 校验仅加注释/锚点的修改（如 `story-chap-drafter trace`）；中文正文请手动保持一句一行。

### 6. 启动学位论文工作流

即使不使用 AI harness，仓库结构与脚本也能独立工作。使用工作流 skill 时，从最符合当前论文状态的一项开始：

| 当前状态 | 从这里开始 |
| --- | --- |
| 已有草稿或 Overleaf 导出 | `story-proj-adopt` |
| 新仓库，来源研究已经准备好 | `story-evid-curator` |
| 证据已登记，但论文中心论点仍不清楚 | `story-syns-coach` |
| 论点与贡献已确认，但章节尚未规划 | `story-outl-planner` |
| 不确定哪些部分已初始化或被阻塞 | `story-flow-status` |

准确的命令前缀取决于 harness：Codex 使用 `$story-*`；Antigravity、Claude Code、Cursor、Devin、Pi 与 Qwen Code 使用 `/story-*`；DSH 与 Kimi Code 使用 `/skill:story-*`。通用 `$story` 或 `/story` 分流器接收自然语言请求并选择一个工作流；其中六个标有 † 的论文级或里程碑 skill 绝不会由通用分流器自行启动（它会征求显式确认、给出准确命令并等待）。输入 `/story-auto <目标>`（Codex 中为 `$story-auto`）即给出显式目标运行授权，允许跨多步启动达成目标所需的全部十六个 skill——包括六个标 † 的 skill——同时完整保留所有确认点、`AGENTS.md` §1 须先询问的选择与安全边界。

## 写作工作流

十六个 skill 组成一条流水线，而不是一套固定不变的顺序。始终使用拥有目标产物的最小 skill。每个 skill 都会先加载共享工作流规范。
每个 skill 完成后，报告都以唯一一行 `下一步：` 交接结束：按[规约 §8（Completion handoff）](docs/mds/story-workflow/writing-workflow-conventions.md#completion-handoff)（英文）的流水线顺序，指出负责最早剩余关口的 skill 及具体目标或命令；若只能由作者解除关口，则写明作者行动；若请求的工作流已经完成，则写 `下一步：无——请求的工作流已完成。`该交接只建议接下来如何做，不会静默启动另一个 skill。

<div align="center">
  <img src="docs/srcs/story-writing-workflow.png" alt="STORY 学位论文工作流：十五个 skill 的调用顺序与一个横向通读的 skill、各自写出什么，以及起草循环与修改回流如何闭合" width="100%">
</div>

| Skill | 适用情形 | 主要产物 |
| --- | --- | --- |
| `story-proj-adopt` † | 已有学位论文或 Overleaf 导出需要安全接入 STORY | `notes/adopt.md`、复制并映射后的源文件、无来源论断积压 |
| `story-evid-curator` | 需要导入、登记、刷新或完整性检查证据 | `mates/`、`mates/MANIFEST.md` |
| `story-syns-coach` † | 需要确认论文问题、中心论点、研究问题、主线或贡献 | `notes/story.md`、`contributions.md`、`publications.md`、`claims.md` |
| `story-outl-planner` † | 已确认的论文总叙事需要转化为章节结构 | 带章节简报的 `notes/outline.md`、`notation.md`、尚无文件的章节的骨架 |
| `story-chap-drafter` | 一个章节或一份前置/后置部分文件需要以作者的学术声音依据证据起草或修改；`trace` 只补充缺失的来源锚点，不重写正文 | 一个 `manus/chaps/`、`manus/fronts/` 或 `manus/backs/` 文件及同步台账 |
| `story-tabs-builder` | 需要一张结果、比较、映射或综合表格 | `manus/tabs/<owner>_<slug>.tex`（`references/table-design.md`、`degree/requirements.md` 优先、每数据行 `% src:`、可选 `fig_render.pl table` 预览） |
| `story-figs-designer` | 需要规划视觉体系（`plan`）或制作/精修图（`explore`/`refine`/`proof`/`harmonize`） | `manus/figs/<owner>_<slug>.tex`、`figs/srcs/` 下可编辑源文件（`.html`/`.py`/TikZ 等）与 `.map.md`、`notes/style.md` `## Visual`、`fig_render.pl`/`fig_check.pl`/`audit_figs.pl` |
| `story-refs-curator` | 需要添加、核验、阅读、去重或定位一项来源 | 参考文献条目与 `notes/refs/` 阅读笔记 |
| `story-copy-editor` | 一个章节、一份前置/后置部分文件或整篇论文（`full`）需要润色作者声音、公式化表达、术语、衔接、重复或符号一致性 | 手稿修改、报告、建议性的 `tasks/prose.md` 或 `notes/style.md` |
| `story-clms-auditor` | 数值、比较和学位贡献论断需要可追溯性检查，或某个数字看起来有误 | 论断与贡献状态、可重新生成的报告、`tasks/audits.md` 中的条目 |
| `story-cite-auditor` | 引用键、文献断言和参考文献条目规范性需要检查 | 引用报告与 `tasks/audits.md` 中的条目 |
| `story-exam-reviewer` | 需要适合当前学位层级的模拟评阅人或委员会评审 | `miles/<slug>/simulations/SIM_EXAM_<date>.md`；没有指定或当前里程碑时为 `wkdrs/reports/SIM_EXAM_<date>.md` |
| `story-revs-resolver` † | 收到导师、委员会、评阅人、答辩、修改或归档反馈，或收到正式结果 | 逐点台账、回复、`tasks/<slug>_promises.md` 中的承诺、正式结果的 RECORD |
| `story-defn-builder` † | 适用的预答辩或答辩需要叙事与演示文稿 | `miles/<slug>/materials/` 下的答辩计划和可编辑演示文稿源文件 |
| `story-depo-packer` † | 一个具名归档里程碑已经可以预检和冻结 | 关口报告、归档包、带校验和与源 commit 的 RECORD、可选本地冻结 tag |
| `story-flow-status` | 不清楚下一步做什么 | 只读状态报告与唯一下一步行动 |

slug 为缩写：`proj` 项目（project），`evid` 证据（evidence），`syns` 综合（synthesis），`outl` 提纲（outline），`chap` 章节（chapter），`tabs` 表格（tables），`figs` 图（figures），`refs` 参考文献（references），`clms` 论断（claims），`cite` 引用（citations），`exam` 评审（examination），`revs` 评审意见（reviews），`defn` 答辩（defense），`depo` 归档（deposit），`flow` 工作流（workflow）。

标有 † 的六个 skill 控制论文总论点、章节边界、学校里程碑或最终定稿。通用 `/story` 分流器绝不自行启动它们：它会征求显式确认、给出准确命令并等待。输入 `/story-auto <目标>` 是作者给出的显式授权，允许目标运行启动达成该目标所需的全部十六个 skill——包括这六个（每个经一行预告后派发子代理执行，记录决策日志并维护按目标问答台账）——同时每个确认点与 `AGENTS.md` §1 须先询问的选择照样询问并等待。这条边界防止 agent 静默改变论文中心论点、整体结构、反馈立场、答辩或归档状态。

章节起草、润色、模拟评审和 lint 共用写作工作流规范 §5 的[学术自然写作契约](docs/mds/story-workflow/writing-workflow-conventions.md#human-writing-contract)（英文）。该契约把 Humanizer 模式适配到学术正文，同时保留证据、限定、术语和经作者确认的声音；它不会依据孤立词语或标点判断作者身份。

## 从研究到归档的路径

常见路径如下：

1. **建立论文实例**——克隆 STORY 或运行 `update.sh --adopt`；依据正式记录确认 `degree/profile.tex`。
2. **整理证据**——分别导入 STAR、STAGE、STORY 或通用仓库，并登记人工材料；每份证据文件都获得指纹。
3. **塑造学位论文**——`story-syns-coach` 把研究历史组织成一个适合当前学位层级的问题、中心论点、研究主线、研究问题、贡献、出版/复用映射和候选论断。
4. **规划章节**——作者把总叙事定稿后，`story-outl-planner` 为每一章（包括已起草的章节）映射目的、研究问题、贡献、论断、证据、视觉材料、依赖和退出条件。
5. **建立文献基础**——`story-refs-curator` 核验书目身份，阅读承载论断的来源，并在 `notes/refs/` 下创建可检查的笔记。
6. **逐章起草**——`story-chap-drafter` 依据已确认简报和证据写作；`story-tabs-builder`（遵循 `references/table-design.md` 与 `degree/requirements.md` 最高优先级）与 `story-figs-designer`（支持 `plan` → `notes/style.md` `## Visual`、可移植 HTML/SVG 或 Matplotlib `plot-kit.md`、位于 `wkdrs/figs_studio/` 的可选 `explore`/`refine`/`proof`/`harmonize` 工作室以及 `fig_check.pl` PDF/字体/重叠/`strays` 门控）创建可追溯视觉材料；同一次修改同步更新论断、符号与提纲记录。
7. **润色而不改动事实**——`story-copy-editor` 删除集中出现的公式化表达，统一术语、作者声音、衔接与跨章节综合，通过 `check_conservation.pl` 证明受保护内容完全守恒，并用 `style_metrics.pl` 测量中英文风格指标及 `Never`/符号规范合规性。
8. **审计**——`story-clms-auditor` 追溯数值和贡献论断；`story-cite-auditor` 检查引用键、书目卫生与文献断言（`cite_check.pl scan` 配合 `.agents/scripts/refs.sh --scan`）。失败项成为 `tasks/audits.md` 中未勾选的条目（仅由负责审计的 skill 在复审通过时勾选），全文审计新鲜度通过 `inputs_sha256` 快照确定性绑定（`audit_inputs.pl` / `cite_check.pl` 校验 `wkdrs/reports/{CLAIMS,CITES}_*.md`）。
9. **评审与修改**——`story-exam-reviewer` 模拟适用于当前学位层级的评审；收到的反馈在 `feedback/` 下保持不变；`story-revs-resolver` 维护工作台账 `response/ledger.md`（点号 `R001` 起）与正式回复信 `response/reply_<date>.md`，记录正式结果，并在开启修改里程碑前先询问。
10. **准备答辩**——培养项目确认要求答辩时，`story-defn-builder` 依据已核验论断以及已确认时长和格式规则创建叙事、问答库与可编辑演示文稿，并用 `fig_check.pl --floor 14 --sources` 校验重绘演示图、用 `fig_render.pl pages` 检查整体视觉节奏。
11. **打包并冻结归档**——`story-depo-packer` 通过 `bash execs/scpts/lint.sh --deposit` 执行全部确定性预检（含由 `audit_inputs.pl` 与 `cite_check.pl` 验证的关口 5 `inputs_sha256` 检查，以及关口 1 的 `pdffonts` 全嵌与零 Type 3 字体检查），并结合升级版 `audit_figs.pl`（全图 PDF/字体/重叠/`strays` 硬门控）、可选 `fig_render.pl pages` 抽检核验[规约 §6（Deposit gates）](docs/mds/story-workflow/writing-workflow-conventions.md#deposit-gates)（英文）中的其余关口，再生成本地归档包与带校验和的 RECORD。它绝不代替作者提交 commit、上传或递交，只有在你确认后才给记录的 commit 打 tag。

任何阶段都可以运行 `story-flow-status`。其收集脚本（`scan.sh`，默认输出高密度摘要，`--verbose` 输出原文）汇报学位档案、证据完整性（`ok`、`tampered`、`missing`、`unregistered`）、各台账状态计数、文献阅读笔记覆盖率、全篇论断与引用审计的 `inputs_sha256` 新鲜度（`audit_inputs.pl` 与 `cite_check.pl`）、委员会确认情况、当前里程碑与 `response/ledger.md` 处置分布、阻塞/建议任务、可见 `\todo` 数量、构建是否最新，以及完整的 `lint.sh --no-build` 诊断，然后只推荐一个下一步行动。

## 证据、归属与论断记录表

三份台账让学位论文保持可答辩：

**A. 证据只能单向流动。** 只有 `mates/MANIFEST.md` 保存了匹配的指纹和来源后，一个文件才成为证据：

```markdown
## project-a/wkdrs/results/results.md
- source-type: star
- source: /path/to/project-a/wkdrs/results/results.md
- source-commit: 3f2a91c
- sha256: 8a31...
- imported: 2026-08-23
- covers: imported thesis evidence
```

随后，`manus/` 中每个定量或比较性句子都必须有邻近来源锚点，或论断记录表中的证据链接：

```tex
% src: mates/project-a/wkdrs/results/results.md#main-comparison
所提出方法把经确认的指标提高了……。
```

如果支持缺失，就写 `\todo{...}`。凭记忆、插值或看起来合理的数值不构成第三种选择。

**B. 论断记录表是枢纽。** `notes/claims.md` 使用 `ID | Claim | Contribution | Stated in | Evidence | Status | Notes`。论断 ID 保持稳定（`C001`、`C002`……）；其生命周期是 `proposed` → `drafted` → `verified`，并用 `unsourced`、`weakened`、`retired` 保存失败与决定，而不是删除历史。综合工作提出论断，章节陈述论断，审计核验论断，评审攻击的仍是同一行记录。

**C. 归属与证据相互独立。** `notes/contributions.md` 把学位贡献（`D001`、`D002`……）映射到研究问题、论断、证据、出版物、章节与归属。`notes/publications.md` 另外记录完整作者署名、候选人本人的贡献、复用材料、重叠及许可或政策状态。出版物不会自动成为学位贡献；证据具有指纹，也绝不意味着 STORY 可以把合作研究描述为候选人独立完成。

关于引用文献的断言遵守同样边界：元数据核验只能确认“这是哪篇论文”；内容核验表示已经阅读来源本身，并且 `notes/refs/` 能支持该断言。公开可访问也绝不等于获得复用许可。

## 学位里程碑

每个适用的开题、考核、中期检查、年度考核、预答辩、外审、答辩、修改轮、归档或学校专属事件，都有一个 `miles/<slug>/` 目录。STORY 不会仅仅因为其他学校或另一学位层级使用某个里程碑，就要求当前论文也创建它。

```text
miles/<slug>/
├── milestone.yml          # 经确认的类型、状态、日期、来源和限制
├── feedback/              # 收到的意见，原样保存
├── simulations/           # 生成的模拟评审（story-exam-reviewer）
├── response/              # 逐点工作台账（ledger.md，R001 起）与正式回复信 reply_<date>.md
├── materials/             # 适用的开题、评审或答辩材料
├── template/              # 原样保存的正式模板，从不重排格式
└── RECORD_<date>.md        # 冻结结果；status: completed 前必须存在
```

`milestone.yml` 的类型可以是 `proposal`、`review`、`midterm-review`、`annual-review`、`pre-defense`、`external-examination`、`defense`、`correction`、`deposit`、`supervision` 或 `other`；状态可以是 `planned`、`active`、`blocked`、`completed` 或 `cancelled`。`supervision` 是存放导师或合作者非正式反馈的常设 `miles/supervision/` 记录：它从不是当前里程碑，不需要 RECORD，只以自己的承诺为关口。日期、页数限制、正式名称和要求来源在确认前保持为空。

收到的反馈永远不在原处编辑。回复为每点记录 `accepted`、`completed`、`planned`、`disagreed` 或 `needs-author`，承诺的修改也会成为 `tasks/` 下的复选框。只有当 `story-depo-packer` 报告[规约 §6（Deposit gates）](docs/mds/story-workflow/writing-workflow-conventions.md#deposit-gates)（英文）中的每个关口都通过时，归档才算就绪。

## Agent harness

各 harness 树共用一个事实源。中立 skill 位于 `.agents/skills/`；共享请求名册位于 `.agents/commands/story.md`，目标运行流程位于同目录的 `story-auto.md`；每个 harness 只拥有其运行时需要的 frontmatter、prompt、hook、设置和命令适配器。

| Harness | Skill 入口 | 项目设置 |
| --- | --- | --- |
| Antigravity | 来自 `.agents/skills/` 的 `/story-*`；通用 `/story` 与 `/story-auto` 包装 skill（`AGENTS.md` §7 显式约束 6 个 `†` 技能） | 自动加载 `.agents/hooks.json` 与 `.agents/skills.json` |
| Codex | `$story-*`；通用 `$story` 与 `$story-auto` 插件 | 用 `/hooks` 批准 `.codex/hooks.json`；按下文安装插件 |
| Claude Code | `/story-*`；通用 `/story` 与 `/story-auto` | 自动加载 `.claude/settings.json` |
| Cursor | `/story-*`；通用 `/story` 与 `/story-auto` | 自动加载 `.cursor/hooks.json` 与规则 |
| Devin | 来自 `.agents/skills/` 的 `/story-*`；通用 `/story` 与 `/story-auto` 包装 skill | 自动加载 `.devin/hooks.v1.json`、`.devin/config.json` 与规则 |
| DeepSeek Harness | `/skill:story-*`；通用 `/story` 与 `/story-auto` | 安装 `.dsh/commands/story`；每台机器运行一次 `bash .dsh/hooks/install.sh` |
| Kimi Code | `/skill:story-*`；通用 `/story` 与 `/story-auto` | 安装 `.kimi-code/plugins/story`；每台机器运行一次 `bash .kimi-code/hooks/install.sh` |
| Pi | `/story-*` prompt；通用 `/story` 与 `/story-auto` | 信任项目后才会加载 `.pi/extensions/` |
| Qwen Code | `/story-*`；通用 `/story` 与 `/story-auto` | 自动加载 `.qwen/settings.json` |

在仓库根目录安装一次 Codex 仓库内分流器，然后新开会话：

```bash
codex plugin marketplace add .
codex plugin add story@story
```

对于 Kimi Code，从仓库根目录启动后在输入框运行；也可以用 `/new` 代替 `/reload`：

```text
/plugins install ./.kimi-code/plugins/story
/reload
```

对于 DSH，把命令 bundle 安装进每个 profile，再重启该 profile：

```bash
dsh plugin --profile YOUR_PROFILE add ./.dsh/commands/story
dsh --profile YOUR_PROFILE --dump-config
```

不带请求的 `$story` 或 `/story` 显示学位论文状态，也可以传入自然语言请求，例如 `审计第 3 章的论断`。所有包装器都从同一份名册分流。

想让 agent 朝一个目标一直推进时，使用 `/story-auto <目标>`（Codex 中为 `$story-auto`；Kimi Code 的显式写法是 `/skill:story-auto`），例如 `/story-auto 第 3 章起草完成并通过审计 involve=low`。输入该命令即你的显式授权，允许目标运行先运行 `story-flow-status`，再接着启动达成目标所需的全部十六个 skill——包括六个仅限显式调用（`†`）的 skill（每次先一行预告匹配项与目标，再派发一个子代理完整读取其归属当前 harness 的 `SKILL.md` 并携带已解析的 `involve=` token，在决策记录中写入 `what matched -> what ran -> what it wrote`，并在多轮对话 skill 重启间维护按目标问答台账）——直到目标的检查通过，并自带四重防护：循环前做 `git status --porcelain` 脏台账快照（拒绝覆写作者已有未提交共享台账或目标文件）、只读/审计/评审目标守卫（绝不启动写入型后继）、`inputs_sha256` / `MANIFEST.md` 新鲜度跳过机制，以及起草章节前先批处理就绪的同章图表，同时对每个 `(skill, target, mode, trigger)` 设最多启动 2 次上限。遇到只有你能解除的关口或越权操作时，它停下并交回所需作者行动。确认点和 `AGENTS.md` §1 规定须先询问的选择，在任何参与度下仍交给你决定（无头运行时原样报告问题并停下）。被启动的写入型 skill 各自保留显式路径提交步骤（绝不触碰运行前已脏文件）；`story-auto` 本身从不自行提交、推送、上传、递交、打 tag、向 `mates/` 导入或刷新证据、虚构学校/学位事实（`degree/`、`milestone.yml`）、写入或改写 `miles/*/feedback/`、在 `story-depo-packer` 通过 `lint.sh --deposit` 之外宣布归档就绪，也不等待 lint 变绿。参与度取你敲下的 `involve=` token，否则取 `.env` 中的 `INVOLVE`。规则见[写作工作流规范 §8（Goal runs）](docs/mds/story-workflow/writing-workflow-conventions.md#goal-runs)（英文）；所有 harness 读取同一份流程 `.agents/commands/story-auto.md`。Codex 和 Kimi Code 都在安装时复制插件，因此已安装的插件要重新安装一次，才能用上 `/story-auto` 以及插件之后的任何改动。在 Codex 中运行 `codex plugin remove story@story`，再运行 `codex plugin add story@story`，然后新开会话；在 Kimi Code 中把上面的插件安装命令再执行一次。

STORY 同时以零新增斜杠命令的方式被动适配原生多 Agent 模式——Antigravity 的 `/swarm`、`/teamwork` 与按需内联 `run_workflow`、Claude Code Agent Teams、Codex multi-agent、Kimi Code `AgentSwarm`、Pi `story_subagent`（`tasks[]`/`chain[]`），以及 Cursor、Devin、DSH 与 Qwen Code 的单层子代理。八个天然可并行的 skill（`story-chap-drafter`、`story-tabs-builder`、`story-figs-designer`、`story-refs-curator`、`story-copy-editor`、`story-clms-auditor`、`story-cite-auditor`、`story-exam-reviewer`）与 `/story-auto` 可按互斥章节、图表、文献批次或只读审计范围并行推进，同时让团队拓扑与内部讨论完全自由并守住五条硬边界（[规约 §8](docs/mds/story-workflow/writing-workflow-conventions.md#delegation-and-collaborative-multi-agent-sessions) 与 [§11](docs/mds/story-workflow/writing-workflow-conventions.md#multi-agent-adapters)，英文）：skill 作为结果契约、默认在主工作区按互斥文件并行（临时隔离工作区销毁前须合回并通过 `run.sh` + `lint.sh`）、共享台账（`notes/*`、活跃入口文件、`reference.bib`、`degree/`、`milestone.yml`、`tasks/*`、`.story/memory/`）与 Git 提交归协调者单写且 `mates/` 只读、`miles/*/feedback/` 不可变、审计与模拟评审对起草上下文保持盲审隔离，且多 Agent 模式绝不自动扩大 `†` 技能、确认点或归档关口 1–8 的权限。在 Antigravity（`agy 1.6.2+`）上，`invoke_subagent` 严格默认 `Model: "inherit"`，仅在作者明确要求时使用当前会话 `Model` 枚举中已启用的 Gemini 模型（未列出时严格回退 `inherit`，且子会话通过自身 `SessionStart` `--resolve` 记录实际 slug `model_id`）；`run_workflow` 保持四档内置层级（`inherit`、`flash_lite`、`flash`、`pro`），而 `/swarm` 支持通过 `swarm(action="models", all=true)` 固定 worker 模型。

Claude Code 以 `model: sonnet`、`effort: medium`、`context: fork` 与 `background: false` 运行 `story-flow-status`：生成的 `.claude/skills/story-flow-status/SKILL.md` 带有这些字段，因为只读的状态扫描所需的推理深度低于起草。其他 skill、其他 harness 都不带模型或 effort 设置；由哪个模型运行 skill、推理多深，由你的 harness 决定。

维护 STORY 本身时，应修改 `.agents/skills/` 与 `.agents/commands/` 下的中立内容，再运行 `bash .github/scripts/port.sh --write`；一般学位论文实例通过 `execs/update.sh` 获取这些文件。

### Hook 与权限

全部九个 harness 通过轻量适配器共享 `.agents/scripts/` 下统一的八脚本 Bash 3.2 / POSIX awk 核心（`json.awk`、`json.sh`、`shell_heredoc.sh`、`commit_guard.sh`、`bash_gate.sh`、`involve.sh`、`memory.sh`、`model_id.sh`，零 `jq` 且零 Python）：

- **会话启动与子代理 hook（全部 9 个 harness）：** 一个说明写入记忆文件 `model_id` 时应复制的模型 ID（[规约 §7](docs/mds/story-workflow/writing-workflow-conventions.md#7-interaction-language-and-provenance)；各 harness 适配细节见 [§11](docs/mds/story-workflow/writing-workflow-conventions.md#11-harness-adapters)，英文），另一个从 `.story/memory/` 的 frontmatter 生成并注入[项目记忆](#项目记忆)索引（兼容 CRLF）。Claude Code 同时在 `SubagentStart` 上触发二者；Pi 另外内置 `.pi/extensions/story-permission-gate.ts`、`.pi/extensions/story-questionnaire.ts`、`.pi/extensions/story-subagent/` 以及 `.pi/agents/` 下三个具名代理（`story-auditor`、`story-collector`、`story-implementer`）。Pi 内核与 STORY 都不提供计划模式：需要时请自行安装 Pi 官方的 `examples/extensions/plan-mode` 或同类扩展。
- **`story_commit_guard.sh`（全部 9 个 harness，任何参与度生效）：** 解包包装命令及其带参选项（`env`、`xargs`、`timeout`、`nice`、`sudo` 等，包括带引号赋值），拒绝全量或强制暂存（`:/.`、`:/*`、`./*`）、改写历史、强制分支操作（`branch -D`/`-f`/`-M`/`-C`）、整体丢弃未提交改动、强制推送（`+refspec`）、删除远程分支或 tag（`push -d`、`--delete`、`--prune` 或 `:dst`）、移动或删除 tag（对 `refs/tags/` 的 `update-ref` 或 `--stdin`），以及暂存文件或 `git commit -m ... <path>` 路径规格超过 10 MB 的提交（通过 `git cat-file --batch-check` 以 O(1) 批量校验）。Antigravity、Claude Code、Codex、Devin、DSH、Kimi Code 与 Qwen Code 在 `PreToolUse` 上运行，Cursor 在 `beforeShellExecution` 上运行，Pi 在 `tool_call` 事件上运行（超时/异常时 fail-closed，并传入 `ctx.cwd`）。
- **`story_involve_gate.sh`（Antigravity、Claude Code、Codex、Devin、Qwen Code）：** 在 `INVOLVE=low` 下自动放行安全的项目内编辑（同时归一化逻辑路径与软链解析后的物理根路径；Antigravity 覆盖 CLI 与 IDE 文件工具），并对 `mates/`、`degree/`、`miles/*/feedback/`、根目录点文件/点目录及经 `..` 越出项目的路径保留提示。Claude Code、Antigravity、Codex 与 Qwen Code 会从会话 transcript 读取最近一次输入的 `/story*`、`/swarm` 或 `/teamwork` `involve=` token（含单前置包装如 `/swarm /story-auto ...`，倒序分块缓存扫描），未指定时回退到 `.env`；Devin 通过 `UserPromptSubmit`（`story_involve_record.sh`）记录最近输入的 token，未记录时回退到 `.env`。在 Claude Code 中，agent 派发 skill 时传入的 token 只能提高参与度，不能降低。输入不带 `involve=` 的 STORY、`/swarm` 或 `/teamwork` 命令（如 `/story-flow-status`）即可恢复 `.env`。Cursor、DSH、Kimi Code 与 Pi 无编辑前权限提示 hook。
- **`story_bash_gate.sh`（Claude Code 与 Devin）：** 在 `INVOLVE=low` 下自动放行安全 shell 命令，但对以下红线保留提示：删除、`sudo`、磁盘/设备写入、包安装（含 `tlmgr`）、进程/服务/内核/计划任务控制、破坏性 `find`、`git push`/`clean`/`stash drop|clear`/整树 `restore|checkout`、强制 `mv`/`cp`、向外传输（`gh`、`scp`/`sftp`/`ftp`、`rclone`、远程 `rsync`，以及任意 `curl`/`wget` 上传，含 `-d`/`--data*`/POST/PUT/PATCH）、解释器内联写操作（`-c`/`-e`）、`'./*'` 通配 pathspec，以及写入/重定向/移动至 `mates/`（`bash execs/scpts/import.sh` 除外）、`degree/`、`miles/*/feedback/`、`.env`、`.git/`、根目录点目录（`.claude/`、`.devin/`、`.agents/`、`.story/` 等）或仓库根外路径。只读读取（`cat`、`grep`、`sed -n`）仍然放行；`story-evid-curator` 复制文件进 `mates/manual/` 前仍会询问。

gate 只读取命令行上出现的路径和命令，因此只是底线而非证明；规范仍禁止绕过受保护记录。

Claude Code 的 `.claude/settings.json` 默认自带三条 allow 规则（model-id resolver 以及 `story-flow-status` 的 `scan.sh`）。`execs/update.sh` 会保留已有的 `settings.json`，并报告缺失的 hook 或 resolver 规则；需要时手动合并：

```json
"permissions": {
  "allow": [
    "Bash(bash .claude/hooks/story_model_id.sh --resolve:*)",
    "Bash(bash .claude/skills/story-flow-status/scripts/scan.sh)",
    "Bash(bash .claude/skills/story-flow-status/scripts/scan.sh:*)"
  ]
}
```

保留的 `.claude/settings.json` 还需在 `hooks.PreToolUse` 的 `Bash` 条目中把 `story_bash_gate.sh` 放在 `story_commit_guard.sh` 旁边（deny 优先于 allow）。Qwen Code 的 `.qwen/settings.json` 同样预放行了 `scan.sh` 与 `story_model_id.sh --resolve *`。其他 harness 在首次询问时批准一次收集脚本即可。

## 项目记忆

一次会话学到、但没有任何仓库文件认领的知识——本机特有的 TeX 限制、作者的长期偏好、可复用的项目判断，或已经尝试并否决的一种论述方式——可以放在 `.story/memory/` 下。一事一文件；会话 hook 从这些文件的 frontmatter 生成每条一行的索引，并在所有九个 harness 的每次会话开头把它交给 agent（任一副本加 `--list` 即可打印，例如 `bash .claude/hooks/story_memory.sh --list`）。

四种类型让记忆库保持清楚：`env`、`pref`、`insight` 和 `deadend`。`.story/memory/local/` 像 `.env` 一样被 git 忽略，存放只在本机成立的事实，以及你不想放进仓库的任何记忆；其余记忆都纳入版本控制，随克隆一起带走。超过 180 天的 `env` 事实会标为过期。记忆永远不是证据，也不能覆盖已经拥有该事实的文件：数值属于 `mates/`，论断属于 `notes/claims.md`，学校要求属于 `degree/`，出版物复用属于 `notes/publications.md`，反馈属于 `miles/`，承诺属于 `tasks/`。

agent 会先询问是否记录记忆；`INVOLVE=low` 把它改为先记录再说明。文件格式（包括必填的一行 `summary`）、索引行和退役规则见写作工作流规范的 [§10 项目记忆](docs/mds/story-workflow/writing-workflow-conventions.md#10-project-memory)（英文）；记忆的 `model_id` 遵循 [§7](docs/mds/story-workflow/writing-workflow-conventions.md#7-interaction-language-and-provenance) 的来源规则。

## 更新 STORY 的 skill 与工作流文档

学位论文实例可以同步 STORY 后续工作流版本，而不修改自己的手稿、证据、学位档案、笔记、里程碑、任务、记忆库、Git 分支或 remote：

```bash
bash execs/update.sh
```

更新器管理共享 agent 指令、中立 skill（含 `references/` 与 7 个零 Python 核心 Perl 5 工具）、`.agents/scripts/`（8 脚本 hook 核心、`rekey.sh`、`refs.sh`）、`/story` 分流器与 `/story-auto` 流程、所选 harness 的入口树、Pi 扩展/代理、hook、Codex manifest、分流器包、工作流规约，以及 `execs/` 下的全部脚本。它在内容一致时保留已有软链（不制造无谓变动），并在 `execs/update.sh` 自身有上游更新时单趟自动重执行完成同步。harness 注册文件、项目配置与四份写作根目录配置（`latexmkrc`、`.latexindent.yaml`、`.editorconfig`、`.vscode/settings.json`）在普通更新与 `--adopt` 时若缺失会自动安装，已有配置在普通更新时保持不变，仅在传入 `--force` 时覆盖；`--diff` 与更新均会用 `.agents/scripts/json.sh` 进行结构化 JSON AST 检查并报告缺失 hook、过时路径/matcher（例如 `.codex/hooks.json` `SessionStart` matcher 或 `.devin/hooks.v1.json` `UserPromptSubmit`）或缺失的 allow 规则。`.gitignore`、`.env.example`、`degree/` 与 `manus/` 仅在 `--adopt` 且目标缺失时安装，普通更新从不覆盖；实例拥有的学位论文状态不在更新范围内。

命令的通用形式是：

```text
bash execs/update.sh [--diff|--dry-run] [--ref REF | REF] [--harnesses LIST] [--skill NAME] [--force] [--prune-retired]
bash execs/update.sh [--ref REF | REF] [--harnesses LIST] --adopt
```

常用示例：

```bash
bash execs/update.sh --diff
bash execs/update.sh TAG_OR_BRANCH
bash execs/update.sh --harnesses claude,pi
bash execs/update.sh --skill story-chap-drafter
bash execs/update.sh --skill story-flow-status
bash execs/update.sh --prune-retired
```

- `--diff`（别名 `--dry-run`）只预览、不写入；有可更新内容时以 `2` 退出，完全一致时以 `0` 退出，出错时以 `1` 退出。
- `REF`（或 `--ref <分支|tag|sha>`）把更新固定到分支、tag 或 commit SHA。
- `--harnesses` 可从 `agy`、`claude`、`codex`、`cursor`、`devin`、`dsh`、`kimi`、`pi`、`qwen` 中任选多个并用逗号分隔；默认值 `all` 更新全部，`none` 只更新共享路径。
- `--skill` 只更新一个 skill 在中立源、所选 harness 树、Codex manifest、Pi prompt 及所需共享运行脚本中的副本。
- `--force` 允许覆盖受管路径中的本地修改及原本会保留的 harness 配置，但不会扩大路径范围。
- `--prune-retired` 清理目标上游 ref 中已不存在的已知退役 STORY 产物（如已取代的 `*_core.sh` / `*_common.sh` / `*_index.sh` 钩子库与退役规约）；不传该选项时仅报告而不删除。
- `--adopt` 只把缺失的骨架文件复制进已有 Git 仓库，绝不覆盖现有路径；它不能与 `--force` 同用。

拉取来源为 `STORY_REPOSITORY`，依次从环境变量、`.env`、官方 GitHub 仓库解析。默认更新不删除任何文件：只存在于本地的文件原样保留，已知退役产物会在输出中列出直到你显式运行 `--prune-retired`。更新前先提交当前工作，不确定时先用 `--diff` 预览；涉及不受更新器覆盖或默认保留的文件（`manus/`、`degree/`、`.gitignore`，以及未传 `--force` 时保留的写作根目录配置）的手动同步说明，见 [`CHANGELOG.md`](CHANGELOG.md)（英文）。`bash execs/update.sh --help` 是权威参数说明。

## 项目约定

1. 学位层级和手稿语言的规范值写在 `degree/profile.tex`，而不是 `.env`；未知学校事实保持为空。
2. 学位论文正文使用学位档案选择的语言；结构路径、键、ID 和状态使用英文稳定值。
3. `notes/story.md` 拥有论文总论点，`notes/outline.md` 拥有章节结构，`notes/claims.md` 是论断记录表。它们应与所管辖的手稿事实放在同一次修改中更新。
4. 手稿中的每项定量或比较性陈述都要有邻近 `% src:` 锚点，或论断记录表中的证据链接；证据缺失时使用 `\todo{...}`。
5. 绝不原地修改导入证据；在来源处修正后重新导入，或把修正后的人工材料登记为新记录。
6. 出版物作者列表、候选人贡献、复用、重叠、许可和政策，应与证据可追溯性分开记录。
7. 收到的反馈保持原样；解释、处理方式、承诺和完成证据写在旁边，而不是写进原反馈。
8. 只用 `bash execs/run.sh` 构建；生成产物放在 `wkdrs/`；引用、论断、元数据、页数限制、里程碑或定稿状态变化后运行 lint。
9. 手稿源文件保持一句一行，让 diff 显示实际修改的句子，而不是它所在的整段。
10. 每次修改由最小的适用工作流负责。章节起草请求不会静默改变证据、学位要求、论文总论点或收到的反馈。
11. 写入型 skill 每个经验证步骤按显式路径暂存并提交一次（`git add -- <paths>`，绝不用 `git add -A`，绝不提交运行前已脏文件或 `wkdrs/`，绝不 `git push`）；`story-flow-status`、`story-evid-curator`、`story-proj-adopt` 与 `story-depo-packer` 从不提交。

完整协作规则见 [`AGENTS.md`](AGENTS.md)；权威工作流规则见[写作工作流规范](docs/mds/story-workflow/writing-workflow-conventions.md)。二者只有英文版，中文运行同样遵循它们，并用中文回复。

## 把 STORY 适配到实际学位论文

创建真实学位论文实例时：

- 只用正式且经作者确认的值替换 `degree/profile.tex` 中的占位符，并完成 `degree/` 下带来源的检查表。
- 选择唯一规范入口，让 `STORY_MAIN`、`% dissertation_language` 和手稿源文件彼此一致。
- 为每个研究或论文仓库使用稳定 slug；登记人工材料，不要把未跟踪证据直接写入手稿。
- 确定章节边界前运行 `story-syns-coach`。出版物式结构、独立综合章节、答辩或某个里程碑，只有在已确认学位层级和学校要求下适用时才启用。
- 把可复用 class/package、项目专属宏和学校正式模板彼此分离。
- 把 `STORY_HARNESSES` 设置为项目实际使用的工具，避免后续更新重新安装不需要的 harness 树。
- 如果实例将公开，应把通用 README 与文档首页替换为该学位论文自己的身份，同时保留 `docs/mds/story-workflow/` 供工作流使用。
- 除非实例有意继续作为 STORY fork，否则删除上游维护者 CI。

这套骨架的作用是承载学位论文的来源和决定，而不是规定论文的学术论点或学校格式。

## 环境要求

- Git 2.25+、Bash 3.2+ 与系统核心 Perl 5（仅用标准库；七个确定性 skill 工具 `audit_inputs.pl`、`cite_check.pl`、`check_conservation.pl`、`style_metrics.pl`、`audit_figs.pl`、`fig_render.pl`、`fig_check.pl` 零 CPAN、零 Python 依赖）
- 带 `latexmk` 的较完整 TeX Live（2022+）或 MacTeX（`story.cls` 使用 `fancyhdr`、`titlesec`、`caption`、`enumitem`、`algorithm`/`algpseudocode`、`cleveref` 与 `natbib`；可选宏包 `XCharter`、`newtxmath`、`zi4`、`pifont`、`nicematrix` 与 `siunitx` 缺失时自动优雅降级）
- 用于手稿格式化的 `latexindent`
- 简体中文模板以及 `cjk` 选项下的中文摘要所需的 CTeX，以及 XeLaTeX 或 LuaLaTeX
- Poppler 命令行工具（`pdfinfo`、`pdffonts`、`pdftotext`、`pdftoppm`），用于页数统计、归档字体与 Type 3 检查、`fig_check.pl` 的 PDF/重叠/`strays` 核验与 3× PNG 预览（缺失时显式降级并给出说明）
- 可选无头 Chrome 或 Chromium（`.env` 中可配置 `CHROME=`），用于 `fig_render.pl html`/`grid`/`pages` 矢量渲染与接触表生成
- 用于可选字数统计的 `texcount`
- 用于接入和上游更新的 `curl`
- 用于证据指纹的 `shasum` 或 `sha256sum`

各 agent harness 可能还有自己的运行要求；例如，安装 DSH 本地分流器要求 `PATH` 上有 `pnpm`。

## 更新日志

按日期整理的发布说明及已有论文仓库的手动同步指引见 [`CHANGELOG.md`](CHANGELOG.md)（英文，`bash execs/update.sh` 跟随 `main`）。

## 引用

如果 STORY 对你的学位论文或研究有帮助，请按如下方式引用：

```bibtex
@misc{story2026,
  title = {{STORY}: Systematic Toolchain for Organizing Research over Years},
  author = {Hao Wang},
  howpublished = {\url{https://github.com/wanghao9610/STORY}},
  year = {2026}
}
```

## 许可证

见 [LICENSE](LICENSE)（MIT）。第三方例外：`manus/stys/story.bst` 改编自 Patrick W. Daly 的 `plainnat.bst`，按 LaTeX Project Public License（LPPL）第 1 版或更高版本再分发；详见该文件头部说明。
