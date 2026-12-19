# M4：真机回归与上架准备 开发记录

- 日期：2026-12-19
- 状态：进行中（隐私政策 URL、真机全量回归、自定义/分享资源、应用图标与上架截图已完成；软著/备案/AGC 待办）

## 1. 隐私政策公开 URL（已完成）

**公开地址（AGC 应用信息「隐私政策链接」填此地址）：**

<https://dailytalk-privacy.app.workbuddy.host/?sharecode=NNE4DHENO2>

- 托管方式：静态单页（`D:/yangyj/yinyuxuexi/privacy-site/index.html`），通过应用发布能力上线，HTTPS，页面无脚本、无统计、无 Cookie、无外部字体/CDN，移动端自适应并支持系统深色模式。
- 内容：与 `docs/PRIVACY-POLICY.md` 八节一致（纯本地不收集 / 本机数据 / 麦克风权限且拒绝可用 + 仅查联网状态的网络权限 / 第三方外链与版权 / 数据删除 / 未成年人 / 词表许可与开源 / 更新与联系）；在联系一节补充了开发者邮箱 <88968851@qq.com>（来自仓库公开提交信息）与 GitHub Issues。
- 线上同步：回归新增的 `GET_NETWORK_INFO` 网络状态权限说明已写入 `privacy-site/index.html` 并重新发布覆盖线上页（链接不变，2026-12-19 21:05 校验线上页已含该说明）。
- 校验：`curl -L` 带 `sharecode` 返回 `200`、`text/html`、标题「日常英语 DailyTalk 隐私政策」；**不带 `sharecode` 访问根路径返回 403「链接不完整」**，因此对外一律使用上面带参数的完整链接。
- 管理入口：设置—数据管理—应用（在列表中可查看/更新/下线该发布页）。

**仓库内镜像（备用，可选启用）：**

- 已提交 `docs/privacy.html`（与线上页同一份 HTML）与 `docs/index.html`（落地页：隐私政策 + 开源仓库入口）。
- 仓库 GitHub Pages 当前未启用（`https://yyj7315.github.io/dailytalk/` 返回 404），且本机存储的 GitHub 凭据无 API 权限，无法代为开启。若需要 `https://yyj7315.github.io/dailytalk/privacy.html` 作为第二可用地址：在仓库 `Settings → Pages → Build and deployment → Deploy from a branch → main /docs → Save` 即可；考虑到 GitHub Pages 在部分网络下访问不稳定，**主地址仍用上面的工作台托管链接**。

**同步更新：**

- `docs/PRIVACY-POLICY.md`：顶部加在线版本链接，第 8 节加邮箱与 Issues 联系方式。
- `README.md`：功能状态行补在线公开页链接。
- 工作区副本 `D:/yangyj/yinyuxuexi/docs/PRIVACY-POLICY.md` 同步。

## 2. 真机全量回归（已完成）

- 设备：华为 PLA-AL10，HarmonyOS 7.0.0.111（API 26），debug 构建（`main` + 本轮回归修复）。
- 时间：2026-12-19；截图见工作区 `artifacts/m4/`。

### 2.1 覆盖项与结果

