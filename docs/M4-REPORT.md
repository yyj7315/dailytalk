# M4：真机回归与上架准备 开发记录

- 日期：2026-12-19
- 状态：进行中（先补隐私政策公开 URL，其余事项随后逐项完成）

## 1. 隐私政策公开 URL（已完成）

**公开地址（AGC 应用信息「隐私政策链接」填此地址）：**

<https://dailytalk-privacy.app.workbuddy.host/?sharecode=NNE4DHENO2>

- 托管方式：静态单页（`D:/yangyj/yinyuxuexi/privacy-site/index.html`），通过应用发布能力上线，HTTPS，页面无脚本、无统计、无 Cookie、无外部字体/CDN，移动端自适应并支持系统深色模式。
- 内容：与 `docs/PRIVACY-POLICY.md` 八节一致（纯本地不收集 / 本机数据 / 仅麦克风权限且拒绝可用 / 第三方外链与版权 / 数据删除 / 未成年人 / 词表许可与开源 / 更新与联系）；在联系一节补充了开发者邮箱 <88968851@qq.com>（来自仓库公开提交信息）与 GitHub Issues。
- 校验：`curl -L` 带 `sharecode` 返回 `200`、`text/html`、标题「日常英语 DailyTalk 隐私政策」；**不带 `sharecode` 访问根路径返回 403「链接不完整」**，因此对外一律使用上面带参数的完整链接。
- 管理入口：设置—数据管理—应用（在列表中可查看/更新/下线该发布页）。

**仓库内镜像（备用，可选启用）：**

- 已提交 `docs/privacy.html`（与线上页同一份 HTML）与 `docs/index.html`（落地页：隐私政策 + 开源仓库入口）。
- 仓库 GitHub Pages 当前未启用（`https://yyj7315.github.io/dailytalk/` 返回 404），且本机存储的 GitHub 凭据无 API 权限，无法代为开启。若需要 `https://yyj7315.github.io/dailytalk/privacy.html` 作为第二可用地址：在仓库 `Settings → Pages → Build and deployment → Deploy from a branch → main /docs → Save` 即可；考虑到 GitHub Pages 在部分网络下访问不稳定，**主地址仍用上面的工作台托管链接**。

**同步更新：**

- `docs/PRIVACY-POLICY.md`：顶部加在线版本链接，第 8 节加邮箱与 Issues 联系方式。
- `README.md`：功能状态行补在线公开页链接。
- 工作区副本 `D:/yangyj/yinyuxuexi/docs/PRIVACY-POLICY.md` 同步。

## 2. 其余 M4 事项（待办）

- [ ] 真机全量回归（全新安装 → 引导 → 定级 → 今日 → 四项任务 → 进度页 → 月测 → 清空数据；杀进程/重启后数据完整；无网络；麦克风拒绝；外链逐条点开；深色模式、字体放大、小屏/大屏；冷启动耗时；合规文案）
- [ ] 应用图标与上架截图
- [ ] 软著材料（源码 60 页 + 说明书）
- [ ] APP 备案
- [ ] AGC 建应用、正式签名 `.app`、上架自检清单
