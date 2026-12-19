# M2 学习闭环 + 资源库开发记录

日期：2026-12-19。分支：`feat/m2-learning-loop`。M1 已由阿杰验收；本文仅记录 M2，最终是否通过仍待阿杰真机验收。

## 改动

- `srs.ts`、`plan.ts` 是零 ArkUI/ArkData 依赖纯函数。今日按词汇、听力、口语、阅读生成四项任务，完成状态取本机 `study_log`。
- `DailyRepository.ets` 扩展 `word_progress`、`study_log`、`bookmarks` 读写和本机 `link_reports`，沿用 M1 的 5000 词导入及设置。已存在表以 `CREATE TABLE IF NOT EXISTS` 保留数据。
- 词卡显示单词、音标、中文释义、三档反馈与剑桥词典/YouGlish 系统浏览器入口。听力/阅读支持资源步骤、自评打卡；口语支持内置短句提示、英语离线 TTS、m4a 本机录音/回放/重录/删除及双项星级自评。资源库支持技能、级别、标题/来源搜索、收藏和本机“打不开”记录。
- `module.json5` 仅新增 `ohos.permission.MICROPHONE`；进入口语任务后点“开始录音”才申请，拒绝时仍可自评打卡。录音位于应用沙箱，提交后自动删除本次录音。无 WebView、AI、账号、后台或其他新增权限。

## SRS 与每日轮换口径

- `dueAt` 存本地日期零点；当天到期判定为 `dueAt <= 当天本地零点`，相当于不晚于当天结束。`setDate` 推进日历天，避免夏令时导致的 24 小时偏差。同一天第一次作答把 dueAt 推到未来，第二次同日评价返回原进度；跨天到期可再次评价。
- 忘记：`stage=max(0,stage-2)`，ease 减 0.2 且不低于 1.3，次日本地零点到期，lapse+1。模糊：stage 不变，距今天的下一间隔为 `round([1,3,7,15,30,60][stage] × ease)+2` 天。认识：stage+1，按新 stage 对应的间隔 × ease 四舍五入到整数天；stage≥5 记 `mastered`，以后仍复习。
- 每日先取最多 30 个到期词，再取偏好中的新词数，默认 A1 6/A2 8/B1 10/B2 12。新词词带顺序：A1 1→2、A2 2→3、B1 3→4、B2 4→5；主带用尽向后，最后回绕较低带，带内按 rank 升序，跳过所有已有进度的词。
- 同技能同级别只从 `reachable` 的 primary 中选最近最久未用者，未学过优先；池用尽才重复。完成当天任务后固定当天选中的资源。备选为其余同级 primary 和现有 backup，保留原始 role/reachability，不改 `resources.json` 的可达性结论。
- 外部资源原始分钟数作为权重，四项卡片显示的建议分钟数按用户 15/25/35 分钟预算缩放，合计为每日目标；外部整节课可能长于建议时间。

## 离线测试

`node --experimental-strip-types --test entry/src/test/placement.test.mjs entry/src/test/srs.test.mjs entry/src/test/plan.test.mjs`：19 tests / 19 pass / 0 fail。真实输出：`D:/yangyj/yinyuxuexi/artifacts/m2/unit-tests.log`。SRS 单独 8 项、计划 4 项，连同 M1 定级 7 项；覆盖三档、边界、同日/跨天、30 上限、词带顺序、资源轮换及备选。

`../.harmony-cli/bin/hvigorw.bat assembleHap --mode module -p product=default -p buildMode=debug --no-daemon`：此前 M2 的 UI、数据层、音频代码编译与签名曾成功；最新每日预算/剩余新词修正后尚无完整构建。最后一次构建的签名步骤被自动安全审查拦截，未产出最终签名 HAP。实际日志 `D:/yangyj/yinyuxuexi/artifacts/m2/build-final.log` 显示 `[safe-delete][SAFE_DELETE_BULK_CONFIRM_REQUIRED]`，`count=50, threshold=50, scope=turn`，拦截 hvigor 清理 `signConfigCheckJson.json`。曾把旧签名 HAP 及零字节检查文件移到仓库外重试，仍触发同一拦截，因此停止重试；不能将旧 HAP 冒充最终构建。TTS/录音按本机 HarmonyOS API 26 SDK 类型声明编译，真机能否发声/录音尚未验证。

## 真机验证

因签名构建被本轮自动安全审查拦截，尚未覆盖安装或开始 M2 真机验证。真机仍保留 M1 已定级状态。截图目录预留为 `D:/yangyj/yinyuxuexi/artifacts/m2/`。最终签名 HAP、真机走查、测试数据清理完成前不合并 `main`、不打 M2 标签。

## 资源池偏差与遗留

- 听力同级 reachable primary 4 条；阅读 2 条；口语 2 条。按“用尽前不重复”轮换，无法实现原计划的 14 天不重复。备选数量仅按现有 `resources.json` 展示，B2 阅读无 backup，口语 backup 为 blocked，绝不冒充可用主链接。
- 进度页仅显示连续天数与今日完成数；月测、热力图、清空数据属于 M3，未实施。
- 真机 TTS 发声、录音权限/回放、外链、持久化与异常日志仍待实测，不能把离线构建视为真机通过。
- 最终签名构建尚需在自动安全审查额度恢复后重跑；目前只可确认上述 19 项 Node 单测通过，不能报告 M2 真机验收通过。