| 场景 | 结果 | 截图 |
| --- | --- | --- |
| 全新安装 → 欢迎页 → 设置/定级（A1，每日 25 分钟）→ 今日页 | 通过 | r01–r05 |
| 词汇卡：认识 / 模糊 / 忘记 → 今日词汇完成，已学 6 词 | 通过 | r06–r08 |
| 听力 / 阅读：任务页「查看任务 / 切换资源」→ 系统浏览器 → 返回打卡 | 通过 | r09–r12、r16–r17 |
| 口语：外链 + 3 句示范 TTS + 录音回放/删除 + 流畅度/可理解度 3 星自评 | 通过 | r13–r17 |
| 12 条主外链逐条真机打开（听力 5、阅读 2、口语 2、词典 1、定级 2） | 均跳转系统浏览器 | `r_link_*.jpeg` |
| 跨天与月测：关闭自动日期，日期调至 2027-12-19 → 显示「月度小测已到期」→ 20 题词汇卷 → 听/读自检 + 口语自评 → 月报 79 分 → 保持 A1 → 历史报告可回看 | 通过（模拟未来周期无学习记录，完成率 0%；评分与分支规则另由单测覆盖） | r19–r26 |
| 日期改回 2026-12-19 后今日页/进度页自动刷新 | 通过 | r63 |
| 离线（飞行模式）：点外链提示「当前无网络，打开外部学习资源需先联网…」且不跳转；词卡、复习、统计、口语 TTS、录音回放离线可用 | 通过 | r31–r37 |
| 麦克风：拒绝后提示「麦克风未授权，可跳过录音直接自评」且可打卡；设置中重新授权后录音/回放/删除正常 | 通过 | r68–r76 |
| 大字体 + 大显示缩放：修复 4 处截断后复测 | 通过 | r41–r62 |
| 应用内隐私政策（7 节，含网络状态权限说明）与关于页 | 通过 | r77–r79 |
| 清空数据：我的 → 清空本机数据 → 二次确认 → 欢迎页；重启后仍为欢迎页 | 通过 | r83 |
| 重启持久化：系统重启并解锁后，级别 A1 / 每日 25 分钟、下次月测 2027-01-18、今日 2/4 已完成、口语已完成且自评 `{"fluency":3,"intelligibility":3}`、麦克风权限仍为已授权（`reqPermissionStates` 0,0） | 通过 | r81、r82 |
| 合规文案：无「官方 / 保过 / 提分」等违规表述；月报含「学习进度评估，不是官方等级证书」 | 通过 | r26、r79 |

### 2.2 回归中发现并修复的问题（随本次提交）

1. **离线点外链无任何提示**（之前仍调用 `openLink` 静默失败）
   - `Index.ets` 新增 `hasNetwork()`（`connection.hasDefaultNetSync()`），打开外链前检查；无网络时给出应用内提示 `OFFLINE_LINK_TIP`，不跳转。
   - `module.json5` 声明 `ohos.permission.GET_NETWORK_INFO`（系统自动授予、无弹窗，仅判断联网状态）。
   - 应用内隐私政策文案、`docs/PRIVACY-POLICY.md`、`docs/privacy.html`、线上源页 `privacy-site/index.html` 同步补充网络状态权限说明。
2. **从浏览器返回或跨天/月测到期后今日页不刷新**
   - `Index.ets` 增加 `onPageShow()`：回到前台且处于首页时刷新今日数据；若停在进度页同时刷新进度数据。
3. **大字体/大显示缩放下文字截断**
   - 备选资源按钮改为固定高度 58 + 2 行省略，基础资源按钮字号 13；等级筛选条字号 12、内边距 0；热力图图例加 `layoutWeight(1)`。

### 2.3 已知现象与未覆盖

- 深色模式：系统切到深色后应用界面仍为浅色（r43、r67），按已知现象记录；当前应用为固定浅色主题，不影响使用，后续再评估是否跟随系统。
- 冷启动耗时未做专门计时。
- 月测的「暂不升级」与巩固期分支已在 M3 真机覆盖；本轮月测只走了「保持级别」路径，升级/巩固/到期等分支由 42 项单测覆盖（`node --experimental-strip-types --test entry/src/test/*.test.mjs`，42/42 通过）。
- 回归结束后已用「清空本机数据」清空测试数据，手机停在欢迎页。

## 3. 其余 M4 事项（待办）

- [x] 真机全量回归（见第 2 节）
- [x] 应用图标与上架截图（见第 5 节）
- [ ] 软著材料（源码 60 页 + 说明书）
- [ ] APP 备案
- [ ] AGC 建应用、正式签名 `.app`、上架自检清单

## 4. 同级备选支持自定义资源与系统分享接收（2026-12-19 完成）

### 4.1 需求

- 学习资料「同级备选」里的资源可以自己添加；
- 刷抖音时看到好的英语资源，可从系统分享面板直接分享到本应用保存。

### 4.2 实现

