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

`../.harmony-cli/bin/hvigorw.bat assembleHap --mode module -p product=default -p buildMode=debug --no-daemon` 构建成功；构建日志：`D:/yangyj/yinyuxuexi/artifacts/m1/build.log`。

## 真机验证

设备 `3KN0224C06025518`。已执行全新卸载和安装签名调试 HAP，两项成功。随后 `aa start` 返回 `10106102: The device screen is locked during the application launch`。真机已锁屏，需阿杰手动解锁。依照约束未尝试绕过锁屏；引导点击、外链跳转、冷启动持久化、数据库实际导入数量、崩溃日志与截图目前均**待验证**。

截图清单：待真机解锁后补充于 `D:/yangyj/yinyuxuexi/artifacts/m1/`。

## 计划偏差与遗留

- 在标记“认识”的词少于 15 个时，抽查实际题数为认识词数量；0 个时直接给结果，避免凭空出题。
- 原计划优先 Hypium，但命令行单测使用零依赖 TypeScript + Node 原生测试，真实结果见日志。
- M1 真机步骤尚未完成，当前不得把 M1 标为验收通过，也不得进入 M2/M3。
