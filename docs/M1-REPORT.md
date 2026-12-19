# M1 骨架 + 定级验收记录

日期：2026-12-19。分支：`feat/m1-skeleton-placement`。

## 已实现

- 首次引导：纯本地提示 → 每日 15/25/35 分钟 → 60 词分层估测 → 至多 15 词四选一释义抽查 → 结果 → 四 Tab 首页。已有级别直接进入首页；“我的”可重新定级。
- 估测逻辑在零依赖 `placement.ts` 中：每个 1,000 词带固定抽 12 个，按带估计词量；抽查低于 60% 降一级；EF SET 外部结果可覆盖。EF SET 50 和 Quick Check 只使用 `resources.json` 中真机标为 `reachable` 的入口，由系统浏览器打开。
- 今日、资源、进度、我的四 Tab。M1 今日与进度仅为骨架；资源列出现有入口；关于页含许可和第三方版权声明。
- `@kit.ArkData` relationalStore 五表：`words`、`word_progress`、`study_log`、`assessments`、`bookmarks`。`preferences` 保存 `level/dailyMinutes/newWordsPerDay/startDate/nextMonthlyTestAt/recordConsentShown`。首次导入使用异步、幂等的 `INSERT OR IGNORE`，页面在导入完成前显示进度。

## 词表来源与结果

2026-12-19 下载的原件保存在仓库外 `D:/yangyj/yinyuxuexi/.cache/wordlist/`：

| 来源 | 原始数量 | 地址与许可 |
| --- | ---: | --- |
| NGSL 1.2 | 2,809 | [官方 CSV](https://www.newgeneralservicelist.com/s/NGSL_12_stats.csv)，Browne & Culligan，CC BY-SA 4.0 |
| NGSL-Spoken 1.2 | 721 | [官方 CSV](https://www.newgeneralservicelist.com/s/NGSL-Spoken_12_stats.csv)，Browne & Culligan，CC BY-SA 4.0 |
| NGSL-GR 1.0 | 5,050 | [官方 CSV](https://www.newgeneralservicelist.com/s/NGSL-GR_rank.csv)，Browne & Culligan，CC BY-SA 4.0 |
| ECDICT | 原始 CSV 66,009,548 字节 | [skywind3000/ECDICT](https://github.com/skywind3000/ECDICT)，检出 `39cfb9672c0906b63569e0453c2e6abfb9ab182a`，MIT，Copyright Linwei |

生成命令 `python tools/build_wordlist.py` 的真实输出：`NGSL=2809 Spoken=721 GR=5050 ECDICT matched=5050`；`wrote 5000 words, 1013896 bytes, spoken flags=721`。输出 SHA-256：`8d44dd18ae112b3b3afbf053db953560e613710572d7bd938c1d336b088cf41c`。五个词带各 1,000 词；无空中文释义。只收录单词与 ECDICT 精简字段，未入库全量 CSV。

## 测试

`node --experimental-strip-types --test entry/src/test/placement.test.mjs`，Node 22.23.4。真实运行结果：7 tests / 7 pass / 0 fail。覆盖全不认识、全认识、抽查降级、999/1000/2200/3600 边界、外部覆盖、干扰项唯一性、抽样确定性。日志：`D:/yangyj/yinyuxuexi/artifacts/m1/placement-test.log`。这是 Node 原生测试，不宣称 Hypium 运行通过。

`../.harmony-cli/bin/hvigorw.bat assembleHap --mode module -p product=default -p buildMode=debug --no-daemon` 构建成功；最终构建日志：`D:/yangyj/yinyuxuexi/artifacts/m1/build-final.log`。计数文本修复后重新构建并覆盖安装验证。

## 真机验证

设备 `3KN0224C06025518`，PLA-AL10 / HarmonyOS 7.0.0.111 / API 26。阿杰解锁后，用 `hdc uninstall com.yongjie.dailytalk` 全新卸载，再安装签名调试 HAP；`aa start` 正常进入欢迎页。以下截图均由真机 `snapshot_display` 生成，逐张实际查看，保存在 `D:/yangyj/yinyuxuexi/artifacts/m1/`：

| 步骤 | 截图 | 观察结果 |
| --- | --- | --- |
| 全新首启 | `m1-fresh-welcome.jpeg` | 欢迎页与纯本地隐私提示、开始设置按钮 |
| 每日时长 | `m1-minutes.jpeg` | 15/25/35 分钟可选，本轮选择 25 分钟 |
| 词汇估测 | `m1-fresh-recognition.jpeg`、`m1-counter-check.jpeg` | 从 1/60 开始，连续作答 60 词后进入抽查；计数修复后第 6 题显示 6/60 |
| 释义抽查 | `m1-fresh-quiz.jpeg` | 进入 1/15 四选一；连续作答 15 题后进入结果 |
| 定级结果 | `m1-fresh-result.jpeg` | 全部标记认识，估测 5000 词；抽查 4/15，低于 60%，降为 B1；显示结果仅供参考与 25 分钟/10 新词计划 |
| 手动外部覆盖 | `m1-external-override.jpeg` | 为验证覆盖功能，手动选择模拟 B2 后结果页变为 B2；这不是实际 EF SET 成绩 |
| 四 Tab | `m1-final-home.jpeg`、`m1-resources.jpeg`、`m1-progress.jpeg`、`m1-me.jpeg` | 今日、资源、进度、我的均可切换；今日显示 B2/25 分钟/12 新词/本地词库 5000 词 |
| 持久化 | `m1-final-restart.jpeg`、`m1-final-after-fix.jpeg` | `aa force-stop` 后重启直接进入今日页，B2 与 25 分钟仍在；最终覆盖安装后再重启结果一致 |
| 重新定级 | `m1-retest-app.jpeg` | 从“我的”点重新定级，重新进入 1/60；未保存的新一轮测评不会覆盖已有级别 |
| 外部校准 | `m1-link-open.jpeg`、`m1-quickcheck.jpeg` | EF SET 50 与 Quick Check 均通过系统浏览器打开，页面分别显示 efset.org 与 Quick Check |
| 关于 | `m1-about.jpeg` | NGSL、ECDICT 来源与许可声明可见 |

数据库实际词数由首页“本地词库 5000 词”提供；该数值来自导入完成后的 `SELECT COUNT(*) FROM words`，见 `m1-final-home.jpeg`。本轮冷启动及重启正常，未出现崩溃。`hdc shell hilog -x` 检查 7,836 行缓冲日志，其中 486 行包含应用标识，按应用标识与 `fatal/JsError/crash` 交叉匹配为 0；记录见 `device-log-check.txt`。这仅说明检查时的日志缓冲区未找到匹配项。

最终真机保留已初始化状态，App 停在“今日”主界面，B2 / 25 分钟。B2 是手动模拟外部结果，供验收覆盖流程；用户可在“我的”重新定级。

## 计划偏差与遗留

- 在标记“认识”的词少于 15 个时，抽查实际题数为认识词数量；0 个时直接给结果，避免凭空出题。
- 原计划优先 Hypium，但命令行单测使用零依赖 TypeScript + Node 原生测试，真实结果见日志。
- 本轮 15 道抽查使用固定点击验证完整路径，并非真实英语水平评估；B2 也是手动模拟的外部结果，不应视为阿杰的实际水平。
- M1 实现与开发侧真机走查已完成，仍待阿杰亲自验收；在此之前不进入 M2/M3。