- `service/custom.ts`（纯函数，可单测）：
  - `normalizeCustomUrl` / `validateCustomResource`：只接受 http/https，未写协议自动补 `https://`，拒绝 `javascript:`、`data:`、`file:`、空格、无域名等；名称必填且 ≤ 40 字。
  - `buildCustomResource`：自定义资源 `role: custom`、全级别 A1–B2、来源「我的资源」、`custom: true`。
  - `parseSharedResource`：从抖音等分享文案中提取首条链接与标题，清洗「复制打开抖音 / 复制此链接 / 打开抖音搜索 / 直接观看视频 / 查看TA的更多作品」等模板及分享码 token（含系统分享面板文案里的 `:1pm`、`VLJ:/`、`m@d.AT` 等随机码），并对被省略号截断的标题去掉省略号及前面半截英文词（`强烈推荐As...` → `强烈推荐`），无标题时回退「抖音分享」，无链接时给出提示。
- `service/plan.ts`：同级备选纳入 `role === 'custom'`；主资源池仍只取内置 `primary`，自定义资源只作为备选，不抢占每日主资源。
- `data/DailyRepository.ets`：新增 `user_resources` 表（id/title/url/skill/createdAt），启动时加载并合并进资源列表；`addCustomResource` / `deleteCustomResource`；`clearAllData` 一并清空 `user_resources` 并还原内置资源列表。
- `pages/Index.ets`：
  - 任务详情页「同级备选」选中项高亮，自定义项带两步确认删除；「＋ 添加我的资源」表单（名称、链接、校验提示），保存后即时刷新今日任务与当前任务；
  - 资源库显示「我的添加 · 仅本机 · 技能」；清空数据确认文案与隐私政策第 2 节同步；
  - 新增「添加分享的学习资源」面板：接收分享文本 → 预填解析的标题/链接，可选听力/口语/阅读（默认听力），确认后保存到本机，支持冷启动、后台、前台场景，普通启动不弹出。
- `service/shareBus.ts` + `entryability/EntryAbility.ets` + `module.json5`：注册 `skills: ohos.want.action.sendData`。uris 同时声明 `type: text/plain`（旧式隐式匹配）与 `scheme: file + utd: general.plain-text / general.text, maxFileSupported: 1`——系统分享面板（Share Kit）按 UTD 匹配，只写 `type` 时应用不会出现在面板列表里。`onCreate` / `onNewWant` 先读取 `ohos.extra.param.key.content`（并兜底 `shareContent` / `content` / `text` / `ability.params.stream` / `http` uri），取不到时调用 Share Kit 的 `systemShare.getSharedData(want)` 解析面板传入的 `SharedRecord`（`content` / `title`），统一交给页面；日志不打印分享正文。
- 文档：`README.md`、`docs/PRIVACY-POLICY.md`、`docs/privacy.html`、`privacy-site/index.html` 补充自定义/分享资源的本机存储与本地解析说明（`privacy-site/index.html` 已重新发布并覆盖线上页，链接不变，校验线上页已含「从系统分享接收」与「分享文字」说明）。

### 4.3 验证（真机 PLA-AL10）

- 单测：新增 `entry/src/test/custom.test.mjs` 11 例，全量 53/53 通过（`node --experimental-strip-types --test entry/src/test/*.test.mjs`）；覆盖 URL 规范化/拒绝项、表单校验、自定义资源字段、同级备选只作备选不抢主资源、当日选中记忆、抖音文案解析与标题清洗（含 ShareKit 截断标题 + 随机码 token 的真实文案）。
- 应用内添加（r84–r92）：听力任务详情 → 打开添加表单 → 空保存提示「请填写资源名称」→ 名称「BBC 6 Minute English」、链接只填 `bbc.co.uk/learningenglish` → 保存后「同级备选」5→6 条并出现「我的添加」行 → 选中后今日资源变为「BBC 6 Minute English · 我的资源」→ 打开跳转系统浏览器 `bbc.co.uk`（已自动补 https）→ 杀进程重启后备选仍为 6 条 → 两步确认删除后恢复 5 条。
- 系统分享模拟（r93–r98）：
  - 冷启动：`aa start -a EntryAbility -b com.yongjie.dailytalk -A ohos.want.action.sendData -t text/plain --ps ohos.extra.param.key.content "8.76 复制打开抖音，看看【每日英语的作品】每天学 5 句日常口语 https://v.douyin.com/iRNBho6u/ ..."` → 直接弹出面板，预填标题「每天学 5 句日常口语」与链接 → 选「口语」保存 → 今日口语卡同级备选 2→3 条，口语任务页出现「每天学 5 句日常口语 · 我的添加」，重装/重启后仍在 → 删除后恢复 2 条。
  - 热启动（应用在前台）：再次发送分享 → 面板正常弹出；修复「打开抖音搜索」模板清洗后，无标题文案回退为「抖音分享」。
  - 普通启动（`aa start -a EntryAbility -b com.yongjie.dailytalk`）不出现分享面板，仍进入今日页。
