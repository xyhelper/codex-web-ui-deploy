# 界面预览

截图来自**全新公开部署 smoke 测试环境**（本仓库 Compose + GHCR 镜像，仅测试管理员与最小数据）以及应用测试环境（含 v76 使用记录 E2E 测试截图，版本 tag `v20261227-e2etest`）的对话/管理页截图；其中真实账号邮箱、账号 ID、上游地址与密钥尾号等已脱敏，不含完整令牌或生产凭据；实际界面以当前版本为准。

## 登录

登录页支持密码登录与邮箱验证码登录（验证码登录默认关闭，需管理员开启）；注册入口与忘记密码按管理端配置显示。

![登录](../images/login.png)

## 注册

自助注册默认关闭；开启后支持邮箱验证、管理员审核、域名白名单、条款/隐私链接（按管理端配置）。

![注册](../images/register.png)

## 对话

![对话空状态](../images/chat-home.png)

![对话与计费](../images/chat-conversation.png)

> 对话与用量/计费截图来自应用测试环境；公开部署首次启动不会自带任何对话或账号。

## 管理后台

### 用户管理

支持创建用户、角色、状态、邮箱验证/注册状态徽标、并发、可用模型、USD 额度与流水、审批/重发验证/发送重置等操作。下图为全新安装初始状态（尚未导入 Codex 账号，顶部会提示没有可用的 Codex 账号）。

![用户管理](../images/admin-users.png)

### Codex 账号

批量导入 `auth.json`/accessToken/`xyhelpertoken`、OAuth 授权链接、用量/重置卡、健康与重新授权。

> 2026-12-28 布局修复：账号表格在 1024–1440 宽度下完整显示操作列；窄屏使用账号卡片。

![Codex 账号](../images/admin-accounts.png)

> 截图中的账号邮箱、账号 ID、上游地址与密钥尾号已脱敏为演示占位值。

### 上游网关

配置 **XYHELPER 接入点**地址（保存即生效）；本部署仅支持 XYHELPER 接入点。下图为保存接入点地址后的管理页面。

![上游网关](../images/admin-gateway.png)

### 远程 Codex Web UI 上游账号（v67 起；v68 用户级权限；v69 套餐计费选项）

v67 起 `/admin/accounts` 支持「添加远程上游」：把另一套 Codex Web UI 实例（推荐 v69+）作为远程上游账号接入本实例，支持 A→B→C 链式转发（最多 8 跳 Codex Web UI 远程转发，透明反代不计）。**v68 起远程上游权限改为用户级**：对端管理员在 `/admin/users` 为对应用户开启「允许作为远程上游」，开启后该用户已有和未来新建的全部 API Key 均可作为远程上游；`/admin/api-keys` 只读展示派生状态（不再有按 Key 开关）。**v69 起还可在同一用户开启「远程上游不使用套餐/订阅」**：开启后该用户作为远程上游的请求只扣余额、不消耗套餐/订阅，普通使用仍按套餐/订阅；**余额不足时 peer 请求会失败（HTTP 402，即使套餐仍有额度）**，请为该用户准备并监控钱包余额。添加后先「测试连接」再「验证接入点」，未验证账号不参与调度。以下截图来自测试环境（地址、Key 均为测试数据，Key 已掩码；界面语言为测试环境设置）。

**远程上游账号列表（类型筛选、状态徽标、地址/掩码 Key、模型范围、行内测试/验证）**

![远程上游账号列表](../images/admin-remote-accounts.png)

**添加/编辑远程上游账号：地址、API Key、模型范围与帮助说明**

![添加远程上游账号](../images/admin-remote-account-dialog.png)

**测试连接成功**

![测试连接成功](../images/admin-remote-account-test-ok.png)

**验证接入点通过**

![验证接入点通过](../images/admin-remote-account-verified.png)

**兼容网关/未接入 XYHELPER 接入点的地址无法通过验证（测试环境错误示例）**

![验证失败示例](../images/admin-remote-account-test-failed.png)

**B 的 API Key 所属用户未开启「允许作为远程上游」时的测试连接失败（v68 权限错误示例）**

![权限错误示例](../images/admin-remote-account-permission-error.png)

