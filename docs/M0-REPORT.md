# 日常英语 DailyTalk · M0 真机验证与收尾报告

日期：2026-12-19。只执行 M0；未进入 M1，未发布，未发送华为工单。真机装机、四 Tab 冒烟与 13 条外链的真机系统浏览器实测均已完成：13 条中 10 条可加载、1 条人机校验拦截（News in Levels）、1 条安全验证（YouGlish）、1 条未确认（VOA 仍在加载，待复测）。资源池已按实测结果回写，但「每技能每级别 2 主 2 备」的覆盖仍未凑齐，见 §4。

## 1. 设备与签名构建

| 项目 | 实测结果 |
|---|---|
| 设备 | `hdc list targets -v` 输出 `3KN0224C06025518 USB Connected`。阿杰确认 PLA-AL10、HarmonyOS 7.0.0.111(SP12C00E111R4P3)、API 26、UDID `9FF2C3E8E4C6B5C8C81E13753A56742A2EDAFBCD3635D4C4497C0701A8D10049`。 |
| 工具 | Command Line Tools 26.0.0.865、Hvigor 6.26.9、ohpm 26.0.0.630、API 26 SDK。用仓库外 ASCII 路径联接 `.harmony-cli` 避开中文路径构建错误。 |
| 签名 | 阿杰已授权 `devecocli auth login` 并执行 `devecocli signature generate --product default`。本地签名材料在 `~/.ohos/config`，未入库。已对 `build-profile.json5` 执行 `git update-index --skip-worktree`，其私有 signingConfigs 不进入本次提交。 |
| HAP | 在仓库根执行 `../.harmony-cli/bin/hvigorw.bat assembleHap --mode module -p product=default -p buildMode=debug --no-daemon`；签名 HAP 为 `entry/build/default/outputs/default/entry-default-signed.hap`，78,034 字节，SHA-256 `77D0DEED87697C6BA747D221444BEB9C30111052E2E0DF152864BDC059A09725`。 |
| 装机包 | `bm dump -n com.yongjie.dailytalk` 显示包名 `com.yongjie.dailytalk`、`versionName: 0.0.1`、`versionCode: 1000000`、`debug: true`。 |

工程仍是 HarmonyOS Stage / ArkTS 四个占位 Tab；未改功能页、导入词表或实现月测。README 保留 MIT 代码许可、NGSL CC BY-SA 4.0 与 ECDICT MIT 的计划来源、第三方版权及本地隐私说明。

## 2. 真机验证

阿杰执行 `hdc install -r entry/build/default/outputs/default/entry-default-signed.hap` 和 `hdc shell aa start -a EntryAbility -b com.yongjie.dailytalk` 均成功。本轮通过 `hdc shell uinput -T -c x 2611` 点击、`snapshot_display` 截图、`hdc file recv` 保存到工作区 `artifacts/`。屏幕为 1316 × 2832。

| Tab | 真机画面 | 截图 |
|---|---|---|
| 今日 | 「日常英语 / DailyTalk / M0 · 立项准备」，今日高亮 | `artifacts/m0-home.jpeg`（阿杰已保存） |
| 资源 | 「资源 · 占位页」，资源高亮 | `artifacts/tab2.jpeg`（阿杰已保存） |
| 进度 | 「进度 · 占位页」，进度高亮 | `artifacts/m0-tab-progress.jpeg` |
| 我的 | 「我的 · 占位页」，我的高亮 | `artifacts/m0-tab-me.jpeg` |

最后点击「今日」返回首页。`hdc shell hidumper -e --list com.yongjie.dailytalk -n 10` 返回 `no records found.`，表示查询的异常退出列表没有记录。读取 `/data/log/faultlog/faultlogger` 被系统拒绝（`Permission denied`），不能声称所有日志均已核查。

## 3. 真机系统浏览器外链实测