- 真机「抖音精选」41.7.0 实测（r113–r133）：
  - 首次走真实入口时，视频 → 右下分享 → 操作行左滑 →「系统分享」→ 兼容分享面板里没有本应用（同一 Want 用 `aa start` 隐式触发能出现在「选择打开方式」里）。原因是面板按 UTD 匹配，原先只声明了 `type: text/plain`；补充 `scheme: file + utd: general.plain-text / general.text` 并接入 `systemShare.getSharedData` 后重装，面板第二排出现「日常英语」。
  - 「GPT 教程」视频（r114–r129）：面板点「日常英语」→ 应用弹出「添加分享的学习资源」，预填「GPT等等Ai大模型！网页插件教程✨。强烈推荐」与 `https://v.douyin.com/PYf7QBH-Nd0/`（原分享文案里的 `As...`、`:1pm 07/25 VLJ:/ m@d.AT` 已清洗）→ 选「口语」保存 → 提示已添加到口语同级备选 → 今日页口语卡备选 2→4（加上前一条旧清洗规则保存的测试项），任务页出现两条「我的添加」→ 两条分别两步确认删除，提示「已删除自定义资源」，口语备选恢复 2 条。
  - 冷启动（先 `aa force-stop com.yongjie.dailytalk` 再走同一路径，r130–r133）：点「日常英语」冷启动直达分享面板，预填标题/链接一致；点「取消」回到今日页，未新增数据；普通启动仍不弹面板。
- 清理：测试添加的自定义资源已全部删除，听力/口语/阅读同级备选恢复为 5/2/2 条，手机停在今日页（B1·每日 15 分钟）。

### 4.4 说明与待办

- 已在真机「抖音精选」41.7.0 走通「分享 → 系统分享 → 日常英语 DailyTalk → 保存」与冷启动路径；抖音主应用（`com.ss.hm.ugc.aweme`）未单独走，分享文案格式相同时应一致。
- 踩坑记录：Share Kit 分享面板只认 `utd`（不认 `type`）；旧的 `aa start` 隐式匹配则按 `type`，所以两套声明都要保留。
- 分享文字只在本机解析与保存，不上传；保存前用户可修改名称、链接与技能。
- 隐私政策文案已更新（自定义/分享资源本机存储与解析），线上隐私页已重新发布覆盖，链接不变。

## 5. 应用图标与上架截图（2026-12-19 完成）

### 5.1 应用图标（分层）

- 设计：品牌深青蓝 `#176381` 纯色背景，前景为白色对话气泡「英」+ 右上角琥珀色小气泡「A」，呼应日常对话与英语学习；无圆角、无内边距、无渐变/投影，圆角与遮罩交给系统生成。
- 包内分层资源（`AppScope/resources/base/media/`）：
  - `background.png`：1024×1024，RGB，无透明通道、纯色；
  - `foreground.png`：1024×1024，RGBA，透明区域 alpha=0，仅抗锯齿边缘为半透明；
  - `layered_image.json`：`background → $media:background`，`foreground → $media:foreground`；
  - `AppScope/app.json5`：`icon` 改为 `$media:layered_image`；
  - `entry/src/main/module.json5`：移除 EntryAbility 上覆盖的 `"icon": "$media:app_icon"`（module 的 icon 优先级高于 app，会让分层图标失效），保留 `startWindowIcon: "$media:app_icon"` 与启动背景；`AppScope` 与 `entry` 下的 `app_icon.png` 均替换为新版扁平图标，供启动窗/旧引用使用。
  - 源文件：`docs/store/icon/`（`background.svg`、`foreground.svg`、`icon.svg`）。