> 列表布局（v69 UI）：远程上游列的两个开关按固定网格右对齐、徽标纵向排列；角色/状态/可用模型标签不换行；窄屏（< 1536px）隐藏“最近登录”列；额度摘要余额/预占分行显示。状态列默认注册状态“正常”不再重复显示（账号状态“正常/已禁用”已表达启用状态），仅“待验证邮箱/待管理员审核/已拒绝”时额外显示注册状态徽标；邮箱验证徽标保留。用户管理截图顶部账号异常告警中的账号邮箱已脱敏。

**B 侧：用户管理 `/admin/users` 的远程上游开关与徽标——「允许作为远程上游」开启、「不使用套餐」关闭（开启后该用户全部 API Key 继承；关闭后全部失效）**

![用户级远程上游权限-开启](../images/admin-users-remote-peer.png)

**B 侧：同时开启「允许作为远程上游」与「不使用套餐」——显示「允许作为远程上游」与「不使用套餐·仅余额」徽标；该用户作为远程上游的请求只扣余额、不消耗套餐/订阅（v69）**

![用户级远程上游权限-不使用套餐-开启](../images/admin-users-remote-peer-no-plan.png)

**B 侧：关闭「允许作为远程上游」——徽标隐藏，「不使用套餐」开关禁用（先开启权限才能设置）**

![用户级远程上游权限-关闭](../images/admin-users-remote-peer-off.png)

**B 侧：编辑用户弹窗中的「允许作为远程上游」与「远程上游不使用套餐/订阅」开关及帮助说明**

![用户级远程上游权限-编辑弹窗](../images/admin-users-remote-peer-dialog.png)

**B 侧：API Key 页面只读展示用户级远程上游权限（v68 不再有按 Key 开关；开启时显示派生徽标，未开启时显示 `—`，并提供「前往用户管理」入口；提示同时说明计费方式由所属用户在用户管理中控制）**

![API Key 远程上游权限-开启](../images/admin-api-key-remote-upstream.png)

![API Key 远程上游权限-关闭](../images/admin-api-key-remote-upstream-off.png)

