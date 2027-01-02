# Codex Web UI 部署仓库

> **非官方声明**：本部署仓库及使用本仓库部署的 Codex Web UI 是第三方 Codex 兼容服务，不是 OpenAI 官方服务；与 OpenAI 及其关联公司不存在隶属、授权、合作、认可或赞助关系。OpenAI、ChatGPT、Codex 及相关名称、标识和图标为其各自权利人的商标或注册商标。使用当前 `latest` 镜像部署后的站点会在登录/注册、聊天、公开分享、管理后台、各页面页脚及邮件页脚固定显示合规声明，并提供 `/legal` 完整法律声明；该声明独立于站点品牌与自定义页脚，管理员无法移除。详见[法律声明](docs/LEGAL_NOTICE.md)。

[Codex Web UI](https://github.com/xyhelper/codex-web-ui-deploy) 的公开部署仓库：使用官方 GHCR 镜像 + PostgreSQL，一条命令即可部署多用户 Codex 网页工作台。支持 Codex 账号管理、远程 Codex Web UI 上游账号（链式转发；v72 起可按账号声明是否支持文件接口）、**Share 对接（chatgpt-share-server 使用码登录/首次绑定/套餐同步/结束对接）**、**Cloudflare Email Service 发信（v73；SMTP 仍为默认，可选 Cloudflare REST 或 Cloudflare SMTP）**、**站点信息与品牌自定义（v74；`/admin/site` 配置站点名称/LOGO/Favicon/页脚）**、**官方新版 Codex 图片生成适配（v75；`/v1/images/generations|edits`，本地 Codex 账号经 CHATPROXY 上游）**、**管理端使用记录（v76；`/admin/usage` 用量/费用/错误/排行/CSV 导出）**、**Responses Lite 与网页聊天本地工具（v77；网页聊天/官方 Lite 客户端对齐、本地图片生成与联网搜索）**、**远程账号联网搜索（v78；按远程账号开启搜索并使用受信任远程上游）**、**版本与更新（当前版本/迁移版本查看、新版本检查提示，不自动升级）**、按量计费与 USD 额度、套餐/订阅/支付、API Key 与桌面 Codex 接入、注册/邮箱认证与通知、MCP/Skills、内容审计、请求日志、告警等能力。

- 镜像：`ghcr.io/xyhelper/codex-web-ui:latest`（公开包；当前版本 v78）
- 默认入口：`http://127.0.0.1:8002`（仅本机；对外请配 HTTPS 反向代理）
- 所有产品设置都在**管理后台 UI/数据库**中配置，`.env` 只保留启动引导/基础设施/安全项；**没有** `CHATPROXY`、`IMAGE_GENERATION_*`、`WEB_SEARCH_*`、`SMTP_*`、`REGISTRATION_*` 等产品环境变量。

![登录](docs/images/login.png)
![对话](docs/images/chat-home.png)

> 更多预览见 [界面预览](docs/preview/README.md)；v69 远程上游账号、用户级权限与套餐计费界面见[远程 Codex Web UI 上游账号预览](docs/preview/README.md#远程-codex-web-ui-上游账号v67-起v68-用户级权限v69-套餐计费选项)；v70 Share 对接界面见[Share 对接预览](docs/preview/README.md#share-对接v70)；v71 版本与更新页面/横幅见[版本与更新预览](docs/preview/README.md#版本与更新v71)；v72 远程账号文件接口开关/列表徽标见[远程上游文件接口开关预览](docs/preview/README.md#远程上游文件接口开关v72)；v73 Cloudflare Email Service 发信设置/错误或队列见[Cloudflare 发信预览](docs/preview/README.md#cloudflare-email-service-发信v73)；v74 站点信息管理与登录品牌见[站点信息与品牌预览](docs/preview/README.md#站点信息与品牌v74)；v75 无新增界面截图（`/admin/images` 自动列出隐藏图片模型 `gpt-image-2`，见[官方新版 Codex 图片生成预览说明](docs/preview/README.md#官方新版-codex-图片生成v75)）；v76 新增 `/admin/usage`「使用记录」页面，见[使用记录预览](docs/preview/README.md#使用记录v76)；v77 无新增界面截图（Responses Lite 协议对齐与网页聊天本地图片/搜索工具，界面不变）；v78 在远程账号弹窗/列表新增「支持联网搜索（/v1/alpha/search）」开关与「支持搜索」徽标（无独立页面截图）。截图来自测试部署；真实账号邮箱、账号 ID、上游地址与密钥尾号等已脱敏，不含完整令牌。

## 使用前必看

### 本部署仓库包含 / 不包含

| 包含 | 不包含（需自行准备并在后台配置） |
| --- | --- |
| `app`（Codex Web UI）+ `postgres:17-alpine`、`./data` 持久化、健康检查、安全加固 | **XYHELPER 接入点**（上游）：本部署仅支持 XYHELPER 接入点，需从 xyhelper 官方渠道获取 |
| 一键安装/升级脚本、`.env` 密钥自动生成、备份/恢复脚本 | **Codex 账号**：`auth.json` / accessToken / OAuth 授权链接，或**远程 Codex Web UI 上游账号**（另一套 v69+ Codex Web UI 实例；链末端须连接 XYHELPER 接入点） |
| 安装、配置、上游、备份、升级、排障文档与界面预览 | 域名、DNS、TLS 证书与反向代理（推荐 Caddy/Nginx） |
| 管理后台全部功能与默认数据（12 条模型价格等） | SMTP 邮箱/Cloudflare 账户、支付渠道、S3/R2 对象存储等第三方凭据 |
| Share 用户登录/套餐同步/结束对接能力（v70；可选） | **chatgpt-share-server（Share）实例及其管理端 API/APIAUTH**：需自行准备并在 `/admin/share` 配置；结束对接后可独立运行 |
| 版本与更新页（`/admin/about`）、当前版本/迁移版本查看、新版本检查提示（v71；**不自动升级**） | **自动升级/自动下载镜像/自动重启**：更新检查只提示，升级仍由管理员执行 `./deploy.sh --backup` 或固定 tag 受控升级 |
| 远程账号「支持文件接口（/v1/files）」开关（v72；默认开启；仅控制文件/附件/pin 是否可使用该账号） | **除 v75 远程图片、v78 远程搜索开关之外的逐项开关或工具剥离**（工具调用/MCP 等）：v72 不做，均按上游支持处理（无开关、不改请求内容）；v75 仅新增官方新版 Images API 的远程图片开关；v77 网页聊天改为本地图片/搜索执行；v78 新增远程账号联网搜索开关（见下）；工具调用/MCP 等仍不提供逐项开关/剥离；raw `/v1/responses` 旧 hosted 图片继续兼容 |
| 发信服务：SMTP（默认）与 **Cloudflare Email Service**（v73；REST 提供商或 Cloudflare SMTP 替代路径） | **Cloudflare 账户/域名/DNS/API Token**：需自行准备并配置；本应用不自动配置 Cloudflare DNS/onboard/抑制名单/目标地址/额度，也不包含 Cloudflare 账户或真实发信额度 |
| **站点信息与品牌自定义**（v74）：`/admin/site` 站点名称/短名称/描述、LOGO（亮/暗）、Favicon、页脚文本与链接；登录/注册、公开分享、聊天侧栏、管理后台、浏览器标题/favicon 与邮件 `{{site_name}}` 生效 | **外部 LOGO URL / SVG / 富文本页脚 / HTML/CSS/JS 注入 / 图片裁剪压缩转码 / 按用户或租户主题**：v74 不做；LOGO/Favicon 以 PNG/JPEG/WebP/ICO 上传并存入数据库 |
| **官方新版 Codex 图片生成适配**（v75）：`/v1/images/generations`、`/v1/images/edits`（及根别名 `/images/...`）；图片上游可为**本地 Codex 账号 + CHATPROXY**，或 `/admin/accounts` 中已开启 **「支持 Images API（/v1/images）」** 的远程 Codex Web UI 上游账号（对端须实现 Images API 并通过应用的远程上游信任校验）；`/admin/images` 自动出现隐藏图片模型 `gpt-image-2`；按张计费、不保存图片、不自动重试 | **未标记的远程账号、未实现 Images API 或未通过远程上游信任校验的直连第三方/通用 Images 上游、multipart/流式/异步、`n>1`、图片保存/历史/内容审核**：v75 不做；有远程图片标记时只走已标记远程账号（不可用 503、不回退本地）；无标记时走本地 Codex 账号 + CHATPROXY；图片由官方客户端本地保存 |
| **管理员使用记录**（v76）：独立 `/admin/usage` 页面（导航「使用记录」，保留 `/admin/request-logs`；21 个管理页）；3 个 Tab（使用记录/错误请求/用户排行）；用量/费用/图片/账号/模型核对、统计图、筛选/排序/分页、详情、CSV 导出、提示词审计时间窗跳转；只读、无新环境变量/表/权限 | **请求/响应正文、提示词、响应内容、Header、API Key 明文、图片数据采集/展示；异步导出/Excel/列设置/清理/轮询/按管理员分权**：v76 不做；提示词审计仍只在既有内容审计页查看；错误请求仅来自请求日志（受保留期限制），无请求日志的用量记录不显示请求元数据 |
| **Responses Lite 与网页聊天本地工具**（v77）：网页聊天/标题/压缩与官方 Lite 客户端使用 Responses Lite；网页聊天图片改为本地 `image_gen.imagegen`（经 Images API，沿用 v75 上游/策略/计费并保存到聊天历史）；网页聊天联网搜索改为本地 `web.run`（经接入点 Codex 搜索端点；`/v1/alpha/search` 直连）；无迁移、无新环境变量/管理页面 | **文献检索（`literature_search_query`）、未开启搜索的远程账号、旧接入点静默降级、GIF/本地图片路径**：v77 不声明也不接受文献检索；v77 时独立搜索仅本地 Codex 账号 + 接入点；v78 起已开启搜索的远程账号也可参与（见下）；接入点不支持 Lite/搜索/Images 端点时安全失败、不静默降级；GIF 与本地图片路径返回安全错误（JSON `null` 视为未提供） |
| **远程账号联网搜索**（v78，迁移 77）：远程账号可开启「支持联网搜索（/v1/alpha/search）」；开启后与本地 Codex 账号共同参与 `/v1/alpha/search`（根别名 `/alpha/search`）与网页聊天 `web.run` 的搜索调度（需远程对端支持搜索并通过应用的远程上游信任校验；`remote_models` 需包含搜索模型；未开启的远程账号不参与）；本应用不写 usage、不按次收费，远程对端可能按其规则计费/扣额度；无新环境变量/管理页面 | **直连不兼容的第三方搜索服务、未开启搜索的远程账号、远程对端按次费用的本应用展示/代扣、远程搜索静默退回 hosted 搜索、自动同步对端模型/计费**：v78 不做；远程搜索失败可在候选账号内轮换（无可用时安全失败）；开启前需确认对端支持搜索与费用规则 |

### 前置条件

- **Linux x86_64** 服务器（镜像当前为 `linux/amd64`；不支持 ARM64），建议 2C4G 起步、磁盘 ≥10GB。
- 已安装 **Docker Engine + Docker Compose v2**（`docker compose`）、`git`、`curl`、`openssl`；备份/恢复脚本另需 `python3`（Ubuntu/Debian 默认自带）。
- 一个 **XYHELPER 接入点**：本机 Codex 账号只支持 XYHELPER 接入点，不支持其他代理、自建反代或第三方中转；请从 xyhelper 官方渠道获取接入点地址，并在管理后台 `/admin/gateway` 配置。使用链式远程 Codex Web UI 上游账号时，链末端实例仍必须连接 XYHELPER 接入点。详见 [上游接入点指南](docs/config/upstream.md)。
- 至少一个可用的 **Codex 账号**（可先部署后在后台导入，或添加远程 Codex Web UI 上游账号；见[链式远程上游](#链式远程上游可选v67-起v68-用户级权限v69-套餐计费选项)）。
- （可选）**Share 对接**：已有 chatgpt-share-server 实例及其管理端 API 地址/APIAUTH、用于映射的本地套餐、按需邮件服务；配置与关停见 [Share 对接指南](docs/config/share.md)。不启用时不影响既有部署。
- （可选）**邮件/发信服务**：注册/验证码/通知等需要发信时准备——可继续使用自己的 **SMTP**（默认，v73 行为不变）；或使用 **Cloudflare Email Service**：Cloudflare 账户、已 onboard 的域名（Email Sending）、具备 `Email Sending: Edit` 的 API Token（v73 REST 需 Account ID+只写 Token；或走现有 SMTP 模式的 Cloudflare SMTP：`smtp.mx.cloudflare.net:465/tls/api_token`/API Token）；免费套餐需先将目标地址加入 Verified Destination Addresses；配置与边界见[管理后台配置指南](docs/config/admin.md#邮件与通知adminemail)。
- （可选）**官方新版 Codex 图片生成（v75）**：图片上游二选一——① 无任何远程账号标记「支持 Images API」时，需要至少一个**本地 Codex 账号**与 `/admin/gateway` 配置的 **CHATPROXY**；② 有远程账号标记时，图片**只**走已标记的**远程 Codex Web UI 上游账号**（需已验证/可调度、对端实现 Images API 并通过应用的远程上游信任校验；无可用时 503、不回退本地；取消全部标记恢复本地）。官方 Codex 客户端配置本部署 `base_url`、用户 API Key 及 actor 请求头；在 `/admin/images` 确认 `gpt-image-2` 图片策略；无需新增环境变量或管理配置页。详见[官方新版 Codex 图片生成](#官方新版-codex-图片生成v75)。
- （可选）**使用记录与错误排查（v76）**：`/admin/usage` 无需额外前置配置；页面统计/明细依赖应用自身产生的用量记录，请求元数据（API Key、HTTP 状态/耗时/IP 等）与「错误请求」Tab 依赖请求日志（`/admin/request-logs`，默认开启、保留 30 天）；无新增环境变量/表/权限。
- （可选）**Responses Lite 与网页聊天本地工具（v77）**：接入点/CHATPROXY 需为支持 Responses Lite 与 Codex 搜索/Images 端点的新版本；官方 Lite 客户端与网页聊天的图片/搜索都经接入点执行，接入点不支持时相关请求安全失败、文本聊天不受影响；无需新增配置。
- （可选）**远程账号联网搜索（v78）**：如需把搜索交给已开启搜索的远程 Codex Web UI 上游账号承接，远程对端需支持搜索并通过应用的远程上游信任校验；远程账号需已验证/可调度并在 `/admin/accounts` 开启「支持联网搜索（/v1/alpha/search）」。本地 Codex 账号始终可参与，未开启的远程账号不参与；远程对端可能按其规则对搜索计费，开启前请确认成本。无需新增环境变量。
- （可选）**版本与更新检查**：默认每 6 小时从官方公开 GHCR 读取 `latest` 元数据（默认只访问 `ghcr.io`、不下载镜像、不发送站点/用户数据）；完全离线/内网环境可关闭自动检查，不影响核心功能；使用自建/测试公开镜像源时才需设置 `UPDATE_CHECK_SOURCE`。详见[版本与更新](#版本与更新v71)。
- 对外服务建议准备**域名 + HTTPS**；`8002` 默认仅监听本机，不要在没有 TLS 的情况下直接暴露到公网。

### 安全密钥须知

- `CREDENTIALS_ENCRYPTION_KEY`（32 字节 base64）用于加密 Codex 账号令牌、SMTP/支付/对象存储密码与邮件队列正文。**导入账号或保存加密设置后不可更换**；丢失/更换后这些数据无法解密，只能重新导入/重新填写。请与数据库/对象备份**分开备份** `.env`（至少 `CREDENTIALS_ENCRYPTION_KEY`）。
- `ADMIN_API_KEY` 仅用于首次创建管理员/应急恢复；创建管理员并确认可登录后，建议在 `.env` 设 `ADMIN_API_KEY_ENABLED=false` 并 `./deploy.sh` 关闭机器密钥（忘记管理员密码时可临时改回 `true`）。
- 数据全部在部署目录 `./data/`（`data/postgres/`、`data/objects/`）；不要删除或覆盖 `data/` 目录，也不要在已有数据时重新生成密钥。详见[安全](#安全)与[故障排查](docs/config/troubleshooting.md)。

## 快速部署

### 方式一：一键安装（推荐）

```bash
curl -sSfL https://raw.githubusercontent.com/xyhelper/codex-web-ui-deploy/main/quick-install.sh | bash
```

脚本会：检查依赖 → 克隆本仓库到 `./codex-web-ui` → 自动生成 `.env` 随机密钥（权限 600，不打印）→ 拉取镜像并启动 → 等待健康检查 → 打印创建首个管理员命令与下一步。

- 数据持久化在部署目录 `./data/`（`data/postgres/` 与 `data/objects/`，相对路径绑定挂载，**不使用 Docker 命名卷**）；停止服务后可直接打包整个部署目录迁移，见[数据目录与整目录迁移](#数据目录与整目录迁移)。
- 仅本机验证：`curl http://127.0.0.1:8002/healthz`。
- 对外提供服务：请配置反向代理 + HTTPS（见[反向代理与 HTTPS](#反向代理与-https) 与 [安装指南](docs/install/README.md)），不要直接把 `8002` 明文暴露公网。
- 临时内网/测试直连：`curl -sSfL https://raw.githubusercontent.com/xyhelper/codex-web-ui-deploy/main/quick-install.sh | APP_BIND_IP=0.0.0.0 bash`（会写入 `.env`；仍需防火墙/后续 HTTPS）。
- 可选环境变量：`INSTALL_DIR`（默认 `codex-web-ui`）、`APP_PORT`（默认 `8002`）、`APP_BIND_IP`、`CODEX_WEB_UI_TAG`（默认 `latest`）、`CODEX_WEB_UI_REPO_URL`（镜像/测试用）。

> 如果当前目录下已存在同名部署，一键安装会拒绝覆盖，请进入已有目录用 `./deploy.sh` 升级。

### 方式二：手动安装

```bash
git clone --depth=1 -b main https://github.com/xyhelper/codex-web-ui-deploy.git codex-web-ui
cd codex-web-ui
./deploy.sh
```

`deploy.sh` 会在缺少 `.env` 时自动生成随机 `POSTGRES_PASSWORD`、`ADMIN_API_KEY`、`CREDENTIALS_ENCRYPTION_KEY`。也可以先 `cp .env.example .env` 手动填写（空值会被 compose 拒绝启动），再执行 `./deploy.sh`。

### 创建第一个管理员

系统不提供默认管理员，也不开放自助注册。先读取机器密钥并用它创建管理员：

```bash
cd codex-web-ui
ADMIN_API_KEY=$(grep '^ADMIN_API_KEY=' .env | cut -d= -f2-)

curl -X POST "http://127.0.0.1:8002/api/admin/users" \
  -H "X-Admin-Key: $ADMIN_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "email": "admin@example.com",
    "password": "replace-with-a-strong-password",
    "display_name": "Admin",
    "role": "admin"
  }'
```

把邮箱、密码换成你的真实信息。然后用该邮箱登录 `http://127.0.0.1:8002/login`（或经反代后的 `https://你的域名/login`），进入管理后台 `/admin/users`。

确认管理员登录正常后，可关闭机器密钥：在 `.env` 设 `ADMIN_API_KEY_ENABLED=false`，执行 `./deploy.sh`。

> 首次启动自动执行数据库迁移（当前迁移版本 77），新库会自动写入 12 条 Codex 模型价格；**没有任何用户、Codex 账号、远程上游账号、套餐/充值卡**，注册/邮件默认关闭（发信服务默认 **SMTP**、未配置；v73 可选 Cloudflare Email Service），v75 新增隐藏图片模型 `gpt-image-2`（仅用于官方新版 Codex Images API 策略/计费，不出现在 `/v1/models` 与聊天模型选择）与远程账号「支持 Images API」标记（默认关闭；见[远程账号图片开关](#远程账号图片开关v75)），v76 迁移仅新增使用记录查询索引（无新表/字段/环境变量/权限；请求日志默认开启、保留 30 天；用量记录不自动清理），v78 迁移 77 新增远程账号「支持联网搜索」开关（默认关闭；无新表/环境变量），Share 对接默认关闭，用户级「允许作为远程上游」与「远程上游不使用套餐/订阅」默认关闭，远程账号文件接口开关默认开启，站点信息默认 `Codex Web UI`/`Codex`/无自定义 LOGO/默认 `/favicon.svg`/空页脚（升级时站点名称优先继承现有邮件发件人名称），上游网关默认未配置；**版本与更新自动检查默认开启（每 6 小时，只读公开 GHCR 标签；可在 `/admin/about` 关闭）**。

## 首次配置（管理后台）

全新安装后请按顺序完成；所有设置均保存到数据库，无产品环境变量，详见 [管理后台配置指南](docs/config/admin.md)。

1. **登录后台**：`/login` → `/admin/users`。
2. **上游接入点（XYHELPER 接入点）**：`/admin/gateway` 填写 **XYHELPER 接入点**地址并保存（立即生效）。本机 Codex 账号只支持 XYHELPER 接入点，不支持其他代理/自建反代/第三方中转；本页只服务本机 Codex 账号，纯远程/远程优先部署可保持未配置（链末端仍需连接 XYHELPER 接入点）。若接入点在宿主机，可用 `http://host.docker.internal:<接入点端口>`（容器可达宿主机）；远程用官方提供的 `https://...` 地址。地址只保留协议/主机/端口，不能带查询参数或片段。保存后发起一次真实聊天确认可用；异常时查看管理端页面提示与日志。详见 [上游接入点指南](docs/config/upstream.md)。
3. **Codex 账号**：`/admin/accounts` 导入 `auth.json` / accessToken / `xyhelpertoken` 或通过授权链接 OAuth 添加；检查账号健康与重新授权。也可添加**远程 Codex Web UI 上游账号**（见下方[链式远程上游](#链式远程上游可选v67-起v68-用户级权限v69-套餐计费选项)）。至少有一个可用账号（本机或已验证的远程账号）聊天才能成功。
4. **模型与价格**：`/admin/models` 已内置 12 条模型价格，可按需修改/新增/隐藏。
5. **用户与额度**：`/admin/users` 创建用户、分配角色、设置 USD 额度、每用户并发（默认 5）与可用模型；或配置好邮件后开启自助注册（见下）。
6. **系统设置**：`/admin/settings` 配置图片生成价格/开关、联网搜索、上下文压缩、功能开关、Codex OAuth 端点（保存即生效）以及维护/调度/自动续费（保存后重启生效）。
7. **注册与邮件（默认关闭）**：先到 `/admin/email`「发信服务」选择并配置发信方式——默认 **SMTP**（可继续使用现有 SMTP，或用 Cloudflare SMTP：`smtp.mx.cloudflare.net` / `465` / `tls` / 用户名 `api_token` / 密码 API Token，仅支持 465 隐式 TLS）；v73 也可选 **Cloudflare Email Service（REST）**：填写 32 位十六进制 Account ID、只写 API Token（需 `Email Sending: Edit`；账户级推荐/用户级亦可）、发件人/Reply-To，域名先 onboard、免费套餐目标地址先验证；先「测试连接」（CF 模式仅校验 Token）→「发送测试邮件」（真实发信）→ 启用邮件服务，再到 `/admin/registration` 开启注册（可选邮箱验证、管理员审核、域名白名单、条款/隐私链接、验证码登录）。未启用邮件服务时注册无法启用。模板、事件开关、发送队列都在 `/admin/email`。
8. **支付与套餐（可选）**：默认仅钱包支付；`/admin/payments` 配置在线渠道（支付宝/微信/Stripe/Airwallex 等）、Public Base URL 与汇率；`/admin/plans` 配置分组/套餐/订单/退款；`/admin/cards` 管理充值卡。
9. **对象存储（可选）**：默认本地对象目录 `./data/objects`（容器内 `/app/data/objects`）；`/admin/storage` 可切换 AWS S3 / Cloudflare R2 / MinIO（需桶与凭据）。
10. **按需开启**：`/admin/tools`（MCP/Skills，MCP 相关默认关闭）、`/admin/content-audit`（默认关闭）、`/admin/alerts`（默认关闭）、`/admin/images`、`/admin/api-keys` 等。
11. **站点信息与品牌（可选，v74）**：`/admin/site` 可设置站点名称/短名称/描述、LOGO（亮/暗）、Favicon、页脚文本与链接（最多 5 条）；保存/上传后登录/注册、公开分享、聊天侧栏、管理后台、浏览器标题/favicon 与邮件 `{{site_name}}` 生效。「恢复默认并清除资源」会清空自定义页脚/资源。无新增环境变量，资产随数据库备份。
12. **官方新版 Codex 图片生成（可选，v75）**：选择图片上游——默认用本地 Codex 账号 + `/admin/gateway` CHATPROXY；若使用支持 Images API 的远程账号，**先升级/部署受支持的远程上游对端**，再部署本应用 v75，最后在 `/admin/accounts` 远程账号编辑中打开 **「支持 Images API（/v1/images）」**（默认关；标记后图片只走已标记远程账号、不再走本地；取消全部标记恢复本地；详见[远程账号图片开关](#远程账号图片开关v75)）；官方 Codex 客户端按[官方新版 Codex 图片生成](#官方新版-codex-图片生成v75)配置 `base_url`、用户 API Key 与 actor 请求头；`/admin/images` 确认隐藏图片模型 `gpt-image-2` 策略；图片按张计费（默认 `$0.05`/张）、不保存图片、不自动重试、300 秒超时；反代需允许 ≥64 MiB 请求体与 ≥300 秒超时；无新增环境变量/管理页。
13. **使用记录与错误排查（只读，v76）**：打开 `/admin/usage`「使用记录」查看用量/费用/图片/账号/模型统计、明细与排行，按需导出 CSV；「错误请求」Tab 基于请求日志（保留 30 天）；`/admin/request-logs` 保留用于全量 HTTP 请求排查；chat/responses 详情可跳转提示词审计（同用户/模型 ±120 秒时间窗）。无新增环境变量/表/权限；建议先确认请求日志采集与保留期设置。

14. **远程账号联网搜索（可选，v78）**：仅当远程账号指向支持搜索并通过应用的远程上游信任校验的远程上游对端，且已通过现有验证时，才在 `/admin/accounts` 远程账号编辑中打开「支持联网搜索（/v1/alpha/search）」（默认关闭；新建时也可指定，创建后默认关）；列表显示「支持搜索」徽标。开启后本地 Codex 与已开启搜索的远程账号共同参与搜索调度（需已验证/可调度；`remote_models` 需包含搜索模型）；未开启的远程账号不参与；主回复账号支持搜索时优先固定该账号，否则回落到搜索候选账号；远程响应必须通过应用信任校验，失败会轮换候选，不修改账号健康（401/402 等账号级错误按远程策略处理）；无可用搜索账号时安全失败、不静默退回 hosted 搜索。远程对端可能按自身规则计费，本应用不写 usage/不按次收费。远程对端需先升级、再部署本应用 v78、最后开启开关。详见[远程账号联网搜索](#远程账号联网搜索v78)。
**最小可用上线清单**：反代 + HTTPS → 创建管理员 → `/admin/gateway` 配置 XYHELPER 接入点 → `/admin/accounts` 导入可用账号 → `/admin/users` 建用户/额度 → 关闭机器密钥 → 备份 `.env` + DB + `./data/objects`（或整目录打包）→ 发起真实聊天确认 XYHELPER 接入点可用。使用远程 Codex Web UI 上游账号时，按下方最小步骤自下而上验证，并确认链末端连接 XYHELPER 接入点。

### 链式远程上游（可选，v67 起；v68 用户级权限；v69 套餐计费选项）

v67 起可把另一套 Codex Web UI 实例作为**远程 Codex Web UI 上游账号**接入本实例，支持 A→B→C 链式转发；**v68 起远程上游权限改为用户级**、**v69 起可设置「远程上游不使用套餐/订阅」**（迁移 68、69）；**v72 起可为每个远程账号设置「支持文件接口（/v1/files）」开关**（迁移 72，默认开启；关闭后该账号不参与文件/附件/pin，普通聊天不受影响）：

1. **升级下游**：将 B、C 等下游 Codex Web UI 升级到 **v69+**（无新增环境变量；启动时自动执行迁移 69；v67→v68 会把旧按 Key 权限合并到所属用户，v68→v69 新增套餐计费选项，升级后请复核）；下游的 `/admin/gateway`（链末端）与 Codex 账号需可用。
2. **下游创建专用用户/Key 并授权**：在 B（以及 C）开启「允许用户生成 API Key」，由 active 用户持有专用 `sk-` Key（可多把）；下游管理员在 **`/admin/users`** 的“远程上游”列（或新建/编辑用户弹窗）为该用户开启「允许作为远程上游」（默认关闭、仅管理员可设置）。开启后该用户**已有和未来新建的全部 Key** 均可作为远程上游；`/admin/api-keys` 只读显示派生徽标，不再有按 Key 开关；关闭用户权限后该用户全部 Key 立即失效；轮换/新建 Key 无需重新开启用户权限。该用户/Key 仍受额度/套餐/钱包、并发、模型权限、API Key 每分钟限流与文件保留期约束，费用记在该用户名下。
3. **（可选）远程上游只扣余额、不消耗套餐/订阅**：如需该用户作为远程上游的请求**只按钱包（余额）扣费、不动其套餐/订阅（5 小时/7 天）额度**，在 B/C 的 `/admin/users` 同一“远程上游”列打开 **「不使用套餐」** 开关并确认（或新建/编辑用户弹窗勾选 **「远程上游不使用套餐/订阅」**；默认关闭）。**仅在「允许作为远程上游」已开启时对 peer 请求生效**；普通网页聊天与非 peer API Key 请求仍按套餐/订阅；**钱包余额不足时该用户 peer 请求会失败（HTTP 402），即使套餐仍有额度**。请为开启该选项的用户准备并监控钱包余额；列表显示「不使用套餐·仅余额」徽标；轮换/新建 Key 无需重新开启该设置。
4. **自下而上验证**：先在 B 的 `/admin/accounts` 点击「添加远程上游」填入 C 的地址与 C 用户的 Key →「测试连接」→「验证接入点」；再到 A 的 `/admin/accounts` 添加并验证 B。未验证/验证失败不参与调度；修改地址或 Key 后需重新验证。**「测试连接」与「验证接入点」都会校验 Key 所属用户的远程上游权限（未开启时测试连接 `ok=false`/模型为空，验证失败标异常且保持未验证；A 提示 `B 的该 API Key 所属用户未开启远程上游权限`；B 侧 403 `该用户未开启远程上游权限`）；「测试连接」只请求 `/v1/models`，整链可用性与末端接入点以「验证接入点」为准。** 验证接入点会发起一次真实 peer 请求：若该用户开启「不使用套餐」，会从 B 钱包扣费；钱包不足时验证失败并提示 `B 的账户余额不足或额度已用尽，请检查 B 的余额`。
5. **真实聊天确认**：用 A 的用户发起真实聊天确认；开启「不使用套餐」的跳应看到钱包扣费（用量记录显示钱包/余额计费）且套餐用量不变；异常时查看各实例管理端提示与日志。
6. **（v72）按对端文件支持情况设置文件接口开关**：A 升级到 **v72+** 后，在 `/admin/accounts` 添加/编辑远程账号时可设置 **「支持文件接口（/v1/files）」**（默认开启；既有账号升级后保持开启）。若对端 B 无法转发文件（或你不想让 A 向 B 发送任何文件请求），关闭该开关即可；**关闭后该账号仍正常服务普通聊天/无文件/无 pin 的 Responses**，只是不参与 `/v1/files*`、`/api/attachments`、聊天附件上传/重传与 pinned 文件请求。链式每跳独立：A 的开关只控制 A 是否向 B 发送文件请求，B 是否支持文件由其自己的账号配置、版本与开关决定，管理员需按**端到端**文件支持情况配置 A 侧开关。本机 Codex 账号始终支持文件接口；修改该开关**不会**重置验证（改地址/API Key 仍会重置）。图片生成/联网搜索/工具调用/MCP 等其他能力没有对应开关，仍默认按上游支持处理。

7. **（v75）按需开启远程账号「支持 Images API（/v1/images）」**：仅当该远程账号指向**已实现 Images API 且通过应用的远程上游信任校验**的远程上游对端时，才在 `/admin/accounts` 远程账号编辑中打开 **「支持 Images API（/v1/images）」**（默认关闭；新建时也可指定，创建后默认关）。开启后列表显示 **「支持图片接口」** 徽标（悬停说明其承接图片请求；未标记的远程账号不参与图片调度）。**只要有任一未删除远程账号开启该开关，所有 `/v1/images/*` 图片请求只从这些已标记远程账号调度（沿用优先级/链/粘性；需已验证/可调度；不受聊天模型范围限制），不再使用本地 Codex；已标记账号都不可用时返回 503，不回退本地**；取消全部远程账号的该开关即恢复本地 Codex + CHATPROXY 路径。修改该开关**不重置**接入点验证（修改地址/API Key 仍会重置）；「验证接入点」仍只测试 Responses，不验证 Images API 可用性；对端未升级或信任校验未通过会被拒绝（直连不兼容的第三方/通用 Images 上游会被拒）；先部署/升级受支持的远程上游对端、再部署本应用 v75、最后标记账号。详见[远程账号图片开关（v75）](#远程账号图片开关v75)。
8. **（v78）按需开启远程账号「支持联网搜索（/v1/alpha/search）」**：仅当该远程账号指向**支持搜索并通过应用的远程上游信任校验**的远程上游对端时，才在 `/admin/accounts` 远程账号编辑中打开 **「支持联网搜索（/v1/alpha/search）」**（默认关闭；新建时也可指定；列表显示 **「支持搜索」** 徽标）。**本地 Codex 账号始终参与搜索；开启该开关的远程账号与本地账号共同按正常优先级/粘性/健康调度参与 `/v1/alpha/search` 与网页聊天 `web.run`；未开启的远程账号不参与；`remote_models` 必须包含搜索模型**。远程搜索响应必须通过应用的远程上游信任校验；校验失败/对端未实现搜索只轮换候选、不修改账号健康；401/402/429/5xx/网络按远程策略处理；无可用搜索账号时安全失败、不静默退回 hosted 搜索。修改该开关**不重置**接入点验证。开启前请确认远程对端的搜索能力、模型与计费规则（远程对端可能按其规则计费，本应用不显示/不代扣）；先升级远程对端、再部署本应用 v78、最后开启开关。

- 最多 **8 跳 Codex Web UI 远程转发**（A→B 为 1 跳、A→B→C 为 2 跳，最多 9 个实例）；多级透明反代不计数，但须原样透传鉴权与流式响应；不要配置循环：超限/成环时请求会在 8 跳内被拒绝或在末端终止（末端有可用 Codex 时可能于末端有限成功，不要依赖；末端无可用 Codex 时通常提示「远程上游链路过深，请检查是否配置了循环上游」，也可能表现为受限的通用上游错误）。
- 每跳分别计费（A 用户付 A、B 的 Key 用户付 B、C 的 Key 用户付 C、链末端使用自身账号与 XYHELPER 接入点）；每跳按该用户有效计费方式（默认套餐/订阅优先、否则钱包；开启「远程上游不使用套餐/订阅」后 peer 请求只扣钱包、不占套餐）；验证/失败/重试/多级转发与工具调用多轮请求都可能消耗各跳额度，跨跳不自动退款。开启「不使用套餐」后套餐限额不再限制 peer 流量，请以有限钱包余额/充值控制消耗。
- 远程账号不支持听写、账号用量/重置卡、OAuth/重新授权/刷新凭据、额度自动暂停；不自动同步下游模型价格、用户/Key、钱包余额/计费方式、MCP/审计配置；不支持 WebSocket、无限链/循环链（不要配环：请求会在 8 跳内被拒绝或在末端终止，不要依赖）。
- 未接入 XYHELPER 接入点的兼容网关/其他代理不受支持。
- **v78 远程联网搜索**：远程账号需开启「支持联网搜索（/v1/alpha/search）」才参与搜索；本地 Codex 始终参与；远程对端须支持搜索并通过应用的远程上游信任校验；远程响应校验失败/未实现搜索只轮换候选、不修改账号健康；401/402/429/5xx/网络按远程策略处理；无可用搜索账号时安全失败、不静默退回 hosted 搜索；开关修改不重置验证；远程对端费用按对端规则（本应用不写 usage/不按次收费）。回滚 v78 应用（v77）时迁移 77 可保持向前（v77 忽略该列），关闭远程账号开关即可立即恢复本地搜索路径；详情见[远程账号联网搜索](#远程账号联网搜索v78)。
- 版本兼容与回滚：**v75 远程图片**需远程上游对端先支持 Images API 与远程上游信任校验（见上）；回滚远程上游对端前先在应用取消全部远程图片标记（或回滚应用），否则已标记远程不可用会返回 503 且不回退本地；v74 应用无 `/v1/images`（官方新版生图 404）。**v69 未改变 B 的 403/权限文案**；v68/v67 对端无「不使用套餐」设置，仍按原有计费；计费选项需 B/C 为 v69+。v68 A 兼容旧 v67 权限拒绝文案；若 A 仍为 v67 而 B 已升 v68+，“测试连接”可能误报权限错误，建议先升级 A 或同步升级 A/B/C。回滚：v69→v68 移除该设置（丢失；远程账号与用户级权限保留，peer 恢复套餐/钱包）；v68→v67 把用户权限写回现有 Key、远程账号保留；<v67 仍不支持远程账号。详见[升级与回滚](docs/config/upgrade.md)与[上游接入点指南 §4](docs/config/upstream.md#4-远程-codex-web-ui-上游账号链式v67)。
- 完整说明（含文件接口开关、文件/附件、错误恢复、计费与限制）见[上游接入点指南 §4](docs/config/upstream.md#4-远程-codex-web-ui-上游账号链式v67)；文件接口开关细节见[§4.5](./docs/config/upstream.md#45-文件接口开关v72)。

### Share 对接（可选，v70）

v70 起可将 **chatgpt-share-server（Share）** 用户接入本部署：Share 用户用 **Share 使用码** 登录，首次登录强制绑定本地邮箱+密码（可按需邮箱验证码）；绑定后可用邮箱+密码或 Share 使用码登录；管理员把 Share 套餐映射为本地套餐，**本地到期时间 = Share 到期时间**；支持**已有本地账号登录后绑定 Share 使用码**（`/account/share`，首次登录邮箱冲突仍拒绝、不合并账号；本地套餐优先/无本地套餐立即同步），并支持**离线结束对接**转为独立运行。完整指南见 [Share 对接指南](docs/config/share.md)。

1. **准备**：在 `/admin/plans` 创建至少一个默认映射套餐（可选 PLUS 套餐）；需要首次绑定邮箱验证码时，先在 `/admin/email` 配置 SMTP 并测试发送；从 Share 管理员获取 Share 访问地址与 **APIAUTH**。
2. **配置 `/admin/share`「Share 对接」**：填写 Share 地址、APIAUTH（加密只写、不回显不写日志）；选择首次绑定邮箱验证（自动/必须验证/不验证）、默认套餐映射、PLUS 套餐映射（可选）、定时同步与间隔；点 **测试连接**（不保存）成功后 **保存配置**。
3. **启用**：打开「启用 Share 对接」与「允许 Share 使用码登录」并保存；确认阶段为「运行中」、登录页出现「Share 使用码」入口与「对接进度」。
4. **验证**：用测试 Share 使用码完成首次绑定（邮箱+密码+按需验证码）→ 邮箱密码/Share 使用码双登录 → 确认 Share 同步套餐到期=Share 到期、5 小时/7 天窗口与用量同步规则 → 测试本地购买转换/防护/未绑定导出 → 再开放用户。
4b. **已有本地账号**：让用户先用原邮箱+密码登录现有账号 → 用户菜单「绑定 Share 使用码」或 `/account/share` → 输入 Share 使用码；无本地生效套餐→立即按映射套餐同步（到期=Share 到期），有本地套餐→本地优先、结束后若 Share 仍有效自动切换；管理员账号不可绑定；不提供自助解绑/换绑。详见 [Share 对接指南 §4.4](docs/config/share.md#44-已有本地账号绑定-share-使用码v70-增补)。
5. **日常**：`/admin/share` 查看已绑定/未绑定、Share 管理/本地管理、最近同步状态/错误；可 **立即同步**、对已绑定用户覆盖套餐、导出未绑定 CSV（不含使用码/APIAUTH）；Share 到期/撤销自动拒绝 Share 登录并处理 Share 同步套餐，邮箱+密码、本地钱包/本地套餐继续。
6. **关停/独立运行（重要）**：计划内退出请用 **结束 Share 对接（retire）**（可离线）：先备份、导出未绑定 CSV 并通知绑定、通知用户改用邮箱+密码 → 「结束 Share 对接」确认（有未绑定用户时需勾选确认；Share 不可达时提示离线结束）→ 验证结束摘要/已迁移账号/原 Share 同步套餐转为本地管理且保留到期/套餐/用量、本地账号/会话/API Key 不变 → 关闭 Share 服务；结束后仍可「重新配置并启用」重新接入。**优先结束对接，不要用回滚 v69 代替**（回滚会丢 Share 表/绑定/配置）。详细 runbook 见 [Share 对接指南 §8–§9](docs/config/share.md#8-结束-share-对接retire与独立运行-runbook)。

### 版本与更新（v71）

v71 起管理员可在后台查看当前运行版本与数据库迁移版本，并在官方发布新镜像时看到**可忽略、可关闭、不会自动升级**的提示。开发构建/自定义镜像不会误报可更新。

- **查看当前版本**：任意管理页面顶栏的版本链接（如 `v20261227-xxxxxxx` / `dev`），或左侧导航「版本」→ **`/admin/about`「版本与更新」**：镜像版本 tag、Git 提交、构建时间、数据库迁移版本与预期迁移版本（不一致时页面警告，不自动修复）；`dev`/缺少构建元数据时标记「开发构建」/无法比较。
- **更新状态**：`/admin/about`「更新状态」显示 已是最新 / 有可用更新 / 无法比较 / 尚未检查 / 检查失败 / 已忽略此版本、最新版本/发布时间/镜像 digest、最近检查时间、检查源与安全错误；操作：**立即检查**、**忽略此版本** / **取消忽略**；升级提示指向 `./deploy.sh --backup` 与本仓库升级/CHANGELOG。
- **自动检查**：默认**开启**，每 **6 小时**检查一次（可在 `/admin/about` 用「启用自动检查」「检查间隔（小时）」关闭或改为 1–168 小时）；关闭后后台不再自动访问 GHCR，**手动「立即检查」仍可用**。检查由服务端匿名读取公开 GHCR 包 `ghcr.io/xyhelper/codex-web-ui:latest` 的 OCI 标签（版本/提交/构建时间）与 digest（主仓库私有，不使用 GitHub Releases；**不拉取镜像层、不下载镜像**）；总超时约 10 秒，失败只记录安全摘要（超时/网络/HTTP 状态/响应异常等），不阻塞登录/聊天/管理。
- **新版本提示**：当最新镜像发布时间晚于当前构建时间且提交/版本不同，管理后台所有页面显示更新横幅「发现新版本 `<最新版本>`（当前 `<当前版本>`）」+「查看更新」→ `/admin/about` +「忽略此版本」；导航「版本」显示提示点。忽略状态保存在服务端（所有管理员/浏览器一致），出现更新版本会重新提示；检查失败时保留上次最新信息但暂不弹横幅，避免用旧数据催升级。
- **只提示、不自动升级**：不下载/执行镜像、不重启容器、不修改部署文件、不接入 watchtower；升级仍由管理员在低峰执行 `./deploy.sh --backup`（或固定 `CODEX_WEB_UI_TAG` 受控升级）。本仓库可选 watchtower 与更新检查互不替代。
- **隐私与权限**：更新检查仅管理员可见；只从服务端访问 GHCR（默认 `ghcr.io`）的 token/manifest/config 元数据，不访问其他站点、不发送站点 URL/用户/会话/数据、无遥测；不记录令牌/请求头/上游响应体；不新增公开 API（`/api/admin/system/version*` 仅管理员会话或机器密钥）。
- **自定义更新源（可选 bootstrap）**：默认官方 `https://ghcr.io/xyhelper/codex-web-ui`；仅测试/自建公开镜像源时在 `.env` 设置 `UPDATE_CHECK_SOURCE`（格式 `http(s)://host[:port]/<owner>/<repo>`；非 loopback 必须 HTTPS；不可含凭据/查询参数/片段；不支持需认证的私有 registry；非法值启动失败），保存后 `./deploy.sh` 或 `docker compose up -d app` 重建应用容器生效；后台不提供 URL 编辑。
- **离线/内网**：关闭自动检查即可（启动后首次失败只记录警告、不影响使用）；或指向内网公开 GHCR 兼容镜像源。升级后到 `/admin/about` 核对版本、提交、迁移版本（当前 76）与最新检查结果；回滚/迁移详见[升级与回滚](docs/config/upgrade.md)。

### 官方新版 Codex 图片生成（v75）

v75 起支持**新版官方 Codex 客户端**（本地 `image_gen.imagegen` 工具 + Images API）经本应用生成/编辑图片：客户端先在 `/responses` 声明本地 `image_gen` 工具，再由客户端调用本应用的 **`POST /v1/images/generations`、`POST /v1/images/edits`**（根别名 `/images/generations`、`/images/edits`）；本应用使用**本地 Codex 账号**经 `/admin/gateway` 配置的 **CHATPROXY** 完成上游生图/编辑，并把 JSON 返回给客户端，**图片由官方客户端本地保存**（本应用不保存生成图片、不写入聊天图片历史、不展示结果）。仅支持官方 Codex JSON Images API；不支持 multipart/流式/异步/`n>1`/自动重试/换号；不使用远程 Web UI 账号或第三方/通用 Images 上游。**与既有网页聊天/原始 `/v1/responses` 的图片生成是两条路径**：旧路径继续按既有方式保存/展示/计费，v75 只新增官方客户端的 Images API 路径。

**官方客户端配置（必要）**：官方客户端需指向本部署 `base_url`、使用**用户 API Key**，并在 provider 配置 actor 授权请求头，否则官方客户端不会启用本地 `image_gen` 工具（属于客户端侧条件，不是本应用接口问题）。示例（`~/.codex/config.toml` 或官方客户端等价配置）：

```toml
model_provider = "codex-web"
model = "gpt-6.3-astra"

[model_providers.codex-web]
name = "codex-web"
base_url = "https://codex-web.example.com/v1"   # 也可用站点根 https://codex-web.example.com（应用同时提供根别名）
wire_api = "responses"
env_key = "CODEX_WEB_API_KEY"                    # 该环境变量填你的用户 API Key（/admin/api-keys 或 /api-keys）
requires_openai_auth = false
supports_websockets = false
http_headers = { "x-openai-actor-authorization" = "local-image-extension" }

[features]
image_generation = true
```

- `base_url` 指向本部署（建议带 `/v1`；不带 `/v1` 时 `/responses`、`/models`、`/files`、`/images/...` 根别名同样可用）；API Key 使用**用户 API Key**（需管理员开启 API Key 功能，用户/钱包/套餐/额度有效）或用户登录会话；管理员无特殊图片权限。
- `x-openai-actor-authorization` 是官方客户端静态标记（示例值 `local-image-extension`），**不是鉴权凭据、不写日志、不参与认证**；认证仍由用户 API Key/会话完成。
- 若客户端没有该标记、或账号/套餐/provider/model 不满足官方条件（如 Free 套餐限制），官方客户端不会发送 `image_gen` 工具。诊断：确认 `/v1/responses` 请求的 `tools` 含 `namespace image_gen`，并确认客户端随后调用 `/v1/images/generations`（或 `/images/...`）。
- **图片上游选择（v75）**：每次请求按当前远程账号标记判定。① 若存在任一未删除的远程 Codex Web UI 上游账号已开启 **「支持 Images API（/v1/images）」**：图片**只**从这些已标记远程账号调度（需已验证/可调度；沿用远程账号优先级/链/粘性；不受聊天模型范围限制），**不再使用本地 Codex**；这些已标记账号当前都不可用时返回 **503** 安全错误，**不回退本地**；② 没有任何远程账号标记该开关：图片走**本地 Codex 账号 + `/admin/gateway` 的 CHATPROXY**；无本地账号或 CHATPROXY 未配置时返回 **503** 安全错误（如 `当前没有可用的本地 Codex 图片上游`）；③ 取消全部远程图片标记即恢复本地路径；未标记的远程账号不参与图片调度；文本聊天与远程 Responses 链不受影响。**无新增环境变量、无新增管理配置页**。

#### 远程账号图片开关（v75）

- **开关位置/默认**：`/admin/accounts` → 添加/编辑**远程 Codex Web UI 上游账号**时的 **「支持 Images API（/v1/images）」** 开关（新建默认关闭；编辑可切换；本地 Codex 账号无此开关/传该字段会报 `该账号不是远程 Codex Web UI 账号`；严格布尔校验，非法值报 `图片接口开关不合法`）。开启后账号列表显示 **「支持图片接口」** 徽标（悬停说明：该账号承接图片请求，需通过应用的远程上游信任校验；未标记远程账号不参与图片调度）。
- **启用条件（重要）**：仅对**已实现 Images API 且通过应用的远程上游信任校验**的受支持的远程上游对端开启；标识由管理员声明，**「验证接入点」仍只测试 Responses，不验证 Images API 或图片可用性**；修改该开关**不重置**接入点验证（修改地址/API Key 仍会重置验证）；账号必须已验证且可调度（`已验证`/未暂停/允许调度），否则不参与图片调度。
- **远程上游信任校验与兼容性**：图片请求由本应用发往已标记远程账号的 `/v1/images/generations|edits`；远程上游对端 2xx 响应必须通过本应用的远程上游信任校验；**缺失/无效校验会被拒绝（502 `图片上游响应校验失败`、预占释放、安全错误）**。**不提供直连第三方图片服务的配置；未实现 Images API 或未通过远程上游信任校验的远程上游对端不可用**；请仅使用受支持的远程上游对端。多跳链（A→B→受支持的远程上游对端）时中间远程实例也须为 v75 并支持 Images API 与远程上游信任校验/转发；当前以直接远程账号→受支持的远程上游对端为主，更长图片链作为后续条件。受支持的远程上游对端需**先部署/升级**（实现 Images API 并通过远程上游信任校验），再部署本应用 v75，最后打开远程账号的 Images 开关。
- **验证与回滚顺序**：请用测试账号/小请求分别验证**文本路径**（`/responses`/聊天）与**图片路径**（`/v1/images/*`）；接入点验证成功不代表图片路径可用。回滚远程上游对端前，**先在 `/admin/accounts` 取消全部远程账号的 Images 标记（或回滚本应用）**，否则已标记远程不可用会持续返回 503 且不回退本地；回滚本应用 v74 后 `/v1/images/*` 消失、官方新版客户端图片调用 404，但文本与旧图片生成仍正常；迁移 75 可保持向前（v74 忽略远程图片标记，隐藏 `gpt-image-2` 不出现在 `/v1/models`）；如手工迁移 75 down，会删除远程账号图片标记与隐藏模型/价格种子（管理员若改过其价格/策略需评估），不影响账号/CHATPROXY/文本。
- **远程图片行为**：已标记远程账号沿用远程 Responses 的调度/链/优先级/冷却/账号错误语义，但**不自动重试/不换号/不回退本地**；忽略聊天模型范围；无可用已标记账号 → 503 `当前没有可用的远程图片上游`（不回退本地）；上游 4xx/5xx/429 映射安全错误（不泄露上游响应体/URL/凭据）；策略、预占/结算/并发与本地路径一致；计费/用量归属所选远程账号。
- **本地路径前提**：无任何远程图片标记时，至少一个可调度的**本地 Codex 账号**（`/admin/accounts` 导入/授权）与 `/admin/gateway` 配置的 **CHATPROXY**；无本地账号或 CHATPROXY 未配置时 `/v1/images/*` 返回 503 `当前没有可用的本地 Codex 图片上游`（无预占/无上游调用）；文本聊天与远程 Web UI 上游链不受影响。
- **图片策略（`/admin/images`）**：迁移 75 自动加入隐藏图片模型 **`gpt-image-2`**（仅用于官方 Images API 策略/计费；不出现在 `/v1/models`，聊天不可选）。策略优先级与既有图片生成一致：**用户覆盖 > 模型覆盖 > 全局覆盖 > 系统默认**（`/admin/settings` 图片生成开关）；关闭时 `/v1/images/*` 在并发/预占/上游之前返回 **403**（OpenAI 错误 `image_generation_not_allowed`，与既有原始 `/v1/responses` 图片策略一致）；用户/全局显式覆盖可开启。**聊天模型上的图片开关仍只控制网页聊天/原始 `/v1/responses` 图片生成，不会拦截官方客户端本地 `image_gen`；全局/用户级关闭仍会阻止**。
- **计费**：按张固定价（沿用 `/admin/settings` 现有图片生成单张价格，默认 `$0.05`/张；开启图片生成时价格需 > 0），不按文本/图片 token；复用既有套餐/订阅/钱包/额度/usage/ledger/API Key 规则：预占 1 张价格 → 成功按上游返回图片数结算（0 张结算 0）→ 上游错误/超时/无效 JSON/信任校验未通过释放预占；usage 记图片模型 `gpt-image-2`（`image_count`/`image_cost`），远程路径归属所选远程账号；不重复结算；占用现有用户并发槽（生成期间保持，最长 300 秒），无新增图片并发/每日配额。
- **限制/超时**：仅 JSON；请求/响应上限 **64 MiB**（超限 413 `请求体不能超过 64 MiB`；反代需 ≥64m，见[反向代理与 HTTPS](#反向代理与-https)）；上游超时固定 **300 秒**，超时 504 `图片生成超时，请稍后重试` 并释放预占（上游可能已生成/产生成本）；**不跟随重定向、不自动重试、不换号**（本地与远程路径均如此；避免重复生成/扣费，失败后确认无重复请求再手动重试）；不支持 `n>1`/multipart/流式/异步/图片存储/历史/内容审核。
- **请求校验（OpenAI 错误形状）**：`model` 仅 `gpt-image-2`（否则 400 `当前仅支持 gpt-image-2 图片模型`）；`prompt` 非空（否则 400 `prompt 不能为空`）；`n` 缺省或 1（`n≠1` → 400 `当前仅支持单张图片请求`）；编辑 `images` 必须非空数组（否则 400 `images 不能为空`）；畸形/类型错误 JSON → 400 `请求参数不合法`；非 JSON/multipart → 415 `仅支持 JSON 请求`；其余字段原样透传。**错误区分为安全文案**：匿名/无效 API Key 401（`登录状态已失效，请重新登录` 等）；图片策略关闭 403 `image_generation_not_allowed`；账号被禁用 403 `账号已被禁用`；无可用本地/远程图片上游 503 `当前没有可用的本地 Codex 图片上游` / `当前没有可用的远程图片上游`；用户余额/额度不足 402（`可用额度不足，无法预占本次请求预计费用`、5 小时/7 天套餐额度用尽或当前套餐不可用）；远程上游信任校验未通过 502 `图片上游响应校验失败`；上游 401 `图片上游账号鉴权失败`、402 `图片上游账号额度不足`、403 `图片生成请求被图片上游拒绝`、404 `图片上游接口不可用`、429 `图片生成请求过于频繁，请稍后重试`、503 `图片上游服务暂时不可用`，上游 5xx/异常 502 `图片上游服务暂时不可用`、无效响应 502 `图片上游返回了无效响应`；超时 504 `图片生成超时，请稍后重试`；并发/上游限流 429；上游原始响应/URL/账号凭据不泄露。
- **隐私/日志/边界**：请求日志/审计只记安全元数据（路径、用户/API Key ID、模型、状态、耗时、图片数、账号 ID），**不记录 prompt、图片 base64、`images` 引用正文、Authorization/API Key**；`x-openai-actor-authorization` 不写日志；不保存图片/不写聊天图片库/不展示历史/不做内容审核；官方客户端侧限制（Free 套餐等）以客户端为准；**真实官方客户端/账号的生成/编辑联调、受支持的远程上游对端联调与发布验证以发布记录为准，本文不声称已完成真实官方 smoke**；生产启用前请按上文配置反代 ≥64 MiB/≥300s、部署顺序与回滚顺序，并先用小请求确认。
- **升级/回滚**：v74→v75 迁移 75 新增隐藏图片模型 `gpt-image-2` 的计费/隐藏种子，以及远程账号「支持 Images API」标记（默认关闭；无新表/无新 env/无新页面）；既有文本、远程 Web UI Responses 链、网页聊天/原始 `/v1/responses` 图片生成不变；**回滚 v74 后 `/v1/images/*` 消失（官方新版客户端图片调用 404），但文本与旧图片生成仍工作**；回滚远程上游对端前先取消全部远程图片标记（或回滚本应用）；迁移 75 通常可保持向前（v74 忽略远程图片标记，隐藏 `gpt-image-2` 不出现在 `/v1/models`）；如手工迁移 75 down 会删除远程图片标记与隐藏模型/价格种子（管理员改过其价格/策略需评估），不影响账号/CHATPROXY/文本；详见[升级与回滚](docs/config/upgrade.md)。

### 使用记录（`/admin/usage`，v76）

v76 新增**独立**管理页「使用记录」→ `/admin/usage`（保留 `/admin/request-logs` 请求日志页不变；管理后台 **21 个页面**、14 个邮件模板不变；**只读**，不写请求日志/用量；无新增环境变量、表、字段、权限或管理员分权；管理员会话或 `ADMIN_API_KEY` 均可访问）。**不新增数据采集**：不采集/展示请求正文、提示词、响应内容、Header 或 API Key 明文；提示词审计仍只在既有 `/admin/content-audit` 页查看。

- **与请求日志的区别**：使用记录以**用量/计费记录**为主（长期保留、不自动清理；含聊天、原始 Responses、图片、标题生成、上下文压缩等），有请求日志时按请求 ID 关联最新一条请求元数据；请求日志是**全量 HTTP 请求元数据**（默认开启、保留 30 天，不含标题生成/对话压缩等内部调用及 `/api/admin/*` 等排除项）。因此：用量记录在请求日志过期/关闭采集后仍保留（**无请求日志的用量记录**，如标题生成/对话压缩或日志已过保留期），但请求详情不可用。**本页不替代请求日志**，页面顶部可直接跳到请求日志。
- **三个 Tab**：
  1. **使用记录**：统计卡（使用请求数、总 Token、总费用、总扣费、图片数、平均耗时/请求日志覆盖率）；趋势图（可切换请求数/Token/费用/图片指标）、模型 Top、请求类型分布；明细表（时间、请求类型、用户、API Key、模型、账号、Tokens、费用/扣费、图片数、状态/耗时、请求 ID 复制、详情）；筛选（时间范围 1h/24h/7d/30d/自定义，默认最近 7 天；用户、API Key、模型、账号、请求类型、关键词；关键词可匹配请求 ID/用户邮箱/API Key 名称或前缀/模型/路径/IP/错误信息）；服务端排序（时间、耗时、总 Token、费用、图片数，升/降序；空值置后）与分页（20/50/100）；CSV 导出（当前 Tab/筛选，见下）。
  2. **错误请求**：独立统计（错误请求、4xx、5xx、其他及平均耗时），数据来自请求日志中的错误条件（HTTP 状态 ≥400 或带错误码/错误信息；入口覆盖 API/Web/认证/支付），**与使用记录分开统计、不重复计数**；筛选（时间、用户、模型、状态码分组/状态码、入口（API/Web/认证/支付）、认证方式、流式、关键词）；错误表（时间、类型、方法+路径、用户/凭证、模型、HTTP 状态、错误、耗时、请求 ID、详情）、分页/排序、CSV 导出；受请求日志保留期限制（过期后错误记录不再可查）。
  3. **用户排行**：按用户聚合请求数、总 Token、费用、实际扣费、图片数；可切换指标（请求数/Tokens/费用/图片数）与条数（默认 10、最大 50）；点击用户回填用户筛选并切回「使用记录」Tab；降序、同值按用户 ID 排序。
- **数据口径/字段**：用量字段（输入/缓存/输出/推理/总 Token、图片数及图片 Token、图片费用、联网搜索次数、费用、实际扣费、用量状态、长上下文、模型/服务档位/上游响应 ID/响应状态等）始终为数值（0 保留 0）；请求元数据字段（API Key ID/名称/前缀、认证方式、方法/路径/脱敏查询、入口（API/Web/认证/支付）、HTTP 状态、耗时、流式、客户端 IP/UA、请求/响应 bytes、错误码/错误信息）来自关联的请求日志，**无请求日志时为空/不可用**（不是 0），并提示「请求详情不可用（请求日志已过期或无请求日志）；仍显示用量与计费信息。」；**API Key 仅来自请求日志**（用量记录本身不保存 API Key），因此按 API Key 筛选只匹配有关联日志的用量；已删除的用户/账号/API Key 仍显示历史值；错误请求行不关联用量；金额以字符串保留 8 位小数，Token/图片数为整数；时间筛选基于用量记录时间（错误 Tab 基于请求日志时间），图表桶按 UTC 对齐（≤48h 用小时桶，否则日桶；空桶补零；超过 1000 桶报错），前端按本地时区展示。
- **保留期/限制**：用量记录**不自动清理**（不因请求日志保留期到期而删除；也不提供本页清理/删除）；请求日志保留默认 **30 天**（`/admin/request-logs` 可调 1–365 天或关闭采集；缩短会立即清理旧日志）；关闭采集后新请求仍写入用量但无请求元数据；错误请求受请求日志保留期限制；平均耗时只统计有关联请求日志的记录（并显示覆盖率）；无请求日志的 `chat`/`responses` 等仍按用量类型归类，API Key/IP/HTTP/耗时等为不可用；请求日志覆盖率/平均耗时可能随日志过期变化，**用量/费用/图片数总额不受影响**。
- **提示词审计关联（±120 秒时间窗，非精确请求 ID）**：仅**聊天/Responses** 记录的详情（使用记录或错误请求）在适用且有用户/时间时显示「查看提示词审计」；图片、标题生成、标题建议、对话压缩等不显示。点击后在 `/admin/content-audit` 带入 `user_id`、`model`、`start_at`、`end_at`（请求开始时间 −120 秒 / +120 秒；优先请求开始时间，否则用量记录时间），自动初始化筛选并查询，页面显示「已按使用记录带入用户、模型与时间窗筛选，可继续调整或清除。」与「清除带入筛选」；手动调整/清除后不再重复套用旧参数；无结果为空态；不改变审计数据/权限/采集。**精度限制**：输入提示词审计事件在计费请求 ID 生成之前创建，通常没有可用的计费请求 ID，**无法按请求 ID 精确关联**；此入口按**同用户 + 同模型 + 请求前后 2 分钟**时间窗匹配，可能包含同窗口其他请求，也可能因审计关闭/保留期过期/输入审计延迟而无事件；输出审计如已有计费请求 ID 可在审计页按其筛选（不新增采集）。提示词正文只在既有内容审计页查看，本页不显示。
- **CSV 导出**：使用记录/错误请求各自导出**当前筛选**的全部匹配行（忽略分页），同步下载（非异步任务、不生成后台文件）；最多 **50,000 行**，超出提示缩小时间范围/筛选条件；UTF-8 BOM + CRLF、字段引号转义；文本字段以 `= + - @` 开头时前置单引号防公式注入；文件名 `usage-records-<UTC>.csv` / `usage-errors-<UTC>.csv`；**不包含**请求正文、提示词、响应内容、图片数据、Header、Authorization 或 API Key 明文；不含列显示设置/Excel/异步导出；导出失败按管理员接口安全错误提示。CSV 公式防护只针对电子表格打开场景，请勿把导出的运营数据当可信输入再次执行。
- **权限/安全/边界**：仅管理员（会话或 `ADMIN_API_KEY`）可访问；沿用现有管理员鉴权，**无新增权限/角色/按管理员分权**；页面与接口只读，不写请求日志/用量、不修改保留设置、不产生审计事件、不删除/清理数据；不采集请求/响应正文、提示词、响应内容、图片数据、Header、Authorization/API Key 明文；关键词查询按转义 LIKE/参数化，导出上限 50,000 行；无列表列设置、无实时轮询、无异步导出/Excel、无清理/删除、无新增第三方图表依赖；错误请求仅表示请求日志错误条件，不等于所有失败都产生用量/请求日志；`/admin/usage` 不替代 `/admin/request-logs`，不改其现有行为/页面。
- **升级/回滚（迁移 76）**：v75→v76 迁移 76 **仅新增查询索引**（无新表/字段/数据/回填、无新 env/权限）；现有用量/请求日志/计费数据立即可查；升级后按需检查 `/admin/usage` 与请求日志设置。**回滚 v75**：`/admin/usage` 页面与新接口消失、导航恢复 20 页，但请求日志/用量/计费数据不变；迁移 76 索引可保留（仅性能优化，v75 忽略）或手工 Down 删除索引（不丢数据）；通常无需回滚数据库/恢复备份；再升级 v76 会自动重建索引；**预览截图已加入（5 张，测试环境 E2E 数据）；E2E spec 38（使用记录）5/5（legacy + strict）**；完整 legacy/strict 回归、最终发布计数与真实生产 smoke 以 lead 发布记录为准，本文档不声称已完成真实生产 smoke。

### Responses Lite 与网页聊天本地工具（v77）

v77 无数据库迁移（schema 保持 76）、无新增环境变量或管理页面配置项。官方新版 Codex 客户端与网页聊天改用 **Responses Lite** 请求形态（工具在请求内声明、会话/线程身份保持一致）；**要求 `/admin/gateway` 的接入点/CHATPROXY 为支持 Lite 与相关端点的新版本**。接入点不支持时，聊天/图片/搜索会返回安全的上游错误或 502/503，**不会静默降级**（文本聊天在接入点正常时不受图片/搜索端点影响）。自建接入点时升级顺序：**先升级接入点，再升级本应用**。

- **网页聊天图片生成**：改用本地 `image_gen.imagegen` 工具，经应用的 `/v1/images/generations|edits` 执行（沿用 v75 的图片策略、按张计费与本地/远程图片上游选择）；生成图片立即保存到聊天图片历史并通过 `image_status`/`image` 事件显示，模型可编辑最近对话图片；不再向模型声明 hosted `image_generation`。原始 `/v1/responses` 的旧 hosted 图片路径保留兼容。GIF 与本地图片路径不支持（返回安全错误）。
- **网页聊天联网搜索**：改用本地 `web.run` 工具，经接入点调用 Codex 搜索端点；搜索结果回传模型，来源写入消息的 `web_search` 展示；成功搜索次数计入下一轮 Responses usage 的 `web_search_requests`，**不按次收费**。官方 Lite 客户端可直接调用 `POST /v1/alpha/search`（根别名 `/alpha/search`）：会话/API Key 鉴权、模型与联网开关、用户并发；成功原样返回，只写请求日志、不写 usage/不扣费。**v77 时远程账号不参与独立搜索；v78 起已开启 `remote_search_enabled` 的远程账号也可参与（见上）**；文献检索 `literature_search_query` 当前不被上游预留的工具声明接受，因此不在工具声明或 `/v1/models` 能力中暴露。
- **升级/回滚**：升级前按常规备份（`./deploy.sh --backup`）；升级后确认 `/admin/about` 版本/schema、官方 Lite 客户端与网页聊天可正常文本对话、生成/编辑图片、联网搜索，核对图片保存到聊天历史、按张计费、搜索来源与 `web_search_requests`。**回滚 v76**：v76 无 `/v1/alpha/search`、`use_responses_lite=false`；网页聊天恢复 hosted 工具、独立搜索不可用；图片/搜索历史与用量数据不变；无数据库结构变化，无需还原数据库（按常规保留升级前备份）；回滚应用不要求回滚已升级的接入点（新接入点向前兼容旧应用）。


### 远程账号联网搜索（v78）

v78 起，远程 Codex Web UI 上游账号可以声明**是否支持联网搜索**（`/v1/alpha/search` 与网页聊天 `web.run` 的搜索调度）；迁移 77 **仅新增每远程账号一个开关（默认关闭）**，无新表/环境变量/管理页面。

- **开关位置/默认**：`/admin/accounts` → 添加/编辑远程账号弹窗新增 **「支持联网搜索（/v1/alpha/search）」** 开关（新建/既有账号默认关闭；编辑回填）；列表显示 **「支持搜索」** 徽标。本机 Codex 账号无该开关且始终支持搜索；开启/关闭不重置接入点验证（修改地址或 API Key 仍会重置）。
- **选择方式**：**本地 Codex 账号 + 已开启搜索的远程账号共同参与**正常调度（优先级/会话粘性/健康；远程账号需已验证/可调度，且 `remote_models` 包含搜索模型）；未开启搜索的远程账号不参与；本地始终可承接。主回复账号支持搜索时，网页聊天 `web.run` 优先固定该账号，否则回落到搜索候选账号。远程失败后本地仍可作为候选；remote-only 且全部失败时安全失败（不静默退回 hosted 搜索）。
- **远程信任与错误**：远程搜索要求远程对端支持搜索并返回可通过应用**远程上游信任校验**的响应（不提供直连第三方搜索服务配置；直连不兼容的第三方会被拒绝）。远程校验失败或对端未实现搜索只轮换候选、不修改账号健康；401/402/429/5xx/网络等按远程上游策略处理；请求错误直接返回、不自动重试。搜索响应只在本应用校验通过后使用；普通客户端不会收到内部信任头。
- **计费**：本应用不写 usage、不按次收费，只记请求日志；**远程对端可能按其自身规则对搜索计费/扣额度**，本应用不显示、不代扣；网页聊天搜索成功次数仍计入下一轮 Responses usage 的 `web_search_requests`（审计/展示），文本 token 照常计费。开启前请确认对端成本与额度。
- **升级/回滚**：**先升级远程上游对端到支持搜索的版本，再部署本应用 v78，最后在 `/admin/accounts` 开启开关**；确认远程账号已验证/可调度。回滚应用 v77 时迁移 77 可保持向前（v77 忽略该列）；关闭远程账号「支持联网搜索」即可立即恢复本地搜索路径，账号/历史/usage 不受影响；如手工执行迁移 77 down 会丢失开关值（不影响账号数据）。
- **验证**：用临时用户/API Key 调 `POST /v1/alpha/search`（根别名 `/alpha/search`），确认返回搜索响应、只写请求日志、不写 usage/不扣费，且远程搜索账号被选中（日志/对端计费可核对）；再在网页聊天触发联网搜索，确认来源写入消息、`web_search_requests` 计数正常。远程对端不可用/未开启搜索时应回到本地 Codex（如可用）或安全失败。

## 服务与端口

| 服务 | 位置 | 说明 |
| --- | --- | --- |
| `app`（Codex Web UI） | 宿主机 `${APP_BIND_IP:-127.0.0.1}:${APP_PORT:-8002}` → 容器 `8002` | 唯一对外入口：前端、API/SSE、`/healthz`、可选 `/metrics` |
| `postgres` | 仅容器网络 `postgres:5432`，不映射宿主机 | 默认数据库；数据在 `./data/postgres/`（绑定挂载到容器 `/var/lib/postgresql/data`） |
| 本地对象存储 | 绑定挂载到容器 `/app/data/objects` | 附件/生成图片；数据在 `./data/objects/`；改用 S3/R2 后可另行备份 |
| `watchtower`（可选） | 不对外 | 默认不启动；`.env` 设 `COMPOSE_PROFILES=watchtower` 才启用自动更新 |

- **不使用 Docker 命名卷**：数据全部保存在部署目录内的相对路径 `./data/`。Compose 项目名固定为 `codex-web-ui`（容器/网络名）；同一台主机运行多套部署时，请分别使用不同目录、不同 `APP_PORT`，并设置不同的 `COMPOSE_PROJECT_NAME`（`docker compose` 会读取环境变量或 `.env`）。
- `data/postgres` 由 Postgres 官方 entrypoint 在启动时修正属主；`data/objects` 由 `./deploy.sh` 创建并设为容器用户 `10001:101`（直接 `docker compose up` 不会设置权限，可能导致附件/图片写入失败）。
- 不包含 Redis；当前为**单实例**架构（进程内并发/限流/SSE 缓冲/审批等待/邮件队列），不要水平扩展多个 app 实例连接同一数据库。
- 日志输出到 stdout，由 Docker `json-file` 保存（单文件 10MB × 3）；`docker compose logs -f app` 查看。
- 健康检查：`GET /healthz` 会 ping 数据库并返回可用账号计数；数据库不可用返回 503，**零可用账号仍返回 200**（仅 liveness）。详见[故障排查](docs/config/troubleshooting.md)。

## 数据目录与整目录迁移

数据（数据库、附件/生成图片）、配置（`.env`）与备份（`backups/`）都在部署目录内，停止服务后可直接把整个目录打包搬到新主机：

```bash
# 旧主机（部署目录 /opt/codex-web-ui）：停止服务（data/ 保留在目录中）
cd /opt/codex-web-ui
docker compose down

# 打包整个部署目录（root 执行可保留 data/postgres 与 data/objects 的属主；包含 .env 密钥）
tar -czpf /root/codex-web-ui-$(date -u +%Y%m%d-%H%M%S).tgz -C /opt codex-web-ui

# 新主机：解包到同一路径（或任意目录）
tar -xzpf codex-web-ui-*.tgz -C /opt
cd /opt/codex-web-ui
./deploy.sh        # 使用原 .env 与 ./data，无需初始化/迁移数据；如需改端口/域名按需编辑 .env
```

注意事项：

- **先停服务再打包**：`docker compose down` 只移除容器/网络，`./data` 会保留；不要在运行中打包数据库目录，否则可能不一致。
- **权限**：`data/postgres` 属主为 Postgres 用户（如 `70:0`）、`data/objects` 为 `10001:101`。请用 root 执行 `tar -czpf` / `tar -xzpf`（或打包后用 `chown -R 10001:101 data/objects` 修正）；`./deploy.sh` 也会修正 `data/objects` 属主。
- **安全**：归档包含 `.env`（数据库密码、管理员密钥、`CREDENTIALS_ENCRYPTION_KEY`）与完整业务数据；请限制权限、加密保管，不要放到公开位置或提交 Git。
- **新环境**：目标主机需安装 Docker/Compose v2；`./deploy.sh` 会按 `.env` 的端口/镜像 tag 启动并做健康检查；反向代理/域名按新环境调整。同机迁移请先停止旧目录的容器（或使用新的 `COMPOSE_PROJECT_NAME` + `APP_PORT`）再启动新目录，避免容器/端口冲突。
- **旧命名卷部署**（私有 `docker-compose.prod.yml` 或本仓库早期使用 `codex-web-ui_postgres_data`/`codex-web-ui_object_data` 的版本）不能直接随目录打包，需先导出到 `./data/` 或 `pg_dump`/`pg_restore`，步骤见[升级与回滚](docs/config/upgrade.md#从自建部署迁移)。
- 仅备份数据（不搬目录）仍可用 `scripts/backup.sh` / `scripts/restore.sh`，见[备份与恢复](#备份与恢复)。

## 配置

- `.env` 仅保留启动引导/基础设施/安全项：数据库（`POSTGRES_*` / 可选 `PROD_DATABASE_URL`）、管理员密钥（`ADMIN_API_KEY` / `ADMIN_API_KEY_ENABLED`）、加密根密钥（`CREDENTIALS_ENCRYPTION_KEY`）、入口（`APP_BIND_IP` / `APP_PORT`）、镜像 tag（`CODEX_WEB_UI_TAG`）、会话/迁移/HSTS（`SESSION_TTL` / `AUTO_MIGRATE` / `HSTS_MAX_AGE`）、可选 `METRICS_TOKEN`、`OBJECT_STORAGE_DIR`、`TZ`、`COMPOSE_PROFILES`；可选 bootstrap `UPDATE_CHECK_SOURCE`（版本与更新检查的公开镜像源，默认官方 GHCR，仅测试/自建公开镜像源时设置；非法值启动失败）；可选 bootstrap `CLOUDFLARE_EMAIL_API_BASE`（Cloudflare Email Service API 基础地址，默认官方 `https://api.cloudflare.com/client/v4`，**通常无需设置**，仅 E2E/自建或私有 API 网关；须为绝对 http(s)、无凭据/查询/片段、非 loopback 必须 HTTPS，非法启动失败；后台不可修改）。逐项说明与约束见 [部署配置](docs/config/README.md) 与 [.env.example](.env.example)。
- 外部 PostgreSQL：在 `.env` 填 `PROD_DATABASE_URL`，`./deploy.sh` 会自动跳过内置 `postgres` 并只启动 `app`（`--no-deps`）；备份/恢复脚本支持外部库，详见 [部署配置](docs/config/README.md) 与 [备份与恢复](docs/config/backup.md)。
- 镜像版本：`CODEX_WEB_UI_TAG` 默认 `latest`，可固定为 GHCR 版本 tag（如 `v20261226-c93880a`）。可用 tag 见 GHCR 包页面或 `docker pull` 日志。更新检查提示不会修改 tag；受控升级/离线与 `UPDATE_CHECK_SOURCE` 详见[版本与更新](#版本与更新v71)与[升级与回滚](docs/config/upgrade.md)。
- 所有产品/业务设置都在 `/admin/*`，升级后旧产品环境变量被忽略；不要通过修改 compose 来开启功能，详见 [管理后台配置指南](docs/config/admin.md)。

## 反向代理与 HTTPS

应用只监听 HTTP，TLS 在反向代理/Ingress 终止。**SSE 路径（`/api/chat/stream`、`/v1/responses`）必须关闭代理缓冲并设置较长读超时**；上传/听写需要足够大的请求体限制；**官方新版 Codex 图片生成（v75，`/v1/images/generations|edits` 与根别名 `/images/...`）请求/响应上限 64 MiB、上游超时 300 秒，反代需允许 ≥64 MiB 请求体并保证读/写超时 ≥300 秒**；前端与 API 必须同源（应用不发送 CORS 头）。

Caddy 示例（自动 HTTPS）：

```caddy
app.example.com {
    encode zstd gzip
    reverse_proxy 127.0.0.1:8002 {
        flush_interval -1
        transport http {
            read_timeout 300s
            write_timeout 300s
        }
    }
}
```

Nginx 示例：

```nginx
server {
    listen 443 ssl http2;
    server_name app.example.com;
    ssl_certificate     /etc/ssl/app/fullchain.pem;
    ssl_certificate_key /etc/ssl/app/privkey.pem;

    client_max_body_size 64m;  # 附件/官方 Images API（上限 64 MiB；图片编辑建议 ≥64m）

    location / {
        proxy_pass http://127.0.0.1:8002;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;

        # SSE / 流式响应；官方 Images API 最长 300 秒
        proxy_buffering off;
        proxy_cache off;
        proxy_read_timeout 300s;
        proxy_send_timeout 300s;
    }
}
```

- **v75 官方 Images API 反代要点**：`POST /v1/images/generations`、`/v1/images/edits`（及根别名 `/images/...`）为 JSON，请求/响应上限 **64 MiB**、应用上游超时 **300 秒**。若沿用 `client_max_body_size 40m`，较大的图片编辑请求可能被反代先拒绝（413）；请将图片相关/全局请求体上限设为 **≥64m**，并把读/写超时设为 **≥300s**（Caddy `read_timeout`/`write_timeout 300s`；Nginx `proxy_read_timeout`/`proxy_send_timeout 300s`）；否则会出现反代 413/504。根路径 `/images/...` 也需转发到应用（不要只转发 `/v1/` 或交给静态站点）。
- 确认 HTTPS 正常后，在 `.env` 设 `HSTS_MAX_AGE=31536000` 并执行 `./deploy.sh`，应用会返回 HSTS（CSP 同时启用 `upgrade-insecure-requests`）；不要在对 HTTPS 没把握前启用。
- 防火墙只放行 `22`、`80`、`443`；`8002` 仅本机监听。不要在没有 TLS 的情况下把 `8002` 直接暴露到公网。
- 上游接入点请直接使用 xyhelper 官方提供的 **XYHELPER 接入点**地址；本机 Codex 账号不支持把其他代理、自建反代或第三方中转作为接入点。远程 Codex Web UI 上游账号链的实例之间可经多级透明反代，但须原样透传鉴权与流式响应；透明反代不计入 8 跳；未接入 XYHELPER 接入点的兼容网关/其他代理不受支持。详见 [上游接入点指南](docs/config/upstream.md)。
- 更多系统优化、防火墙、Caddy 安装与完整步骤见 [安装指南](docs/install/README.md)。

## 升级

升级只拉取新镜像并重建容器，**不会覆盖 `.env`、compose 文件或 `./data` 数据目录**；数据库迁移由应用启动时自动执行。

```bash
cd codex-web-ui
# 推荐：升级前自动备份（数据库 + ./data/objects），随后拉取镜像、等待进行中的生成结束、重建并做健康检查
./deploy.sh --backup
```

- 默认会等待进行中的生成结束（`messages.status='streaming'` 为 0，最长 180 秒；`--wait-seconds` 可调），避免硬中断用户对话；超时会中止并提示，确认可中断后再用 `--force`。
- `./deploy.sh` 会保留 `.env` 中所有真实密钥/配置，仅补全空/占位项；检测到已有 `data/` 数据目录但 `.env` 缺失或密钥为空/占位时会**拒绝启动**并提示恢复原 `.env`，不会覆盖已有数据。
- 受控升级：在 `.env` 将 `CODEX_WEB_UI_TAG` 固定为具体版本 tag，确认无误后再升级；`./deploy.sh` 成功后会清理悬空镜像，但带 tag 的版本仍可从 GHCR 拉取。更新提示始终指向 `latest` 通道，不会自动改 tag；使用固定 tag 时请以实际镜像版本为准，勿把「可更新」当作已升级。
- **版本与更新提示（v71）**：`/admin/about`「版本与更新」只提供版本查看/新版本提示，**不会自动升级**；看到「发现新版本」后按本流程 `./deploy.sh --backup` 升级。可先点「立即检查」确认，升级后打开 `/admin/about` 核对当前版本/提交/构建时间、迁移版本（71）、检查状态与最新版本；若自动检查关闭，可手动检查。离线/内网可关闭自动检查或设置 `UPDATE_CHECK_SOURCE`（见[配置](#配置)）。旧版本镜像（< v71）没有 `/admin/about`，升级前无需配置；迁移 71 只新增更新检查设置，默认开启自动检查。
- **v77 Responses Lite 与网页聊天本地工具（无迁移）**：升级前备份；无新 env/表/管理页面；确认接入点/CHATPROXY 已升级到支持 Responses Lite 与 Codex 搜索/Images 端点（自建接入点时先升级接入点）；升级后检查 `/admin/about` 版本与 schema 76、官方 Lite 客户端与网页聊天的文本/图片/搜索，确认图片保存/计费、搜索来源与 `web_search_requests` 正常。
- **v78 远程账号联网搜索（迁移 77）**：升级前备份；先升级远程上游对端到支持搜索的版本，再升级本应用 v78；迁移 77 仅新增远程账号「支持联网搜索」开关（默认关闭）；升级后检查 `/admin/about` 版本与 schema 77、远程账号弹窗/列表开关与徽标；按需开启搜索开关后验证 `/v1/alpha/search` 与网页聊天 `web.run`；确认本应用只写请求日志、不写 usage，远程对端费用按对端规则。回滚 v77（迁移可向前）或关闭开关即可恢复本地搜索路径。
- **回滚**：数据库迁移只向前执行，没有自动降级。回滚镜像前请确认兼容性或使用升级前备份恢复（`scripts/restore.sh`）；不要只回滚镜像而不评估数据库结构变化。**v78→v77 回滚**：v78 仅新增迁移 77（远程账号「支持联网搜索」开关，默认关闭）；v77 镜像可忽略该列；关闭远程账号搜索开关即可恢复本地搜索路径（或回滚应用），账号/历史/usage 不变；无需回滚数据库（按常规保留升级前备份）。**v77→v76 回滚**：v77 无迁移（schema 76）；v76 无 `/v1/alpha/search`、`use_responses_lite=false`，网页聊天恢复 hosted 工具、独立搜索不可用；图片/搜索历史、usage 与请求日志数据不变；无需回滚数据库（按常规保留升级前备份）；回滚应用无需回滚已升级的接入点（新接入点向前兼容旧应用）；**v76→v75 回滚**：v75 无 `/admin/usage` 页面/新接口——导航恢复 20 页，使用记录/错误请求/排行/CSV 导出不可用；请求日志/用量/计费数据不变；迁移 76 **仅新增查询索引**，通常可保持向前（v75 忽略，仅性能优化）或手工 Down 删除索引（不丢数据）；通常无需回滚数据库/恢复备份；再升级 v76 会自动重建索引；**v75→v74 回滚**：v74 无 `/v1/images/*` 接口——官方新版 Codex 客户端的图片调用会 404，但文本聊天与既有网页聊天/原始 `/v1/responses` 图片生成仍正常；迁移 75 仅新增隐藏图片模型/计费种子，通常可保持向前（v74 不提供 Images API，隐藏 `gpt-image-2` 不出现在 `/v1/models`）；如手工迁移 75 down 会删除隐藏模型/价格种子（管理员若改过其价格/策略需评估），不影响账号/CHATPROXY；官方客户端恢复图片需升级回 v75。远程上游账号为 v67 新增能力，旧镜像（< v67）不支持；v69→v68 回滚会移除用户级「远程上游不使用套餐/订阅」设置（该设置丢失；远程账号与用户级权限保留，peer 请求恢复套餐/钱包）；v68→v67 回滚会把用户级远程上游权限写回该用户现有各 Key（远程账号保留；无 Key 的用户标记不保留，v67 新建 Key 默认无权限）；回滚到 < v67 仍会删除远程账号。**v74→v73 回滚**：迁移 74 仅新增站点信息设置（站点名称/短名称/描述/页脚/LOGO/Favicon 等，品牌资产存数据库）；v73 忽略这些设置，回滚后页面回退内置 `Codex Web UI`/`Codex`/内置图标/默认 favicon、无自定义页脚，**邮件 `{{site_name}}` 回退发件人名称（或 `Codex Web UI`）**，属预期；迁移保持向前即可、通常无需回滚数据库（可选手工迁移 74 down，会删除品牌文本与图片；SMTP/Cloudflare 等配置保留）；回滚前备份数据库（品牌资产随 DB，备份/恢复需成对）；v73 与 v74 均含更新检查启动刷新修复。**v73→v72 回滚**：迁移 73 仅新增发信服务设置（服务提供商/Cloudflare Account ID/Token 密文；既有 SMTP 配置与默认 SMTP 不变），v72 忽略新列、按 SMTP 字段发送。**回滚前务必先在 `/admin/email` 切回 SMTP 并配置/验证 SMTP**（否则 v72 会忽略 Cloudflare 提供商，按可能未配置的 SMTP 字段发送导致邮件不可用）；迁移保持向前即可、通常无需回滚数据库（可选手工迁移 73 down，会删除 Cloudflare 配置、SMTP 配置保留；如再升级 v73 需重配 Cloudflare）；已入队/重试中的 Outbox 行回滚后按 SMTP 人工重试/处理。v73 含更新检查启动刷新修复；回滚旧 v72 镜像后若版本页仍显示旧 latest，可手动「立即检查」/重启。**v72→v71 回滚**：迁移 72 仅新增远程账号「支持文件接口」开关（默认开启），v71 不读取该设置，回滚 v71 镜像通常**无需回滚数据库**（迁移保持向前；如确需清理由维护者手工执行迁移 72 down，已关闭的开关信息丢失）；回滚后所有远程账号按 v71 行为均参与文件接口、开关/徽标消失，属预期。**v71→v70 回滚**：迁移 71 仅新增更新检查设置；v70 不读取该表，回滚 v70 镜像通常无需回滚数据库（迁移保持向前；如确需清理再由维护者手工执行迁移 71 Down，非必需）。回滚后版本与更新页/横幅消失、更新检查设置被忽略，属预期；如使用升级前备份恢复则同时恢复。**v70→v69 回滚**：Share 迁移 down 会把 Share 同步订阅转为本地管理员订阅（保留到期/套餐/用量）并删除 Share 配置/绑定/票据/来源标记；本地账号/密码/本地套餐保留，但 Share 登录/绑定/配置消失、绑定关系不恢复（优先用「结束 Share 对接」）。回滚前请先备份。
- **不要** `git reset --hard`、`git checkout .` 或删除 `data/` 来升级/排障——会丢失本地改动/数据。升级只需 `./deploy.sh`，无需拉取仓库文件；停止服务后整目录打包迁移见[数据目录与整目录迁移](#数据目录与整目录迁移)。
- 自动更新（watchtower，默认关闭；与 v71「版本与更新检查」不同——后者只提示、不升级）：如确需自动更新，可在 `.env` 设 `COMPOSE_PROFILES=watchtower`（仅更新 app，镜像 scope 限定）；它**不会等待生成结束、不会自动备份**，可能中断生成并触发迁移，生产不推荐。可用宿主机 cron 定时执行 `./deploy.sh --backup` 代替。
- 详细升级/回滚/迁移步骤见 [升级与回滚](docs/config/upgrade.md) 与 [CHANGELOG](CHANGELOG.md)。

## 备份与恢复

```bash
# 备份数据库 + ./data/objects → backups/<UTC 时间>/{db.dump,objects.tgz,manifest.json}
scripts/backup.sh

# 校验备份并查看恢复计划（不改动数据，默认 dry-run）
scripts/restore.sh --backup backups/20261227-031500

# 正式恢复：先自动安全备份，再停 app → 恢复 DB 与 ./data/objects → 启动 app → 健康检查
scripts/restore.sh --backup backups/20261227-031500 --apply --yes

# 仅备份数据库（使用 S3/R2 时；对象桶需另行备份）
scripts/backup.sh --no-objects
```

- 必须同时保存：**数据库**、**`./data/objects`**（或 S3/R2 桶）、**`.env`（尤其 `CREDENTIALS_ENCRYPTION_KEY`）**。数据库在 `./data/postgres` 中，由 `pg_dump` 逻辑备份；`scripts/backup.sh` 不会备份 `.env` 与加密密钥。没有加密密钥，数据库中的账号令牌/集成凭据无法解密。临时备份/演练可用脚本；**整目录迁移**可直接打包部署目录（含 `./data/postgres`、`./data/objects`、`.env`、`backups/`），见[数据目录与整目录迁移](#数据目录与整目录迁移)。
- **站点品牌资产（v74）**：LOGO/深色 LOGO/Favicon 图片与站点名称/短名称/描述/页脚/链接均存于数据库，随数据库备份/恢复（不依赖 `./data/objects` 或 `CREDENTIALS_ENCRYPTION_KEY`）；恢复后公开配置/资源按 revision 生效；如恢复的是旧库，迁移 74 会按当时邮件发件人名称初始化站点名称；无需单独备份图片目录。
- 备份脚本支持内置 PostgreSQL 与外部 `PROD_DATABASE_URL`；默认保留 14 天（`--retention-days N` 可调，0 关闭）；同一时间只能运行一个备份/恢复任务；备份文件权限受限、清单不含任何密钥/连接串。
- 恢复默认 dry-run；`--apply` 需要 `--yes`（或 `RESTORE_CONFIRM=yes`）。恢复前会先备份当前状态（`--no-safety-backup` 可跳过但不推荐），失败时尽量重新启动 app。恢复时 `.env` 的 `CREDENTIALS_ENCRYPTION_KEY` 必须与备份时一致；S3/R2 对象桶需按同一时间点另行恢复。
- 详细格式、手动命令、S3/R2、异地保存、演练与恢复后检查见 [备份与恢复](docs/config/backup.md)。

### 从自建/旧部署迁移

已有自建 Codex Web UI 部署（如私有 `docker-compose.prod.yml`、旧命名卷 `codex-web-ui-prod_*`）迁移到本仓库时：**先备份旧库/旧命名卷/`.env`** → 保留原 `CREDENTIALS_ENCRYPTION_KEY`、`ADMIN_API_KEY`、数据库密码 → 把数据库与对象数据导入新部署的 `./data/postgres`、`./data/objects`（`pg_dump`/`pg_restore`，或停旧栈后导出旧卷到 `data/`；也可用备份恢复）→ 启动自动迁移 → 在 `/admin/gateway` 重新配置 XYHELPER 接入点并发起真实聊天确认可用 → 检查账号/邮件/支付/存储等加密数据可读。旧产品环境变量不会再生效；详细命令与顺序见 [升级与回滚 §从自建部署迁移](docs/config/upgrade.md#从自建部署迁移)。若两套都是本仓库的绑定目录部署，直接停服务后打包整个目录即可（[整目录迁移](#数据目录与整目录迁移)）。

## 安全

- **网络**：默认仅监听 `127.0.0.1:8002`，公网只暴露反代的 `80/443`；不要在无 TLS 时暴露 `8002`。
- **密钥**：`.env` 权限 600、绝不提交；`CREDENTIALS_ENCRYPTION_KEY` 不可更换；`ADMIN_API_KEY` 仅首次建管理员/应急，确认管理员登录后设 `ADMIN_API_KEY_ENABLED=false`。
- **默认关闭**：自助注册、邮箱验证码登录、邮件/发信服务（发信服务默认 **SMTP**、未配置；v73 可选 Cloudflare Email Service）、在线支付渠道、API Key、**Share 对接**、内容审计、MCP（含审批/授权）、告警中心默认关闭，按需开启；**用户级「允许作为远程上游」与「远程上游不使用套餐/订阅」**默认关闭，仅对专用 peer 用户由管理员在 `/admin/users` 开启；开启「不使用套餐」后请确保该用户钱包余额充足；只读分享链接仅在用户主动创建后存在；开启前阅读管理页说明。
- **容器**：非 root 镜像、只读根文件系统、`/tmp` tmpfs、丢弃全部 capabilities、`no-new-privileges`；数据库不映射宿主机端口；日志轮转。
- **应用**：`APP_ENV=production` 关闭错误栈；管理端/用户端登录分离；`/api/admin` 仅管理员会话或机器密钥；CSP、HTML 转义、链接协议限制等内置；不提供内置 TLS/CORS，由反代层负责。
- **邮件/注册（v73）**：启用注册前先配好当前发信服务（默认 SMTP；或 Cloudflare Email Service）并**先测试连接、再发送测试邮件**；`public_base_url` 必须是对外 HTTPS 域名，否则验证/重置链接错误；SMTP 密码、Cloudflare API Token 与邮件正文均加密存储，管理端/API 只显示掩码/是否已配置、不回显 Token/密码/正文；Cloudflare Token 需 `Email Sending: Edit`、只写存储、不写日志/错误/Outbox/接口响应；Cloudflare 模式「测试连接」只校验 Token（不验证发信权限/域名/目标地址），实际发信以「发送测试邮件」与 Outbox/Cloudflare Activity log 为准；`CLOUDFLARE_EMAIL_API_BASE` 仅运维 bootstrap（默认官方、通常不设、后台不可改，非法启动失败）；Cloudflare 失败按可重试/不可重试策略处理（400/401/403/404、永久退信/抑制、配置/Token 不可解密不自动重试，其余可重试；修复后可手动重试）；不自动配置 Cloudflare DNS/DKIM/SPF/DMARC、抑制名单、目标地址、额度；**未用真实 Cloudflare 凭据在 CI/生产验证发信**；详见[故障排查 §3.16](docs/config/troubleshooting.md#316-cloudflare-email-service-发信v73)。
- **远程 Codex Web UI 上游链（v67 起；v68 用户级权限；v69 套餐计费选项）**：只接入你确认安全的 Codex Web UI 实例（推荐 v69+）；每跳使用专用 peer 用户的 API Key，并在对端 `/admin/users` 为**该用户**开启「允许作为远程上游」（该用户全部 Key 继承；不要与管理员/普通用户共用）；按最小权限设置额度/套餐/钱包/模型/限流；如需 peer 请求只扣余额、不消耗套餐/订阅，同时开启「远程上游不使用套餐/订阅」（仅 peer 请求生效；钱包不足会 402 并使链失败；套餐限额不再限制 peer 流量，请以有限钱包余额/充值控制）；远程账号验证通过后才调度；链最多 8 跳且不要配置循环（超限/成环会在 8 跳内被拒绝或在末端终止；末端有可用 Codex 时可能有限成功，不要依赖）；每跳各自计费，跨跳不自动退款；对端关闭用户权限、禁用用户或撤销 Key 会使远程账号不可用；v69→v68 回滚丢失 「不使用套餐」设置，v68/v67 对端无该设置。
- **远程上游文件接口开关（v72）**：仅控制远程账号是否参与 `/v1/files*`、`/api/attachments`、聊天附件上传/重传与 pinned 文件请求；关闭后该账号仍服务普通聊天（含图片/联网/工具/MCP 等既有内容），不做工具剥离/请求重建；v75 起该账号若另开启「支持 Images API（/v1/images）」仍可承接官方新版 Images API 图片请求（两开关独立）；本机 Codex 始终支持；文件能力错误不调用上游、不写用量、不改账号状态/健康/文件映射；链式每跳独立，A 的开关只控制 A 是否向 B 发文件请求，B 是否真正支持文件由 B 自身决定（按端到端支持情况配置 A 侧开关）；开关 PATCH 不重置验证（改地址/Key 仍重置）；详见 [上游接入点指南 §4.5](./docs/config/upstream.md#45-文件接口开关v72)。
- **Share 对接（v70）**：`/admin/share` 仅管理员；Share 地址与 APIAUTH 在后台配置（无环境变量）；APIAUTH 加密保存、只写不回显、不写日志；Share 使用码不保存、不写日志/审计、不回显（列表仅掩码；导出 CSV 不含使用码/APIAUTH）；首次绑定前不创建本地账号/会话；绑定票据/验证码仅存哈希（票据 10 分钟一次性；验证码 6 位/10 分钟/5 次/60 秒）；登录/发码/绑定限流（单实例进程内）；结束对接清空 APIAUTH/地址/映射并作废票据/验证码，不撤销本地会话/API Key；请通过 HTTPS 访问、限制 Share 管理端权限并轮换 APIAUTH；计划内退出用「结束 Share 对接」而非回滚 v69（详见 [Share 对接指南](docs/config/share.md)）。
- **版本与更新（v71）**：更新检查仅访问公开 GHCR（默认 `ghcr.io`，可由运维用 bootstrap `UPDATE_CHECK_SOURCE` 覆盖）的 tag/manifest/config 元数据，不拉取镜像、不自动升级/重启、无遥测、不发送站点/用户/会话数据；仅管理员可见；只记录安全错误摘要，不记录令牌/请求头/响应体；默认自动检查每 6 小时、可在 `/admin/about` 关闭（手动检查仍可用）；`UPDATE_CHECK_SOURCE` 由运维在 `.env` 配置、后台不可编辑，禁止填凭据，非 loopback 必须 HTTPS，非法值启动失败；不支持需认证的私有 registry。
- **站点信息与品牌（v74）**：`/admin/site` 仅管理员可改；LOGO/深色 LOGO 为 PNG/JPEG/WebP ≤1 MiB、Favicon 为 PNG/ICO ≤256 KiB（服务端按魔数识别，拒绝 SVG/空/错误类型/超限；超限 413）；不做裁剪/压缩/转码；文本纯文本渲染并转义、页脚链接仅允许 `http(s)://`、`mailto:`、`tel:`、站内单 `/`（最多 5 条，外链 `noopener noreferrer`），不支持 HTML/CSS/JS 注入、外部 LOGO URL、按用户/租户主题；品牌文本/图片存数据库并随数据库备份（不依赖对象存储或 `CREDENTIALS_ENCRYPTION_KEY`），公开页面只读品牌配置/图片且不含更新者/路径/密钥；站点名称影响邮件 `{{site_name}}`，发件人显示名仍取邮件发件人名称；回滚 v73 前知悉品牌/页脚不显示、邮件站名回退发件人名称；详见[管理后台配置指南 §站点信息](docs/config/admin.md#站点信息adminsite)与[故障排查 §3.17](docs/config/troubleshooting.md#317-站点信息与品牌v74)。
- **官方新版 Codex 图片生成（v75）**：`/v1/images/generations|edits`（及根别名 `/images/...`）仅限用户会话/用户 API Key（匿名 401；管理员无特殊权限）；图片上游二选一——无远程图片标记时仅用本地 Codex 账号 + `/admin/gateway` 的 CHATPROXY；存在任一远程账号开启「支持 Images API（/v1/images）」时只从已标记远程账号调度（需已验证/可调度、对端实现 Images API 并通过应用的远程上游信任校验；无可用 503、不回退本地；取消全部标记恢复本地）；未标记远程账号/未实现 Images API 或未通过远程上游信任校验的直连第三方 Images 上游不参与/被拒绝；无本地账号/CHATPROXY 未配置 → 503，不预占/不调上游；图片策略先于并发/预占/上游（关闭 403 `image_generation_not_allowed`）；按张固定价预占/结算/释放（0 张结算 0，失败/超时/信任校验未通过释放），不自动重试/不换号/不回退本地；上游 401/402/429/5xx 映射安全错误，不泄露上游响应体/URL/账号凭据；请求日志不记录 prompt、图片 base64、`images` 引用正文、Authorization/API Key（`x-openai-actor-authorization` 不写日志、不是凭据）；不保存图片/不写聊天图片库/不做内容审核；仅 JSON、请求/响应 ≤64 MiB、超时 300 秒；隐藏模型 `gpt-image-2` 不在 `/v1/models`/聊天中可选；远程账号开关/验证/部署与回滚顺序见[远程账号图片开关](#远程账号图片开关v75)；真实官方客户端/账号及受支持的远程上游对端联调以发布记录为准，不声称已完成真实官方 smoke；详见[官方新版 Codex 图片生成](#官方新版-codex-图片生成v75)。
- **使用记录（v76）**：`/admin/usage` 与导出仅管理员（会话或 `ADMIN_API_KEY`）可访问，沿用现有管理员鉴权、无新增权限/角色/按管理员分权；只读（不写请求日志/用量、不改保留设置、不删除/清理数据、不产生审计事件）；不采集/展示请求正文、提示词、响应内容、图片数据、Header、Authorization/API Key 明文；API Key 仅来自请求日志关联（无日志的用量记录 API Key/IP/HTTP/耗时不可用）；关键词 LIKE 转义/参数化；CSV 同步导出当前筛选全部匹配行、上限 50,000 行（超出报错）、UTF-8 BOM+CRLF、公式注入防护、不含正文/Key/Header；提示词审计跳转仅带入同用户/模型 ±120 秒时间窗（不是精确请求 ID，可能包含窗口内其他事件，无事件/审计关闭时为空态）；错误请求来自请求日志错误条件并受请求日志保留期限制；用量记录不自动清理；无异步导出/Excel/列设置/轮询/清理；回滚 v75 后页面/接口消失、数据不变、索引可保留或 down 删除；详见[使用记录](#使用记录adminusagev76)与[故障排查 §3.19](docs/config/troubleshooting.md#319-使用记录adminusagev76)。
- **备份**：备份文件含用户/账单数据（v74 起也含站点品牌文本与 LOGO/Favicon 图片），请存放在受限目录/加密介质并异地保存；不要放进 Web 根目录或提交 Git；**v75 官方 Images API 不保存生成图片，无需额外备份**；既有网页聊天/原始 `/v1/responses` 图片仍按对象存储/备份策略处理；v75 远程账号「支持 Images API」标记与隐藏模型种子在数据库（迁移 75），随数据库备份/恢复；**v76 使用记录无新增采集/表/数据**，新增的用量/请求日志数据本就在数据库，迁移 76 仅索引（随库备份/恢复自动处理）；**v78 远程搜索开关保存在数据库（迁移 77，随库备份/恢复/迁移）**；无需额外备份路径。

## 常见问题

- 后台看不到新版本提示/版本页显示「无法比较」：`dev`/未注入构建元数据的本地或自定义构建、自定义/领先构建、最新镜像缺少标签时会显示「无法比较」，不会误报可更新；使用官方发布镜像（`publish-ghcr.sh` 构建）后可比较。检查失败（超时/网络/限流/响应异常）时保留上次最新信息但暂不弹横幅，手动「立即检查」或看 `/admin/about` 错误码后重试；离线可关闭自动检查。
- 想关闭自动更新检查/使用内网或私有镜像源：`/admin/about` 关闭「自动检查」后仅手动检查会访问 GHCR，不影响核心功能；自建/测试公开镜像源可在 `.env` 设 `UPDATE_CHECK_SOURCE`（格式 `http(s)://host[:port]/<owner>/<repo>`；非 loopback 必须 HTTPS；不含凭据；不支持需认证的私有 registry），保存后 `./deploy.sh` 或 `docker compose up -d app` 生效。
- 版本页提示「迁移版本落后」：二进制预期迁移版本（当前 76）大于数据库已应用版本；检查 `AUTO_MIGRATE=true`、启动日志/迁移失败原因，重启或按升级流程完成迁移；该页面不会自动执行迁移。
- 为什么有更新但不能自动升级/升级后仍显示旧版本：本功能**只提示不升级**；请按 `./deploy.sh --backup` 或固定 tag 升级（升级后浏览器刷新/等最多 5 分钟或点「立即检查」；比较基于当前运行二进制实时计算，重启后自动更新）。
- 聊天失败/提示上游不可用：`/admin/gateway` 未配置、接入点不可达，或填写的不是 XYHELPER 接入点；先看管理端「上游网关」页面提示与 `docker compose logs app`。本机 Codex 账号仅支持 XYHELPER 接入点，详见 [上游接入点指南](docs/config/upstream.md)。
- 添加远程 Codex Web UI 上游账号后不能聊天/显示「待验证」：先确认 B/C 已升级到 **v69+**，B 的 API Key 所属用户在 `/admin/users` 已开启「允许作为远程上游」（该用户全部 Key 继承；如开启「不使用套餐」还需钱包余额充足），末端实例已连接 XYHELPER 接入点且有可用 Codex 账号与额度；在 `/admin/accounts` 先「测试连接」再「验证接入点」，多级链自下而上验证（B 验证 C，A 验证 B）。详见 [上游接入点指南 §4](docs/config/upstream.md#4-远程-codex-web-ui-上游账号链式v67)。
- 远程账号提示「B 的该 API Key 所属用户未开启远程上游权限」或链上无可用账号：到对应下游实例的 `/admin/users` 为所用 Key 的所属用户开启「允许作为远程上游」（关闭后该用户全部 Key 失效，轮换 Key 无需重开）、检查该用户余额/额度/钱包/并发/模型；或改用其他已开启用户的 Key；修复后在 A 侧重新测试/验证或清除错误。「测试连接」与「验证接入点」都会校验该用户权限（未开启时测试连接 `ok=false`/模型为空）；运行中请求会被 B 拒绝（403 `该用户未开启远程上游权限`，透传，不自动换号/标错；旧 v67 B 为 `API Key 未开启远程上游权限`）。
- 远程账号/链上请求反复失败、A 显示账号异常/无可用账号，且 B 有套餐仍报 402：到 B 的 `/admin/users` 检查该用户是否开启「远程上游不使用套餐/订阅」——开启后 peer 请求只按钱包预占，**钱包余额不足会返回 402（即使套餐还有额度）**，A 按远程 402 标异常/切换；验证接入点提示 `B 的账户余额不足或额度已用尽，请检查 B 的余额`。给 B 该用户钱包充值，或关闭「不使用套餐」改用套餐（若套餐有额度），修复后重验/清错。开启「不使用套餐」时套餐限额不再限制 peer 流量，请监控钱包余额并控制充值。
- 提示「远程上游链路过深，请检查是否配置了循环上游」或循环链请求失败/受限：检查各跳远程账号是否成环；最多 8 跳 Codex Web UI 远程转发（透明反代不计）。循环链会在 8 跳内被拒绝或在末端终止（末端有可用 Codex 时可能有限成功，不要依赖）；移除循环后清除可能的错误/冷却并自下而上重新验证。
- 远程链被重复计费/额度消耗：每跳向该跳 API Key 所属用户计费，验证/失败/重试/多级转发均可能消耗额度，跨跳不自动退款；请按 A/B/C 各实例用量与日志分别核对。
- 文件/附件报「当前没有支持文件接口的上游账号」或聊天带附件失败：当前没有可用账号支持文件接口——检查是否把全部远程账号都关闭了「支持文件接口（/v1/files）」、本机 Codex 是否可用（本机 Codex 始终支持）、远程账号是否已验证/可调度/异常/冷却；若存在支持文件接口的账号但暂时不可用（冷却/并发/故障），应显示既有「当前没有可用的上游账号」/上游 502 而非本错误。文件能力错误不会调用上游、不写用量、不会把账号标错；开启至少一个支持文件接口的账号（或本机 Codex/CHATPROXY）后重试。
- 文件/附件报「文件所属的上游账号不支持文件接口，请重新上传或联系管理员」：已上传文件所属的远程账号后来被关闭了文件接口；原生 `/v1/responses` 引用该文件或 `/v1/files/{id}/uploaded` 会直接报此错误（不切账号、不改账号状态/文件映射）；聊天附件会尝试故障切换重传到支持文件接口的账号，无可用支持账号时返回「当前没有支持文件接口的上游账号」。重新开启该账号文件接口（原文件映射可继续用，无需重新验证）或重新上传到支持文件接口的账号/联系管理员。
- 远程账号的「支持文件接口（/v1/files）」/「支持 Images API（/v1/images）」开关改后验证是否重置/其他能力是否也有开关：**都不会重置验证**（仅修改名称/备注/模型范围/文件接口/图片接口/优先级/并发/可调度/启停保留验证；修改地址或 API Key 仍重置）；开关保存后立即对新请求生效，不影响已上传文件映射。v72 增加文件接口开关；**v75 新增远程图片「支持 Images API」开关**（默认关，仅对实现 Images API 且通过应用的远程上游信任校验的远程对端启用；有任一标记时图片只走已标记远程账号、不可用 503 不回退本地；取消全部标记恢复本地；不影响文件接口开关；关闭文件接口的账号如开启 Images 仍可承接图片请求）；v78 新增远程搜索开关（见上，默认关）；工具调用/MCP 等仍无逐项开关，按上游支持处理；关闭文件接口的账号不会被选用于文件/附件/pin，但仍正常服务普通聊天/无文件/无 pin 请求。
- **远程账号联网搜索（v78）**：搜索优先走已开启搜索的远程账号还是本地由优先级/粘性/健康决定，并非“开启后只走远程”；开启后远程对端可能按其规则按次或按 token 计费（本应用不展示、不代扣），开启前确认成本；远程搜索校验失败/未实现搜索会轮换候选、不标账号异常；账号级错误（401/402/429/5xx/网络）按远程上游策略处理；无可用搜索账号时返回安全错误、不静默退回 hosted 搜索；远程账号 `remote_models` 必须包含搜索模型；开关修改不重置验证；关闭开关即可恢复本地搜索。
- 链式部署中 A 侧文件接口开关与 B 的关系：每跳独立；A 的远程 B 账号开关只控制 A 是否向 B 发送 `/v1/files` 请求；B 收到后按 B 自己的账号配置/文件接口开关继续转发 C。若 B 实际无法转发文件（例如 B 的远程账号关闭了文件接口、B 版本/配置不支持），请在 A 侧关闭 B 的「支持文件接口」；否则可能出现 A 允许发文件、但链上 B 侧无支持账号/失败的组合，需要逐跳排查。
- 提示没有可用的上游账号（听写在无本机 Codex 账号时仍提示「当前没有可用的 Codex 账号，请稍后重试」）：`/admin/accounts` 导入账号/重新授权/清除错误；使用远程账号时确认其已验证且下游可用；`/healthz` 中 `usable=0` 仍返回 200。
- 登录页没有「Share 使用码」/Share 登录被拒：确认 `/admin/share` 已启用对接并允许 Share 使用码登录、Share 地址/APIAUTH/默认套餐已配置且未结束（`/api/auth/config.share_login_enabled=true`）；「Share 登录未开启」= 登录开关关闭；「Share 对接已结束，请使用邮箱和密码登录」= 已结束对接，需重新配置并启用；「Share 服务暂不可用」= Share 离线/APIAUTH 错误（已绑定用户可先用邮箱+密码）。
- 首次绑定失败/收不到验证码：绑定有效期 10 分钟（过期重新输入 Share 使用码）；验证码 6 位、10 分钟、最多 5 次、60 秒后可重发；检查 `/admin/email` SMTP 与发送队列；「该邮箱已被使用」= 已有本地账号/绑定，请用该邮箱+密码登录或换邮箱（不自动合并）；「绑定邮箱必须验证时需要先启用邮件发送」= 先启用邮件服务或调整验证码模式。
- 已绑定用户 Share 登录报「Share 使用码已过期，请使用邮箱和密码登录」/「Share 使用码无效或已过期」：Share 使用码到期（记录仍在）→ 在 Share 续费；无效/被删除/撤销 → 用邮箱+密码，后台同步会标记撤销并取消 Share 同步套餐；Share 恢复后同步/登录可按规则恢复；本地套餐/钱包/API Key 不受影响。
- Share 同步套餐不能升级/自动续费/取消，或删除套餐被拒：属设计限制；直接购买本地套餐即转本地管理后可升级/自动续费；管理员取消被拒可停用账号或等 Share 到期；被 Share 引用的套餐先调整映射/覆盖再删除。
- 结束 Share 对接被拒（「仍有 N 个 Share 用户未绑定」）/结束后用户无法登录：先通知未绑定用户绑定或导出未绑定 CSV；勾选确认后重试（或 Share 离线时离线结束）；结束后已绑定用户用邮箱+密码，未绑定用户无本地账号（需重新接入后再绑定）；详见 [Share 对接指南 §8–§9](docs/config/share.md#8-结束-share-对接retire与独立运行-runbook)。
- 修改 Share 地址后旧用户无法用 Share 使用码登录：确认重置会删除旧绑定（剩余 Share 同步套餐本地化保留、本地账号/密码保留）；原用户用邮箱+密码，同邮箱再绑定会冲突；非必要不改地址，计划内关停用结束对接。
- 新版官方 Codex 图片生成返回 404：先确认部署已是 **v75** 且反代把 `/v1/images/generations|edits` 与根别名 `/images/...` 转发到应用（v74 及更早无这些路由）；再确认客户端 `base_url` 指向本部署（建议带 `/v1`）且客户端确实调用 `/v1/images/...` 而非别的地址；若只是网页聊天/旧 `/v1/responses` 图片不受影响。
- 官方 Codex 客户端没有出现 `image_gen` 工具/没有发起图片请求：官方客户端只有在 provider 允许 actor 授权并满足账号/套餐/模型条件时才暴露本地 `image_gen`；请在客户端 provider 配置 `http_headers = { "x-openai-actor-authorization" = "local-image-extension" }`（或官方等价配置）并开启 `[features] image_generation = true`，确认 `/responses` 请求 `tools` 含 `namespace image_gen`；`x-openai-actor-authorization` 不是 API Key，真正认证仍用用户 API Key/会话；Free 套餐等客户端限制以官方客户端为准。
- `/v1/images/*` 返回 403（`image_generation_not_allowed`）：`/admin/images` 中 `gpt-image-2` 或全局/用户图片生成策略被关闭；按「用户 > 模型 > 全局 > 系统默认」在该页开启（用户/全局显式覆盖可开启）；聊天模型上的图片开关只控制网页聊天/原始 `/v1/responses`，不会拦截官方本地 `image_gen`，但全局/用户关闭仍阻止；开启后重试。
- `/v1/images/*` 返回 503：分两种情况——① **有远程账号开启「支持 Images API（/v1/images）」**：图片只走已标记远程账号，当前没有已验证/可调度的已标记远程账号即返回 503 `当前没有可用的远程图片上游`，**不回退本地**；检查已标记远程账号是否已验证/未暂停/允许调度、远程上游对端是否已升级到支持 Images API 与远程上游信任校验的版本；如要恢复本地生图，**取消全部远程账号的 Images 开关**（立即恢复本地路径）；② **没有任何远程图片标记**：部署没有可调度的**本地 Codex 账号**，或 `/admin/gateway` 的 **CHATPROXY** 未配置/不可用（未标记的远程账号不参与），返回 503 `当前没有可用的本地 Codex 图片上游`；导入/恢复本地 Codex 账号并确认账号健康、CHATPROXY 与出站可达后重试。文本聊天/远程 Responses 链不受影响。
- 远程账号已开启「支持 Images API」但图片仍失败/被拒绝：确认该远程账号已验证/可调度且远程上游对端已实现 Images API 并通过应用的远程上游信任校验；本次请求若缺失/无效校验会被应用拒绝（502 `图片上游响应校验失败`、释放预占、安全错误）；**不提供直连第三方图片服务的配置**；直连不兼容的第三方/通用 Images 上游不可用；接入点验证只测 Responses，不代表图片可用；先部署/升级受支持的远程上游对端，再部署本应用 v75，最后标记账号；用测试账号/小请求分别验证文本与图片路径；失败不自动重试/不换号/不回退本地。
- 取消/回滚远程图片标记与远程上游对端：先在 `/admin/accounts` 关闭所有远程账号的「支持 Images API（/v1/images）」（或回滚本应用 v74），再回滚远程上游对端；否则已标记远程不可用时图片请求会持续 503 且不回退本地；回滚 v74 后 `/v1/images/*` 404、官方新版生图不可用，但文本与旧图片生成仍正常；迁移 75 可保持向前（down 会删除远程图片标记与隐藏模型种子，改过价格/策略需评估）。
- 图片生成 402/429/5xx/504：402=用户余额/套餐额度不足或预占失败（充值与额度见 `/admin/users`/`/admin/plans`）；429=上游限流或用户并发槽占满（长耗时生成占用现有用户并发槽，可等待/调整并发）；5xx=上游/本地图片上游异常；504=超过 300 秒超时并已释放预占（上游可能已产生成本）——**不自动重试/不换号**，请确认无重复请求后手动重试；同时检查 `/admin/accounts` 账号健康、CHATPROXY 与反代读超时 ≥300 秒。
- 官方 Images API 报 400/413/415：`400` 检查 `model` 必须 `gpt-image-2`、`prompt` 非空、`n` 只能为 1、编辑 `images` 为非空数组（其余字段原样透传）；`415` 表示非 JSON/multipart（仅支持官方 Codex JSON Images）；`413` 表示请求/响应超过 64 MiB——请减小编辑图片或调整反代 `client_max_body_size`（≥64m）；畸形 JSON 返回 `请求参数不合法`。
- 官方客户端生成成功但应用里看不到图片/历史：预期——v75 Images API 不保存图片、不写聊天图片库、不在应用内展示；图片由官方客户端从 JSON 响应中取用并本地保存；应用只在 `/admin/request-logs` 记录安全元数据（不记录 prompt/base64/`images` 正文/Authorization/API Key），所以日志里也看不到 prompt/图片内容；计费在 `/admin/users`/usage/ledger 可见（模型 `gpt-image-2`、按张计费，0 张结算 0）。
- 官方客户端第一次 `/v1/responses` 是否按图片计费：不会——`image_gen.imagegen` 是客户端本地工具命名空间，不触发既有网页聊天/原始 `/v1/responses` 图片策略/预占/图片计费，该次只按文本 token；图片在随后 `/v1/images/*` 按张计费（用户/模型/全局/系统默认图片策略按 `gpt-image-2` 判定）。
- 回滚 v74 后官方新版生图 404：预期——v74 没有 `/v1/images/*`；迁移 75 可保持向前，文本/旧图片生成/远程链正常；回滚前备份数据库；如再升级 v75 无需重新迁移（未 down 时远程图片标记保留）；如手工迁移 75 down 会删除隐藏模型/价格种子（改过价格/策略需评估）。
- 使用记录页没有数据/统计为空（v76）：先确认时间范围（默认最近 7 天；可切 1h/24h/7d/30d/自定义）与用户/API Key/模型/账号/请求类型/关键词筛选；用量记录在请求产生并结算后才出现，标题生成/对话压缩等内部调用也可能产生无请求日志的用量；检查是否误用「错误请求」Tab（它只显示请求日志中的错误）；刷新/放宽筛选；若数据库已从旧备份恢复或时间范围选在无请求时段，可能确实为空；统计为 0 表示该范围内无用量。
- 使用记录行的「请求详情不可用」/API Key、IP、HTTP 状态、耗时为空（v76）：预期——该行**无关联请求日志**（如标题生成/上下文压缩，或请求日志已过保留期/采集被关闭）；用量/Token/费用/图片数仍保留且准确；API Key 仅来自请求日志关联（用量记录本身不保存 API Key），所以按 API Key 筛选只匹配有日志的行；请求日志默认保留 30 天（`/admin/request-logs` 可调或关闭）；不要为了恢复元数据而删除用量或改库；如需更多请求元数据请调整请求日志保留/采集设置（仅影响新请求）。
- 「错误请求」Tab 为空或与使用记录不一致（v76）：错误请求来自请求日志的错误条件（HTTP 状态 ≥400 或带错误码/错误信息，入口覆盖 API/Web/认证/支付），**与使用记录分开统计、不重复计数**；无错误、请求日志被关闭/已过保留期、筛选过窄（状态分组/状态码/来源/认证/流式/关键词）都会为空；用量记录可以保留而错误记录因日志过期消失，属预期；检查请求日志设置与时间范围。
- 提示词审计链接打开后无事件/出现其他请求（v76）：该入口仅对**聊天/Responses**记录显示，按**同用户 + 同模型 + 请求时间前后 2 分钟（±120 秒）**带入内容审计筛选，**不是精确请求 ID 关联**（输入提示词审计事件在计费请求 ID 生成前创建），可能包含同窗口内其他请求，也可能因审计关闭/保留期过期/输入审计延迟而无事件；内容审计页会显示「已按使用记录带入用户、模型与时间窗筛选，可继续调整或清除。」，可调整或清除筛选；图片/标题生成/标题建议/对话压缩不显示该按钮；输出审计如已有计费请求 ID 可在审计页按其筛选；提示词正文只在内容审计页查看，使用记录不显示。
- 使用记录 CSV 导出失败/过大/公式（v76）：导出为**当前 Tab + 当前筛选**的全部匹配行（忽略分页），同步下载、无后台异步任务；最多 **50,000 行**，超出请缩小时间范围或筛选条件；UTF-8 BOM + CRLF 便于 Excel 打开；以 `= + - @` 开头的文本字段会前置单引号防公式注入；导出不含请求正文/提示词/响应/图片/Header/Authorization/API Key 明文；若浏览器拦截下载/反代超时，检查浏览器下载权限与反代超时；不使用列设置/Excel/异步导出。
- 使用记录/错误请求/导出提示时间或参数错误（v76）：`开始时间和结束时间必须同时提供`（自定义时间需同时给开始与结束）、`开始时间不能晚于结束时间`、时间须为 RFC3339（界面本地时间会自动转换）、`时间范围过大，请缩小时间范围`（趋势分桶超过 1000）、`分桶粒度不合法`、`导出记录过多，请缩小时间范围或筛选条件`、`每页数量必须在 1 到 100 之间`、`排序字段不合法`/`排序方向不合法`/`分页参数不合法`/`排行指标不合法`/`导出类型不合法`/`用户 ID 不合法`/`API Key ID 不合法`/`账号 ID 不合法`/`模型名称不合法`/`请求类型不合法`/`状态码分组不合法`/`状态码不合法`/`入口（surface）参数不合法` 等；按提示调整时间/筛选/分页；图表桶按 UTC 对齐、前端按本地时区展示。
- 使用记录与请求日志有什么区别/会不会删数据（v76）：使用记录以用量/计费数据为主（长期保留、不自动清理），请求日志是 HTTP 请求元数据（默认开启、保留 30 天，可调/关闭）；隐藏/过期请求日志只影响请求元数据与「错误请求」，不影响用量/费用/图片数；`/admin/request-logs` 保留不变、`/admin/usage` 不替代它；不提供清理/删除/异步导出/列设置/轮询/按管理员分权；回滚 v75 后 `/admin/usage` 消失但用量/请求日志/计费数据不变、索引可保留或 down 删除。
- 改了站点名称/LOGO/页脚但部分页面没变：当前管理标签页在保存/上传/删除/重置后立即刷新；**其他已打开页面/标签页需刷新或重新进入**（无实时推送）；浏览器/反代可能缓存旧 favicon/LOGO，强制刷新或清缓存；公开配置按 revision 缓存破坏（`?v=<revision>`），图片/文本保存后 revision 递增；`/admin/site` 保存的是文本/链接，LOGO/Favicon 上传/移除即时生效（未保存文本会保留）；若重启/回滚后仍显示旧品牌，检查是否回滚到 v73（忽略站点设置）或浏览器缓存。
- 站点 LOGO/Favicon 上传失败：仅支持 PNG/JPEG/WebP（LOGO/深色 LOGO，≤1 MiB）与 PNG/ICO（Favicon，≤256 KiB）；**不接受 SVG**、空文件、错误类型/MIME 或超限（超限 413）；服务端按文件魔数识别，不信任扩展名；按提示更换图片后重试；旧资源在成功替换前保持可用，上传失败不会破坏已保存资源。
- 邮件里的站点名称与发件人名称是什么关系（v74）：邮件 `{{site_name}}` 优先取 **`/admin/site` 站点名称**，其次邮件「发件人名称」，再回退 `Codex Web UI`；**发件人显示名仍取邮件「发件人名称」**（改站点名称不会改发件人显示名，反之亦然）；升级 v74 时站点名称自动初始化为现有发件人名称以保持原邮件站名；预览/测试发送/通知/Share 模板统一该优先级；修改站点名称后新渲染/新入队邮件生效，已入队邮件按入队时渲染内容发出。
- 页脚链接为什么保存失败/不显示：页脚文本（≤500 字符，纯文本、可换行）与最多 5 条链接（名称 ≤40 单行、地址 ≤500）；地址仅允许 `http://`/`https://`（需有主机）、`mailto:`、`tel:` 或站内单 `/...`，禁止 `//...`、`javascript:`、`data:`、`file:` 等与空白/控制字符；不支持 HTML/富文本；外链新窗口打开并带 `noopener noreferrer`；聊天侧栏仅在配置了自定义页脚时显示紧凑页脚（收起 rail 不显示），其他已打开页面需刷新生效。
- 回滚 v73 后站点品牌/邮件站名变化：预期——v73 忽略站点信息，页面回退内置 `Codex Web UI`/`Codex`/内置图标/默认 favicon、无自定义页脚；邮件 `{{site_name}}` 回退邮件发件人名称/`Codex Web UI`；品牌文本与图片仍保留在数据库（未执行迁移 74 down 时，再升级 v74 会恢复生效）；迁移 73/74 通常无需回滚（保持向前），如手工 down 74 会删除品牌与图片、SMTP/Cloudflare 等配置保留；恢复备份会连同品牌一起还原。
- 注册入口不显示/无法注册：注册默认关闭；需先在 `/admin/email` 配好当前发信服务（默认 SMTP；或 v73 Cloudflare Email Service）并测试连接/发送测试邮件，再到 `/admin/registration` 开启；检查 `public_base_url` 与服务条款/隐私链接。
- 收不到邮件：看 `/admin/email` 发送队列/失败原因、当前发信服务（SMTP 或 Cloudflare）的测试连接/发送测试邮件、`public_base_url`、发件域 SPF/DKIM/DMARC；Cloudflare 模式检查域名 onboard、Token 权限（`Email Sending: Edit`）、免费套餐目标地址是否已验证、Account ID 是否匹配、是否触发 429/额度；队列可手动重试/取消，完整错误表见 [故障排查 §3.16](docs/config/troubleshooting.md#316-cloudflare-email-service-发信v73)。
- Cloudflare 发信「测试连接通过但发送测试邮件失败」：正常——Cloudflare 模式「测试连接」只校验 Account ID/Token 有效（账户级 Token 校验，401/403 时回退用户级），不验证发信权限、域名 onboard、目标地址或额度；「发送测试邮件」会真实发信并暴露 `403/10102`（缺 `Email Sending: Edit`）、`403/10204`（域名未 onboard）、`403/10208`（免费套餐仅已验证目标地址）、`429/10004`（限流/额度）等。按错误文案处理 Cloudflare 侧配置后重试；仍失败看 Cloudflare Activity log 与 Outbox 安全错误。
- 想用 Cloudflare 发信但不想配置 REST 字段：可继续用 **SMTP 模式**连接 Cloudflare：主机 `smtp.mx.cloudflare.net`、端口 `465`、加密 `tls`、用户名 `api_token`、密码为 Cloudflare API Token；Cloudflare 仅支持 465 隐式 TLS + AUTH PLAIN/LOGIN，不支持 587/STARTTLS；该路径按 SMTP 既有行为重试（错误不套用 Cloudflare REST 错误码），且未用真实 Cloudflare 账户验证。
- 回滚 v72 前邮件要做什么：先把 `/admin/email` 发信服务切回 **SMTP** 并配置/验证 SMTP（v72 不识别 Cloudflare 提供商，会按 SMTP 字段发送）；迁移 73 通常无需回滚（v72 忽略新列）；如执行迁移 73 Down 会删 Cloudflare 配置、保留 SMTP 配置；已入队/失败 Outbox 行按 SMTP 手动重试；详见[升级与回滚](docs/config/upgrade.md)。
- `CLOUDFLARE_EMAIL_API_BASE` 需要设置吗：通常不需要（默认官方 `https://api.cloudflare.com/client/v4`）；仅 E2E/自建/私有 API 网关时由运维在 `.env` 设置，须为绝对 http(s)、无凭据/查询/片段、非 loopback 必须 HTTPS，非法值启动失败；后台不可修改，改后 `./deploy.sh` 或 `docker compose up -d app` 生效。
- 上传失败/听写不可用：反代请求体上限（附件 40m；官方 Images API 需 ≥64m）与超时；听写需 HTTPS 安全上下文。
- 支付回调失败：`/admin/payments` 的 Public Base URL 必须是公网 HTTPS 可访问地址；渠道密钥/回调配置正确。
- 数据库/密钥错误：不要更换 `CREDENTIALS_ENCRYPTION_KEY`、不要删除 `data/` 目录；已有 `data/` 与 `.env` 不匹配时恢复原 `.env` 或备份。`data/objects` 权限异常时以 root 运行 `./deploy.sh` 或执行 `chown -R 10001:101 data/objects`。详见[故障排查](docs/config/troubleshooting.md)。

## 文档

- [安装指南](docs/install/README.md)：系统准备、一键/手动安装、首个管理员、反向代理/HTTPS、常用命令、升级概览。
- [部署配置](docs/config/README.md)：`.env` 全表、密钥约束、外部 PostgreSQL、镜像 tag、`./data` 数据目录与安全边界。
- [管理后台配置指南](docs/config/admin.md)：首次配置顺序、21 个管理页逐项说明（含 `/admin/share` Share 对接、`/admin/about` 版本与更新、`/admin/email` 发信服务与 Cloudflare Email Service、`/admin/site` 站点信息与品牌、`/admin/images` 隐藏图片模型 `gpt-image-2`、`/admin/accounts` 远程账号「支持 Images API」开关与官方新版 Images API 策略、`/admin/usage` 使用记录与 `/admin/request-logs` 请求日志/内容审计提示词审计关联）、默认值与安全建议。
- [Share 对接指南](docs/config/share.md)：Share 使用码登录、首次绑定邮箱+密码、套餐映射/同步、本地购买转换、未绑定导出、**结束对接/独立运行/重新接入/回滚 v69 runbook**、安全与排障。
- [上游接入点指南（XYHELPER 接入点）](docs/config/upstream.md)：获取/配置 XYHELPER 接入点、`/admin/gateway`、Codex 账号导入与健康、**远程 Codex Web UI 上游账号（v67 起；v68 用户级权限；v69 远程上游套餐计费选项；v72 文件接口开关）**、常见症状与 FAQ。
- [备份与恢复](docs/config/backup.md)：脚本/手动备份、恢复演练、S3/R2、密钥与迁移。
- [升级与回滚](docs/config/upgrade.md)：备份、安全等待、固定 tag、版本与更新检查/升级提示、不自动升级/watchtower 边界、离线/私有镜像源、回滚限制（含 v76→v75 使用记录/迁移 76 索引、v75→v74 官方 Images API、v74→v73 站点品牌、v73→v72、v72→v71、v71→v70）、整目录迁移、自建/命名卷部署迁移。
- [故障排查](docs/config/troubleshooting.md)：健康/指标/日志语义、常见错误表、不要做的事。
- [界面预览](docs/preview/README.md)（v76 新增 `/admin/usage` 使用记录页与 5 张截图；v75 无新增界面截图，`/admin/images` 自动列出隐藏 `gpt-image-2`、`/admin/accounts` 远程账号弹窗新增「支持 Images API（/v1/images）」开关/「支持图片接口」徽标） · [变更日志](CHANGELOG.md)
- [法律声明](docs/LEGAL_NOTICE.md)：第三方 Codex 兼容服务与非官方声明、部署站点固定展示位置、不可移除策略与自定义邮件模板边界。

## 已知边界与说明

- 单实例部署（无 Redis/HA/多副本）；不支持 ARM64 镜像、Kubernetes/Helm、macOS/Windows 主机。
- 本仓库不包含 XYHELPER 接入点、Codex 账号、远程 Codex Web UI 上游实例、**chatgpt-share-server（Share）实例及其管理端 API/APIAUTH**、**Cloudflare 账户/DNS/API Token 与邮件发信额度**、邮件/支付/对象存储服务；文档不声称已实测外部 SMTP/真实 Cloudflare 账户发信、支付渠道或接入点，请以实际环境测试为准；本机 Codex 账号与远程链末端仅支持 XYHELPER 接入点。
- 远程 Codex Web UI 上游账号（v67 起；v68 用户级权限；v69 套餐计费选项）：仅支持 Codex Web UI 实例链式转发（推荐 v69+；v67/v68 旧权限与计费兼容见[升级与回滚](docs/config/upgrade.md)），最多 8 跳 Codex Web UI 远程转发（透明反代不计，勿配循环）；每跳需专用 peer 用户的 API Key，且对端管理员在 `/admin/users` 为该用户开启「允许作为远程上游」（该用户全部 Key 继承；API Key 页面只读；关闭即全部失效；轮换 Key 无需重开）；v69 起可在同一用户开启「远程上游不使用套餐/订阅」：peer 请求只扣钱包、不消耗套餐/订阅，钱包不足返回 402（即使套餐有额度），普通请求仍按套餐/订阅；A 侧无该字段，A 自己的用户计费不受影响；每跳独立设置，开启后套餐限额不再限制 peer 流量；每跳分别计费、跨跳不自动退款；不支持听写、远程账号用量/重置卡、OAuth/重新授权/刷新凭据、额度自动暂停；不自动同步模型价格/用户/Key/钱包/计费方式/MCP/审计配置；不支持 WebSocket、无限链/循环链（循环链会在 8 跳内被拒绝或在末端终止；末端有可用 Codex 时可能有限成功，不要依赖，建议避免）；v67→v68 升级会把旧按 Key 权限合并到用户（升级后复核）；v69→v68 回滚会丢失 「不使用套餐」设置（远程账号与用户级权限保留）；v68→v67 回滚把用户标记写回现有 Key、远程账号保留，<v67 仍不支持远程账号；未接入 XYHELPER 接入点的兼容网关/其他代理不受支持；实例间透明反代须原样透传鉴权与流式响应。
- 远程上游文件接口开关（v72）：**仅控制远程账号是否参与文件接口**（`/v1/files*`、`/api/attachments`、聊天附件上传/重传、pinned 文件请求）；关闭后普通聊天、无文件引用/无 pin 的 Responses（含图片生成/联网搜索/工具调用/MCP 等既有内容）完全不变；**图片/联网/工具等其他能力没有开关、默认按上游支持处理**，不做工具剥离或请求重建；本机 Codex 账号始终支持文件接口；修改开关不重置验证（改地址/API Key 仍重置）；已上传文件所属账号被关闭后原生文件引用/完成会报 pinned 错误（不切账号），聊天附件按现有故障切换重传，重新开启后原文件映射可继续使用；链式每跳独立，A 的开关只控制 A 是否向 B 发文件请求，需按端到端文件支持情况配置；回滚 v71 后开关/徽标消失且所有远程账号按支持文件处理（迁移 72 为纯新增，v71 可在迁移 72 库上运行）；详见 [上游接入点指南 §4.5](docs/config/upstream.md#45-文件接口开关v72)。
- 使用记录（v76）：独立 `/admin/usage` 页面（保留 `/admin/request-logs`；管理页 **21 个**、模板 14 个不变）；3 Tab（使用记录/错误请求/用户排行）；只读、管理员会话或 `ADMIN_API_KEY`、无新权限/角色/分权；**无新环境变量/表/字段/数据采集**，迁移 76 仅查询索引；以用量/计费记录为主，按请求 ID 关联最新请求日志元数据；无请求日志的用量记录仍显示用量/Token/费用/图片数，但 API Key/IP/HTTP/状态/耗时等请求元数据不可用（0 与不可用区分）；API Key 仅来自请求日志，API Key 筛选只匹配有日志的用量；错误请求来自请求日志错误条件（4xx/5xx/其他；与使用记录分开统计），受请求日志保留期限制（默认 30 天，可调/关闭）；用量记录不自动清理、不提供清理/删除；提示词审计入口仅 chat/responses，按同用户+模型 ±120 秒时间窗（非精确请求 ID，可能包含同窗口其他事件/无事件）；内容审计 URL 带入筛选/提示/清除；统计卡/趋势（UTC 桶、≤48h 小时否则日、>1000 桶报错、空桶补零）/模型/请求类型分布；排序/分页（20/50/100）；CSV 当前筛选全部匹配行、上限 50,000 行、UTF-8 BOM+CRLF、公式注入防护、不含正文/提示词/响应/图片/Header/API Key 明文、同步导出；无正文/提示词/响应/图片/Header/Key 采集/展示；无异步导出/Excel/列设置/轮询/清理/分权；回滚 v75 页面/接口消失、数据不变、索引可保留或 down 删除；预览截图 5 张已加入（测试环境 E2E）；E2E spec 38 5/5（legacy + strict），完整回归与真实生产 smoke 以发布记录为准；详见[使用记录](#使用记录adminusagev76)。
- Responses Lite 与网页聊天本地工具（v77）：网页聊天/标题/压缩与官方 Lite 客户端使用 Lite 请求形态；需接入点/CHATPROXY 支持 Lite 与 Codex 搜索/Images 端点，否则相关请求安全失败（文本聊天不受影响，不静默降级）；网页聊天本地 `image_gen.imagegen` 经 Images API 执行并把图片保存到聊天历史（沿用 v75 策略/计费/远程图片选择；GIF/本地图片路径不支持）；`web.run` 经接入点搜索，来源写入 `web_search`、成功次数计入下一轮 usage 的 `web_search_requests`、不按次收费；远程账号不参与独立搜索；文献检索 `literature_search_query` 不在工具声明/模型能力中暴露；`/v1/alpha/search` 仅本地 Codex 账号 + 接入点，只写请求日志、不写 usage/不扣费；无迁移/无新环境变量；回滚 v76 无独立搜索、网页聊天恢复 hosted 工具，数据不变。
- 官方新版 Codex 图片生成（v75）：仅支持官方 Codex 本地 `image_gen.imagegen` + JSON Images API（`/v1/images/generations|edits` 与根别名 `/images/...`）；图片上游二选一——**本地 Codex 账号 + CHATPROXY**（无远程图片标记时），或**已标记「支持 Images API」的远程 Codex Web UI 上游账号**（存在任一标记时只走已标记远程账号；需已验证/可调度，对端须实现 Images API 并通过应用的远程上游信任校验；无可用 503、不回退本地；取消全部标记恢复本地）；未标记远程账号与未实现 Images API 或未通过远程上游信任校验的直连第三方/通用 Images 上游不参与/被拒绝；仅 JSON、`model=gpt-image-2`、`prompt` 非空、`n=1`、编辑 `images` 非空数组；请求/响应 ≤64 MiB、超时 300 秒、不跟随重定向、**不自动重试/不换号**；不保存图片/不写聊天图片库/无图片历史/无内容审核；`/admin/images` 自动出现隐藏 `gpt-image-2`（`/v1/models` 隐藏、聊天不可选；策略 user > model > global > env；关闭 403 `image_generation_not_allowed`；聊天模型图片开关仅控制网页聊天/原始 `/v1/responses`）；按张固定价（默认 `$0.05`/张）预占/结算/释放（0 张结算 0；失败/超时/信任校验未通过释放；沿用用户并发槽；远程路径计费归属所选远程账号）；远程账号「支持 Images API（/v1/images）」开关默认关闭、列表「支持图片接口」徽标、严格布尔校验（`图片接口开关不合法`）；验证接入点只测 Responses、不验证图片可用性；切换开关不重置验证；**先部署/升级受支持的远程上游对端 → 再部署应用 v75 → 最后标记账号；回滚远程上游对端前先取消全部远程图片标记或回滚应用**；无新增环境变量/管理页；请求日志仅安全元数据、不记 prompt/base64/`images` 正文/Authorization/API Key；真实官方客户端/账号及受支持的远程上游对端联调与发布验证以发布记录为准（不声称已完成真实官方 smoke）；回滚 v74 后 `/v1/images/*` 404、旧图片/文本正常，迁移 75 可保持向前（down 删远程图片标记与隐藏模型/价格种子）；生产反代需 ≥64 MiB/≥300s；详见 [README 官方新版 Codex 图片生成](./README.md#官方新版-codex-图片生成v75)。
- 站点信息与品牌（v74）：`/admin/site` 自定义站点名称/短名称/描述、LOGO（亮/暗）、Favicon、页脚文本与链接；单实例全局（不按界面语言/用户/租户）；LOGO/深色 LOGO 仅 PNG/JPEG/WebP ≤1 MiB、Favicon 仅 PNG/ICO ≤256 KiB；拒绝 SVG、空/错误类型/超限（413）、外部 LOGO URL、富文本/HTML/CSS/JS、图片裁剪/压缩/转码；页脚纯文本（≤500 字符）+ 最多 5 条白名单链接（`http(s)`/`mailto`/`tel`/站内单 `/`；外链 `noopener noreferrer`）；品牌资产存数据库并随数据库备份（不依赖对象存储/`CREDENTIALS_ENCRYPTION_KEY`）；页面标题/favicon/meta、登录/注册/公开分享/聊天侧栏/管理后台/404/403 与邮件 `{{site_name}}` 使用品牌（模型/产品名称如 Codex 账号、Codex Desktop 不变）；邮件 `{{site_name}}` 优先级为站点名称→邮件发件人名称→`Codex Web UI`，发件人显示名仍取邮件发件人名称；升级时站点名称继承现有发件人名称；缓存按 revision（其他已打开页面需刷新/重新进入；旧 favicon 可能被浏览器缓存）；回滚 v73 后品牌/自定义页脚不显示、邮件站名回退发件人名称（迁移 74 可保持；down 丢品牌与图片）；登录页未配置自定义页脚时底部显示站点名称（默认 `Codex Web UI`，替代旧 `Codex Web`），未配置短名称时标题后缀仍为 `· Codex`；如实说明未用真实外部 LOGO/品牌素材做生产验收；详见[管理后台配置指南 §站点信息](docs/config/admin.md#站点信息adminsite)。
- 发信服务与 Cloudflare Email Service（v73）：发信服务默认 **SMTP**（既有行为不变）；可选 **Cloudflare Email Service（REST）** 或继续用 SMTP 模式连接 Cloudflare（`smtp.mx.cloudflare.net:465/tls`、`api_token`/API Token；仅 465 隐式 TLS/PLAIN/LOGIN，不支持 587/STARTTLS）；Cloudflare 侧需域名 onboard、API Token `Email Sending: Edit`（只写存储）、发件地址属于已 onboard 域名、免费套餐仅能发已验证目标地址；本应用单收件人、无 CC/BCC/附件/自定义 Header，不做 Workers binding/Email Routing/DNS 自动配置/抑制名单/目标地址/额度管理，不做自动 provider fallback；Cloudflare 失败按可重试（409/10206、429/10004、500/10002、500/10003、503/10100、网络/超时/响应异常）与不可重试（400/401/403/404、永久退信/抑制、配置/Token 不可解密）分类，修复后可手动重试；Token 不回显/不写日志/错误/Outbox；`CLOUDFLARE_EMAIL_API_BASE` 仅运维 bootstrap（默认官方、通常不设、非法启动失败、后台不可改）；**未用真实 Cloudflare 凭据在 CI/生产验证发信**（协议/错误映射经本地 fake API/E2E；Cloudflare Beta 接口/错误码以 2026-12 官方为准）；回滚 v72 前先切回 SMTP 并验证，迁移 73 可保持（v72 忽略新列；Down 删 Cloudflare 配置、SMTP 保留）；详见[故障排查 §3.16](docs/config/troubleshooting.md#316-cloudflare-email-service-发信v73)。
- Share 对接（v70）：仅支持 chatgpt-share-server 用户接入（使用码登录/首次绑定/映射同步）；不修改 Share 代码/数据；套餐映射为本地套餐且到期=Share 到期；本地购买/兑换/管理员发放会转本地管理；Share 到期/撤销只影响 Share 登录与 Share 同步套餐，邮箱+密码/本地套餐/钱包/API Key 继续；支持离线结束对接（转本地管理、保留到期/套餐/用量、可重新接入）；回滚 v69 会丢 Share 配置/绑定/来源；改 Share 地址会重置旧绑定（不保证原账号恢复 Share 登录）；详见 [Share 对接指南](docs/config/share.md)。
- 版本与更新（v71）：只查看当前版本/迁移版本并检查公开 GHCR 最新标签；**不下载镜像、不自动升级/重启**；只访问公开 GHCR（默认 `ghcr.io`，或运维 bootstrap `UPDATE_CHECK_SOURCE` 指向的公开镜像源），无遥测、不发送站点/用户数据；不支持需认证的私有 registry；`dev`/自定义/领先构建显示「无法比较」不提示更新；更新提示可能滞后/受网络影响，升级仍以本仓库 `./deploy.sh --backup`/固定 tag 流程为准。
- 自动更新（watchtower）默认关闭且不推荐用于生产；升级前请备份并等待空闲。
- 本部署仓库的 smoke 验收覆盖：全新安装（内置/外部 PostgreSQL）与 `./data` 相对路径绑定挂载、管理员创建/登录、管理页面、升级/等待/健康检查、备份/恢复（dry-run、apply、安全备份）、整目录打包迁移、已有数据目录保护；不覆盖真实上游/支付/外部 SMTP。
- 迁移/升级前请阅读 [升级与回滚](docs/config/upgrade.md)；任何生产变更先备份并保留回滚路径。