方法：在真机上通过 `hdc shell aa start -a MainAbility -b com.huawei.hmos.browser -U <url>` 逐条用系统浏览器（`com.huawei.hmos.browser`，MainAbility）打开，等待 10–22 秒后 `snapshot_display` 截图并 `file recv` 到 `artifacts/links/`，按截图实际画面判定。测试时手机为双卡 5G + Wi-Fi 正常联网，未开代理。每次自动化打开后页面中部都会出现系统「暂无可用打开方式」弹窗（系统级提示，不影响页面在后方加载，实机手动点击网址时不一定出现）。截图均为 1316 × 2832。

| 不同 URL | 真机结论 | 真机看到的关键内容 | 截图（`artifacts/links/`） |
|---|---|---|---|
| https://elllo.org/ | reachable | ELLLO 首页正常加载，可见 A1–C1 分级入口 | `elllo.jpeg` |
| https://www.esl-lab.com/ | reachable | 首页正常加载，可见 ESL Cyber Listening Lab 内容 | `esllab.jpeg` |
| https://breakingnewsenglish.com/ | reachable | 首页正常加载，可见最新分级课程列表 | `bne.jpeg` |
| https://learnenglish.britishcouncil.org/free-resources | reachable | British Council 页面加载，首屏为 Cookie 提示 | `bc-free.jpeg` |
| https://learnenglish.britishcouncil.org/ | reachable | British Council 首页加载，首屏为 Cookie 提示 | `bchome.jpeg` |
| https://www.bbc.co.uk/learningenglish/english/features/6-minute-english | blocked | 两次实测（10s / 22s）均提示「网络连接不稳定，请点击屏幕重试」，未加载出页面 | `bbc6min.jpeg` |
| https://www.bbc.co.uk/learningenglish/english/features/pronunciation | blocked | 长时间停留在「页面内容较多，正在为您努力加载」，未加载出页面 | `bbcpron.jpeg` |
| https://learningenglish.voanews.com/ | uncertain | 首次 10s 仍在「页面内容较多，正在为您努力加载」；之后手机自动锁屏，无法继续复测 | `voa.jpeg`（首测时为加载页，后次截图被锁屏覆盖，需复测重拍） |
| https://www.newsinlevels.com/ | challenge | Cloudflare「Quick security check / We are seeing unusual automated traffic」拦截页，未进入正文 | `newsinlevels.jpeg` |
| https://dictionary.cambridge.org/ | reachable | 页面加载，首屏为隐私/Cookie 同意弹层 | `cambridge.jpeg` |
| https://youglish.com/ | challenge | 「正在进行安全验证」，未进入正文 | `youglish.jpeg` |
| https://www.efset.org/ef-set-50/ | reachable | EF SET 测试介绍页加载 | `efset50.jpeg` |
| https://www.efset.org/quick-check/ | reachable | EF SET English practice test 介绍页加载 | `efsetquick.jpeg` |

与桌面直连探测的差异：British Council 全系列与 EF SET 在手机 5G 下可加载（桌面直连此前超时）；BBC 两页在手机上同样不可达；VOA 未确认。`resources.json` 中 `reachability` 现取值 `reachable / blocked / challenge / uncertain`，`verifiedAt` 均为 `2026-12-19`，note 记录真机实测日期与所见。此前 `tools/check_links.py` 的桌面 HTTP 结果仅留作过程记录，不再作为主备依据。

## 4. 资源池覆盖与缺口

计划要求每个「技能 × A1/A2/B1/B2」组至少 **2 主 + 2 备**。按真机实测结果已把可加载的入口恢复为 primary、不可加载/被拦截的保持 backup，现状：

