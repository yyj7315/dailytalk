# M2 学习闭环 + 资源库开发记录

日期：2026-12-19。分支：`feat/m2-learning-loop`。M1 已由阿杰验收；本文记录 M2 实现、真机走查与遗留，最终是否通过仍待阿杰验收。

## 改动

- `srs.ts`、`plan.ts` 是零 ArkUI/ArkData 依赖纯函数。今日按词汇、听力、口语、阅读生成四项任务，完成状态取本机 `study_log`。
- `DailyRepository.ets` 扩展 `word_progress`、`study_log`、`bookmarks` 读写和本机 `link_reports`，沿用 M1 的 5000 词导入及设置。已存在表以 `CREATE TABLE IF NOT EXISTS` 保留数据。
- 词卡显示单词、音标、中文释义、三档反馈与剑桥词典/YouGlish 系统浏览器入口。听力/阅读支持资源步骤、自评打卡；口语支持内置短句提示、英语离线 TTS、m4a 本机录音/回放/重录/删除及双项星级自评。资源库支持技能、级别、标题/来源搜索、收藏和本机“打不开”记录。
- `module.json5` 仅新增 `ohos.permission.MICROPHONE`；进入口语任务后点“开始录音”才申请，拒绝时仍可自评打卡。录音位于应用沙箱，提交后自动删除本次录音。无 WebView、AI、账号、后台或其他新增权限。

### 真机走查中发现并修复的问题

- **录音回放失败**：初版 `AudioService.play()` 在 `player.url` 赋值后立刻 `prepare()`，真机报 `BusinessError: The current state is idle. Prepare operation only supports stopped/initialized.`（见 `artifacts/m2/m2-24-playback.jpeg` 与 hilog 17:01:05）。改为监听 `stateChange`：`initialized → prepare()`、`prepared → play()`、`completed → release()`，并在完成时通知页面更新提示。修复后真机回放成功（`g4a-playing.jpeg`、`g4b-play-ended.jpeg`）。
- **删除录音/旧录音清理**：`deleteRecording()`、`stop()`、`start()` 的 fd 关闭和释放补 try/catch，避免单个句柄状态异常导致删除流程中断；`start()` 前清理沙箱内历史 `practice-*.m4a`，防止残留累积；页面删除按钮加兜底，日志记录删除异常。修复后删除按钮生效且沙箱无残留（`g7-deleted3.jpeg`，`ls .../files` 为空）。
- **资源库筛选按钮文案被截断**：6 个技能筛选按钮原默认内边距下“全部/查词/定级”显示为 `…`；改为 `fontSize(12)` + 左右 `padding 0` 后完整显示（`z2-resources-chips.jpeg`）。

## SRS 与每日轮换口径

- `dueAt` 存本地日期零点；当天到期判定为 `dueAt <= 当天本地零点`，相当于不晚于当天结束。`setDate` 推进日历天，避免夏令时导致的 24 小时偏差。同一天第一次作答把 dueAt 推到未来，第二次同日评价返回原进度；跨天到期可再次评价。
- 忘记：`stage=max(0,stage-2)`，ease 减 0.2 且不低于 1.3，次日本地零点到期，lapse+1。模糊：stage 不变，距今天的下一间隔为 `round([1,3,7,15,30,60][stage] × ease)+2` 天。认识：stage+1，按新 stage 对应的间隔 × ease 四舍五入到整数天；stage≥5 记 `mastered`，以后仍复习。
- 每日先取最多 30 个到期词，再取偏好中的新词数，默认 A1 6/A2 8/B1 10/B2 12。新词词带顺序：A1 1→2、A2 2→3、B1 3→4、B2 4→5；主带用尽向后，最后回绕较低带，带内按 rank 升序，跳过所有已有进度的词。
- 同技能同级别只从 `reachable` 的 primary 中选最近最久未用者，未学过优先；池用尽才重复。完成当天任务后固定当天选中的资源。备选为其余同级 primary 和现有 backup，保留原始 role/reachability，不改 `resources.json` 的可达性结论。
- 外部资源原始分钟数作为权重，四项卡片显示的建议分钟数按用户 15/25/35 分钟预算缩放，合计为每日目标；外部整节课可能长于建议时间。

## 离线测试与构建

- `node --experimental-strip-types --test entry/src/test/placement.test.mjs entry/src/test/srs.test.mjs entry/src/test/plan.test.mjs`：19 tests / 19 pass / 0 fail（日志 `artifacts/m2/unit-tests-final.log`）。SRS 单独 8 项、计划 4 项、定级 7 项；覆盖三档、边界、同日/跨天、30 上限、词带顺序、资源轮换及备选。
- `../.harmony-cli/bin/hvigorw.bat assembleHap --mode module -p product=default -p buildMode=debug --no-daemon`：BUILD SUCCESSFUL，最终签名 HAP 1,452,356 字节（17:17 构建，含上述回放/删除/筛选修复），已安装到真机 `PLA-AL10 / HarmonyOS 7.0.0.111 / API 26`。

