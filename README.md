# 日常英语 · DailyTalk

面向成人日常英语自学的 HarmonyOS 原生应用。计划提供本地学习安排、打卡、复习和进度统计；第三方学习内容通过系统浏览器在原站打开。

**当前阶段：M0 立项准备。** 仓库目前只有可编译的四个 Tab 占位首页和资源入口清单；正式学习功能尚未开发。M0 结果见 [docs/M0-REPORT.md](docs/M0-REPORT.md)。

## 目录

- `AppScope/`：应用包名、名称和图标。
- `entry/`：Stage 模型 ArkTS 主模块；`rawfile/resources.json` 是资源入口数据。
- `tools/check_links.py`：不走环境代理的本机 HTTP 探测脚本。此结果不能代替真机浏览器验证。
- `docs/`：里程碑报告。

## 构建

使用 HarmonyOS API 26 Release SDK、Hvigor 和 ohpm，在纯英文路径打开工程。`build-profile.json5` 使用目标与兼容 SDK 26.0.0，与旧项目配置一致。命令行示例：

```powershell
hvigorw assembleHap --mode module -p product=default -p buildMode=debug --no-daemon
```

调试签名由 `devecocli signature generate --product default` 生成。`build-profile.json5` 中的 `signingConfigs` 是本地私有配置，不入库；克隆后需重新生成。签名证书、Profile 和口令也不得提交。

## 数据来源与许可

- 应用代码采用 [MIT](LICENSE) 许可。
- 后续计划使用 NGSL、NGSL-Spoken、NGSL-GR 词表，署名 Browne & Culligan，按 **CC BY-SA 4.0** 使用和分享词表数据；本仓库目前没有导入词表。
- 后续计划使用 ECDICT 的词典字段，署名 Linwei，按 **MIT** 许可使用；本仓库不包含 ECDICT 全量 CSV。
- `resources.json` 仅保存第三方网站入口、名称和自编学习步骤。第三方文章、音频、视频等版权归各原站及权利人；应用不抓取、缓存或内嵌这些内容。

应用设计为纯本地使用，无账号、无后端、无广告、无内购、无统计 SDK；不收集或上传个人信息。访问资源链接由系统浏览器完成，受原站隐私政策约束。