- 真机验证（PLA-AL10）：重新构建安装后，桌面应用抽屉搜索「日常英语」图标正常显示——系统圆角遮罩正常、无自带圆角重影、无透明栅格/锯齿/切角（`artifacts/m4/icon/icon_search.jpeg`、`launcher_icon_crop.png`）。
- 上架图标文件（AGC 传其一，与包内图标保持一致）：`docs/store/app_icon_1024.png`（1024×1024 RGB PNG，约 21 KB，≤3 MB）、`docs/store/app_icon_216.png`（216×216 RGB PNG，约 8 KB）。

### 5.2 上架截图（6 张，1080×1920 PNG）

规格：竖屏 9:16、1080×1920、PNG、3–10 张、单张 ≤5 MB（AGC 手机素材规范）。全部取自真机 PLA-AL10（1316×2832）实际界面，界面内容未改动、未伪造功能。

| 文件 | 素材文案（主题） | 手机内真实界面 | 实机数据 |
| --- | --- | --- | --- |
| `docs/store/shot_01_today.png` | 01 今日计划：「每天 15 分钟，英语练进日常」 | 今日页：进度环、今日达标、下次月度小测、词汇/听力任务卡 | B1 · 每日 15 分钟；4/4 已完成；连续学习 1 天 |
| `docs/store/shot_02_vocab.png` | 02 词汇词卡：「高频词卡，按记忆节奏复习」 | 词汇学习：`achievement`、音标、美音发音、词典外链、释义与忘记/模糊/认识自评 | 1 / 10；n. 完成，成就，功业 |
| `docs/store/shot_03_speaking.png` | 03 口语跟读：「听完示范，跟着开口说」 | 口语任务：今日情景「看医生」、内置示例句、示范播放、打开学习内容、同级备选 | 预计 3 分钟 |
| `docs/store/shot_04_progress.png` | 04 学习统计：「每天一点，坚持看得见」 | 进度页：连续/累计/时长统计卡、2026 年 12 月学习热力图与词汇掌握 | 连续 1 天 · 累计 1 天 · 约 15 分钟 |
| `docs/store/shot_05_resources.png` | 05 资源库：「原版学习资源，按级别挑着学」 | 资源库：搜索、技能筛选、级别筛选、资源卡（打开/收藏/打不开） | 17 条内置免费外链 |
| `docs/store/shot_06_report.png` | 06 月度小测：「每月一次小测，进步有迹可循」 | 月度报告已生成：综合评估分、分项、评估周期概况、结论与建议 | 综合 62：词汇 10/20→50%（权重 60%）、完成率 100%（20%）、自评均分 3/5（20%）；结论保持当前级别 |

- 版式：统一「品牌行（新图标 + 日常英语 DailyTalk）+ 序号主题胶囊 + 两行标题（关键词深青蓝强调）+ 副标题 + 深色窄边框手机展示真实页面」，浅青渐变背景 + 琥珀色圆环呼应图标；标题与副标题是素材文案，手机屏幕内全部为真实界面截图。
- 制作方式：`.workbuddy/make_store_shots.py` 用 Edge headless 按 1080×1920 渲染（HTML 中间文件在 `artifacts/m4/store/build/`，原图与预览在 `artifacts/m4/store/`）。
- 校验：6 张均为 1080×1920 PNG，单张约 474–698 KB（≤5 MB）；手机内截图按原比例缩放，无拉伸变形。

### 5.3 过程中修复

- 今日页任务卡片在口语打卡后直接显示原始 JSON 自评（`自评 {"fluency":3,"intelligibility":3}`）；`Index.ets` 新增 `ratingText()`，把口语 JSON 格式化为「流利 3/5 · 清晰 3/5」，其余自评原样显示；重新构建安装后历史打卡数据按新格式显示。
- 截图准备时清理了分享测试残留的一条自定义资源（听力备选「抖音分享 · 我的添加」），两步确认删除后恢复。

### 5.4 说明与待办