## 真机验证（2026-12-19，PLA-AL10，API 26）

真机走查步骤与结果（截图在 `D:/yangyj/yinyuxuexi/artifacts/m2/`；codex 执行到口语回放前耗尽了本轮额度，剩余步骤及修复由小W用 hdc 续做）：

1. **安装与启动**：`install -r` 覆盖成功，保留 M1 的 B2 / 25 分钟设置；`aa start` 正常进入“今日”，四张任务卡与完成环显示正常（`m2-01-home.jpeg`、`f1-home.jpeg`）。
2. **词汇任务**：进入词卡，单词/音标/释义显示；**离线 TTS 不可用**（系统语音合成 `createEngine` 失败，见下）；剑桥词典入口跳转系统浏览器（`m2-02-word-front.jpeg`~`m2-04-word-reveal.jpeg`）；忘记/模糊/认识三档逐词生效（`m2-05-three-grades.jpeg`、`m2-06-word-end.jpeg`）；完成 12 词后回首页显示“词汇·已完成 / 今天已学 12 词”，完成环 1/4（`m2-07-vocab-done.jpeg`）；`aa force-stop` 重启后进度保持（`m2-08-vocab-restart.jpeg`）。
3. **听力任务**：任务页显示步骤、今日资源、4 条同级备选（`m2-09-listening-detail.jpeg`）；主链接在系统浏览器打开 Breaking News English（`m2-10-listening-browser.jpeg`）；回到应用自评“听懂 30–70%”并打卡，首页显示 2/4（`m2-11`,`m2-12`）。
4. **阅读任务**：步骤、主链接跳浏览器、选择“理解 50–80%”、打卡后 3/4（`m2-14`~`m2-18`）。
5. **口语任务**：首次点“开始录音”弹出麦克风权限，点允许后开始录音（状态栏录音指示，`m2-21`、`m2-22`）；停止后生成沙箱文件 `practice-*.m4a`（4 秒约 39,879 字节）。**回放问题修复后**：点击“回放录音”提示“正在回放录音（仅本机）”，约 12 秒后提示“回放结束，可重录或自评”（`g4a`,`g4b`）。重录会先清理旧文件再生成新文件；删除本次录音后按钮消失、提示“录音已删除”，沙箱文件清空（`g7-deleted3.jpeg`）。流畅度/可理解度选 4 星（`g8-stars.jpeg`），提交打卡后自动删除本次录音，首页显示 4/4、今日达标（`g9-speaking-done.jpeg`）。
6. **资源库**：技能筛选（听）只显示听力资源（`h3-filter-listening.jpeg`）；搜索 `bbc` 过滤出 BBC 6 Minute English（`y5-search.jpeg`）；收藏 ELLLO 后显示“★ 已收藏”，重启及重装覆盖后仍保留（`h2-favorite.jpeg`、`y1-resources-persist.jpeg`、`z2-resources-chips.jpeg`）；点 Breaking News 的“打不开？”提示“已在本机记录‘打不开’”（`y4-broken-report.jpeg`）；筛选按钮文案修复后完整显示“全部/听/读/说/查词/定级”。
7. **数据核对**：拉取真机 `dailytalk.db` 核对：`word_progress` 12 行、`study_log` 16 行（12 条词评分 + 1 条词汇小结 + 听力/阅读/口语各 1 条）、`bookmarks` 1 行（`listening-elllo`）、`assessments` 1 行（M1 定级）。`link_reports` 在点击前为 0，点击后界面已提示记录成功。
8. **其它页**：进度页正常显示“连续学习 1 天 / 今日完成 4/4”（M3 才会扩展月测/热力图，`y6-progress.jpeg`）；我的页显示当前级别、每日时长、重新定级、关于入口（`y7-me.jpeg`）。
9. **日志**：修复后的全流程 `hilog` 中 `com.yongjie.dailytalk/JSAPP` 仅有两次 `DailyTalk seed words in relationalStore: 5000` 的普通日志，无 fatal/JsError/crash（`artifacts/m2/hilog-errors.txt`；17:01 的回放失败为修复前版本，已修复并复测）。
10. **测试数据清理**：卸载重装后首次启动停在欢迎页“开始设置”，截图 `z3-fresh-welcome.jpeg`；M2 走查产生的学习进度、收藏、打不开记录均已清除。

### 走查过程中的其它事实

