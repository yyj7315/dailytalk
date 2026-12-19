# M3 阶段一：学习统计（进度页）开发记录

- 日期：2026-12-19
- 分支：`feat/m3-stats`（提交 `35def07`、`ee57894`），合并 `main` 后标签 `v0.3-m3-stats`
- 范围：本次只做「统计」——进度页（连续天数、月历热力图、累计数据、词汇掌握度、各技能完成天数、定级记录）。月度小测/月报/升级建议、清空数据、隐私政策与来源声明页留待 M3 阶段二，未抢跑。

## 改动

| 文件 | 内容 |
|---|---|
| `entry/src/main/ets/service/stats.ts`（新增） | 纯函数：`buildDayStats`、`buildStudyStats`、`buildMonthHeatmap`、`chunkWeeks`、`shiftDate`，零依赖（不 import ArkUI/ArkData），供 Node 单测直接跑 |
| `entry/src/test/stats.test.mjs`（新增） | 10 个用例：任务口径、重复打卡、streak/longest、空数据、词汇掌握/到期、12 月与 2 月（平年/闰年）热力图对齐、跨月/跨年日期 |
| `entry/src/main/ets/service/plan.ts` | `PlanLog` 增加可选 `plannedMinutes?: number`（统计时长用，不影响原逻辑） |
| `entry/src/main/ets/data/DailyRepository.ets` | `getLogs()` 增查 `plannedMinutes`；新增 `getAssessments()`（解析 `reportJson` 里的 `externalLevel`） |
| `entry/src/main/ets/pages/Index.ets` | 进度 Tab 改为真实统计页；今日页连续天数改用同一套算法；切到进度 Tab 时重读日志/进度/测评记录 |
| `README.md` | 功能状态与测试命令补充统计 |

### 真机走查中发现并修复的问题

1. **切月后热力图不刷新**（真实 bug）：从 12 月切到 11 月时标题变了、格子和着色仍是 12 月的数据（首行多出一格 `30`）。原因是 `ForEach` 以周序号/格序号作键，键不变时 ArkUI 复用旧节点不刷新。修复：外层键加入 `viewYear-viewMonth`，内层键加入 `cell.date / level / isToday`（见 `ee57894`）。修复后 11 月全空且周对齐正确（2026-11-01 周日在末列、30 天），切回 12 月着色恢复。
2. 顶部累计时长「约 55 分钟」在窄列换行 → 改为「55 分钟」+ 标签「累计时长（约）」。
3. 定级记录显示「— → A1」与实际级别 B2 不一致（`assessments.levelSuggested` 存的是外部校准前的估测建议）→ 不改数据语义，改为展示最终结果：解析 `reportJson.externalLevel`，显示「结果 B2（估测建议 A1）」。

## 统计口径（实现约定）

- **每日任务数（0–4）**：只认 `study_log` 中 `vocab_done / listening / speaking / reading` 四类记录；逐词复习的 `vocab` 行不计。同一天同一任务重复提交只算 1 项，时长取当日该任务的最大 `plannedMinutes`。
- **当日分钟**：当日四类任务各自最大 `plannedMinutes` 之和（词汇 8 + 任务 17 = 25 等），累计时长标注「约」，为任务预估分钟累加而非真实计时。
- **连续天数**：今日有完成任务记录则从今日往前数，否则从昨日起往前数（当日尚未完成不打断连续）；按本地日历日逐日判断。**最长连续**：全部学习日按日期升序的最长连续段。
- **热力图**：周一起始 7 列；月首前、月末后补空格到整周；格子 `level` = 当日完成任务数（0–4）；今日格描边高亮；可翻看上/下月，当前月之后的月份不可翻。跨月/跨年/闰年由 `shiftDate` 与 `buildMonthHeatmap` 单测覆盖。
- **词汇掌握**：已学 = `word_progress` 行数；已掌握 = `status='mastered'`；学习中 = 已学 − 已掌握；今日到期 = `isDue(progress, today)`（`dueAt ≤ 今日本地零点`）。
- **各技能累计完成天数**：有该类任务完成记录的日期数（同日多次只计 1 天）。
- **数据来源**：全部来自本机 `study_log`、`word_progress`、`assessments`，无网络。

## 离线测试与构建

```
node --experimental-strip-types --test entry/src/test/*.test.mjs
# 29 tests, 29 pass, 0 fail（placement 7 + srs/plan 12 + stats 10），日志：artifacts/m3/unit-tests.log
../.harmony-cli/bin/hvigorw.bat assembleHap --mode module -p product=default -p buildMode=debug --no-daemon
# BUILD SUCCESSFUL，产物 entry/build/default/outputs/default/entry-default-signed.hap
```

## 真机验证（2026-12-19，PLA-AL10 / HarmonyOS 7.0.0.111 / API 26）

### 模拟跨天的方式

设备零售版 `hdc shell` 无 root：不能写应用沙箱（`file send` 到 rdb 目录被拒），也不能用 `date -s` 改系统时间（Operation not permitted）。改从系统设置 → 系统 → 日期和时间：关闭「自动设置」后修改时区（真实时间不变、当地日期随偏移变化），等效模拟跨天：