| 技能 | 主用（reachable） | 备选 | 结论 |
|---|---|---|---|
| 听力 | ELLLO、ESL Lab、Breaking News English、British Council free-resources（均 A1–B2） | BBC 6 Minute English（B1–B2，blocked）、VOA（A2–B1，uncertain） | 主用满足 2+；备选 B1–B2 有 2 条但均不可达，A1/A2 无可用备选 → 缺口 |
| 阅读 | Breaking News English、British Council free-resources（均 A1–B2） | News in Levels（A1–B1，challenge） | B2 无备选，A1–B1 仅 1 条且被拦截 → 缺口 |
| 口语 | ELLLO、British Council free-resources（均 A1–B2） | BBC Pronunciation（A2–B2，blocked） | A1 无备选，A2–B2 仅 1 条且不可达 → 缺口 |
| 查词 | Cambridge Dictionary（A1–B2） | YouGlish（A2–B2，challenge） | 仅 1 主 1 备（B2 无备选）→ 缺口 |
| 定级 | EF SET 50、EF SET Quick Check、British Council 首页（均 A1–B2） | — | 主用满足；无备选 → 缺口 |

没有用重复条目或未实测链接凑数。后续需补测并纳入的候选（仅在报告中提议，**未写入 `resources.json`、未实测**）：听力/口语 A1 级的 ELLLO 分级课程页与 British Council 分级筛选页直达链接；阅读 B2 的 ReadTheory、British Council 分级阅读直达链接；查词备选的 Merriam-Webster / Oxford Learner's Dictionaries；定级备选的剑桥英语测试页。补齐前，M1 的「推荐资源」先只用已 reachable 的入口。

## 5. GitHub、签名与咨询

公开仓库 <https://github.com/yyj7315/dailytalk>，仓库根 `daily-english/`，分支 `main`。本机签名材料、口令和证书内容未写入报告或提交；克隆后需重新生成调试签名。

### 华为类目／资质咨询稿（仅存档，待阿杰决定是否发送）

> 您好，我们计划以已实名认证的个人开发者主体，在华为应用市场发布「日常英语（DailyTalk）」，包名 `com.yongjie.dailytalk`。该 App 面向成人日常英语自学，提供本机学习计划、单词复习、任务打卡和进度统计；不售卖课程，不提供未成年人或学校教学内容，无账号和后端，用户数据只存本机。第三方免费学习资源仅保存标题和入口链接，点击后由系统浏览器打开原站；不抓取、缓存或内嵌课程内容。应用纯免费，无广告、无内购。请协助确认：① 应选择哪个应用类目？② 个人开发者主体上架此形态需要哪些资质与材料（含软著、APP 备案、隐私政策）？③ 是否会被归入「学习教育类」并要求教育移动互联网应用程序备案？若需要，该备案是否接受个人主体，或需调整主体？烦请给出适用规则、提交入口与审核口径，方便我们按真实功能准备材料。谢谢。

**自查清单**：

- [ ] 确认个人开发者账号实名认证与上架主体一致。
- [ ] 保留本报告的真实功能说明和调试包，咨询时如实展示四个页面与后续规划。
- [ ] 请客服明确类目及资质要求，留存工单编号、回复原文和日期。
- [ ] 核对单机 APP 备案类型、软著、隐私政策公开 URL 的实际要求。
- [ ] 不以工具类目掩盖学习用途；如审核要求教育备案，先评估个人主体可办理性。

本次**未发送咨询，也未收到华为答复**，上述内容不能视为审核结论。


## 6. 遗留事项

1. 解锁手机后复测 VOA（`learningenglish.voanews.com`），补回真实截图并更新 `resources.json` 的 reachability；同样复测 News in Levels 与 YouGlish，确认「正常人工点击」是否仍被拦截。
2. 按 §4 列表补测候选入口，补齐每个「技能 × 级别」的 2 主 + 2 备，缺口保持真实。
3. 华为类目／资质问题待阿杰决定是否咨询；本次没有发送工单。
4. 发布（应用市场上架）尚未开始：当前仅是 M0 占位工程，需先完成 M1–M3 功能、M4 真机回归与上架准备（正式发布证书/Profile、隐私政策、软著、APP 备案、应用市场素材），再进入 M5 提审。

M0 到此停止，等待阿杰验收后再决定后续工作。