> v69 的「远程上游不使用套餐/订阅」是 API/计费行为：开启后 peer 请求只扣余额、不消耗套餐/订阅，余额不足时 B 返回 402（即使套餐仍有额度），A 将远程账号标异常/切换，页面无新增错误文案；详见[上游接入点指南 §4](../config/upstream.md#4-远程-codex-web-ui-上游账号链式v67)与[故障排查 §3.12](../config/troubleshooting.md)。

配置与验证步骤见[上游接入点指南 §4](../config/upstream.md#4-远程-codex-web-ui-上游账号链式v67)；管理端说明见[管理后台配置指南](../config/admin.md)。旧版本兼容、v67→v68 合并、v69 计费选项与回滚见[升级与回滚](../config/upgrade.md)。

### 模型与价格

新库内置 12 条模型价格，可编辑/新增/隐藏；按用户限制可用模型。

![模型与价格](../images/admin-models.png)

### 系统设置

集中管理图片生成价格/开关、联网搜索、上下文压缩、功能开关、Codex OAuth 端点，以及维护/调度/自动续费（保存后重启生效）。

![系统设置](../images/admin-settings.png)

### 注册与认证

配置自助注册、邮箱验证、管理员审核、域名白名单、验证码登录、条款/隐私链接、限流与事件审计；默认关闭，启用前需先配置邮件。

![注册与认证](../images/admin-registration.png)

### 邮件与通知

配置 SMTP、发件人、Public Base URL、管理员收件人、事件开关；管理双语模板、发送队列与重试/取消。

![邮件与通知](../images/admin-email.png)

### Share 对接（v70）

v70 新增 `/admin/share`「Share 对接」：接入 chatgpt-share-server 用户——用 **Share 使用码** 登录，首次登录强制绑定本地邮箱+密码（可按需邮箱验证码），绑定后可用邮箱+密码或 Share 使用码登录；**已有本地账号**可在 `/account/share`（用户菜单「绑定 Share 使用码」）把使用码绑定到现有账号（首次绑定邮箱冲突仍拒绝、不合并账号；无本地套餐立即同步，有本地套餐则本地优先、结束后自动恢复）；管理员把 Share 套餐映射为本地套餐（到期=Share 到期），支持定时/手动同步、用户级套餐覆盖、未绑定导出、**离线结束对接/独立运行/重新接入**。`APIAUTH` 加密只写、不回显；Share 使用码不保存/不写日志（仅掩码展示）。以下截图来自测试环境（Share 地址、使用码、邮箱均为测试数据；密钥已掩码）。

**`/admin/share`「Share 对接」：基础配置（Share 地址、APIAUTH 只写、验证模式、默认/PLUS 映射、同步间隔）、测试连接与对接进度**

![Share 对接配置与进度](../images/admin-share-settings.png)

**Share 用户列表：绑定/本地账号、套餐管理、映射/覆盖、同步状态与未绑定导出**

![Share 用户列表](../images/admin-share-users.png)

**结束对接（已结束视图）：结束摘要、已迁移账号与重新配置并启用入口**

![Share 已结束视图](../images/admin-share-retired.png)

**登录页「Share 使用码」模式**

![Share 使用码登录](../images/login-share-mode.png)

**首次登录绑定邮箱和密码（含按需邮箱验证码/PLUS 摘要）**

![首次绑定邮箱和密码](../images/share-bind-first-login.png)

**已有本地账号绑定 Share 使用码（`/account/share`）：未绑定表单与本地套餐优先提示（使用码输入为空）**

![已有本地账号绑定表单](../images/share-binding-form.png)

**已有本地账号绑定成功：成功提示、Share 用户/PLUS/到期/映射套餐/当前管理方式与到期**

![已有本地账号绑定成功](../images/share-binding-linked.png)

**用户管理中的 Share 来源徽标与未验证提示/标记已验证**

![Share 用户徽标](../images/admin-users-share-badge.png)

**Share 同步套餐防护（用户端套餐页）：Share 同步套餐不支持补差升级，页面提示直接购买本地套餐（购买后转为本地管理）**

![Share 同步套餐补差升级禁用](../images/share-managed-plan-guard.png)

> 其他防护（自动续费禁用、管理员取消禁用、被引用套餐删除被拒）与本地购买/兑换的「转为本地管理」确认以页面提示为准，详见 [Share 对接指南 §6–§7](../config/share.md)。

> 首次绑定、套餐映射/同步、本地购买转换、结束对接/离线运行/重新接入与回滚 v69 的完整说明见 [Share 对接指南](../config/share.md)；UI 标签/测试点与应用侧 API 见应用仓库 `docs/SHARE_INTEGRATION.md`。

### 版本与更新（v71）

v71 新增「版本与更新」：任意管理页顶栏显示当前版本链接（`vYYYYMMDD-xxxxxxx` 或 `dev`），左侧导航新增「版本」→ **`/admin/about`「版本与更新」**。页面查看当前程序版本（镜像 tag）、Git 提交、构建时间、数据库迁移版本（已应用/预期，当前 71）与更新状态（已是最新 / 有可用更新 / 无法比较 / 尚未检查 / 检查失败 / 已忽略此版本）；可 **立即检查**、**忽略此版本** / **取消忽略**，并可配置「启用自动检查」与「检查间隔（小时）」（默认开启、6 小时；在页面下方设置区）。检查只匿名读取公开 GHCR `latest` 的标签元数据，**不下载镜像、不自动升级/重启、不发送站点/用户数据**；升级仍由管理员执行 `./deploy.sh --backup`。

> 截图来自测试环境（**英文界面**；版本 tag、构建时间、更新源为测试数据，仅测试用户/数据；不含密钥/使用码）。中文界面标签对应：`Version & updates`=「版本与更新」、`Current version`=「当前版本」、`Update status`=「更新状态」、`Update available`=「有可用更新」、`Check now`=「立即检查」、`Ignore this version`=「忽略此版本」、`View update`=「查看更新」、`New version … available (current …)`=「发现新版本 …（当前 …）」、`Enable automatic checks`=「启用自动检查」、`Check interval (hours)`=「检查间隔（小时）」。

**`/admin/about`「Version & updates / 版本与更新」：当前版本（Version / Git revision / Build time / Database migrations Applied 71 / expected 71）、更新状态（Update available / 最新版本、发布时间、最近检查、检查源）、立即检查/忽略此版本与升级提示（检查设置位于页面下方）**

![版本与更新](../images/admin-about.png)

**管理后台更新横幅（Users 页面示例）：发现新版本 `<最新版本>`（当前 `<当前版本>`）+「查看更新」/「忽略此版本」；导航「版本」显示提示点；只提示不自动升级**

![发现新版本横幅](../images/admin-version-banner.png)

> 升级/回滚、离线与私有镜像源、`UPDATE_CHECK_SOURCE` 与不自动升级边界见 [升级与回滚 §3](../config/upgrade.md#3-版本与更新检查v71)；管理页说明见 [管理后台配置指南](../config/admin.md#版本与更新adminabout)。

### 远程上游文件接口开关（v72）

v72 起，`/admin/accounts` 的「添加远程上游账号」/编辑远程账号弹窗新增 **「支持文件接口（/v1/files）」** 开关（默认开启；编辑回填），用于按远程账号声明其是否支持文件接口。关闭后该账号**仅不参与** `/v1/files*`、`/api/attachments`、聊天附件上传/重传与 pinned 文件请求，普通聊天/无文件/无 pin 的响应（含图片/联网/工具/MCP）不受影响；本机 Codex 始终支持；无可用支持账号时文件/附件报 `当前没有支持文件接口的上游账号`；已上传文件所属账号被关闭后原生引用/完成报 `文件所属的上游账号不支持文件接口，请重新上传或联系管理员`（pinned，不切账号）；聊天附件按既有故障切换重传；重新开启后原文件映射可继续使用；**修改开关不重置验证**（改地址/API Key 仍重置）。**v72 只提供文件接口开关**，图片/联网/工具等其他能力默认按上游支持处理、无对应开关。以下截图来自测试环境（**英文界面**；仅测试数据，含回环测试地址与掩码 Key，不含真实密钥/令牌）。

> 中文界面标签对应：`Support file interface (/v1/files)`=「支持文件接口（/v1/files）」、`Files disabled`=「不支持文件接口」；开关说明（中文）：关闭后该账号不参与 /v1/files、聊天附件上传与文件引用（pin）请求；普通聊天等不受影响；已归属该账号的文件可能需重新上传；修改此开关不会重置接入点验证（修改地址或 API Key 仍会重置）。

**编辑远程账号弹窗：「支持文件接口（/v1/files）」开关（截图回填为关闭状态，默认开启；同屏可见模型范围/优先级/并发/允许调度；含关闭影响、已归属文件可能需重新上传与「修改开关不重置验证」说明）**

![远程账号文件接口开关](../images/remote-files-dialog.png)

**`/admin/accounts` 远程账号列表（Remote Web UI 筛选）：关闭文件接口的账号（`Remote files UI …`）显示紧凑徽标「不支持文件接口」（`Files disabled`）；链式账号 `Remote B (E2E chain)` 无徽标；其余正常显示**

![不支持文件接口徽标](../images/remote-files-disabled-badge.png)

> 规则、错误、已上传文件/pinned、聊天故障切换、链式每跳独立与升级/回滚见 [上游接入点指南 §4.5](../config/upstream.md#45-文件接口开关v72)；管理页说明见 [管理后台配置指南](../config/admin.md#codex-账号adminaccounts)。

### Cloudflare Email Service 发信（v73）

v73 起 `/admin/email`「发信服务」（原「SMTP」）新增**服务提供商**选择：**SMTP**（默认，既有行为不变）或 **Cloudflare Email Service**（REST API）；切换提供商不清空另一套配置/凭据。Cloudflare 模式填写 **Cloudflare Account ID**（32 位十六进制）与 **Cloudflare API Token**（只写、加密存储、只显示掩码与已配置；留空=保留、勾选清除并保存=删除；需 `Email Sending: Edit`；不回显于页面/API/日志/Outbox），发件人/Reply-To 与 SMTP 共用；页面同时提供 Cloudflare SMTP 替代路径提示（`smtp.mx.cloudflare.net` / `465` / `tls` / 用户名 `api_token` / 密码 API Token）与使用说明（域名 onboard、Token 权限、免费套餐仅已验证目标地址、「测试连接」只校验 Token、「发送测试邮件」验证实际发信）。**未使用真实 Cloudflare 凭据在 CI/生产验证发信**；以下截图来自测试环境（**英文界面**；仅测试数据：本地 fake Cloudflare API、测试 Account ID、回环 `public_base_url`，**不含真实/明文 Token**——页面只显示已配置掩码状态 `••••2026` 与输入框占位点）。

> 英文标签对应：`Email & notifications`=「邮件与通知」、`Email delivery`=「发信服务」、`Email provider`=「发信服务提供商」、`Provider`=「服务提供商」、`Cloudflare Email Service`、`Enable email delivery`=「启用邮件服务」、`Cloudflare Email Service connection`=「Cloudflare Email Service 连接」、`Cloudflare Account ID`、`Cloudflare API Token`、`Clear saved Cloudflare API Token`=「清除已保存的 Cloudflare API Token」、`Save settings`=「保存设置」、`Test connection`=「测试连接」、`Send test email`=「发送测试邮件」、`Test result`=「测试结果」、`Queue`=「队列」。

**`/admin/email` →「Email delivery / 发信服务」Cloudflare Email Service 模式：`Email provider`（启用邮件服务已开、服务提供商=Cloudflare Email Service）、Cloudflare SMTP 替代提示/文档入口、Cloudflare Account ID、只写 API Token（输入框仅占位点；状态行 `Cloudflare API Token configured (••••2026, hidden)` 仅显示掩码/已配置；留空保持、需 Email Sending: Edit）、清除已保存 Token 选项与 `Cloudflare Email Service notes`；顶部为保存成功提示（测试数据）**

![Cloudflare Email Service 设置](../images/cloudflare-email-settings.png)

**Cloudflare 测试连接失败安全文案示例（`403/10102`：API Token 缺少 `Email Sending: Edit` 权限）：顶部 toast 与 `Test result` 内联错误均显示 `Cloudflare connection verification failed: Cloudflare API Token lacks email sending permission (Email Sending: Edit required).`（中文：`Cloudflare 连接校验失败：Cloudflare API Token 缺少发信权限（需要 Email Sending: Edit）`）；同屏可见发件人名称/地址、Reply-To、**回环测试的站点公开地址（`http://127.0.0.1:<port>`）**、管理员收件人、投递策略（最大重试/队列保留/每分钟上限）及测试收件人/模板/语言、`Test connection`/`Send test email`；页面无 Token 明文**

![Cloudflare 测试连接失败安全文案](../images/cloudflare-email-error-or-outbox.png)

> Cloudflare 前置（域名 onboard、Token `Email Sending: Edit`、免费套餐 Verified Destination Addresses、限制）、错误码表、Outbox 自动/非自动重试与手动重试、SMTP 替代路径、`CLOUDFLARE_EMAIL_API_BASE` 与 v72 回滚见 [故障排查 §3.16](../config/troubleshooting.md#316-cloudflare-email-service-发信v73) 与 [管理后台配置指南](../config/admin.md#邮件与通知adminemail)。

### 站点信息与品牌（v74）

v74 新增管理页导航「站点信息」→ **`/admin/site`**：管理员可自定义站点名称/短名称/描述、LOGO（亮/暗）、Favicon、页脚文本与最多 5 条链接，并在「预览」查看效果；保存文本/链接与上传/移除资源即时生效（当前管理标签页立即刷新，其他已打开页面刷新/重新进入后生效；资源 URL 按 revision 缓存破坏）。默认保持 `Codex Web UI`/`Codex`/内置图标/默认 favicon/空页脚；升级时站点名称默认继承现有邮件发件人名称。品牌展示覆盖登录/注册/验证/找回、公开只读分享、聊天侧栏（配置页脚时）、管理后台顶栏/底部、404/403、浏览器标题/favicon/meta，并影响邮件 `{{site_name}}`（优先级：站点名称→邮件发件人名称→`Codex Web UI`；发件人显示名仍取邮件「发件人名称」）。LOGO/深色 LOGO 支持 PNG/JPEG/WebP ≤1 MiB、Favicon 支持 PNG/ICO ≤256 KiB，拒绝 SVG/空/错误类型/超限；文本纯文本转义、页脚链接白名单；品牌资产存数据库并随数据库备份；无新增环境变量。以下截图来自测试环境（**英文界面**；测试品牌 `Atlas Labs`/短名 `Atlas`、测试描述 `Independent workspace for E2E checks`、页脚/链接与 **E2E 内联生成的测试 LOGO/Favicon 图片**（`AL` 徽标），仅测试数据，不含真实凭据）。

> 英文标签对应：`Site`=「站点信息」、`Basics`=「基本资料」、`Site name`=「站点名称」、`Short name`=「站点短名称」、`Site description`=「站点描述」、`Brand assets`=「品牌资源」、`Light theme logo`=「亮色主题 Logo」、`Dark theme logo`=「深色主题 Logo」、`Upload logo`/`Upload dark logo`/`Upload favicon`=「上传 Logo / 上传深色 Logo / 上传 Favicon」、`Remove …`=「移除 …」、`Footer`=「页脚」、`Footer text`=「页脚文本」、`Footer links`=「页脚链接」、`Add link`=「添加链接」、`Preview`=「预览」、`Brand preview`/`Footer preview`=「品牌预览/页脚预览」、`Save site settings`=「保存站点信息」、`Reset to defaults and clear assets`=「恢复默认并清除资源」。

**`/admin/site`「Site / 站点信息」：顶部为自定义品牌（`AL Atlas Labs`）与 `Reset to defaults and clear assets` / `Save site settings`；`Basics` 显示站点名称 `Atlas Labs`、短名称 `Atlas`、站点描述；`Brand assets` 显示亮色/深色主题 Logo 预览（均已配置，可替换/移除）与 Favicon（未配置，使用默认 `/favicon.svg`，可上传）；`Footer` 与 `Preview` 位于页面下方（截图未含）**

![站点信息管理](../images/admin-site.png)

**登录页自定义品牌：自定义 Logo（`AL`）、站点名称 `Atlas Labs`（`Sign in to Atlas Labs`）、站点描述 `Independent workspace for E2E checks` 与自定义页脚 `Atlas Labs · E2E footer` / `Second line` 与链接 `Documentation`（外链，新窗口 `noopener noreferrer`）、`Pricing`（站内路径）、`Support`（`mailto:`）；测试品牌与生成的测试 Logo；浏览器标题/favicon 同由品牌配置生成（截图未含浏览器 chrome）**

![登录页品牌](../images/login-branding.png)

> 字段/限制/校验、展示位置、缓存/revision、邮件 `{{site_name}}` 优先级、回滚 v73 与故障排查见 [管理后台配置指南 §站点信息](../config/admin.md#站点信息adminsite) 与 [故障排查 §3.17](../config/troubleshooting.md#317-站点信息与品牌v74)。

### 官方新版 Codex 图片生成（v75）

v75 新增官方新版 Codex 客户端图片链路（本地 `image_gen.imagegen` + Images API），**无新增管理页面、无新增界面截图**（v75 当时 `docs/images/` 保持 40 张；v76 使用记录新增 5 张，现共 **45 张**，见下节）；既有管理页仅有小幅增量，外观与现有页面一致：

- **`/admin/images`（图片生成）**：策略列表自动出现隐藏图片模型 **`gpt-image-2`**（`/v1/models` 不展示、聊天不可选）；策略仍按 **用户 > 模型 > 全局 > 系统默认** 配置，页面布局与既有图片生成策略一致。
- **`/admin/accounts`（Codex 账号 → 远程账号弹窗）**：新增 **「支持 Images API（/v1/images）」** 开关（英文 `Support Images API (/v1/images)`；新建默认关闭、编辑回填），说明：仅对已实现 Images API 且通过应用的远程上游信任校验的远程对端启用（如经允许的远程上游对端）；启用后所有图片只走已标记远程账号、不再走本地 Codex；取消全部标记恢复本地；验证接入点仍只测试 Responses；修改开关不重置验证。开启后远程账号列表显示 **「支持图片接口」** 徽标（英文 `Images API enabled`；悬停说明该账号承接图片请求、需有效的远程上游信任校验；未标记远程账号不参与图片调度）。**不提供单独的图片上游配置页/新环境变量**；图片上游选择由远程账号标记决定（有任一标记 → 只走已标记远程账号、无可用 503 `当前没有可用的远程图片上游` 不回退本地；信任校验未通过 502 `图片上游响应校验失败`；无标记 → 本地 Codex + CHATPROXY，无本地账号/CHATPROXY 时 503 `当前没有可用的本地 Codex 图片上游`）。
- 官方客户端需在 Codex provider 配置本部署 `base_url`、用户 API Key、`x-openai-actor-authorization` 头与 `image_generation` 功能；图片由官方客户端本地保存，应用不保存图片/不在聊天历史展示（无新增图片库/历史界面）；请求校验/计费/错误/远程开关/部署与回滚顺序见 [README 官方新版 Codex 图片生成](../../README.md#官方新版-codex-图片生成v75)、[远程账号图片开关](../../README.md#远程账号图片开关v75) 与[故障排查 §3.18](../config/troubleshooting.md#318-官方新版-codex-图片生成images-apiv75)。真实官方客户端/账号及受支持的远程上游对端联调以发布记录为准，不声称已完成真实官方 smoke。

### 使用记录（v76）

v76 新增独立管理页 **`/admin/usage`「使用记录 / Usage records」**（导航「使用记录」，保留 `/admin/request-logs` 请求日志；管理页 **21**、模板 14 不变）：顶部时间范围（1h/24h/7d/30d/自定义，默认最近 7 天）与筛选/刷新/导出；3 个 Tab——**使用记录**（统计卡：使用请求/总 Token/总费用/总扣费/图片数/平均耗时与请求日志覆盖率；趋势图可切换请求数/Token/费用/图片、模型 Top、请求类型分布；明细表含时间、类型、用户、API Key、模型、账号、Tokens、费用/扣费、图片数、状态/耗时、请求 ID、详情；排序/分页；CSV 导出）、**错误请求**（独立统计错误请求/4xx/5xx/其他及平均耗时、筛选、错误表、详情、CSV）、**用户排行**（请求数/Tokens/费用/图片切换、点击用户回填用户筛选并切回使用记录）；**详情抽屉**（请求信息/调用方/模型与账号/用量计费/错误；无请求日志的用量记录显示「请求详情不可用（请求日志已过期或无请求日志）；仍显示用量与计费信息。」，API Key/IP/HTTP 等为空，Tokens/费用/图片数保留；字段缺失 `—`、0 保留 0）；**提示词审计**：仅 chat/responses 详情显示「查看提示词审计」，打开 `/admin/content-audit` 带入同用户+模型 ±120 秒时间窗筛选并显示「已按使用记录带入用户、模型与时间窗筛选，可继续调整或清除。」+「清除带入筛选」（非精确请求 ID，可能包含同窗口其他事件/无事件）。只读、无新增 env/表/权限；不采集/展示请求正文、提示词、响应、图片、Header、API Key 明文；用量记录不自动清理，请求日志默认保留 30 天（错误请求与请求元数据受其限制）。详见 [管理后台配置指南 §使用记录](../config/admin.md#使用记录adminusage) 与 [故障排查 §3.19](../config/troubleshooting.md#319-使用记录adminusagev76)。

**`/admin/usage`「Usage records / 使用记录」→「Usage / 使用记录」Tab：顶部筛选（Last 7 days、测试用户 `e2e-usage-main-e2e`、模型 `gpt-6.2-astra`、其余 All）、`View request logs`/`Refresh`；统计卡：Usage requests 3、Total tokens 900（Input 660 · Cached 0 · Output 240）、Total cost $0.09、Total charged $0.09、Images 0、Average duration —（0 samples with request logs，请求日志覆盖 0%（0/3），即当前筛选为无请求日志的用量记录）；`Usage trend` 用量趋势（Requests 选中，12-27 柱值 3）；模型 Top/请求类型分布图与明细表位于下方（截图未含）**

![使用记录列表](../images/usage-records.png)

**使用记录详情（无请求日志的用量记录，`usage-detail.png`）：`Usage record details` 弹窗顶部显示 `Request details unavailable (request log expired or missing); usage and billing are still shown.`（中文「请求详情不可用（请求日志已过期或无请求日志）；仍显示用量与计费信息。」）；`Request` 区 Request ID 为 `e2e-usage-a-E2E_USAGE_AF9AB399E9`、`Kind = title`、`Request type = Title (title)`，其余请求元数据为 `—`/`0 B`；`Caller` 保留用户 `e2e-usage-main-e2e…`/User ID 3，API Key 等为 `—`；`Model & account` 保留模型 `gpt-6.2-astra`、账号 `E2E Fake Codex Account`（`codex`）；`Usage & billing` 位于下方（截图未含）；标题类型不显示提示词审计入口；背景可见 `Top models` 与明细表（Compaction/Title suggestion/Title 行、`Export CSV`、`Rows per page 20`）**

![使用记录详情](../images/usage-detail.png)

**「Errors / 错误请求」Tab：独立统计卡（Error requests 3、4xx client errors 1、5xx server errors 1、Other errors 1、Average duration 424 ms）、筛选（时间/用户/模型/状态码分组/状态码/入口/流式/关键词）、错误表（Responses 500、Image 400、Chat HTTP 200 但带 `e2e_stream_error`/错误信息的流式错误；含请求 ID/耗时/详情）；错误请求不限于 HTTP ≥400——HTTP 200 但带错误码/错误信息也会计入；`Rows per page 20`、`Export CSV`；测试数据中的公式防护载荷按文本展示；受请求日志保留期限制、与使用记录分开统计**

![错误请求](../images/usage-errors.png)

**「User ranking / 用户排行」Tab：自定义时间窗（12/27/2026 04:52 PM–05:12 PM）、指标 `Images` 选中（Requests/Tokens/Cost/Images 可切换）、排行表（Rank/User/Requests/Tokens/Cost/Charged/Images；`e2e-usage-rank2…` 2 请求/200 Token/5 图，`e2e-usage-rank1…` 3 请求/900 Token/0 图）；提示 `Ordered descending by the selected metric; click a user to fill the user filter and return to Usage.`（点击用户回填用户筛选并切回使用记录）；测试数据**

![用户排行](../images/usage-ranking.png)

**提示词审计带入（`usage-prompt-audit.png`）：`Content audit` 页顶部显示 `Filters imported from usage records (user, model and time window); adjust or clear them as needed.`（中文「已按使用记录带入用户、模型与时间窗筛选，可继续调整或清除。」）与 `Clear imported filters`；`Custom range` 为 12/27/2026 08:00 PM–08:04 PM（4 分钟窗口 = 请求时间 ±120 秒）、User 3、Model `gpt-6.3-astra`、Events Tab 与筛选自动带入；`Audit events` 事件行在下方（截图未含）；该关联按同用户+同模型+时间窗匹配，**不是精确请求 ID**，可能包含窗口内其他事件，审计关闭/无事件时为空态**

![提示词审计带入筛选](../images/usage-prompt-audit.png)

> 英文标签对应：`Usage records`=「使用记录」、`Usage`/`Errors`/`User ranking`=「使用记录/错误请求/用户排行」Tab、`View request logs`=「查看请求日志」、`Refresh`=「刷新」、`Rows per page`=「每页条数」、`Export CSV`=「导出 CSV」、`Usage trend`/`Top models`=「用量趋势/模型 Top」、`Usage record details`=「使用记录详情」、`Request details unavailable (request log expired or missing); usage and billing are still shown.`=请求详情不可用提示、`Filters imported from usage records (user, model and time window); adjust or clear them as needed.`=内容审计带入筛选提示、`Clear imported filters`=「清除带入筛选」。
>
> 截图来自测试环境（`v20261227-e2etest`，**英文界面**；E2E 测试数据：`e2e-usage-*` 用户/测试 Key（已掩码）/`E2E Fake Codex Account`，不含真实账号、令牌或生产数据），共 5 张（`docs/images/` 40→45）；部分区块（列表下方图表/明细、详情 `Usage & billing`、审计事件行）位于截图折叠下方。实际字段、Tabs、排序/分页与导出以当前版本为准；真实生产 smoke/发布验证以 lead 发布记录为准（本文不声称已完成真实生产 smoke），E2E spec 38（使用记录）5/5（legacy + strict）、完整回归计数由发布记录补充。v76 无新的邮件模板/管理页权限；`/admin/request-logs` 页面保持原样（见下方「其他页面」）。

## 其他页面

- 套餐与订单 `/admin/plans`、支付设置 `/admin/payments`、充值卡 `/admin/cards`
- 图片生成 `/admin/images`、内容审计 `/admin/content-audit`、告警中心 `/admin/alerts`、请求日志 `/admin/request-logs`、使用记录 `/admin/usage`
- 对象存储 `/admin/storage`、工具与技能 `/admin/tools`、API Key `/admin/api-keys`

页面功能与默认值见 [管理后台配置指南](../config/admin.md)；首次配置顺序见 [README](../../README.md#首次配置管理后台)。