- **TTS 不可用（已于 2026-12-19 修复）**：M2 走查时 `textToSpeech.createEngine({language:'en-US', person:8, online:1})` 在本机失败，hilog 见系统 TTS 服务 `HiAI_TtsEngine: Invalid relative path` / `createEngine by promise failed`。SDK 文档注明英文女声（person 8）为 “download required”，判断为本机未下载英语离线语音包。应用此前已优雅降级：语音按钮置灰并提示“本机英语离线语音不可用”，不崩溃、不阻塞打卡。后续按方案 (a) 在 `AudioService` 增加语音包查询与下载（见下方“语音包下载（TTS）真机验证”），现已可在真机发声。
- 走查中一次定位点击（“打不开？”按钮）因界面滚动偏移未命中，应用退到后台/最近任务后该点击落到桌面并打开了第三方应用“中国电信”；未点击其中任何授权或确认，随即用 `aa force-stop` 结束该第三方应用并返回桌面重新启动日常英语。属验证脚本坐标问题，与应用代码无关；本报告保留记录以免误读日志中的 `RecentExit`。

## 遗留问题（待后续里程碑或阿杰决定）

2. **资源池缺口未变**：听力同级 reachable primary 4 条、阅读 2 条、口语 2 条；B2 阅读无可用 backup，口语 backup 为 blocked。按“用尽前不重复”轮换，无法实现 14 天不重复；“每技能每级 2 主 2 备”仍未达标，待补候选并真机实测。
3. **未在 M2 范围**：月测、热力图、连续天数规则、清空数据、真实定级自测等属 M3；进度页当前只读展示“连续学习 1 天 / 今日完成 4/4”。
4. **正式发布前置**：M4 上架准备（正式发布证书、隐私政策、软著、APP 备案、华为类目/资质确认）尚未开始。

## 补充：语音包下载（TTS）真机验证（2026-12-19）

按阿杰选定的方案 (a)，`AudioService.initTts` 改为先确保英语语音包就绪再创建引擎：

- 流程：`textToSpeech.listVoices({ requestId, online: 1 })` 查找 `person === 8` 且语言为 `en-US/en_US` 的条目 → `status === 'INSTALLED'` 直接就绪；`status === 'GA'` 调 `textToSpeech.downloadVoice({ requestId, language, person, style })` 并监听 `start/progress/complete/error`；`status === 'EOM'` 视为不可用。`downloadVoice` 回调 `1002300010`（已下载）按成功处理；下载设 120 秒超时，失败/超时回落为“语音不可用”提示，不阻塞学习。初始化加了并发去重与 120 秒兜底。
- 首次下载时系统 `hiai` 会弹出确认框「是否下载以下语言包？当前服务需要下载劳拉语音包…」，点「下载」后开始。

真机实测（PLA-AL10 / API 26，无线网络）：

| 步骤 | 结果 | 证据 |
|---|---|---|
| 首次进入词汇会话触发 `listVoices` | 返回 person 8：`language=en_US status=GA`（可下载，劳拉女声，约 11 MB） | JSAPP: `DailyTalk TTS voice person 8: language=en_US status=GA` |
| `downloadVoice` 下载 | 弹出系统确认框，确认后进度 1% → 57% → 完成，状态 `INSTALLED`，约 2 秒 | JSAPP: `DailyTalk voice download progress: 1%..57%`；AI_INNER: `"status":"INSTALLED"` |
| 首次点击词卡「🔊 美音发音」 | 按钮已可用（蓝色），系统 TTS 实际渲染并播放 | `hiai.tts` 日志：`slient 2frames change to not slient` → `not slient 44frames change to slient` |
| 强停重启后进入词汇会话 | `listVoices` 直接返回 `status=INSTALLED`，不再下载 | JSAPP: `DailyTalk TTS voice person 8: language=en_US status=INSTALLED` |
| 重启后点击词卡发音、口语任务「示范播放」 | 均正常发声（示范句约 2.6 秒） | `hiai.tts` 日志 `not slient 44frames` / `not slient 146frames` |

UI：下载期间词卡/口语页提示「正在下载英语语音包，完成后可发音…」，就绪后清空提示并点亮发音按钮；下载失败仍回落“本机英语离线语音不可用”。截图：`artifacts/tts/v1-session-start.jpeg`（系统确认框）、`v2-after-confirm.jpeg`（下载完成、按钮点亮）、`v3-speaking.jpeg`、`v6-speaking-demo.jpeg`。

注意：语音包下载由系统弹窗确认，首次需联网；已安装的语音包属于系统资源，卸载重装应用后仍可直接复用。语音包大小由系统侧决定（本次日志显示约 11 MB），下载失败或取消不影响其它功能。
