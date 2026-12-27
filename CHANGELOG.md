# Changelog

面向部署与使用的公开变更记录。只说明用户可见的功能变化、配置项和升级注意事项，
不记录内部实现、数据库字段、代码路径或调试过程。

日期为发布日，与本仓库镜像的 `latest` 标签同步。升级方式见
[README 的「升级」章节](./README.md#升级)；备份与恢复见
[README 的「备份与恢复」章节](./README.md#备份与恢复) 与 [备份与恢复文档](./docs/config/backup.md)。

## [2026-12-27]

首个公开部署版本：提供 `codex-web-ui` 的官方 Compose 部署（`app` + `postgres`）、GHCR 镜像、安装/升级/备份/恢复脚本与完整运维文档，内置当前最新应用镜像（`latest`；当前版本 v68）能力。

### 新增

- **部署与运维**
  - 新增 Codex Web UI 公开部署仓库：`docker-compose.yml`（`app` + `postgres`，项目名 `codex-web-ui`）、`.env.example`、`deploy.sh`、`quick-install.sh`。
  - 数据持久化在部署目录内（相对路径绑定挂载，**不使用 Docker 命名卷**）：`./data/postgres` → 容器 `/var/lib/postgresql/data`，`./data/objects` → 容器 `/app/data/objects`；`.env`、`data/`、`backups/` 都在部署目录内，停止服务后可整目录打包迁移。
  - 应用镜像 `ghcr.io/xyhelper/codex-web-ui`；默认仅监听 `127.0.0.1:8002`，配合 HTTPS 反向代理对外服务；容器非 root、只读根文件系统、`/tmp` tmpfs、丢弃全部 capabilities，仅 `./data/objects` 为可写挂载，并带健康检查。
  - `deploy.sh`：首次安装自动生成随机密钥（`POSTGRES_PASSWORD`、`ADMIN_API_KEY`、`CREDENTIALS_ENCRYPTION_KEY`，不打印、不覆盖已有真实密钥）；创建 `./data/postgres`、`./data/objects` 并把 `data/objects` 属主设为容器用户 `10001:101`；升级默认等待进行中的生成结束（可用 `--force` 跳过），支持 `--backup`、`--wait-seconds`、`--no-pull`、`--help`；支持仅启动 app 连接外部 PostgreSQL（`PROD_DATABASE_URL`）。
  - `deploy.sh` 前置保护：检测到已有数据目录（`data/postgres` 或 `data/objects` 非空）但缺少 `.env`、或 `.env` 中仍有空/占位密钥时中止并提示恢复原 `.env`，避免误生成新密钥导致已有数据无法解密；确认全新安装并丢弃旧数据时需先备份并把 `data/` 改名/清空（或使用独立部署目录）。
  - `scripts/backup.sh`：备份数据库与 `./data/objects`（宿主机 `tar`；`--no-objects` 仅 DB）到 `backups/<UTC>/`（含 `manifest.json` 校验；`DATA_DIR` 可覆盖数据目录，默认 `./data`），默认保留 14 天、`--retention-days N` 可调；`scripts/restore.sh`：默认 dry-run（`--backup backups/<UTC>`），`--apply --yes` 前自动安全备份、停/启应用并做健康检查，恢复数据库与 `./data/objects`（清空目录、解包并修正属主 `10001:101`）；恢复支持 `--db-only`、`--objects-only`、`--no-objects`、`--no-safety-backup`。
  - 整目录迁移：停止服务（`docker compose down`）后以 root 打包整个部署目录（`tar -czpf`，含 `.env`、`./data`、`backups/`），在新主机以 root 解包（`tar -xzpf`）并运行 `./deploy.sh` 即可；归档包含密钥与业务数据，需妥善保管。旧命名卷部署的迁移方式见[升级与回滚 §从自建部署迁移](./docs/config/upgrade.md#从自建部署迁移)。
  - 健康与可观测：`GET /healthz`（数据库与账号池计数）；可选 Prometheus `GET /metrics`（`METRICS_TOKEN` Bearer，留空关闭）；Docker 日志轮转（10MB × 3）。
  - 可选 watchtower 自动更新（默认不启用，`COMPOSE_PROFILES=watchtower`；生产推荐手动升级并先备份）。
  - 运维文档：安装、配置、管理后台、上游接入点（XYHELPER 接入点）、备份、升级、故障排查、功能预览。

- **管理后台与运行时设置**
  - 管理后台 17 个页面：用户管理、API Key、Codex 账号、上游网关、模型与价格、图片生成、内容审计、告警中心、请求日志、套餐与订单、支付设置、充值卡、对象存储、工具与技能、系统设置、注册与认证、邮件与通知。
  - 所有产品与业务设置改为管理后台/数据库配置，**不再读取旧产品环境变量**（`CHATPROXY`、`IMAGE_GENERATION_*`、`WEB_SEARCH_*`、`AUTO_COMPACT_*`、`SMTP_*`、`REGISTRATION_*`、`PAYMENT_*`、`S3_*` 等）。`.env` 只保留启动引导、基础设施与安全项。
  - 系统设置页面集中管理图片生成价格、联网搜索、上下文压缩、附件/听写/Skills 开关、Codex OAuth 端点（保存即生效），以及维护与保留、后台任务、账号调度、自动续费（保存后重启生效）。
  - 用户并发限制（默认每用户 5、等待 30 秒、最多排队 20；0=不限）；网页聊天与 API Key `/v1/responses` 共享并发槽；支持用户级设置与批量设置；支持账号级并发与账号池容量规划。
  - 新库内置模型价格（含聊天模型、标题模型与内部审查模型），管理员可编辑价格、新增模型、全局隐藏模型，并按用户限制可用模型。

- **注册、邮箱认证与通知**
  - 默认关闭的自助注册：可选邮箱验证、管理员审核、邮箱域名白名单、服务条款/隐私链接；公开认证页支持 `/login`、`/register`、`/verify-email`、`/forgot-password`、`/reset-password`。
  - 邮箱认证：验证邮件、重发验证、忘记/重置密码、6 位邮箱验证码登录（默认关闭）、改密安全通知；注册审核（通过/拒绝/标记邮箱验证通过/重发验证/发送重置密码）与认证事件审计。
  - 邮件系统：SMTP（STARTTLS/TLS/明文，密码只写不回显）、13 类内置邮件模板（每类中文/英文，可覆盖/预览/重置）、通知事件开关、持久化发送队列（重试/退避/取消/限流/保留清理）、管理员新注册通知；支持测试连接与测试发送。
  - 通知覆盖账号/安全、注册审核、支付成功、退款完成、自动续费成功/失败等事件；用户可关闭非安全类通知。

- **上游接入点（XYHELPER 接入点）**
  - 本机 Codex 账号**仅支持 XYHELPER 接入点**；不支持其他上游、普通自建代理、自建反代或第三方中转。请从 xyhelper 官方渠道获取 XYHELPER 接入点地址。
  - `/admin/gateway` 配置接入点地址：保存即生效、无需重启；地址路径自动规整为 origin、拒绝查询参数/片段；进行中的请求可能仍使用旧地址；接入点不再通过环境变量配置。
  - 保存后发起一次真实聊天确认可用；异常时查看管理端页面提示与日志；普通用户只看到通用上游错误。修改接入点地址后请重新发起请求确认可用。详见[上游接入点指南（XYHELPER 接入点）](./docs/config/upstream.md)。
  - Codex 账号管理：批量导入 `auth.json`/`accessToken`/`xyhelpertoken`、授权链接 OAuth 添加、用量与重置卡、额度用尽自动暂停、冷却与错误处理、重新授权/刷新凭据、健康状态与账号池监控。

- **远程 Codex Web UI 上游账号（链式，v67 起；v68 用户级权限）**
  - 新增远程 Codex Web UI 上游账号：可把另一套 Codex Web UI 实例（推荐 v68+）加入账号池并链式转发（A→B 为 1 跳、A→B→C 为 2 跳，最多 8 跳 Codex Web UI 远程转发/最多 9 个实例；透明反代不计；不要配置循环：超限/成环会在 8 跳内被拒绝或在末端终止，末端有可用 Codex 时可能有限成功，不要依赖；末端无可用 Codex 时通常提示「远程上游链路过深，请检查是否配置了循环上游」，也可能表现为受限的通用上游错误）。
  - 每跳使用对端用户的 API Key；v68 起对端管理员在 **`/admin/users`** 为所用 Key 的**所属用户**开启「允许作为远程上游」（默认关闭、仅管理员可设置）——该用户已有和未来新建的全部 API Key 均继承；关闭后该用户全部 Key 立即失效；`/admin/api-keys` 只读展示派生徽标，不再有按 Key 开关；轮换/新建 Key 无需重新开启用户权限。该用户/Key 仍受对端额度/套餐、并发、模型权限、每分钟限流与文件保留期约束，费用记在该用户名下；链末端实例必须连接 XYHELPER 接入点。
  - `/admin/accounts` 支持「添加远程上游」（弹窗「添加远程上游账号」）、「测试连接」、「验证接入点」；未验证/验证失败不参与调度；多级链自下而上验证（先 B 验证 C，再 A 验证 B）；编辑地址或 API Key 会清除验证需重验，改名称/模型范围/优先级/并发/启停保留验证；支持按类型筛选（Codex / 远程 Web UI）、可选模型范围、掩码显示 Key、停用/软删除。注意：「测试连接」与「验证接入点」都会校验 Key 所属用户的远程上游权限；未开启时测试连接返回 `ok=false`/模型为空并提示「B 的该 API Key 所属用户未开启远程上游权限」，验证失败并标异常且保持未验证；B 侧返回 403「该用户未开启远程上游权限」；「测试连接」只请求 `/v1/models`，整链可用性与末端接入点以「验证接入点」为准。
  - 支持聊天/Responses、模型目录、原生 `/v1/files*` 与网页附件链式转发；每跳分别计费（A 用户付 A、B 的 Key 用户付 B、C 的 Key 用户付 C、链末端使用自身账号与 XYHELPER 接入点）；验证、失败、重试、多级转发与工具调用多轮请求都可能消耗各跳额度，跨跳不自动退款。
  - 不支持听写、远程账号的账号用量/重置卡、OAuth/重新授权/刷新凭据、额度自动暂停；不支持按 A 用户自动拆分对端用户/Key（B 侧为用户级权限，建议专用 peer 用户）、A 的 `/api/*` 走远程、对端模型价格自动同步、自动在对端建用户/Key/充值、WebSocket、无限链/循环链（不要配环：请求会在 8 跳内被拒绝或在末端终止，不要依赖）、对端 MCP/审计配置同步。
  - A 的 `/admin/gateway` 只服务本机 Codex 账号，纯远程/链式可保持未配置；实例之间可经多级透明反代，但须原样透传鉴权与流式响应；未接入 XYHELPER 接入点的兼容网关/其他代理不受支持。
  - B 关闭用户的「允许作为远程上游」时：该用户全部 Key 立即失效；A 的「测试连接」与「验证接入点」都会失败并给出明确错误（测试连接模型为空，验证失败标异常且保持未验证）；运行中请求被 B 拒绝（403「该用户未开启远程上游权限」透传，不自动换号/标错、不计 A 用量）；恢复用户权限或改用其他已开启用户的 Key 后重新测试/验证或清错即可恢复；轮换 Key 无需重开用户权限。
  - 无新增环境变量；升级下游到 v68+ 后启动自动执行迁移 68（v67→v68 会合并旧按 Key 权限，升级后复核 `/admin/users`）。最小步骤：下游升级到 v68+ → 下游管理员在 `/admin/users` 为专用 peer 用户开启「允许作为远程上游」→ 自下而上添加/验证（B 验证 C、A 验证 B）→ A 发起真实聊天确认。详见[上游接入点指南 §4](./docs/config/upstream.md#4-远程-codex-web-ui-上游账号链式v67)与[升级与回滚](./docs/config/upgrade.md)。

- **用户级远程上游权限与迁移 68（v68）**
  - 远程上游权限由按 API Key 迁移到**用户级**：新增 `users.allow_remote_peer`（默认 false）；管理员在 `/admin/users` 的“远程上游”列（或新建/编辑用户弹窗）开启「允许作为远程上游」；开启后该用户已有和未来新建的全部 API Key 均可用作远程上游；关闭后全部立即失效；仅管理员可设置，用户端不可见/不可设置。原 `user_api_keys.allow_remote_peer` 按 Key 标志已移除。
  - 管理端：`/admin/api-keys` 的“远程上游”列改为**只读派生**徽标（开启时显示「允许作为远程上游」，未开启时显示 `—`，并提示前往用户管理/提供入口；不再有按 Key 开关/确认弹窗）；`/admin/accounts` 远程账号测试/验证错误更新为用户级文案。
  - 管理 API：`PATCH /api/admin/users/{id}` 接受 `allow_remote_peer`；`GET/POST/PATCH /api/admin/users*` 的 user 项含 `allow_remote_peer`（POST 可带，默认 false）；`GET /api/admin/api-keys` 项含只读派生 `allow_remote_peer`；`PATCH/PUT /api/admin/api-keys/{id}` 不再接受 `allow_remote_peer`（仅传该字段返回 400「请求参数不合法」）；B 侧 403 文案为「该用户未开启远程上游权限」。
  - 升级与回滚：v67→v68 迁移只要该用户任一 Key 曾开启旧权限，升级后该用户标记开启、其全部 Key 继承（升级后请复核并关闭不需要的用户）；v68→v67 回滚把用户标记写回该用户现有各 Key（无 Key 的用户标记不保留），远程账号保留；回滚后 v67 新建 Key 默认无权限；回滚到 < v67 仍会删除远程账号。v68 A 兼容旧 v67 B 的旧权限拒绝文案；若 A 仍为 v67 而 B 已升 v68，测试连接遇到新 403 文案可能误报，建议先升级 A 或同步升级 A/B/C。

- **API Key 与 Codex 桌面/CLI 接入**
  - 管理员可开启"允许用户生成 API Key"（默认关闭），设置每用户最大 Key 数（默认 5）与文件映射保留天数（默认 30）；全局查看/撤销/编辑限流；用户页 `/api-keys` 生成（明文仅显示一次）、撤销与接入说明。
  - 原生 `/v1/models`、`/v1/responses` 与 `/v1/files`（含根路径别名）支持 API Key 接入 Codex 桌面/CLI；文件上传协议不落文件字节，`/responses` 绑定文件所属账号；支持 API Key 每分钟限流（默认不限）与请求幂等。
  - 关闭 API Key 功能后已有 Key 立即失效，但用户与管理员仍可查看/撤销；网页聊天不受影响。

- **对话与内容能力**
  - 会话搜索（标题与消息内容）、项目/文件夹分组、只读分享链接（公开只读页，不暴露敏感信息）。
  - SSE 断流续传：聊天事件带序号，断线后可按序号续传（服务重启/过期时回退历史轮询）。
  - 图片生成：默认开启、每张 `$0.05`、每回复最多 4 张；支持一次多图与编辑图片；管理员可按全局/模型/用户覆盖开关。
  - 联网搜索（默认开启）、自动上下文压缩（默认开启）、附件上传与识别（图片/PDF/Office/音频/文本）、语音听写（默认开启，需 HTTPS 安全上下文）。
  - 模型与思考强度选择、会话置顶/归档/锁定、失败重试与历史恢复。

- **工具与技能（MCP / Skills）**
  - 网页聊天 Skills：管理员维护指令型共享技能，支持新建/编辑/导入/内置预设一键导入/启用停用/删除、版本历史与回滚、使用次数与最近使用；用户每轮最多选择 3 个。
  - 远程 MCP（默认关闭）：远程 Streamable HTTP 服务器、只读工具自动执行、每轮显式选择、工具调用审计、自定义 Header、限流与熔断、服务器健康状态；写工具/需审批工具与逐次审批（默认关闭）、审批授权（默认关闭）、MCP/内置工具输出审计（默认关闭）。
  - API Key 桌面 Codex 客户端仍可使用本地 MCP/Skills 与 `config.toml` 配置（不受服务端网页聊天 MCP 限制）。

- **内容审计与请求日志**
  - 内容审计（默认关闭）：关键词规则（contains/exact/regex，block/flag）、可选 Qwen3Guard 兼容 Guard 节点（默认关闭）、异步审计/同步阻止（默认异步，失败关闭）、事件列表/详情/删除、运行状态、保留清理；支持 MCP/内置工具输出阻断与模型输出异步审计（默认关闭）。
  - 请求日志（默认开启、保留 30 天）：记录 API/网页/认证/支付请求元数据（状态、耗时、模型、Token、费用、账号、错误），不保存请求体/提示词/响应体/Header/Token；支持筛选、详情、采集开关与保留天数调整。

- **计费、套餐与支付**
  - 分组（倍率、5 小时/7 天 USD 限额）、套餐、订单、订阅、跨分组补差升级、在线退款与退款记录。
  - 钱包支付默认开启；在线渠道（支付宝官方/EasyPay、微信支付官方/EasyPay、Stripe、Airwallex）默认关闭，需管理员配置 Public Base URL、汇率与渠道凭证后热生效。
  - 在线余额充值（CNY→USD）、最低/最高/每日限额、到账倍率、商品名前缀/后缀、在线支付手续费（钱包免收）、支付总开关。
  - 充值卡（余额卡/订阅卡）：批量生成、导出、批量修改、停用/过期、兑换记录。
  - 订阅自动续费：仅钱包余额续费，默认需用户主动开启；按当前套餐价续期，失败重试，72 小时宽限后自动关闭；管理端续费记录。

- **对象存储与告警**
  - 对象存储：默认本地对象目录 `./data/objects`（绑定挂载到容器 `/app/data/objects`）；管理员可在 `/admin/storage` 配置 AWS S3、Cloudflare R2 或 MinIO；测试连接、保存并切换时自动复制被引用对象；密钥只写不读。
  - 告警中心（默认关闭）：Webhook（URL/密钥加密、HMAC 签名）、测试发送、冷却与账号池阈值（默认仅无可用账号时告警）、事件确认、90 天保留。
  - 账号池健康条与请求/邮件/审计/告警等管理页面配套运维能力。

### 默认行为

- 新数据库**没有任何用户、管理员、Codex 账号、远程 Codex Web UI 上游账号、分组/套餐或充值卡**；管理员需用机器密钥创建首个管理员。
- **默认关闭**：自助注册及邮箱认证流程、邮箱验证码登录、SMTP/邮件通知、在线支付渠道、API Key、用户级「允许作为远程上游」（v68）、内容审计、MCP（含需审批工具/审批授权）、告警中心。
- 远程 Codex Web UI 上游账号仅由管理员添加；添加后默认「待验证」，验证通过后才参与调度；最多 8 跳 Codex Web UI 远程转发；远程上游权限默认关闭，仅管理员可在 `/admin/users` 对专用 peer 用户开启。
- 默认仅钱包支付；用户订阅自动续费默认关闭（需用户主动开启）；图片生成、联网搜索、自动上下文压缩、附件、听写、Skills、请求日志默认开启。
- 公开分享默认不会产生任何公开链接；用户可在会话中按需创建/撤销只读分享链接。
- 上游接入点默认未配置；未配置时可登录后台与查看本地功能，但聊天、文件、听写、用量、重置卡等上游相关功能暂不可用。

### 升级说明

- 本次为部署仓库首个版本；升级方式见 [README 的「升级」章节](./README.md#升级) 与 [升级与回滚](./docs/config/upgrade.md)。
- 升级只拉取新镜像并重建容器，不会覆盖 `.env`、compose 文件或 `./data` 数据目录；`./deploy.sh` 保留已有真实密钥，检测到已有 `data/` 数据目录但密钥为空/占位时会拒绝启动并提示恢复原 `.env`。
- 应用镜像按 `CODEX_WEB_UI_TAG` 拉取（默认 `latest`；生产建议固定版本 tag 以便回滚）。升级前请先备份（`./deploy.sh --backup` 或 `scripts/backup.sh`；`--backup` 与备份/恢复脚本需要 `python3`）。
- 数据库结构由应用启动时自动迁移（`AUTO_MIGRATE=true`），无需手工执行 DDL；生产不支持在线降级迁移，回滚需使用备份或对应版本镜像并遵循升级文档。
- v68 无新增环境变量，启动自动迁移 68（v67 远程账号基础 + v68 用户级远程上游权限）；如需链式远程上游，建议先将 A 升级到 v68（或 A 与 B/C 同时升级），再将 B/C 等下游升级到 **v68+**，并先在 B/C 的 `/admin/users` 为专用 peer 用户开启「允许作为远程上游」，再按[上游接入点指南 §4](./docs/config/upstream.md#4-远程-codex-web-ui-上游账号链式v67)自下而上配置与验证。已有本机 Codex 账号与设置保持不变。
- **v67→v68 权限合并**：只要该用户任一旧 Key 曾开启按 Key 权限，升级后该用户标记开启、其全部 Key 继承；升级后请在 `/admin/users` 复核并关闭不需要的用户。v68 A 兼容旧 v67 B 的权限拒绝提示；若 A 仍为 v67 而 B 已升 v68，测试连接遇到新 403 文案可能误报，建议先升级 A 或同步升级 A/B/C。
- **回滚**：v68→v67 回滚会把用户级权限写回该用户现有各 Key（无 Key 的用户标记不保留），远程账号保留；回滚后 v67 新建 Key 默认无权限。回滚到 < v67 仍会删除远程账号。回滚到旧镜像前请先备份，优先使用升级前备份恢复（回滚限制见[升级与回滚](./docs/config/upgrade.md)）。
- `.env` 仅含启动引导/基础设施/安全项；**旧的产品环境变量在升级后会被忽略**。若旧部署（早期版本）曾依赖非默认旧环境变量（图片价格、联网搜索、压缩、SMTP、注册、支付、S3 等），升级/迁移后请在管理后台重新填写；若旧部署已使用管理后台/数据库配置，设置随数据库保留（XYHELPER 接入点仍需在 `/admin/gateway` 重新保存），详见 [管理后台配置指南](./docs/config/admin.md)。
- 本机 Codex 账号与远程链末端仅支持 XYHELPER 接入点：使用本机 Codex 账号时须在 `/admin/gateway` 配置 XYHELPER 接入点地址并发起真实聊天确认；纯远程/远程优先的 A 可保持未配置，但链末端必须连接 XYHELPER 接入点。非 XYHELPER 接入点、未接入接入点的兼容网关或其他代理不保证可用。详见[上游接入点指南（XYHELPER 接入点）](./docs/config/upstream.md)。
- 升级会等待进行中的生成结束；`--force` 或 watchtower 自动更新会中断进行中的生成，且 watchtower 不会自动备份，请谨慎使用。
- 反向代理需关闭 SSE 缓冲并设置足够的读超时；监听 `8002` 默认仅本机，HTTPS 终止在反代层。详见 [安装部署](./docs/install/README.md) 与[故障排查](./docs/config/troubleshooting.md)。

### 持久化

- 数据保存在部署目录内的相对路径绑定挂载中：`./data/postgres`（PostgreSQL 数据）与 `./data/objects`（本地对象存储），**不使用 Docker 命名卷**；`data/postgres` 由 Postgres 启动时维护属主，`data/objects` 由 `./deploy.sh` 创建并设为容器用户 `10001:101`（直接 `docker compose up` 不会自动设置权限）。
- `.env`、`data/`、`backups/` 都在部署目录内，停止服务后可直接打包整个目录迁移（见[升级与回滚 §整目录迁移](./docs/config/upgrade.md#整目录迁移)）；`data/` 与 `.env` 必须成对保留，不要删除 `data/postgres` 或 `data/objects`。
- 同一主机运行多套部署时使用不同部署目录、不同 `APP_PORT`，并设置不同 `COMPOSE_PROJECT_NAME`；`docker compose down` 只移除容器/网络，`./data` 保留；`docker compose down -v` 不会删除绑定数据目录，但旧命名卷部署执行 `down -v` 会删除旧命名卷，切勿对旧栈误用。
- 日常备份用 `scripts/backup.sh`（DB + `./data/objects`；`DATA_DIR` 可覆盖数据目录）与 `scripts/restore.sh`；整目录归档包含 `.env` 密钥与全部业务数据，请限制权限并加密保管。

### 从自建/旧部署迁移

迁移分两种情况（完整命令、卷名与回滚步骤见[升级与回滚](./docs/config/upgrade.md)）：

**情况 A：源部署已使用 `./data` 绑定目录（本仓库或同类绑定目录部署）**

1. 备份并停止服务：`docker compose down`（只移除容器/网络，`./data` 保留在目录中；不要加 `-v`）；保留 `.env` 与 `data/`。
2. 以 root 打包整个部署目录（含 `.env`、`data/`、`backups/`），复制到新主机后以 root 解包；运行 `./deploy.sh`（使用原 `.env` 与 `./data`，自动迁移）。
3. 验证 `/healthz`、管理员登录、账号可解密、`/admin/gateway` 配置 XYHELPER 接入点并发起真实聊天确认可用、附件/图片与邮件/支付（如启用）。同机迁移请先停旧目录容器，或使用不同 `APP_PORT` 与 `COMPOSE_PROJECT_NAME`。
   - 详见 [升级与回滚 §整目录迁移](./docs/config/upgrade.md#整目录迁移)；归档包含 `.env` 密钥与业务数据，需限制权限/加密保管。

**情况 B：旧命名卷部署（私有 `docker-compose.prod.yml` 的 `codex-web-ui-prod_*`，或本仓库早期使用 `codex-web-ui_postgres_data`/`codex-web-ui_object_data` 的版本）**

旧命名卷数据不在部署目录中，不能直接随目录打包，需先导出到 `./data/` 或使用 `pg_dump`/`pg_restore`。完整步骤见 [升级与回滚 §从自建部署迁移](./docs/config/upgrade.md#从自建部署迁移)，要点如下：

1. **先备份、停旧应用**：备份旧库（`pg_dump`）、旧命名卷/S3 桶与旧 `.env`（尤其 `CREDENTIALS_ENCRYPTION_KEY`、`ADMIN_API_KEY`、`POSTGRES_PASSWORD`）；停旧 `app` 避免写入，**不要同时运行两套应用写同一个数据库**。
2. **保留原密钥**：新部署 `.env` 填入原 `CREDENTIALS_ENCRYPTION_KEY`、`POSTGRES_PASSWORD`（以及非默认的 `POSTGRES_USER`/`POSTGRES_DB`）；`ADMIN_API_KEY` 等可沿用原值。不要用新生成的随机值覆盖已有数据的密钥。
3. **导入数据到 `./data`**：数据库用 `pg_restore` 导入新栈；对象数据从旧卷导出到新部署的 `./data/objects`（并 `chown -R 10001:101 data/objects`），或在停旧容器后把旧 Postgres 卷内容复制到 `./data/postgres`（需相同 PostgreSQL 大版本）。数据库与对象数据必须来自同一时间点。
4. **启动与验证**：`./deploy.sh` 启动并自动迁移；到 `/admin/gateway` 重新保存 XYHELPER 接入点地址并发起一次真实聊天确认可用；检查 Codex 账号、邮箱、支付、对象存储等已保存的加密设置仍可读；再发送真实聊天验证。
5. **配置随数据库保留，旧环境变量不再生效**：`CHATPROXY`、`SMTP_*`、`PAYMENT_*`、`S3_*`、`IMAGE_GENERATION_*` 等旧 env 不会被读取；已在管理后台保存的配置随数据库迁移保留，无需重填。XYHELPER 接入点需重新保存；若旧部署仍是早期依赖环境变量的版本，请重新填写相应设置。
6. **上游接入点要求**：本部署仅支持 XYHELPER 接入点；迁移后请在 `/admin/gateway` 重新保存 XYHELPER 接入点地址并确认真实聊天可用；非 XYHELPER 接入点或其他代理不保证可用。先确认接入点可用，再切换应用。
7. **切换入口与下线旧栈**：确认新栈稳定后，再把反向代理/HTTPS 切到新部署，最后下线旧栈（旧栈不要 `down -v`，保留旧卷与备份一段时间）；迁移后用 `scripts/backup.sh` 建立新的备份基线（`scripts/restore.sh` 只接受本仓库 `scripts/backup.sh` 生成的 manifest 备份；旧部署 dump 需 `pg_restore` 手动恢复）。

### 注意事项与已知边界

- 当前为**单实例**部署（无 Redis/多副本）：用户并发槽、API Key 限流、SSE 续传缓冲、审批等待、邮件队列等为进程内状态；重启会清零正在进行中的等待/内存态，请按[升级说明](./docs/config/upgrade.md)在空闲时升级。当前镜像仅支持 `linux/amd64`（不支持 ARM64，也不包含 Kubernetes/Helm 或 macOS/Windows 主机部署）。同一主机运行多套部署时需使用不同目录、`APP_PORT` 与 `COMPOSE_PROJECT_NAME`。
- 本部署包不包含 XYHELPER 接入点、Codex 账号、邮件服务、支付渠道账号或外部对象存储（S3/R2）；外部服务需自行准备并在管理后台配置/测试。本文档不声称已实测外部 SMTP、支付渠道或接入点，请以实际环境测试为准。
- 本部署的本机 Codex 账号仅支持 XYHELPER 接入点；非 XYHELPER 接入点或其他代理不保证可用。用户侧只看到通用上游错误，管理员可查看管理端提示与日志；接入点的可用性/计费以 XYHELPER 官方说明为准。
- 远程 Codex Web UI 上游账号（v67 起；v68 用户级权限）：仅支持 Codex Web UI 实例链式转发（推荐 v68+；v67 为旧按 Key 权限语义），最多 8 跳（透明反代不计，勿配循环）；每跳需专用 peer 用户的 API Key，且对端管理员在 `/admin/users` 为该用户开启「允许作为远程上游」（该用户全部 Key 继承；API Key 页面只读；关闭即全部失效；轮换 Key 无需重开）；链末端必须连接 XYHELPER 接入点；每跳分别计费、跨跳不自动退款；不支持听写、远程账号用量/重置卡、OAuth/重新授权/刷新凭据、额度自动暂停；不自动同步模型价格/用户/Key/MCP/审计配置；不支持 WebSocket、无限链/循环链（循环链会在 8 跳内被拒绝或在末端终止；末端有可用 Codex 时可能有限成功，不要依赖，建议避免）；v67→v68 升级会合并旧按 Key 权限到用户（升级后复核）；v68→v67 回滚写回现有 Key、远程账号保留，<v67 仍不支持远程账号；未接入 XYHELPER 接入点的兼容网关/其他代理不受支持；实例间透明反代须原样透传鉴权与流式响应。
- 内容审计同步阻止、MCP 写工具/审批、用户订阅自动续费等按需开启（默认关闭/需用户主动开启）；开启前请阅读对应管理页面说明并评估风险；开启审批/输出审计前请注意模型输出与工具结果的内容留存与保留期。
- 备份不包含 `.env`、`CREDENTIALS_ENCRYPTION_KEY`、`ADMIN_API_KEY` 与 S3/R2 桶对象；请单独保存密钥并另行备份桶。整目录归档包含 `.env` 与全部数据，需限制权限/加密保管。
- 不得在无 HTTPS 时把 `8002` 明文暴露到公网；不要删除 `data/`（`data/postgres`、`data/objects`）或 `.env`；`docker compose down -v` 不会删除新的绑定数据目录，但旧命名卷部署执行 `down -v` 会删除旧命名卷（切勿对旧栈误用）；不要更换已有数据的 `CREDENTIALS_ENCRYPTION_KEY`。
- 详细排障见[故障排查](./docs/config/troubleshooting.md)；管理页面、默认值与安全建议见[管理后台配置指南](./docs/config/admin.md)；上游接入点见[上游接入点指南（XYHELPER 接入点）](./docs/config/upstream.md)。