- 截图完成后已在真机用「我的 → 清空本机数据」清空演示数据（B1/每日 15 分钟、今日 4/4、1 条月度报告与测试资源），手机回到欢迎页，应用与麦克风权限保留。
- M4 剩余：软著材料（源码 60 页 + 说明书）、APP 备案、AGC 建应用/正式签名 `.app`/上架自检清单。

## 6. 资源删除与替换（M4 补充）

### 6.1 能力与规则

- 内置资源（含今日主资源、同级备选、资源库条目）与「我的资源」统一支持「替换」与「删除」：
  - 替换：把该条资源的名称与链接换成用户自己的（同一条目、同一 id），技能、级别、分钟与学习步骤保持不变；内置资源替换后显示「我的替换 · 仅本机」，可随时「恢复默认」还原内置名称与链接；我的资源替换即更新名称/链接。
  - 删除：内置资源在本机隐藏（不删词库与外链数据），可在资源库底部「全部恢复」；我的资源直接删除。两者均两步确认（删除 → 确认删）。
- 存储：`DailyRepository` 新增 `hidden_resources (id, hiddenAt)` 与 `resource_overrides (id, title, url, updatedAt)` 表；启动时由内置 `resources.json` + 覆盖/隐藏/自定义记录实时组合 `resources`；`clearAllData` 一并清空并恢复内置列表。
- 计划：抽出 `selectPrimaryResource`（今日计划与月度资源共用）。内置可达主资源仍按最久未用轮换，被替换的内置主资源保持主位并打开新链接；仅当某技能/级别没有任何内置主资源时，才从「我的资源」或可达内置备选中选主资源，避免删光后任务空置；有内置主资源时自定义资源仍只进同级备选。
- UI：任务详情的主资源区与每条备选均有「替换 / 删除」；资源库每张卡片新增第二行「替换 / 删除」及底部「已删除 N 条内置资源 · 全部恢复」；替换使用同一套校验（`validateCustomResource`，自动补 https、拒绝非 http/https）。

### 6.2 单测

- `node --experimental-strip-types --test entry/src/test/*.test.mjs`：56/56 通过（新增 plan 4 例：替换保留主位并输出新链接、内置主存在时我的资源不进主位、删光内置主后由我的资源顶上、不可达备选不顶位）。

### 6.3 真机验证（PLA-AL10，A1 / 15 分钟）

- 主资源替换：听力任务详情点主资源「替换」→ 表单预填 Breaking News 标题与链接 → 链接追加 `/my` → 保存后今日资源显示「我的替换」，任务/资源库同步更新 → force-stop 重启仍保留 → 打开替换表单出现「恢复默认内置链接」→ 恢复后回到原 provider。
- 资源库替换与恢复：资源库点 Randall's ESL Lab「删除/替换」行中的「替换」→ 独立表单页修改链接并保存 → 资源库显示「我的替换 · 仅本机 · 听力」→ 再次进入表单点「恢复默认内置链接」→ 还原为「主链接 · 可正常打开」。
- 删除内置与恢复：听力备选 ELLLO 两步删除 → 同级备选 3→2、详情提示「可在资源库底部恢复」→ 重启保持 2 条 → 资源库底部出现「已删除 1 条内置资源」→ 点「全部恢复」→ 今日页恢复 3 条、ELLLO 回归。
- 自定义资源：添加 `My Reading Link`（无协议链接自动补 `https://`）→ 同级备选出现「我的添加」→ 「替换」修改链接 → 「已更新我的资源」→ 两步删除 → 消失；无残留。
- 数据库核对（拉库）：`user_resources` / `hidden_resources` / `resource_overrides` 表存在且测试清理后计数均为 0；`word_progress` / `study_log` 仍为 0。手机恢复原状（A1 / 15 分钟、全部内置资源、无自定义/覆盖/隐藏记录）。
- 隐私文本：应用内隐私页、`docs/PRIVACY-POLICY.md`、`docs/privacy.html`、`privacy-site/index.html` 已补充「内置资源替换（名称与链接）与删除记录仅存本机、清空数据一并删除」；线上隐私页尚未重新发布同步该句。

### 6.4 说明

- 「删光某技能全部内置主资源后由我的资源顶上主位」的真机场景未逐一走查，由单测覆盖；其余链路均已真机验证。
