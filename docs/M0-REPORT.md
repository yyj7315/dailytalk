# 日常英语 DailyTalk · M0 立项准备报告

日期：2026-12-19。依据已确认的项目计划 v1.0，仅执行 M0。**当前 M0 未达到真机验收标准**：设备离线，尚无新包名的调试签名与真机外链记录。华为类目/资质尚待咨询。

## 1. 设备与环境

| 检查项 | 本次结果 |
|---|---|
| `hdc list targets -v` | 使用 HarmonyOS 26 工具包中的 hdc 执行，输出 `[Empty]`；没有联机设备。型号、系统版本和 API 均不能由本次实测确认。旧项目记录的 `PLA-AL10 / HarmonyOS 7.0.0.111 / API 26` 仅作参考。 |
| DevEco Studio | 本机 PATH、常见安装目录、卸载项和开始菜单未定位到 IDE 可执行文件；本次未验证 IDE 可用性。 |
| 命令行工具 | 旧项目目录旁的只读参考工具包：HarmonyOS Command Line Tools `26.0.0.865`，Hvigor `6.26.9`，ohpm `26.0.0.630`；工具包声明 HarmonyOS 26.0.0 Release / API 26 SDK。 |
| SDK 路径 | 原工具包路径含中文，资源编译器拒绝非 ASCII 参数。通过工作区英文路径的目录联接 `.harmony-cli` 指向原工具包后编译成功；原项目文件未修改。 |
| SDK 配置 | `targetSdkVersion` 和 `compatibleSdkVersion` 均为 `26.0.0`；`oh-package.json5` 模型版本为 `26.0.0`。编译工具链使用 API 26。 |

工作区联接 `D:\yangyj\yinyuxuexi\.harmony-cli` 位于仓库外，只用于在纯英文路径调用工具链；它不是 Git 交付物。无本次真机截图。

## 2. 工程与编译

- 工程：`D:\yangyj\yinyuxuexi\daily-english`，HarmonyOS Stage / ArkTS `entry` 模块，包名 `com.yongjie.dailytalk`，应用名「日常英语」，首页显示 DailyTalk、M0 状态和「今日 / 资源 / 进度 / 我的」四个可切换占位 Tab。
- 构建命令：`D:\yangyj\yinyuxuexi\.harmony-cli\bin\hvigorw.bat assembleHap --mode module -p product=default -p buildMode=debug --no-daemon`。
- 结果：`BUILD SUCCESSFUL`；HAP 为 `entry/build/default/outputs/default/entry-default-unsigned.hap`，**32139 字节**，SHA-256 `2AE34EF2F205BC375F167A6234C03DAE12B0A941D74956D7B4058E2AFB7FFFD6`。
- 签名与装机：构建日志显示 `No signingConfig found for product default`。当前产物未签名，不能作为已跑通的真机调试包；设备亦未联机，故未安装、未启动、未截图。需为新包名配置独立调试证书和 Profile，材料只保存在本机并加入忽略规则。

## 3. 外链可达性（仅本机直连 HTTP 探测，非真机实测）

`tools/check_links.py` 对计划 §4.1 全部 17 条资源记录对应的 13 个不同 URL 发起 GET，禁用 Python 环境代理，超时 15 秒。`verified` 仅表示本机收到正常 HTTP 响应；`blocked` 表示本机请求超时；`untested` 表示 403 可能由人机校验或访问限制导致，不能据此判定真人浏览器是否可用。**没有真机浏览器点开记录，也未能验证系统层 VPN/路由状态。** `verifiedAt` 均为 `2026-12-19`，记录的是本机探测日期。

| URL | 技能 | 级别 | 主备 | 本机结果 | 备注 |
|---|---|---|---|---|---|
| https://elllo.org/ | 听力 | A1–B2 | 主 | verified | HTTP 200；同一入口也用于口语。 |
| https://www.esl-lab.com/ | 听力 | A1–B2 | 主 | verified | HTTP 200。 |
| https://breakingnewsenglish.com/ | 听力 | A1–B2 | 主 | verified | HTTP 200；同一入口也用于阅读。 |
| https://learnenglish.britishcouncil.org/free-resources | 听力 | A1–B2 | 备 | blocked | 读取超时；原计划主用，本机未通，暂降为备选。 |
| https://www.bbc.co.uk/learningenglish/english/features/6-minute-english | 听力 | B1–B2 | 备 | blocked | 连接超时。 |
| https://learningenglish.voanews.com/ | 听力 | A2–B1 | 备 | blocked | 连接超时。 |
| https://learnenglish.britishcouncil.org/free-resources | 阅读 | A1–B2 | 备 | blocked | 与上方同一 URL；读取超时。 |
| https://breakingnewsenglish.com/ | 阅读 | A1–B2 | 主 | verified | HTTP 200。 |
| https://www.newsinlevels.com/ | 阅读 | A1–B1 | 备 | untested | HTTP 403；可能需要真人浏览器。 |
| https://learnenglish.britishcouncil.org/free-resources | 口语 | A1–B2 | 备 | blocked | 与上方同一 URL；读取超时。 |
| https://elllo.org/ | 口语 | A1–B2 | 主 | verified | HTTP 200。 |
| https://www.bbc.co.uk/learningenglish/english/features/pronunciation | 口语 | A2–B2 | 备 | blocked | 连接超时。 |
| https://dictionary.cambridge.org/ | 查词 | A1–B2 | 备 | verified | HTTP 200；工具入口。 |
| https://youglish.com/ | 查词 | A2–B2 | 备 | untested | HTTP 403；真人浏览器结果未知。 |
| https://www.efset.org/ef-set-50/ | 定级 | A1–B2 | 主 | verified | HTTP 200。 |
| https://www.efset.org/quick-check/ | 定级 | A1–B2 | 备 | verified | HTTP 200。 |
| https://learnenglish.britishcouncil.org/ | 定级 | A1–B2 | 备 | blocked | 读取超时。 |

