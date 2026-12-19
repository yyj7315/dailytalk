# 日常英语 · DailyTalk

面向成人日常英语自学的 HarmonyOS Stage / ArkTS 原生应用。纯本地、免费、无账号；第三方学习内容通过系统浏览器访问。

## 功能状态

M1 实现了首次引导、15/25/35 分钟目标、离线 5,000 词定级（60 词认识度 + 至多 15 词词义抽查）、可选 EF SET 外部结果覆盖、结果持久化、重新定级与今日/资源/进度/我的四个底部 Tab。今日任务和进度页仍是 M1 骨架，完整学习闭环属后续里程碑。验收记录见 [docs/M1-REPORT.md](docs/M1-REPORT.md)。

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
```

调试签名配置位于本机 `build-profile.json5` 的 `signingConfigs`，该文件已在此工作区标记 `skip-worktree`。克隆后须在本机重新配置签名，绝不提交口令、证书、Profile、token 或私有签名配置。

本应用 M1 不申请麦克风权限，不接 AI、WebView、后端、统计、广告或支付 SDK。学习进度仅存本机；卸载应用会删除本地数据。
