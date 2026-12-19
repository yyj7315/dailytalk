# 日常英语 DailyTalk · M0 真机验证与收尾报告

日期：2026-12-19。只执行 M0；未进入 M1，未发布，未发送华为工单。真机装机与四 Tab 冒烟完成；**13 个外链的真机浏览器验证未完成，资源池仍不能验收**。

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

## 3. 系统浏览器外链验证

`bm dump -a` 找到系统浏览器 `com.huawei.hmos.browser`。向执行环境提交带 URL 的 `hdc shell aa start ... -U <url>` 命令时，命令在启动前被策略拒绝，**没有在真机打开任何目标 URL，也没有浏览器截图**。不带 URL 的隐式启动返回 `10103101 Failed to find a matching application`。下表真机结果均为 `uncertain / 未测`，截图为无；此前本机 HTTP 结果不能当作真机结论。`resources.json` 暂保留本机直连探测状态及「未进行真机浏览器验证」注记，不虚构真机可达性。

| 不同 URL | 既有本机直连 | 真机结果 | 真机关键内容 | 截图 |
|---|---|---|---|---|
| https://elllo.org/ | HTTP 200 | uncertain／未测 | 未打开 | 无 |
| https://www.esl-lab.com/ | HTTP 200 | uncertain／未测 | 未打开 | 无 |
| https://breakingnewsenglish.com/ | HTTP 200 | uncertain／未测 | 未打开 | 无 |
| https://learnenglish.britishcouncil.org/free-resources | 超时 | uncertain／未测 | 未打开 | 无 |
| https://www.bbc.co.uk/learningenglish/english/features/6-minute-english | 超时 | uncertain／未测 | 未打开 | 无 |
| https://learningenglish.voanews.com/ | 超时 | uncertain／未测 | 未打开 | 无 |
| https://www.newsinlevels.com/ | HTTP 403 | uncertain／未测 | 未打开，403 成因未定 | 无 |
| https://www.bbc.co.uk/learningenglish/english/features/pronunciation | 超时 | uncertain／未测 | 未打开 | 无 |
| https://dictionary.cambridge.org/ | HTTP 200 | uncertain／未测 | 未打开 | 无 |
| https://youglish.com/ | HTTP 403 | uncertain／未测 | 未打开，403 成因未定 | 无 |
| https://www.efset.org/ef-set-50/ | HTTP 200 | uncertain／未测 | 未打开 | 无 |
| https://www.efset.org/quick-check/ | HTTP 200 | uncertain／未测 | 未打开 | 无 |
| https://learnenglish.britishcouncil.org/ | 超时 | uncertain／未测 | 未打开 | 无 |

原 `tools/check_links.py` 对 17 条资源记录对应的 13 个 URL 禁用 Python 环境代理做 15 秒 GET；本机 `verified` 只表示 HTTP 正常响应，`blocked` 表示超时，`untested` 表示 403。本轮未核查手机代理或网络状态。`artifacts/links/` 没有可据以判读的外链截图。

## 4. 资源池缺口与候选来源

计划要求每个「技能 × A1/A2/B1/B2」组至少 **2 主 + 2 备**。此前按本机探测列为 primary 的 6 条记录已暂降为 backup，并注明真机未测；当前没有真机验证可用的主用入口。听力的本机超时来源、阅读 B2 的单一来源、口语的来源不足、查词和定级主备数量不足都仍是缺口。没有以重复条目或未经真机实测的候选凑数。

后续可调查的候选来源：[ELLLO 分级课程](https://www.elllo.org/levels/)可评估听力及跟读，[ELLLO 短文听读](https://elllo.org/how/how-to-1-use-elllo.html)可评估阅读，[ReadTheory](https://readtheory.org/)可评估分级阅读。这些仅是网站资料提示，**本次均未在真机实测，不写入资源池，也不计入主备覆盖**。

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

1. 在真机系统浏览器逐条打开上述 13 个 URL，等待加载、保存截图并据实际画面判定 reachable／blocked／challenge／uncertain；随后回写 `resources.json` 的日期、真机注记和主备角色。
2. 补齐每个「技能 × 级别」的 2 主 + 2 备，候选必须先实测可达，缺口保持真实。
3. 华为类目／资质问题待阿杰决定是否咨询；本次没有发送工单。

M0 到此停止，等待阿杰验收后再决定后续工作。