`resources.json` 包含计划 §4.2 的全部字段，并按技能、级别数组和主备角色组织。计划要求每个「技能 × 级别」组至少 2 主 + 2 备；**当前未满足**，尤其阅读、口语资源不足。没有以重复条目或未验证链接虚构覆盖。待真机核验后补选可用入口，达到数量要求前不能把资源池视为定稿。

## 4. GitHub

- 公开仓库：<https://github.com/yyj7315/dailytalk>；仓库根为 `daily-english/`，远端 `git@github.com:yyj7315/dailytalk.git`，分支 `main`。
- 初始提交：`06aaaa1`，信息 `chore: M0 scaffold for DailyTalk (日常英语)`，已通过 SSH 推送。仓库创建时浏览器登录 `yyj7315`；凭据管理器中的 HTTPS 凭据调用 GitHub API 返回 401，未打印或落盘凭据。
- README 包含项目简介、M0 阶段、目录、构建方法、NGSL CC BY-SA 4.0 / ECDICT MIT 计划来源、第三方版权归原站和不收集个人信息声明；代码附 MIT 许可。仓库当前无词表数据。
- `.gitignore` 排除签名证书、密钥、Profile、`.deveco-local`、构建产物等；初始提交文件列表已人工核对，没有签名材料或凭据。

## 5. 华为类目/资质咨询稿（待阿杰发送）

> 您好，我们计划以已实名认证的个人开发者主体，在华为应用市场发布「日常英语（DailyTalk）」，包名 `com.yongjie.dailytalk`。该 App 面向成人日常英语自学，提供本机学习计划、单词复习、任务打卡和进度统计；不售卖课程，不提供未成年人或学校教学内容，无账号和后端，用户数据只存本机。第三方免费学习资源仅保存标题和入口链接，点击后由系统浏览器打开原站；不抓取、缓存或内嵌课程内容。应用纯免费，无广告、无内购。请协助确认：① 应选择哪个应用类目？② 个人开发者主体上架此形态需要哪些资质与材料（含软著、APP 备案、隐私政策）？③ 是否会被归入「学习教育类」并要求教育移动互联网应用程序备案？若需要，该备案是否接受个人主体，或需调整主体？烦请给出适用规则、提交入口与审核口径，方便我们按真实功能准备材料。谢谢。

**自查清单**：

- [ ] 确认个人开发者账号实名认证与上架主体一致。
- [ ] 保留本报告的真实功能说明和调试包，咨询时如实展示四个页面与后续规划。
- [ ] 请客服明确类目及资质要求，留存工单编号、回复原文和日期。
- [ ] 核对单机 APP 备案类型、软著、隐私政策公开 URL 的实际要求。
- [ ] 不以工具类目掩盖学习用途；如审核要求教育备案，先评估个人主体可办理性。

本次**未发送咨询，也未收到华为答复**，上述内容不能视为审核结论。

## 6. 遗留问题与阿杰需操作事项

1. 接入 HarmonyOS 真机后重跑 `hdc list targets -v`，确认型号、系统与 API；为 `com.yongjie.dailytalk` 创建独立调试签名/Profile，安装并启动 HAP，保存真机截图。当前未签名 HAP 不能代替装机验收。
2. 在真机系统浏览器、无代理/VPN 的目标运营商网络上逐条打开上表 13 个 URL，记录能否实际加载和关键内容能否使用；重点复核 British Council、BBC、VOA、News in Levels、YouGlish，并回写 `resources.json`。
3. 补齐每个「技能 × A1/A2/B1/B2」资源池的 2 主 + 2 备，先验证可达性再提升为主用。
4. 由阿杰向华为审核客服或 AGC 工单发送上方咨询稿，并将答复原文、工单号和日期补入后续记录。
5. 本阶段到此停止，不进入 M1。M0 真机与资质结论待阿杰验收。