| 步骤 | 时区 | 设备当地日期 | 完成的任务 | 当日结果 |
|---|---|---|---|---|
| 引导 | GMT+8 | 12-19 17:45 | 全新安装 → 开始设置 → 25 分钟 → 60 词全选不认识 → 结果页选外部 B2 → 进入今日（B2 / 25 分钟） | — |
| 第 1 天 | GMT-11 帕果帕果（萨摩亚） | 12-18 22:47 | 词汇 12 词全「认识」+ 听力（>70%）+ 口语（5/5 星）+ 阅读（>80%，生词 +2） | 4/4，今日达标，连续 1 天（`day1_today_done.jpeg`） |
| 第 2 天 | GMT+8 上海 | 12-19 17:50 | 新词配额为 0（见遗留 1），完成听力（30–70%）+ 口语（4/4 星）+ 阅读（50–80%） | 3/4，连续 2 天（`day2_today.jpeg`） |
| 第 3 天 | GMT+14 圣诞岛（基里巴斯），等当地跨过 00:00 | 12-20 00:00 | 新词 12：10 认识 + 2 忘记；听力（>70%） | 2/4，连续 3 天 |

### 进度页（当地 12-20，UTC+14）

- 顶部：连续 3 天 / 累计 3 天 / 55 分钟；热力图 12 月：18 日最深（4 项）、19 日次深（3 项）、20 日浅色且描边（今日，2 项）；日期与星期对齐正确（12-01 周二在第 2 列）；图例与「最长连续 3 天」。截图 `p4_dec20_top.jpeg`（修复后版本）。
- 词汇掌握：已学 24 / 已掌握 0 / 学习中 24 / 今日到期 0；进度条 0%。截图 `p2_dec20_mid.jpeg`（同数据，修复前版本布局相同）。
- 各技能累计完成天数：词汇 2 / 听力 3 / 口语 2 / 阅读 2，进度条按学习天数占比。截图 `p7_dec20_bottom.jpeg`。
- 定级与测评记录：「2026-12-19 · 定级评估 · 结果 B2（估测建议 A1）」，下方月报占位文案。截图 `p7_dec20_bottom.jpeg`。
- 切月：`‹` → 2026 年 11 月，1 日在周日列、30 天、全部空格（`p5_nov.jpeg`）；`›` 回 12 月着色恢复（`p6_dec_back.jpeg`）。修复前的错误画面留档为 `p3_nov.jpeg`（11 月标题+12 月格子）。

### 恢复时区为 Asia/Shanghai 后的最终状态

- 时区恢复 GMT+8（上海），杀进程重开：今日页 3/4，「连续学习 2 天」（18、19 日有记录；20 日记录是模拟出来的“未来”行，不计入今日连续）；截图 `final_today_dec19.jpeg`。
- 进度页：连续 2 天 / 累计 3 天 / 55 分钟；热力图 18（4 项）深色、19（3 项）描边为今日、20（2 项）浅色保留；最长连续 3 天；词汇 24/0/24/0；技能 词汇 2 / 听力 3 / 口语 2 / 阅读 2；截图 `final_progress_dec19_top.jpeg`。
- 数据库核对（拉取 `dailytalk.db` + WAL 用 sqlite 读）：`study_log` 任务行 12-18 四条（8/6/5/6 分钟）、12-19 三条（6/4/7）、12-20 两条（8/5），合计 55 分钟；`word_progress` 24 行全为 `learning`；`assessments` 1 条（placement，估测 A1，reportJson.externalLevel=B2）。
- `hilog` 过滤应用相关 fatal/JsError/应用层 error：无（仅系统 Ace/资源类 W/E 噪声如 `FeatureManager`、`GetAsset`、`ICorrectionRule` 等，与 M1/M2 相同）。
- 手机时区已恢复「GMT+08:00 中国标准时间」，时间正常（18:05 CST）。当前 App 停留在进度页（数据保留供阿杰查看）。验证用截图/日志均在 `D:/yangyj/yinyuxuexi/artifacts/m3/`。

## 遗留问题与边界（如实记录）

1. **新词配额为 0 的边界**：模拟第 2/3 天里 `word_progress.firstLearnedAt` 的绝对时间在 GMT+8 下落在 12-19，被算作「今日已学 12 词」，`remainingNew=0`、无到期词 → 今日词汇卡显示「未完成 · 新词 0」，点「开始学习」会立即进入空的完成页（不写日志）。真实使用只有在“同一天内把级别/每日词量调低到低于已学数”或“跨日期变更线旅行”时可能出现。建议阶段二或 P1 处理：空队列时给出明确提示，或按完成处理（改动需同步 `stats` 与热力图口径，本次未动）。
2. **最终设备数据含 12-20 一行**（UTC+14 模拟的“今天”，恢复 CST 后为未来日期），热力图会显示该格。需要干净数据可卸载重装（数据全清，回到欢迎页）；阶段二「清空数据」上线后也可一键清空。
3. **已掌握 = 0**：SRS 需连续 5 次成功复习（间隔 1/3/7/15/30 天）才能到 `mastered`，3 天模拟数据达不到；`mastered / due` 的统计由 `stats.test.mjs` 覆盖，真机只验证了 `learning` 与 0 值展示。
4. **今日到期 = 0**：12-20 标「忘记」的 2 个词 `dueAt` 为 UTC+14 的 12-21 00:00（= CST 12-20 18:00），未到期；真机未出现非零到期数，`isDue` 口径由单测覆盖。
5. **真机只做到 3 个连续日**（时区偏移最多只能取到当前时刻前后各 1 天），未在真机做 5 天连续与跨月；跨月、跨年、闰年、最长连续段由单测覆盖。计划 M3 验收标准里的「改系统日期跨 5 天」因零售机不可写系统时间而改用可等价验证的时区跨天 + 单测补足。
6. 切换时区/跨天后若 App 仍在后台，回到前台不会自动刷新（页面停在重开前的数据）；杀进程重开会按新日期计算。属既有 M2 行为，未在本次改动范围。
7. 月度小测、月报历史、清空数据、隐私政策/来源声明页：M3 阶段二，进度页已留月报占位文案。
