# 写作工作流 Skill 指南

**语言：** [English](writing-workflow-skills.md) | 简体中文

本文件是 `writing-workflow-skills.md` 的中文对照版，随英文版同步维护，供人阅读；两版冲突时以英文版为准。

STORY 提供十六个彼此衔接的学位论文工作流 skill，把学术研究或工程实践成果组织成一部可答辩、可归档的本科毕业论文（或本科毕业设计）、硕士学位论文或博士学位论文：一个与多个研究/论文仓库或独立证据衔接的工作区、一份位于 `mates/` 的带指纹只读证据库、一份位于 `degree/` 的经作者确认的学位档案与学校要求检查表、一套将学位贡献与出版物复用同论断记录分开管理的论文总叙事、一份带章节简报与按宿主编键视觉计划的大纲、受证据约束的章节与图表、核验过的参考文献与阅读笔记库、不改动任何事实与数字的文字润色、基于 `inputs_sha256` 的零 Python 确定性论断与引用审计、适合学位层级的模拟评审、不可篡改的反馈与承诺闭环、按需启用的答辩准备，以及归档预检与冻结记录。

本指南为每个 skill 提供一段紧凑参考。所有 skill 共同遵守的规则——事实源、学位层级契约、按需创建、证据锚点、记录状态、出版物复用、章节与文件命名、[学术自然写作契约](writing-workflow-conventions.md#human-writing-contract)、里程碑与归档关口 1–8、Git 自动提交与向外传输边界、验证、项目记忆以及 harness 适配——统一定义在 [writing-workflow-conventions.md](writing-workflow-conventions.md)（英文）；每个 skill 借助该文件顶部的 `Section loading map` 按需只读其清单点名的章节。新克隆不预置 `notes/*.md` 文件：各负责 skill 在首次使用时创建自己拥有的产物，下游 skill 把缺失视为阶段尚未初始化。

## 流水线

```text
已有论文草稿，或全新克隆
  → story-proj-adopt †：安全复制并映射已有草稿到 STORY 布局，
    将既有定量陈述登记为 unsourced 论断并验证构建（从不提交）

学校事实（由作者在 degree/profile.tex、requirements.md、committee.md 中确认）
  % degree_level: bachelor | master | doctoral   % dissertation_language: en | zh

证据（STAR / STAGE / STORY / 通用仓库，或人工文件）
  → story-evid-curator：快照、登记、固定版本与完整性检查 —— mates/MANIFEST.md（从不提交）

论文综合与结构
  → story-syns-coach †：notes/story.md、contributions.md、publications.md、claims.md
  → story-outl-planner †：notes/outline.md、notation.md、章节骨架、rekey.sh
  → story-refs-curator：manus/bibs/reference.bib、notes/refs/、refs.sh --sync-index

  ┌─ 起草循环 —— 按章、前置/后置文件、表、图重入 ──────────────────────────────────┐
  │  → story-chap-drafter：起草/修订单个文件（或 trace 仅补 % src: 锚点）         │
  │  → story-tabs-builder：仅从 mates/ 证据生成表格，每行 % src: 与 table-design  │
  │  → story-figs-designer：plan/explore/refine/proof/harmonize + fig_render/check│
  │  → story-copy-editor：自然中英文润色 + check_conservation.pl + style_metrics  │
  └───────────────────────────────────────────────────────────────────────────────┘

审计 —— 确定性、零 Python、绑定 inputs_sha256
  → story-clms-auditor：数字与学位贡献 ⇄ mates/（audit_inputs.pl）
  → story-cite-auditor：\cite 键、书目卫生与文献断言 ⇄ notes/refs/（cite_check.pl）

评审、反馈、答辩与归档 —— 按适用的 miles/<slug>/ 运行
  → story-exam-reviewer：适合学位层级的模拟评审 → simulations/
  → story-revs-resolver †：原样保存 feedback/ → response/ledger.md（R001+）、回复信、承诺
  → story-defn-builder †：答辩叙事、可编辑演示文稿、问答库 → materials/
  → story-depo-packer †：lint.sh --deposit（关口 1–8）、校验和归档包、RECORD、可选冻结 tag

  ⌾ story-flow-status：只读扫描整个仓库 ——
    学位档案、证据完整性、inputs_sha256 审计新鲜度、待办、构建/lint 与唯一一行下一步
```

这条流水线是迭代的而非僵硬线性的。`story-proj-adopt` 仅在接入已有草稿时运行；`story-evid-curator` 在上游研究推进时随时重跑（`import.sh --diff`、`--check`、`--impact`）；起草循环按章节、前置/后置文件、表、图以及每条反馈承诺反复进入；只要数字或引用变动，就可随时重跑轻量的 `story-clms-auditor` 与 `story-cite-auditor`；里程碑类 skill 只为已确认学位层级和学校实际要求的里程碑启用（导师或合作者的非正式反馈归入常设的 `miles/supervision/`）。

![STORY 学位论文工作流：十五个 skill 的调用顺序与一个横向通读的 skill、各自写出什么，以及起草循环与修改回流如何闭合](../../srcs/story-writing-workflow.png)

| Skill | 使用时机 | 主要产物 |
| --- | --- | --- |
| `story-proj-adopt` † | 已有学位论文或 Overleaf 导出需要安全接入 STORY | `notes/adopt.md`、复制并映射后的源文件、播好种子的 `notes/claims.md`（从不提交） |
| `story-evid-curator` | 需要导入、登记、刷新、固定版本或检查证据 | `mates/` 与 `mates/MANIFEST.md`（从不提交） |
| `story-syns-coach` † | 论文问题、中心论点、研究问题、主线、贡献或复用映射待确认 | `notes/story.md`、`contributions.md`、`publications.md`、`claims.md` |
| `story-outl-planner` † | 总叙事需要转化为章节结构与视觉计划 | `notes/outline.md`、`notes/notation.md`、章节骨架（复用 `.agents/scripts/rekey.sh`） |
| `story-chap-drafter` | 单个章节或前置/后置文件需要受证据约束的起草、修订或 `trace` 补锚点 | 单个 `manus/chaps/`、`manus/fronts/` 或 `manus/backs/` 文件及同步台账 |
| `story-tabs-builder` | 需要从已登记证据生成 LaTeX 表格 | `manus/tabs/<owner>_<slug>.tex`（`references/table-design.md`、`degree/requirements.md` 优先、`fig_render.pl table`） |
| `story-figs-designer` | 需要视觉体系（`plan`）或可追溯图（`explore`/`refine`/`proof`/`harmonize`） | `manus/figs/<owner>_<slug>.tex`、`figs/srcs/<owner>_<slug>.{html,py,...}`、`.map.md`、`notes/style.md` `## Visual`（`fig_render.pl`、`fig_check.pl`、`audit_figs.pl`） |
| `story-refs-curator` | 需要抓取、核验、阅读、对账或去重文献记录 | `manus/bibs/reference.bib`、`notes/refs/`，通过 `.agents/scripts/refs.sh` 同步 |
| `story-copy-editor` | 需要润色作者声音、公式化模式、术语、衔接或配置 `notes/style.md` | 守恒核验后的正稿修改（`check_conservation.pl`、`style_metrics.pl`）、`tasks/prose.md` 或 `notes/style.md` |
| `story-clms-auditor` | 需要检查数字、比较和学位贡献论断的可追溯性 | 台账判定、带 `inputs_sha256` 的 `CLAIMS_*.md`（`audit_inputs.pl`）、`tasks/audits.md` |
| `story-cite-auditor` | 需要检查引用键、书目卫生或文献断言 | 带 `inputs_sha256` 的 `CITES_*.md`（`cite_check.pl`、`refs.sh --scan`）、`tasks/audits.md` |
| `story-exam-reviewer` | 已构建的论文需要适合学位层级的模拟评审 | `miles/<slug>/simulations/SIM_EXAM_<date>.md`（无里程碑时写入 `wkdrs/reports/`） |
| `story-revs-resolver` † | 收到导师、委员会、评阅人、答辩、修改或归档反馈，或正式结果 | 原样 `feedback/`、`response/ledger.md`（`R001`+）、`reply_<date>.md`、承诺与结果 `RECORD_<date>.md` |
| `story-defn-builder` † | 需要准备适用的预答辩或答辩叙事、演示文稿与问答库 | `miles/<slug>/materials/` 下的答辩计划、可编辑演示文稿与问答库 |
| `story-depo-packer` † | 具名归档里程碑就绪，需要执行关口 1–8 预检与冻结 | `lint.sh --deposit` 预检、带校验和的归档包、`RECORD_<date>.md`、可选本地冻结 tag（从不提交） |
| `story-flow-status` | 不清楚当前状态或下一步做什么 | 只读状态摘要（`scan.sh`）与唯一一行 `下一步：`（从不提交） |

## 怎么调用

| 工具 | skill 目录 | 调用方式 | 例子 |
| --- | --- | --- | --- |
| Antigravity | `.agents/skills/` | `/story-<name>` | `/story-chap-drafter 03_method` |
| Claude Code | `.claude/skills/` | `/story-<name>` | `/story-chap-drafter 03_method` |
| Codex | `.agents/skills/` | `$story-<name>` | `$story-chap-drafter 03_method` |
| Cursor | `.cursor/skills/` | `/story-<name>` | `/story-chap-drafter 03_method` |
| Devin | `.agents/skills/` | `/story-<name>` | `/story-chap-drafter 03_method` |
| DSH | `.dsh/skills/` | `/skill:story-<name>` | `/skill:story-chap-drafter 03_method` |
| Kimi Code | `.kimi-code/skills/` | `/skill:story-<name>` | `/skill:story-chap-drafter 03_method` |
| Pi | `.pi/skills/` | `/story-<name>` | `/story-chap-drafter 03_method` |
| Qwen Code | `.qwen/skills/` | `/story-<name>` | `/story-chap-drafter 03_method` |

九个 harness 共用 `.agents/skills/` 下唯一的中立源（Antigravity、Codex 与 Devin 原生加载，其余六棵具名 harness 树由 `.github/scripts/port.sh` 机械生成）。通用 `/story`（Codex 中为 `$story`）分流器读取 `.agents/commands/story.md`，将自然语言请求路由到唯一匹配的 skill。

六个 skill——`story-proj-adopt`、`story-syns-coach`、`story-outl-planner`、`story-revs-resolver`、`story-defn-builder` 与 `story-depo-packer`——只能显式调用（`†`）：它们管辖论文级结构、里程碑决定或归档定稿。通用路由 `/story` 绝不自行启动它们——仅在你点名调用（或亲自输入 `/story-auto <目标>` 授予覆盖全部十六个 skill 的目标自主运行权限）时运行。具名 harness 清单带有 `disable-model-invocation: true`，Codex 在 `.codex/skills/` 下设置 `allow_implicit_invocation: false`（软链入 `.agents/skills/`），Cursor 通过 `.cursor/rules/skill-roots.mdc` 约束，Devin 在 `.devin/skills/` 下为每个 `†` skill 生成 `triggers: [user]` 包装，Antigravity 则由 `AGENTS.md` §7 显式守卫。

所有 skill 共用同一个参数形状：`<skill> [TARGET] [DESCRIPTION] [involve=<level>]`。`involve=low|medium|high` 最先被剥离（仅对本次运行覆盖 `.env` 中的 `INVOLVE`，绝不撤回已有授权，也不跳过确认点或 `AGENTS.md` §1 须先询问的选择）；目标按各 skill 文档解析；其余自由文本作为描述在 skill 既定边界内传达意图（[规约 §7](writing-workflow-conventions.md#7-interaction-language-and-provenance)，英文）。Claude Code 与 Qwen Code 在 skill 菜单中显示 `argument-hint`，Pi 显示在 `.pi/prompts/*.md`，Devin 显示在 `/story` 与 `/story-auto` 包装上；Claude Code 还为只读的 `story-flow-status` 配置了 `model: sonnet`、`effort: medium`、`context: fork`、`background: false`。所有指令与 `references/*.md` 均为英文；语言解析为中文的运行（`STORY_LANG=zh` 或对话语言）照常遵循它们，用中文回复并用中文撰写新 Markdown，而手稿正文语言仍受 `degree/profile.tex` 的 `% dissertation_language` 约束。

写入型 skill **每个经验证步骤自动提交一次**，仅按显式路径暂存并提交本次运行写过的文件（`git add -- <paths>` 与 `git commit -m "<skill-name>: ..." -- <paths>`，绝不使用 `git add -A`，绝不混入运行前已脏的未提交文件或 `wkdrs/`，绝不执行 `git push`）：`medium`/`high` 在未获预先提交授权时先征询，`low` 则直接提交并在回复中报告。有四个 skill 从不提交：`story-flow-status`、`story-evid-curator`、`story-proj-adopt` 与 `story-depo-packer`（[规约 §7](writing-workflow-conventions.md#7-interaction-language-and-provenance)）。

每个步骤完成后，报告以唯一一行 `下一步：` 结尾，点名负责最早未满足关口的 skill 与具体目标或命令（若建议的参与度不同于 `.env`，命令中会写明 `involve=<level>`），若只能由作者解除则写明作者行动，若整个流程已无未满足关口则写 `下一步：无——请求的工作流已完成。`这项建议不构成运行另一个 skill 的授权。只读的状态、审计或模拟评审请求在交付报告后即告结束，绝不接着启动写入型后继。

名册之外还有一条命令：`story-auto <目标> [involve=<level>]` 是作者的显式目标运行授权，可跨达成目标所需的全部十六个 skill（包括六个仅限显式调用的 `†` skill）朝给定目标推进（例如 `story-auto 第 3 章起草完成并通过审计`），每次启动只做一个工作单元。下一步为 `†` skill 时，它先用一行预告匹配项与目标，再派发一个子代理完整读取该 skill 归属当前 harness 的 `SKILL.md` 并携带已解析的 `involve=` token 执行，随后在决策记录中写入 `what matched -> what ran -> what it wrote`，并在多轮对话 skill 重启间维护按目标记录的问答台账（Q&A ledger）。循环前它会先做一次 `git status --porcelain` 快照（拒绝覆写作者已有未提交的共享台账或目标文件）、启用只读/审计/评审目标守卫（绝不启动写入型后继）、在 `inputs_sha256` 或 `MANIFEST.md` 已是最新时跳过冗余复检，并在起草章节前先批处理证据就绪的同章图表，同时对每个 `(skill, target, mode, trigger)` 设最多启动 2 次的上限（仅在取得持久进展后允许第 2 次，禁止第 3 次）。所有确认点与 `AGENTS.md` §1 须先询问的选择仍会询问并等待（无头运行时原样报告问题并停下）；遇到作者行动、脏台账冲突或越权操作即停下。被启动的写入型 skill 各自保留显式路径提交步骤，而 `story-auto` 本身从不自行提交、推送、上传、递交、打 tag、向 `mates/` 导入证据、虚构学校/学位事实（`degree/`、`milestone.yml`）、写入或改写 `miles/*/feedback/`、在 `story-depo-packer` 通过 `lint.sh --deposit` 之外宣布归档就绪，也绝不等待 lint 变绿（[规约 §8 Goal runs](writing-workflow-conventions.md#goal-runs)；[`.agents/commands/story-auto.md`](../../../.agents/commands/story-auto.md)）。

八个可并行 skill（`story-chap-drafter`、`story-tabs-builder`、`story-figs-designer`、`story-refs-curator`、`story-copy-editor`、`story-clms-auditor`、`story-cite-auditor`、`story-exam-reviewer`）与 `story-auto` 同时支持并行委派与原生多 Agent 会话（Antigravity `/swarm`、`/teamwork` 及按需内联 `run_workflow`、Claude Code Agent Teams、Codex multi-agent、Kimi Code `AgentSwarm`、Pi `story_subagent` 与其余 harness 的子代理兼容），不新增第三条命令。互斥的章节、图表、文献批次或只读审计范围可并行推进，同时守住五条硬边界（[规约 §8](writing-workflow-conventions.md#delegation-and-collaborative-multi-agent-sessions) 与 [§11](writing-workflow-conventions.md#multi-agent-adapters)）：内部协作自由、skill 作为结果契约、主工作区互斥文件优先（临时隔离工作区销毁前须合回并过 `run.sh` + `lint.sh`）、共享台账与 Git 提交归协调者单写且 `mates/` 只读、`miles/*/feedback/` 不可变、审计与模拟评审不复用起草上下文、绝不扩大 `†` 技能或归档关口 1–8 的权限，并设 2–3 轮无收敛熔断；`/swarm` 与 `/teamwork` 提示词同样参与 `involve=` 权限 hook 解析，未带 `involve=` 时回落到 `.env`。在 Antigravity（`agy 1.6.2+`）上，`invoke_subagent` 严格默认 `Model: "inherit"`，仅在作者明确要求时使用当前会话 `Model` 枚举中已启用的 Gemini 模型（未列出时严格回退 `inherit`，且子会话通过自身 `SessionStart` `--resolve` 记录实际 slug `model_id`）；`run_workflow` 保持四档内置层级（`inherit`、`flash_lite`、`flash`、`pro`），而 `/swarm` 支持通过 `swarm(action="models", all=true)` 固定具体 worker 模型。

## 各个 skill

### story-proj-adopt

仅限显式调用（`†`）。在不破坏原文件的前提下将已有学位论文草稿或 Overleaf 导出接入 STORY。它先只读盘点入口文件、章节、资源、参考文献引擎（`natbib` 或 `biblatex`）、学校模板类以及超过 10 MB 的资产；在做层级相关映射前请作者确认 `% degree_level`；要求作者先提交接入前检查点（`pre_adoption_commit`）；随后按确认后的映射**复制**而非移动文件到 `<key>_<slug>` 命名布局；写入 `notes/adopt.md` 并在 `tasks/adopt.md` 记录未解决项；将既有定量或比较性陈述作为 `unsourced`（若证据已登记则为 `drafted`）播入 `notes/claims.md`；最后验证构建与 lint。从不提交，便于作者先审阅接入结果。

### story-evid-curator

证据关口。通过 `execs/scpts/import.sh` 从 STAR、STAGE、STORY 或结构化通用仓库导入指定材料到 `mates/<slug>/`（位于 `RESEARCH_HOME` 下时以可移植的 `$RESEARCH_HOME/<rel>` 记录来源路径，并保留人工整理过的 `covers:` 与作者确认的 `- pinned: <commit>` 行）；经确认来源、归属人、日期和覆盖范围后将独立文件登记到 `mates/manual/`；使用 `import.sh --check` / `--diff` 区分本地篡改（`tampered`）与上游过期（`stale`）；经确认固定有意冻结的快照（`pin`）；并通过 `import.sh --impact` 反查刷新影响的论断与锚点。从不原地编辑 `mates/`，从不改写 `notes/claims.md`，也从不提交，让入库证据留在 `git status` 中由作者审阅提交。

### story-syns-coach

仅限显式调用（`†`）。在确认 `degree/profile.tex` 中的 `% degree_level`（`bachelor`、`master` 或 `doctoral`）后塑造论文整体叙事，同时覆盖学术研究型论文与本科工程/毕业设计。它创建或更新 `notes/story.md`（一句话核心论点、研究问题、中心论证、`RQ1`+、研究或设计主线、论文级综合、范围与局限）、`notes/contributions.md`（`D001`+ 映射到研究问题、证据、出版物、章节与作者归属）、`notes/publications.md`（`P001`+ 记录完整作者、候选人贡献、复用与重叠、带来源的许可/政策状态；无复用时写带日期的确认缺席行）以及 `notes/claims.md`（将 `C001`+ 登记为 `proposed`），并支持只记录作者提供出版物复用事实的快捷路径。仅在作者明确确认后才把 `notes/story.md` 置为 `status: finalized`、贡献置为 `confirmed`，随后按显式路径提交。

### story-outl-planner

仅限显式调用（`†`）。将已定稿的总叙事（或经作者显式选择的 `provisional: true` 暂行大纲）转化为章节结构：`notes/outline.md`（`## Chapters`、`## Figures`、`## Tables` 及带 `Inclusion: adapt | as-published` 的 `## Chapter briefs`）、`notes/notation.md`、尚未建文件的章节骨架，以及按大纲顺序接入当前 `STORY_MAIN` 入口文件的 `\input` 行，并验证构建与 lint。已有草稿会被映射而非覆盖；经确认的章节重编号、键宽扩位、拆分、合并与移除均通过 `.agents/scripts/rekey.sh` 执行，原子同步章节、图表资源、引用路径与各台账。验证通过后提交一次。

### story-chap-drafter

**每次运行起草或修订单个章节或单个前置/后置部分文件**（`degree/requirements.md` 要求的中英文双语摘要作为联动目标一并维护），严格依据章节简报、台账、已登记证据、阅读笔记、符号表与可选的 `notes/style.md`，并遵循[学术自然写作契约](writing-workflow-conventions.md#human-writing-contract)。每项定量或比较性陈述都必须带 `% src:` 锚点或写作 `\todo{...}`；复用已发表材料遵守 `notes/publications.md`（改写需 `in-scope`/`cleared`，原样文字或 `as-published` 需 `cleared`）；首次落地 `\cite*` 时同步激活入口文件的参考文献指令；`trace TARGET` 模式在不改动任何排版文本的前提下补齐缺失 `% src:` 锚点（经 `fmt.sh --check-equiv` 校验）。同步更新 `notes/{claims,outline,notation}.md`，对英文稿运行 `fmt.sh`，执行构建与 lint，并按显式路径提交。

### story-tabs-builder

仅依据本次运行读到的已登记 `mates/` 证据构建或修订单个 LaTeX 表格（`manus/tabs/<owner>_<slug>.tex`，键取引入它的章节/附录或前置 `00`），每行含数字或比较的数据带 `% src:` 锚点，缺失值写 `\todo{...}`。按需加载 `references/table-design.md`，并读取 `degree/requirements.md` 与 `notes/style.md` `## Visual`——已确认的学校格式要求（如黑白三线表）绝对优先于条纹底色（Banded），`manus/backs/[a-z]_*` 附录默认使用无底色 Open `booktabs`/`longtable`，允许使用条纹底色的正文章节表格可调用 `story.sty` 受保护的 `\tablestyle`、`Light*` 浅色高亮与普通单元格撑杆。支持用 `fig_render.pl table` 渲染紧凑独立预览（或按章 `fig_render.pl onpage --chapter` 预览），负责维护宿主文件中的 `\input{tabs/<owner>_<slug>}` 与首表 `\listoftables`，跨宿主迁移调用 `.agents/scripts/rekey.sh`，同步更新 `notes/{outline,claims,notation}.md` 与非审计 `tasks/`，验证构建与 lint 后按显式路径提交。

### story-figs-designer

每次运行规划、探索、制作、精修、校对、统一风格、审计或修订一张可追溯的学位论文图，按需加载四份英文 `references/`（`visual-standards.md`、`html-svg-pipeline.md`、`plot-kit.md`、`studio-workflow.md`）。`plan` 模式用 `fig_render.pl measure` 实测当前入口文件的正文宽度，并在 `notes/style.md` 下维护 `## Visual`（与 `story-copy-editor` 按节共管，互不触碰对方节；遵守 `degree/requirements.md` 最高优先级、匹配 `% dissertation_language` 的中英字体搭配、默认 ≥9pt 字号下限、全篇色板锁定、主章节不重复的主/备图表形态、旗舰图/章节结果图/`manus/backs/` 简洁附录分层，以及 `mates/manual/` 参考图池）。支持跨 9 harness 可移植的单文件 `.html`/SVG → 无头 Chrome 矢量 PDF（`fig_render.pl html` 内置纯 Perl `@font-face` 注入，读取 `FIG_FONTS_DIR`/`--fonts`，配 `<!-- src: ... -->`、`.map.md` 与 `.render.yml`，可选 `role: illustrative-only` 示意插图），并与 Python/Matplotlib（`plot-kit.md`，含中文 CFF `.otf` 空白字形避坑）、TikZ、SVG、Draw.io、PPTX 共存。可选工作室模式（`explore`、`refine`、`proof`，以及受 `notes/publications.md` `cleared` 门控且绝不触碰 `as-published` 章节的 STORY 专属 `harmonize` 模式）在被 git 忽略的 `wkdrs/figs_studio/<owner>_<slug>/` 中用无偏置 `fig_render.pl grid` 接触表与冷上下文盲审校对迭代，仅将胜出可编辑源文件与成图晋升到受追踪路径，并把受影响正文句子记为 `tasks/` 交接复选框。通过 `fig_check.pl`（多页、未嵌字体、Type 3 字体、过小字号、裁切、文字重叠或无证据支撑的 `strays` 数值均以退出码 `2` 阻断 `ready`）、可选快速按章预览 `fig_render.pl onpage --chapter` 与 `audit_figs.pl` 校验后，构建、lint 并按显式路径提交（只读审计从不提交）。

### story-refs-curator

维护学位论文参考文献库与阅读笔记，按需加载三份英文 `references/`（`source-policy.md`、`venue-tiers.md`、`refs-index-template.md`）。按 DBLP → Crossref → Semantic Scholar → arXiv 顺序抓取权威书目记录（原始响应缓存至 `wkdrs/refs_<date>/raw/`，绝不凭记忆补字段，抓不到的文献记入 `%% Needs manual check`）；撰写带已核验可引事实的阅读笔记 `notes/refs/<key>.md`；维护 `notes/refs/refs_index.md`（`unverified | metadata-verified | content-verified | stale`）；仅在活跃正文存在 `\cite*` 时激活入口文件的参考文献指令；运行 `.agents/scripts/refs.sh --sync-index`（确认后改名用 `--rename`）与 `cite_check.pl scan` 自检，并按显式路径提交（从不提交 `wkdrs/`）。

### story-copy-editor

在[学术自然写作契约](writing-workflow-conventions.md#human-writing-contract)下润色单个章节、单个已接线前置/后置文件（含成对双语摘要）或全篇论文（`full`），绝不改变任何事实、数字、公式、引用/交叉引用/标签键、`% src:` 锚点、`\todo{}`、论断强度或归属。编译前必须运行 `check_conservation.pl` 证明所有改动文件的受保护内容完全守恒（退出码 `0`）；对英文稿运行 `fmt.sh`，执行构建与 lint，并用 `style_metrics.pl` 测量中英文文风指标及 `Never`/符号规范违例。`style` 模式按需加载 `references/style-profile.md`，通过访谈、样本文本测量或学位论文预设创建/更新 `notes/style.md` 的文字风格节而不改动正文，并原样保留 `story-figs-designer` 拥有的 `## Visual` 节。按显式路径提交正稿修改与建议性 `tasks/prose.md`（`style` 模式仅提交 `notes/style.md`）。

### story-clms-auditor

对 `manus/` 与 `mates/` 保持只读，审计正文、表格及图 `.map.md` 中的定量陈述、比较、来源锚点以及学位贡献论断是否符合 `mates/` 证据与 `degree/profile.tex`（`% degree_level`）。通过 `import.sh --check`/`--diff` 核验 `mates/`（尊重 `- pinned: <commit>` 条目），更新 `notes/claims.md` 状态（`verified` / `weakened` / `unsourced`）及全文审计时的 `notes/contributions.md` 状态（`confirmed` ↔ `evidenced`），对账 `tasks/audits.md` 下的 `## Claims`（仅本审计器可勾选通过项），并通过 `audit_inputs.pl snapshot` + `check` 把 `wkdrs/reports/CLAIMS_<date>.md`（`scope: all`）或 `CLAIMS_<date>_<scope-slug>.md`（局部审计）绑定到精确的 `inputs_sha256` 快照。仅提交有变动的台账/任务文件（`notes/claims.md`、`notes/contributions.md`、`tasks/audits.md`），从不提交 `wkdrs/reports/`。

### story-cite-auditor

对 `manus/`、`manus/bibs/reference.bib` 与 `notes/refs/` 保持只读，审计所有引用键、书目卫生缺陷、阅读笔记支撑、文献断言、漏引及 `Used in chapters` 漂移。运行 `cite_check.pl scan`（支持 natbib 与 biblatex 命令、重复键/标题/DOI、注释内 `@`、`%% Needs manual check` 重叠、以及 `notes/refs/` 与 `MANIFEST` 已登记 `mates/*/metds/refs/` 的阅读笔记解析）并配合 `refs.sh --scan`，对账 `tasks/audits.md` 下的 `## Citations`，再通过 `cite_check.pl snapshot` + `check` 把 `wkdrs/reports/CITES_<date>.md`（`scope: all`）或 `CITES_<date>_<scope-slug>.md`（局部审计）绑定到 `inputs_sha256` 快照。仅在 `tasks/audits.md` 有改动时提交它，从不提交 `wkdrs/reports/`。

### story-exam-reviewer

对已构建的学位论文进行适合当前学位层级的模拟评阅人或委员会评审。它解析 `% degree_level` 与目标里程碑，构建并 lint 入口文件，执行非阻断的 `inputs_sha256` 新鲜度预检（`audit_inputs.pl` 与 `cite_check.pl`），通读全部核心台账与已确认委员会/评分细则，从中心论点、学位贡献、出版物综合、方法与证据、文献掌握、局限与[学术自然写作契约](writing-workflow-conventions.md#human-writing-contract)等维度输出评审报告与答辩问题库至 `miles/<slug>/simulations/SIM_EXAM_<date>.md`（同日追加 `_02`；无里程碑时写入 `wkdrs/reports/SIM_EXAM_<date>.md`）。从不编辑手稿、台账或 `feedback/`；仅在写入 `miles/<slug>/simulations/` 时提交该报告。

### story-revs-resolver

仅限显式调用（`†`）。将导师、委员会、评阅人、答辩、修改或归档反馈（或正式结果）归档至确认的 `miles/<slug>/` 里程碑（非正式反馈入常设 `miles/supervision/`）。收到的意见原样保存至 `feedback/`；维护逐点工作台账 `response/ledger.md`（`R001`+，处置 `accepted | planned | completed | disagreed | needs-author`）；按面向委员会的语言单独起草正式回复信 `response/reply_<date>.md`；在 `tasks/<slug>_promises.md` 中同步 `planned`/`needs-author` 承诺复选框；以 `RECORD_<date>.md` 冻结正式结果（`status: completed`）；并在确认开启 `kind: correction` 修改里程碑时完整转移未完成承诺。按显式路径提交一次。

### story-defn-builder

仅限显式调用（`†`）。严格依据 `verified` 论断、已登记证据、模拟评审、反馈台账以及 `milestone.yml` 中确认的时长、格式与语言键，为适用的 `pre-defense` 或 `defense` 里程碑规划、构建并检查答辩叙事、可编辑演示文稿（`miles/<slug>/materials/deck.<ext>`）与问答库。LaTeX/Beamer 演示文稿通过 `bash execs/run.sh --main miles/<slug>/materials/deck.tex` 构建至被 git 忽略的 `.build/`，按逻辑帧数对照 `talk_minutes`，用 `fig_render.pl pages` 生成逻辑帧多页总览检查节奏与可读性；重绘简化演示图时复用 `html-svg-pipeline.md` 并以 `fig_check.pl --floor 14 --sources` 校验字号与 `strays` 数值不偏离已核验论文证据；将未核验论断或过期的 `inputs_sha256` 审计明示为答辩风险，仅按显式路径提交 `miles/<slug>/` 下的可编辑源文件（从不提交 `.build/` 或 `wkdrs/`）。

### story-depo-packer

仅限显式调用（`†`）。为**具名** `deposit` 里程碑执行归档关口 1–8 预检——先查关口 8 工作区干净状态，用 `execs/run.sh` 构建，运行确定性的 `bash execs/scpts/lint.sh --deposit`（覆盖构建/lint、定稿叙事、有证贡献、就绪大纲、零 `drafted`/`unsourced` 论断、`mates/` 完整性、已清权限出版物、已确认委员会、零未关闭要求/任务/承诺、由 `audit_inputs.pl` 与 `cite_check.pl` 验证的关口 5 `inputs_sha256` 审计新鲜度、关口 7 无占位符/正式模式以及 `pdffonts` 全嵌/零 Type 3 字体与 `pdfinfo` 检查），再辅以升级版 `audit_figs.pl`（全图 PDF/字体/Type 3/裁切/重叠/`strays` 硬门控）、可选的 `fig_render.pl pages` 关键页视觉抽检（输出到 `wkdrs/builds/deposit/<slug>/`）与 `degree/requirements.md` 定性核对。任一关口失败即路由修复且不修改手稿；全部通过并获作者明确确认后，在 `wkdrs/builds/deposit/<slug>/` 生成带校验和的工作归档包、可选在 `<source commit>` 上创建本地附注冻结 tag、写入 `miles/<slug>/RECORD_<date>.md` 并将 `milestone.yml` 设为 `status: completed`。从不提交、推送、上传或修改正文。

### story-flow-status

严格只读的仓库全景扫描。运行 `.agents/skills/story-flow-status/scripts/scan.sh`（默认输出紧凑摘要，`--verbose` 输出原文节选），汇总学位档案与委员会确认情况、总叙事/大纲/暂行状态、各台账计数、`mates/` 完整性、`refs.sh --scan` 文献与阅读笔记覆盖、里程碑与反馈处置、阻断性与建议性 `tasks/`、全篇论断与引用审计的 `inputs_sha256` 新鲜度（`audit_inputs.pl` 与 `cite_check.pl`）、构建新鲜度、`\todo` 计数及 `lint.sh --no-build` 诊断，并以唯一一行 `下一步：` 收尾。不写任何文件，也从不提交。

## 各处定义在哪

- 共享工作流规范与 § 编号：[writing-workflow-conventions.md](writing-workflow-conventions.md)（英文）—— `§1` 事实源与学位契约、`§3` 记录状态、`§5` 章节命名与学术自然写作契约、`§6` 里程碑与归档关口 1–8、`§7` 授权、语言与 Git 自动提交、`§8` 验证、交接、`story-auto` 与委派/多 Agent 会话、`§9` 技能名册、`§10` 项目记忆、`§11` harness 与多 Agent 适配。
- 中立 skill 清单、按需加载的英文 `references/*.md` 与七个零 Python 核心 Perl 5 工具（`audit_inputs.pl`、`cite_check.pl`、`check_conservation.pl`、`style_metrics.pl`、`audit_figs.pl`、`fig_render.pl`、`fig_check.pl`）：统一编写于 `.agents/skills/`（Antigravity、Codex 与 Devin 原生加载），再由 `.github/scripts/port.sh` 机械移植到六棵具名 harness 树。
- 面向用户的总览、快速上手、harness 配置与更新器说明：仓库 [README.zh-CN](../../../README.zh-CN.md)。
