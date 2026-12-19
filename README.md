# 日常英语 · DailyTalk

面向成人日常英语自学的 HarmonyOS Stage / ArkTS 原生应用。纯本地、免费、无账号；第三方学习内容通过系统浏览器访问。

## 功能状态

M1 已验收：首次引导、每日时长、离线 5,000 词定级、可选 EF SET 校准与四 Tab。M2 增加每日四项计划、词汇 SRS、听力/阅读/口语自评打卡、应用内口语练习提示与本机录音回放、按级别轮换的第三方资源库及收藏。M3 完成：进度页统计（连续学习天数、月历热力图、累计时长、词汇掌握度、各技能完成天数、定级记录）+ 月度小测与月报（30 天周期、词汇 20 题、听力/阅读自检与口语自评、加权综合分、升级/保持/巩固建议、历史月报、升级建议确认后切级别与词带）+ 隐私政策/来源声明页 + 清空本机数据。M3 记录见 [docs/M3-REPORT.md](docs/M3-REPORT.md)，隐私政策见 [docs/PRIVACY-POLICY.md](docs/PRIVACY-POLICY.md)（在线公开页：<https://dailytalk-privacy.app.workbuddy.host/?sharecode=NNE4DHENO2>）；M2 记录见 [docs/M2-REPORT.md](docs/M2-REPORT.md)；M1 记录见 [docs/M1-REPORT.md](docs/M1-REPORT.md)。

补充（M4 资源删除与替换）：所有内置学习资源（含当前主资源）和「我的资源」都可删除或替换。「替换」会用你的名称和链接覆盖该条资源（技能、级别与学习步骤不变，仅存本机），内置资源可随时恢复默认；「删除」内置资源仅在本机隐藏，可在资源库底部一键全部恢复；删除采用两步确认。若某技能/级别删光了全部内置主资源，今日计划会自动用你的资源（或可达的内置备选）顶替主任务位，其余情况自定义资源仍只进入同级备选。数据表新增 `hidden_resources`、`resource_overrides`，清空本机数据时一并清除。

补充（M4 回归）：任务页「同级备选」支持自行添加、切换和删除本机自定义资源（仅存本机）；应用注册了系统分享接收（`ohos.want.action.sendData`，同时声明 Share Kit 的 UTD `general.plain-text` / `general.text` 与 `text/plain`），已在真机「抖音精选」实测：视频页「分享 → 操作行左滑 → 系统分享 → 日常英语」后会弹出面板，识别分享文案里的链接与标题并清洗随机码/截断省略号，确认名称、链接和所属技能后保存到对应任务的同级备选。

## 词表构建

`python tools/build_wordlist.py` 从官方 NGSL 原始文件和 ECDICT 生成 `entry/src/main/resources/rawfile/words.json`。下载缓存默认在仓库外 `D:/yangyj/yinyuxuexi/.cache/wordlist/`，可用 `--cache` 指定。脚本拒绝缺源或大量缺词的生成。仓库只包含约 1 MB 的精简生成物，不包含 ECDICT 全量 CSV。

- NGSL 1.2、NGSL-Spoken 1.2、NGSL-GR 1.0：Browne & Culligan，**CC BY-SA 4.0**。[项目与下载](https://www.newgeneralservicelist.com/word-lists)
- ECDICT：Copyright Linwei，**MIT**。[项目与许可](https://github.com/skywind3000/ECDICT)
- 第三方文章、音频、视频等版权归各原站及权利人。本应用只保存入口链接与自编索引，不抓取、不缓存、不内嵌第三方内容。

## 构建与测试

在纯英文路径的工程根目录，使用本机 HarmonyOS API 26 SDK：

```powershell
..\.harmony-cli\bin\hvigorw.bat assembleHap --mode module -p product=default -p buildMode=debug --no-daemon
node --experimental-strip-types --test entry/src/test/placement.test.mjs
node --experimental-strip-types --test entry/src/test/*.test.mjs
# 全量 42 tests（placement 7 + srs/plan 12 + stats 10 + monthly 10 + report 3）
```

调试签名配置位于本机 `build-profile.json5` 的 `signingConfigs`，该文件已在此工作区标记 `skip-worktree`。克隆后须在本机重新配置签名，绝不提交口令、证书、Profile、token 或私有签名配置。

M2 仅新增 `ohos.permission.MICROPHONE`：进入口语任务后，主动点击录音时才请求；拒绝后可直接自评打卡。m4a 录音保存在应用沙箱，不上传。应用不接 AI、WebView、后端、统计、广告或支付 SDK。学习进度仅存本机；卸载应用会删除本地数据。
