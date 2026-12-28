# 故障排查

> 本文面向部署与运维人员：先看健康/日志/指标，再按症状定位。上游接入点（XYHELPER 接入点）与远程 Codex Web UI 上游链（v67 起；v68 用户级权限；v69 套餐计费选项）的获取/配置见[上游接入点指南（XYHELPER 接入点）](./upstream.md)；远程链症状见下方 §3.12；管理后台配置见[管理后台配置指南](./admin.md)；备份恢复见[备份与恢复](./backup.md)；升级回滚见[升级与回滚](./upgrade.md)。
>
> 所有命令默认在部署目录执行；内置数据库命令通过容器内 `POSTGRES_USER`/`POSTGRES_DB` 读取库名，如使用外部数据库（`PROD_DATABASE_URL`）请改用对应 `psql`/DSN 或数据库客户端。**不要把 `ADMIN_API_KEY`、`CREDENTIALS_ENCRYPTION_KEY`、`.env` 全文、账号凭据或用户密码粘贴到工单/聊天/截图里。**

## 1. 先做这五步

```bash
cd codex-web-ui   # 你的部署目录（按实际修改）
docker compose ps                       # app / postgres 是否 healthy、是否反复重启
docker compose logs --tail=200 app      # 应用最近日志（含启动与错误）
curl -sS http://127.0.0.1:8002/healthz  # 健康与账号池计数
grep -E '^(APP_BIND_IP|APP_PORT|CODEX_WEB_UI_TAG|AUTO_MIGRATE|ADMIN_API_KEY_ENABLED|HSTS_MAX_AGE|POSTGRES_USER|POSTGRES_DB)=' .env
```

不要只看 `/healthz` 的 HTTP 状态码：**零可用账号仍返回 200**，请同时看 `accounts.usable`；`docker compose ps` 健康但 `accounts.usable=0` 是"能服务、但聊不了"的典型状态。

## 2. 健康、日志与指标怎么读

### 2.1 `/healthz`

- 无鉴权、`Cache-Control: no-store`；只读数据库与账号池，不访问上游、不消耗重置卡。
- 正常：`200 {"status":"ok","accounts":{"usable":3,"total":4,"error":1,"next_unpause_at":null}}`。
- 数据库 ping 失败：`503 {"status":"unhealthy"}`；容器会继续运行但无法服务。
- `accounts` 聚合查询失败时会记录 WARN 并省略该字段（不是 0）；零可用账号仍 `200`，避免容器重启循环。
- `usable` 与调度器一致（active + 可调度 + 未冷却）；`total = usable + cooling + error + disabled`；`next_unpause_at` 为冷却账号最早恢复时间（RFC3339 UTC 或 `null`）。管理员在 `/admin/accounts` 或健康接口可看 `needs_reauth` 等详细分类。
- 远程 Codex Web UI 上游账号未验证时不计入 `usable`，会计入 `error` 并出现在 `needs_reauth`（带远程账号类型/远程实例地址，摘要“远程实例未验证，请验证接入点”）；详见 §3.12。

### 2.2 Prometheus `/metrics`

- 仅当 `.env` 的 `METRICS_TOKEN` 非空才启用；为空时 `GET /metrics` 返回 404。启用后只接受 `Authorization: Bearer <token>`（缺失/错误 → 401 + `WWW-Authenticate: Bearer realm="metrics"`），不接受管理员会话或 `X-Admin-Key`。抓取不写请求日志、不计入自身指标。

```bash
METRICS_TOKEN=$(grep '^METRICS_TOKEN=' .env | cut -d= -f2-)
curl -fsS -H "Authorization: Bearer $METRICS_TOKEN" http://127.0.0.1:8002/metrics | head -30
```

- 常用指标：`codex_http_requests_total{method,route,status_class}`、`codex_http_request_duration_seconds_*`、`codex_accounts_usable/cooling/error/disabled/total/needs_reauth`、`codex_active_generations`、`codex_tool_approvals_pending`、`codex_quota_holds_active`、`codex_content_audit_jobs_pending`、`codex_build_info`。标签不含用户/邮箱/token/会话 ID。个别采集失败只省略对应样本，端点仍 200。

### 2.3 日志

- 日志输出到 stdout，由 Docker `json-file` 保存（单文件 10MB、保留 3 个）；`docker compose logs -f app`、`docker compose logs --tail=200 postgres`。
- 启动时值得确认的日志（不包含密钥）：
  - `runtime settings: source=db ...`（运行时设置来源）
  - `chatproxy: configured=true host=<host>` 或 `chatproxy: configured=false ...`
  - `user concurrency: default=5 wait=30s max_waiters=20 source=db`
  - `email delivery: enabled=false ...`（或 `enabled=true host=...`，不显示密码）
  - `request logs: enabled=true retention_days=30 ...`（请求日志采集与保留）
  - `subscription auto-renew: enabled every ...`（启用自动续费调度时）
  - 接入点/上游请求失败、账号错误等会记录在日志中；管理端「上游网关」页面也会显示接入点状态与提示
  - 优雅关闭：`server gracefully shutting down by signal: terminated` / `all servers shutdown`
- 日志不含请求体/密码/token，但账号错误信息、上游错误与 URL 主机可能出现在日志里；对外分享前请脱敏。

### 2.4 数据库只读检查（内置 postgres）

```bash
# 当前迁移版本（当前镜像（v76）迁移版本为 76；以实际输出为准）
docker compose exec -T postgres sh -c 'PGPASSWORD="$POSTGRES_PASSWORD" psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -tAc "SELECT max(version_id) FROM goose_db_version WHERE is_applied;"'
# 账号状态（不输出凭据）
docker compose exec -T postgres sh -c 'PGPASSWORD="$POSTGRES_PASSWORD" psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT id, status, schedulable, cooldown_until FROM codex_accounts WHERE deleted_at IS NULL ORDER BY id;"'
# 邮件发送队列
docker compose exec -T postgres sh -c 'PGPASSWORD="$POSTGRES_PASSWORD" psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT status, count(*) FROM email_outbox GROUP BY status;"'
```

使用外部 PostgreSQL 时改成本机 `psql "$PROD_DATABASE_URL"` 或临时容器；不要在命令行历史中留下连接串。

### 2.5 数据目录与权限

- 数据保存在部署目录内：`./data/postgres`（数据库，由 Postgres 启动时维护属主，如 `70:0`）与 `./data/objects`（本地对象目录，属主应为容器用户 `10001:101`）；**不使用 Docker 命名卷**。`.env`、`data/`、`backups/` 都在部署目录内，可整目录打包迁移。
- 检查：`ls -la data data/postgres data/objects`、`du -sh data/postgres data/objects`；`data/objects` 属主异常时以 root 运行 `./deploy.sh` 或执行 `chown -R 10001:101 data/objects`。
- 同一台主机运行多套部署：使用不同目录、不同 `APP_PORT`，并设置不同 `COMPOSE_PROJECT_NAME`，避免容器/网络/端口冲突。

## 3. 常见故障速查

### 3.1 上游接入点（XYHELPER 接入点）

本机 Codex 账号与远程 Codex Web UI 上游链的末端**仅支持 XYHELPER 接入点**；非 XYHELPER 接入点或其他代理不保证可用。本机 Codex 账号的接入点地址在 `/admin/gateway` 配置，保存即生效；保存后请发起一次真实聊天确认可用，异常时查看管理端页面提示与 `docker compose logs app`。使用远程上游账号时，A 的 `/admin/gateway` 只服务本机 Codex 账号（纯远程/远程优先可保持未配置），链末端必须连接 XYHELPER 接入点；远程链路的症状见 §3.12。

| 现象 | 可能原因 | 处理 |
|---|---|---|
| 聊天报"上游 Responses 网关暂时不可用"；原始 `/v1/responses` 502；用量/文件/听写也失败；`/admin/gateway` 显示未配置 | 接入点未配置（新库默认） | 在 `/admin/gateway` 保存 XYHELPER 接入点地址；启动日志会提示接入点未配置 |
| 已配置地址但仍报上游错误 | 协议/主机/端口写错；接入点未运行；容器访问不到接入点；路径被规整后与预期不符；防火墙拦截 | 见下方连通性检查；确保接入点监听容器可达地址；填写 xyhelper 官方渠道获取的 XYHELPER 接入点地址；修改后发起一次真实聊天确认 |
| 管理端提示接入点异常/请求失败 | 填写的不是 XYHELPER 接入点；使用了普通自建反代/第三方中转；中间层改写了请求/响应 | 本部署仅支持 XYHELPER 接入点；请改用 XYHELPER 接入点地址；确认从 app 容器可达；查看管理端提示与日志 |
| 保存后仍走旧地址或仍失败 | 进行中的请求未结束；保存未成功；或新地址不可达 | 重新发起请求；确认页面显示已保存；检查地址与接入点状态 |
| 普通用户只看到"上游 Responses 网关暂时不可用"等通用错误 | 用户侧只显示通用上游错误；详细提示仅管理员可见 | 管理员查看 `/admin/gateway` 页面提示与 `docker compose logs app` 定位 |

**容器内连通性检查**（把地址换成你的 XYHELPER 接入点；只要收到 HTTP 响应即说明网络可达，重点看是否连接超时/拒绝）：

```bash
docker compose exec app sh -c 'wget -T 3 -S -O /dev/null http://host.docker.internal:7009/ 2>&1 | head -n 8'
```

宿主机侧确认监听与防火墙：`ss -lntp | grep 7009`（应为 `0.0.0.0:7009` 或 `*:7009`，而不是仅 `127.0.0.1`）。若接入点在另一台主机/容器，检查对应网络与安全组。接入点获取与配置见[上游接入点指南（XYHELPER 接入点）](./upstream.md)。

### 3.2 账号池与并发

| 现象 | 可能原因 | 处理 |
|---|---|---|
| 聊天报"当前没有可用的上游账号"；`/healthz` 的 `usable=0`；管理页顶部提示"当前没有可用的上游账号，聊天将失败"（新库/空账号池初始状态也会显示） | 没有账号；账号全部异常/禁用/不可调度；全部冷却；额度用尽自动暂停；远程账号未验证/链路失败/全部不可用 | 看 `/admin/accounts` 与健康条：重新授权、启用、清除错误/冷却、导入备用账号；使用远程账号时确认已验证且各跳可用（§3.12）；**不要靠重启容器解决** |
| 听写报"当前没有可用的 Codex 账号，请稍后重试" | 听写只使用本机 Codex 账号；纯远程部署、本机账号全部不可用时会出现 | 导入/恢复本机 Codex 账号，或混合部署；远程上游账号不提供听写（详见 §3.12） |
| 账号显示"需要重新授权" | refresh token 失效（常见于长时间未刷新/被撤销） | 用新的 `auth.json`/`xyhelpertoken` 重新授权或重新导入；检查上游与网络 |
| 账号全部冷却 / 5h/7d 100% | 上游 429 用量限制；冷却到重置时间；`auto_pause_on_expired` 自动暂停 | 查看用量窗口与 `next_unpause_at`；确认是否确有用量；必要时使用重置卡（消耗最早到期的一张，不可撤销）；检查是否有其他客户端共用账号 |
| 用户请求 429 `gateway_concurrency_limit` / `gateway_queue_full` | 用户并发达上限/排队满（默认上限 5、等待 30s、每用户 20 个等待位） | `/admin/users` 看"当前在途 / 上限"；提高该用户并发、设为 `0`（不限）或让用户稍后重试；同时确认账号池容量足够 |
| 聊天/请求偶发 429 | API Key 每分钟限流（默认 0=不限）或用户并发；也可能是上游账号 429 | 区分错误码/位置：API Key 限流是 `rate_limit_exceeded`，用户并发是 `gateway_*`，上游 429 会换号/冷却 |
| 管理员自己也被限流 | 管理员账号同样受并发限制（默认 5） | 在 `/admin/users` 给自己设为 `0` 或提高上限 |

账号诊断命令见 §2.4；重新授权与账号维护步骤见[上游接入点指南（XYHELPER 接入点）](./upstream.md)。

### 3.3 上传、听写与流式输出

| 现象 | 可能原因 | 处理 |
|---|---|---|
| 上传附件返回 413 | 反代请求体限制过小（Nginx 默认 `client_max_body_size 1m`）或超出应用限制 | 按 README 示例设 `client_max_body_size 40m;`（应用转写请求体上限 40MiB；需要更大上传时相应调大）；附件限制：每条消息最多 5 个，图片/PDF/Office/音频单文件 ≤10MB，文本/代码 ≤1MB，合计 ≤20MB，生成图片单张 ≤25MB |
| 上传/长请求超时（504/524） | 反代读超时太短、网络到上游对象存储慢 | Nginx `proxy_read_timeout 300s; proxy_send_timeout 300s;`；Cloudflare 等 CDN 读超时通常 100s，大文件/长请求可能需要绕过或升级套餐 |
| 听写按钮不显示/点麦克风报错 | 页面不是安全上下文（麦克风要求 HTTPS 或 `localhost`）；`/admin/settings` 关闭了听写；无可用本机 Codex 账号/上游不可用；纯远程部署不支持听写 | 用 HTTPS 域名访问（不要用 `http://服务器IP:8002`）；确认听写开关开启、用户已登录、CHATPROXY 与本机账号池正常；远程账号不提供听写，纯远程需保留本机 Codex 账号；录音单段 ≤32MiB；浏览器需允许麦克风权限 |
| 聊天"卡住"后整段出现、或代理出现 502/504 | 反代缓冲了 SSE；读超时太短；等待并发队列 30s 叠加 | Caddy 需 `flush_interval -1` 并设置 `read_timeout 300s`/`write_timeout 300s`；Nginx 需 `proxy_buffering off; proxy_cache off; proxy_read_timeout 300s; proxy_send_timeout 300s;`（应用已返回 `X-Accel-Buffering: no`）；确认读超时 ≥ 60s（建议 300s）；Cloudflare 100s 限制可能中断长生成 |
| 刷新/断网后回答丢失 | SSE 连接中断；可恢复流/历史轮询兜底；或服务重启导致 turn 中断 | 重新打开会话查看历史/续传；升级前用 `./deploy.sh` 等待进行中的生成结束，避免 `--force`/watchtower 打断 |

### 3.4 注册、邮件与发送队列

| 现象 | 可能原因 | 处理 |
|---|---|---|
| `/register` 不可用或提示"注册暂未开放" | 注册默认关闭 | 先在 `/admin/email` 启用邮件服务并测试，再到 `/admin/registration` 开启 |
| 保存注册设置失败："请先在邮件设置中启用邮件服务" | 邮件服务未启用 | 先在 `/admin/email` 选择并配置发信服务（默认 SMTP，或 v73 的 Cloudflare Email Service；当前提供商配置完整）、保存并启用邮件服务，再开启注册/验证码登录/管理员通知 |
| 注册/验证/重置提示"邮箱服务暂不可用，请稍后重试" | 邮件服务未启用，或当前发信服务（SMTP/Cloudflare）不可用/配置不完整 | `/admin/email` 检查启用状态、发信服务提供商与配置（SMTP 或 Cloudflare Account ID/Token/发件人），并按当前提供商「测试连接/发送测试邮件」；Cloudflare 错误见 §3.16 |
| 测试连接/发送测试邮件失败（SMTP 模式） | SMTP 主机/端口/加密方式不匹配（587 STARTTLS、465 TLS、25 none）；用户名与密码必须成对；密码错误/需应用专用密码；服务器封禁出站 25/465/587；TLS 证书问题；Cloudflare SMTP 替代路径需 `smtp.mx.cloudflare.net`+`465`+`tls`+`api_token`/API Token（不支持 587/STARTTLS） | 对照邮件服务商文档核对；先测试连接再发送测试邮件；公网不要用 `none`；检查服务器出站防火墙；Cloudflare REST 模式错误见 §3.16；本部署不包含邮件服务，外部 SMTP 需你自行验证 |
| 邮件里的站点名称不对/与发件人名称不一致（v74） | 模板 `{{site_name}}` 优先级为**站点名称（`/admin/site`）→ 邮件「发件人名称」→ `Codex Web UI`**；`发件人名称`仅作为发件人显示名；升级 v74 时站点名称默认继承升级时的发件人名称，之后修改站点名称不会再自动跟随发件人名称（反之亦然）；已入队邮件按入队时渲染内容发出 | 到 `/admin/site` 确认站点名称、到 `/admin/email` 确认「发件人名称」；先「发送测试邮件」核对主题/正文 `{{site_name}}` 与发件人显示名；修改后新渲染/新入队邮件生效，已入队邮件按原内容发出；详见 §3.17 |
| 用户收不到验证/重置邮件 | SMTP 丢弃/进垃圾箱；发件域未配 SPF/DKIM/DMARC；`站点公开地址` 不是正式 HTTPS 导致链接错误；队列失败/暂停 | 看 `/admin/email` 的队列状态与错误；配置 SPF/DKIM/DMARC；把发件人加入测试白名单；确认 `public_base_url` 正确 |
| 队列积压/失败 | 发信服务长时间不可用、发送限速、邮件服务被关闭；v73 Cloudflare 的可重试错误（409/10206、429/10004、500/502/503、网络/超时）会退避重试，不可重试错误（400/401/403/404、永久退信/抑制、配置/Token 不可解密）会直接 failed | 修复当前发信服务（SMTP 或 Cloudflare）后保存；在队列中手动重试；`SELECT status, count(*) FROM email_outbox GROUP BY status;`；Cloudflare 重试分类/错误见 §3.16；必要时调高每分钟发送数/重试次数 |
| 登录提示"邮箱尚未验证"/"等待管理员审核"/"注册申请未通过审核" | 注册状态未完成 | `/admin/users` 或 `/admin/registration` 的"待处理"中通过/重发验证；必要时让用户重新注册 |
| 启用邮件后收到大量历史订单/续费通知（正常不应发生） | 首次启用时 `notifications_since` 默认设为当前时间，不补发历史；如出现说明该值被改动或数据异常 | 在 `/admin/email` 检查设置；必要时由运维核查 `notifications_since`；不要随意批量重发/重试历史队列 |
| 登录/验证码请求 429 | 登录失败、注册、重发、验证码或发信触发限流 | 等待窗口结束；检查反代是否正确传 `X-Forwarded-For`（否则所有用户共享代理 IP 的限流桶）；必要时在 `/admin/registration` 调整限流阈值 |

### 3.5 支付与回调

| 现象 | 可能原因 | 处理 |
|---|---|---|
| 在线渠道无法启用/校验失败 | 未填 Public Base URL；官方支付宝/微信汇率 ≤ 0；渠道凭证不完整；钱包被关闭且无在线渠道 | `/admin/payments`：填写对外 HTTPS 根地址（如 `https://你的域名`）、设置 USD→CNY 汇率 > 0、补全渠道凭证并先"校验" |
| 用户付款成功但订单一直待支付 | 支付渠道回调未到达（Public Base URL 错误、公网/防火墙拦截、反代改写了请求体或拦截了回调、渠道后台未配置回调地址）；查单也失败 | 确认公开地址可从公网访问且 HTTPS 有效；反代不要改写 `/api/payment/webhook/*` 请求体、不要对回调做登录跳转/WAF 挑战；在渠道后台核对回调；请求日志可看到回调请求与状态；应用会轮询查单补偿 |
| 回调返回 4xx/5xx | 签名/密钥不匹配、渠道配置错误（AppID/商户号/证书/密钥）、Public Base URL 与回调域名不一致 | 对照渠道后台重新复制密钥与回调地址；先校验支付配置；查看请求日志与渠道后台日志 |
| 用户看到"支付功能暂未开启" | 支付总开关关闭 | `/admin/payments` 确认总开关；关闭时新订单被拒但已有待支付订单仍可完成 |
| 余额充值不可用 | 没有启用的在线渠道、USD→CNY 汇率 ≤ 0，或金额超出最低/最高/每日限额 | 余额充值只支持在线支付；配置至少一个可用在线渠道并设置汇率 > 0；核对限额设置 |
| 退款/取消按钮不可用或报错 | 仅符合条件的未使用钱包订单可全额退款；已用/续期/多次购买/非钱包订单不可退；已支付充值订单不可退 | 按页面提示与[管理后台配置指南](./admin.md)的订单规则处理；在线退款需渠道支持，未配置完整渠道时会报"支付渠道未配置，无法在线退款" |

支付配置、回调路径（`/api/payment/webhook/alipay`、`/wxpay`、`/stripe`、`/airwallex`、`/easypay`）与渠道参数见 `/admin/payments` 页面说明。**部署包不包含支付渠道账号，也未经真实外部支付验证。**

### 3.6 对象存储（S3/R2/MinIO）

| 现象 | 可能原因 | 处理 |
|---|---|---|
| 测试连接失败 | Bucket/Endpoint/Region/凭据错误；R2 应为 `region=auto` 且 path-style 开；AWS 留空 endpoint；MinIO 填 `http(s)://host:9000`；缺少 `ListObjectsV2` 权限；容器出网/DNS/TLS 问题；时钟偏差 | 按 `/admin/storage` 表单提示与供应商预设核对；确认密钥有桶内 List/Get/Put/Delete 权限；检查出口防火墙与 DNS |
| 保存报"缺失对象"/保存失败 | 切换时新存储缺少被引用对象，切换流程中止以防丢数据 | 不要强行切换；确认桶/前缀/权限正确后重试；旧存储保持生效 |
| 修改 Access Key ID 后保存失败/仍用旧凭据 | 密钥只写不回显；修改 Access Key ID 后必须重新填写 Secret | 重新输入 Secret（已保存时留空表示保持原 Secret）；必要时清除 Session Token 后重填 |
| 启动后存储显示配置错误 | 保存的配置无法解密（密钥变化）或参数非法 | 恢复原 `CREDENTIALS_ENCRYPTION_KEY`；或在 `/admin/storage` 重新填写并保存应用 |
| 启用 S3/R2 后备份缺少对象 | `scripts/backup.sh` 默认备份 `./data/objects`（宿主机 `tar`）；S3/R2 的对象不在备份内 | 备份时加 `--no-objects`，并另行按同一时间点备份桶（开启版本/生命周期请评估，勿对前缀设置提前过期规则） |
| 本地对象目录 `data/objects` 占满 | 生成图片/附件长期累积 | 维护任务会按软删保留期与对象 GC 宽限清理孤儿对象；`du -sh data/objects`（以 root 执行）与 `df -h` 检查占用；不要删除仍被引用的对象；改用 S3/R2 可把对象移出本地目录 |
| 上传附件/生成图片写入失败或报权限/服务器错误 | `data/objects` 属主不是容器用户 `10001:101`（如直接 `docker compose up` 或手工建目录），或目录不可写/磁盘满 | 以 root 运行 `./deploy.sh`，或执行 `chown -R 10001:101 data/objects` 后重启 app；确认 `OBJECT_STORAGE_DIR=/app/data/objects` 且绑定挂载为 `./data/objects:/app/data/objects`；检查磁盘余量（见 §2.5） |
| 整目录迁移后附件/图片失败 | 非 root 打包/解包导致属主变化；或未停服务就打包导致数据不一致 | 启动前执行 `chown -R 10001:101 data/objects`（`./deploy.sh` 也会修正）；迁移前先 `docker compose down` 并以 root 打包/解包（见 §3.11） |

### 3.7 数据库、迁移与加密密钥

| 现象 | 可能原因 | 处理 |
|---|---|---|
| 容器启动即退出，日志含 `CREDENTIALS_ENCRYPTION_KEY is required` / `must decode to 32 bytes` / `must be base64 encoded` | `.env` 缺失或密钥不是 32 字节 base64 | 恢复原 `.env` 备份；或按 `.env.example` 用 `openssl rand -base64 32` 生成（**仅在全新环境**；已有数据时更换会导致无法解密） |
| 应用连不上数据库 / `/healthz` 503 / 日志有 `password authentication failed` | 数据库未就绪；`POSTGRES_PASSWORD` 与 `data/postgres` 初始化时不一致；外部数据库连接串/网络错误；磁盘满 | 看 `docker compose ps`、`docker compose logs --tail=100 postgres`；核对 `.env`（`POSTGRES_USER`/`POSTGRES_PASSWORD`/`POSTGRES_DB` 或 `PROD_DATABASE_URL`）；恢复初始化时的 `.env`/备份，不要删除 `data/postgres`；确认磁盘与连接数 |
| 升级后无法启动，日志含 `apply migrations` 失败 | 迁移失败：磁盘满、数据库权限/连接问题、异常中断或数据库结构被手工改动 | 先看完整日志与磁盘余量；保留现场与备份；不要反复强制启动；必要时用 `scripts/restore.sh` 恢复备份后再排查（先 dry-run） |
| 忘记/更换了 `CREDENTIALS_ENCRYPTION_KEY` | 账号令牌、远程上游账号保存的对端 API Key、SMTP/支付/存储凭据、邮件队列正文无法解密；表现为账号批量异常、远程账号无法测试/验证、设置显示已配置但测试失败 | **恢复原密钥**（从 `.env` 备份/密码管理器）；若彻底丢失只能重新导入本机账号、重新填写远程账号 Key 与各集成凭据，历史加密邮件正文无法恢复 |
| 忘记管理员密码 | 无法登录管理后台 | 临时把 `.env` 的 `ADMIN_API_KEY_ENABLED=true` → `./deploy.sh`（或 `docker compose up -d app`）→ 用机器密钥创建新的管理员账号并登录 → 改回 `false` 重建；紧急时不要长期开启机器密钥 |
| 迁移版本异常（当前镜像 v78 对应迁移版本 77） | 新镜像迁移未执行（`AUTO_MIGRATE=false`）或启动失败 | 确认 `AUTO_MIGRATE=true` 并重建应用（env 变更需 `docker compose up -d app`，外部数据库加 `--no-deps`；或直接 `./deploy.sh`）；首次安装/升级不要关闭自动迁移；版本以 `goose_db_version` 与启动日志为准 |
| `./deploy.sh` 报"检测到已有数据目录…但缺少 .env"或"检测到已有数据目录…但 .env 中仍有空/占位密钥" | `data/postgres` 或 `data/objects` 非空（已有部署的数据），但 `.env` 丢失或还是模板占位值；脚本为防止误生成新密钥破坏已有数据而中止 | 恢复原 `.env` 备份（`POSTGRES_PASSWORD` 必须与已有数据库一致、`CREDENTIALS_ENCRYPTION_KEY` 必须与加密数据一致）后重试；**不要**为绕过检查而重新生成密钥。若确认要全新安装并丢弃旧数据，先备份再把 `data/` 改名/清空（如 `mv data data.bak-$(date +%Y%m%d-%H%M%S)`）；或使用独立部署目录/项目 |
| 数据库/迁移回滚 | 应用不自动执行降级迁移 | 升级前先备份；回滚镜像前先 `./deploy.sh --backup`/`scripts/backup.sh`；需要回滚数据时用 `scripts/restore.sh`（先 dry-run），见[升级与回滚](./upgrade.md) |

> **不要删除 `data/` 目录**（`data/postgres`、`data/objects`）来"解决"数据库或密钥问题；它们就是数据库与对象数据，删除后不可恢复。`docker compose down -v` 不会删除绑定数据目录，但旧命名卷部署执行 `down -v` 会删除旧命名卷（旧栈切勿误用）；不要用 `docker volume rm` 删除旧栈旧卷。也不要修改 `POSTGRES_PASSWORD` 后只重启不更新数据库角色密码。

### 3.8 端口、反代与容器平台

| 现象 | 可能原因 | 处理 |
|---|---|---|
| 本机 `curl 127.0.0.1:8002/healthz` 正常，但域名打不开/502 | 反代 upstream 地址/端口不对；反代未运行；证书/域名问题 | 检查 Caddy/Nginx 配置与日志；`docker compose ps` 确认端口映射；确认 `APP_PORT` 与反代一致 |
| 外部访问超时/拒绝 | 只绑定了 `127.0.0.1`（默认，正确做法）；服务器防火墙/安全组未放行 80/443；直接访问 `8002` | 防火墙只放行 `22`、`80`、`443`（SSH 按需）；不要为图省事把 `8002` 暴露公网；云服务器还需检查安全组 |
| 反代层出现 `413`/`504`/`502` | 见 §3.3（请求体/读超时）；`502` 多为 app 未运行、端口错误或反代到错误主机 | 先 `curl` 本机 `/healthz`，再看反代错误日志与 `docker compose logs app` |
| `docker compose up` 报环境变量缺失/校验失败 | `.env` 中 `POSTGRES_PASSWORD`、`ADMIN_API_KEY`、`CREDENTIALS_ENCRYPTION_KEY` 为空（Compose `:?` 校验）；或 `ADMIN_API_KEY` 少于 16 字符（`deploy.sh` 会拒绝） | 运行 `./deploy.sh` 自动补全（已有真实密钥不会覆盖）；或手动按 `.env.example` 填写；不要用弱默认值 |
| `docker compose ps` 显示 app 反复重启 | 启动失败：密钥/DB/迁移/端口冲突/只读文件系统写入失败/watchtower 更新循环；或在 ARM64 主机上运行 `exec format error`（当前镜像仅 `linux/amd64`） | `docker compose logs --tail=200 app` 找首个致命错误；检查 `.env`、DB、`data/objects` 的属主/权限（app 仅可写 `/app/data/objects`，容器根文件系统只读）；暂关 watchtower：`.env` 清空 `COMPOSE_PROFILES` 后执行 `docker compose --profile watchtower rm -sf watchtower`；查看 `docker inspect` 退出码；ARM64 需改用 x86_64 主机 |
| 启动报端口占用/容器或网络冲突 | 同一主机上已有使用相同端口或相同 Compose 项目名的部署 | 停旧部署（`docker compose down`），或为新部署目录设置不同 `APP_PORT` 与 `COMPOSE_PROJECT_NAME`；数据目录已按部署目录隔离（见 §3.11） |
| 修改 `.env` 后不生效 | 只执行了 `docker compose restart`（不会重读环境变量） | 用 `./deploy.sh` 或 `docker compose up -d app`（外部数据库用 `--no-deps`）重建容器；数据库里的"重启后生效"设置才用 `docker compose restart app` |
| 改了设置但页面行为没变 | "重启后生效"字段尚未重启；改的是已废弃的旧环境变量；或改了未保存 | 保存后按需重启；旧产品 env 不会被读取，统一在管理后台配置 |

### 3.9 磁盘、镜像清理与备份恢复

| 现象 | 可能原因 | 处理 |
|---|---|---|
| 磁盘满/镜像拉取失败/数据库写入失败 | Docker 镜像与日志、备份、`data/objects`、`data/postgres`、DB WAL、生成图片累积 | `df -h`、`docker system df`、`du -sh data/postgres data/objects`；清理悬空镜像 `docker image prune -f`；清理旧备份（`backups/` 保留策略默认 14 天；也可手动删除旧目录）；确认日志轮转（10MB×3）；**不要删除 `data/`、`data/postgres`、`data/objects` 或 `backups/`（旧命名卷部署也不要删旧卷）**；不要 `docker system prune -a --volumes` |
| 升级后磁盘增长 | 旧版本镜像/标签累积（`docker image prune` 只清悬空镜像） | 保留一个可回滚的固定 tag 镜像，其余按需清理；生产不建议开启 watchtower 自动更新 |
| 备份失败 | 缺少 `python3` 或 `tar`；`docker compose`/`docker` 不可用；`BACKUP_DIR`/`DATA_DIR` 不可写或路径不对、空间不足；S3/R2 场景未加 `--no-objects`；`data/objects` 不存在/为空/不可读（权限不足）；外部数据库未配 `PROD_DATABASE_URL`；或已有备份/恢复任务持锁（`backups/.lock`） | 安装 `python3`、`tar`（`./deploy.sh --backup`、`scripts/backup.sh`、`scripts/restore.sh` 都需要）；确认 `DATA_DIR`（默认 `./data`）、`BACKUP_DIR` 与磁盘；建议以 root 运行；S3/R2 用 `--no-objects` 并另备桶；外部数据库设置 `PROD_DATABASE_URL`；确认无并发任务后再处理锁；`./deploy.sh --backup` 在备份失败时会中止升级；保留期可用 `--retention-days N` 调整（默认 14 天） |
| 恢复失败/恢复后数据不对 | 没有先 dry-run；DB 与 `data/objects` 不是同一时间点；S3/R2 只恢复了 DB；`.env`/`CREDENTIALS_ENCRYPTION_KEY` 与备份时不一致；没有停应用/恢复被中断；非 root 运行导致 `data/objects` 属主/解包失败；或拿旧部署 dump 直接喂给 `scripts/restore.sh` | 先 `scripts/restore.sh --backup backups/<UTC>`（默认只校验并打印计划）；再 `scripts/restore.sh --backup backups/<UTC> --apply --yes`（会自动安全备份、停/启 app 并做健康检查）；可用 `--db-only`、`--objects-only`、`--no-objects`、`--no-safety-backup`；恢复目标为 `./data/objects`（支持 `DATA_DIR` 覆盖），会自动清空目录、解包并 `chown -R 10001:101`；本地对象后端需 DB + `data/objects` 同一时间点；S3/R2 需另恢复桶；必须使用同一密钥；建议以 root 运行；失败先看日志、不要盲目重复 `--apply`。旧部署 dump 请手动 `pg_restore`（`scripts/restore.sh` 只接受本仓库 `scripts/backup.sh` 的 manifest 备份；旧版 manifest 的旧命名卷记录仍可识别） |
| 备份文件里找不到 `.env`/密钥 | 设计如此：备份脚本不包含 `.env`、`CREDENTIALS_ENCRYPTION_KEY`、`ADMIN_API_KEY`；整目录归档才包含它们 | 单独安全保存 `.env`/密钥；备份清单会提醒；丢失密钥后加密数据不可恢复；整目录归档需限制权限/加密保管 |

备份/恢复脚本行为：默认 `BACKUP_DIR=./backups`、数据目录 `DATA_DIR=./data`（对象目录 `DATA_DIR/objects`）、保留 14 天；`objects.tgz` 在宿主机用 `tar` 打包 `./data/objects`；先写临时目录校验后原子落盘；同一备份目录加锁（`backups/.lock`）防止并发备份/恢复；脚本 `umask 077`、建议以 root 运行。完整命令与选项详见[备份与恢复](./backup.md)；升级与回滚见[升级与回滚](./upgrade.md)；整目录迁移见 §3.11。

### 3.10 管理员登录与机器密钥

- 首个管理员用 `.env` 中的 `ADMIN_API_KEY`（请求头 `X-Admin-Key`）创建；确认登录正常后建议设 `ADMIN_API_KEY_ENABLED=false`，`/api/admin` 只接受管理员登录会话，机器密钥返回 401（这是预期行为）。
- 不打印密钥，检查机器密钥配置与是否生效：

```bash
grep '^ADMIN_API_KEY_ENABLED=' .env
docker compose exec app printenv ADMIN_API_KEY_ENABLED 2>/dev/null || true
ADMIN_API_KEY=$(grep '^ADMIN_API_KEY=' .env | cut -d= -f2-)
curl -sS -o /dev/null -w '%{http_code}\n' \
  -H "X-Admin-Key: $ADMIN_API_KEY" \
  "http://127.0.0.1:8002/api/admin/users?page=1&page_size=1"
```

  返回 `200` 表示机器密钥生效；`401` 表示已关闭或密钥不匹配；`403` 表示非管理员权限。`ADMIN_API_KEY_ENABLED=false` 时，请改用管理员登录会话访问管理接口。
- **临时开启/关闭**：编辑 `.env` → `./deploy.sh`（或 `docker compose up -d app`；外部数据库用 `docker compose up -d --no-deps app`）重建容器 → 验证后再改回。`docker compose restart app` 不会重新读取 `.env`。`ADMIN_API_KEY` 少于 16 个字符或为空时，Compose 会拒绝启动（`./deploy.sh` 会自动补全缺失/占位值，但不会覆盖已有真实密钥）。
- **忘记管理员密码**：临时开启机器密钥 → 重建容器 → 用 `X-Admin-Key` 创建新的管理员账号（或临时管理员）并登录 → 改回 `ADMIN_API_KEY_ENABLED=false` 重建。不要长期开启机器密钥；不要把 `ADMIN_API_KEY` 写进脚本/工单/截图。
- **401/403/429**：401 常见于会话过期（`SESSION_TTL` 默认 168h）、机器密钥关闭或令牌错误 → 重新登录；403 常见于普通用户访问管理接口；429 为登录失败/注册等限流（默认登录失败每邮箱 15 分钟 10 次、每 IP 50 次，可在 `/admin/registration` 调整），等待窗口后重试，并确认反代正确传递 `X-Forwarded-For`。

### 3.11 整目录迁移与数据目录

本部署不使用 Docker 命名卷，数据（`./data/postgres`、`./data/objects`）、配置（`.env`）与备份（`backups/`）都在部署目录内，停止服务后可整目录打包迁移。完整命令与注意见[升级与回滚 §整目录迁移](./upgrade.md#整目录迁移)，要点：

- **先停服务**：`docker compose down`（只移除容器/网络，`./data` 保留；不要加 `-v`）；运行中打包 `data/postgres` 可能得到不一致的数据库副本。
- **以 root 打包/解包**：`tar -czpf` 保留属主（`data/postgres` 如 `70:0`，`data/objects` 为 `10001:101`）；新主机 `tar -xzpf` 后运行 `./deploy.sh`。非 root 打包/解包导致属主变化时，启动前执行 `chown -R 10001:101 data/objects`（`./deploy.sh` 也会修正；`data/postgres` 由 Postgres 启动时修正）。
- **归档安全**：归档含 `.env`（数据库密码、`ADMIN_API_KEY`、`CREDENTIALS_ENCRYPTION_KEY`）与完整业务数据；限制权限（如 `chmod 600`）、加密保管，迁移后清理临时副本与旧归档。
- **端口/项目/路径**：`.env` 随目录带走（含 `APP_PORT`、`APP_BIND_IP`、`CODEX_WEB_UI_TAG`、`HSTS_MAX_AGE`）；新主机端口不同请先改 `.env`；同机迁移先停旧目录容器，或使用不同 `APP_PORT` 与 `COMPOSE_PROJECT_NAME`；目标主机需安装 Docker/Compose v2。
- **旧命名卷部署不适用**：私有 `docker-compose.prod.yml` 的 `codex-web-ui-prod_*` 或本仓库早期 `codex-web-ui_postgres_data`/`codex-web-ui_object_data` 的数据不在部署目录内，需先导出到 `./data/` 或 `pg_dump`/`pg_restore`，见[升级与回滚 §从自建部署迁移](./upgrade.md#从自建部署迁移)。
- **验证**：启动后检查 `/healthz`、管理员登录、账号可解密、`/admin/gateway` 真实聊天确认可用、附件/图片（`data/objects`）、邮件/支付（如启用）。如使用远程上游账号：确认 B/C 的 `/admin/users` 远程上游权限（v67→v68 合并后复核）与 v69「远程上游不使用套餐/订阅」设置/钱包余额、远程账号、验证状态与真实聊天正常；迁移后若 B/C 地址变化需在 A 更新并重新验证，链末端仍需连接 XYHELPER 接入点。如使用 Share 对接（v70）：确认 `/admin/share` 配置/APIAUTH 可用/套餐映射/最近同步/绑定进度；已绑定用户邮箱+密码/Share 登录与套餐到期正常；Share 不可达时邮箱+密码/本地功能正常；关停按 [Share 对接指南 §8](./share.md) 执行。 如使用远程上游文件/附件（v72）：确认 A 为 v72+、`/admin/accounts` 中远程账号的「支持文件接口（/v1/files）」开关与「不支持文件接口」徽标符合预期；关闭文件接口后普通聊天正常、带附件请求有本机 Codex 或其他支持账号兜底；已上传文件所属账号被关闭时 pinned 报错、重新开启后原文件映射可继续使用；修改开关未重置验证。如使用版本与更新（v71）：打开 `/admin/about` 确认当前版本/提交/迁移版本（当前 76）与检查状态；离线/内网可关闭自动检查；迁移后首次自动检查失败属正常（不影响功能）。如使用使用记录（v76）：打开 `/admin/usage` 核对使用记录/错误请求/用户排行 3 Tab、统计卡/趋势图、筛选/排序/分页、详情、CSV 导出与 chat/responses 提示词审计跳转（`/admin/content-audit` 带入筛选/提示）；确认无请求日志的用量记录仍显示 Tokens/费用/图片数但请求元数据不可用、API Key 仅来自请求日志、错误请求独立且受请求日志保留期限制；`/admin/request-logs` 页面/设置/数据不变；迁移 76 仅索引；如使用官方新版 Codex 图片生成（v75）：打开 `/admin/images` 确认隐藏图片模型 `gpt-image-2` 与策略（`/v1/models` 不展示、聊天不可选）；确认本地 Codex 账号健康 + `/admin/gateway` 的 CHATPROXY 可用；官方客户端按 `base_url`/API Key/actor 头配置后验证 `/v1/images/generations|edits`（或根别名）生成/编辑、图片客户端本地保存、应用不保存/无历史、日志无 prompt/base64、按张计费/0 张结算 0/失败释放、`/responses` 本地 `image_gen` 只按文本计费；反代需 ≥64 MiB/≥300 秒（真实官方客户端联调以发布记录为准）；如使用站点信息/品牌（v74）：打开 `/admin/site` 确认站点名称（升级时默认继承现有邮件发件人名称/新装 `Codex Web UI`）、短名称、LOGO/深色 LOGO/Favicon/页脚与 `/api/public/site`；核对登录/注册/公开分享/聊天侧栏/管理后台/浏览器标题/favicon/页脚与邮件 `{{site_name}}`（发件人显示名仍取邮件发件人名称）；其他已打开页面刷新/重新进入后生效；如使用邮件/发信（v73）：确认 `/admin/email` 发信服务提供商（默认 SMTP）/SMTP 配置与启用状态/模板/事件/Outbox 正常；如使用 Cloudflare Email Service（REST）：Account ID/只写 Token（Email Sending: Edit）/发件人已配置、域名 onboard、免费套餐目标地址已验证，先测试连接（仅 Token）再发送测试邮件（真实发信）；`CLOUDFLARE_EMAIL_API_BASE` 通常未设置（如设置须合法并随 `.env` 保留）。

### 3.12 远程 Codex Web UI 上游账号（链式，v67 起；v68 用户级权限；v69 套餐计费选项）

A（本部署）可把另一套 Codex Web UI 实例（B，推荐 v69+）作为远程上游账号，并链式转发到 C 等更下游；**最多 8 跳 Codex Web UI 远程转发**（透明反代不计），链末端必须连接 XYHELPER 接入点。 **v72 起远程账号可按账号设置「支持文件接口（/v1/files）」开关**（默认开启；关闭后不参与文件/附件/pin，普通聊天/图片/联网/工具/MCP 不变；本机 Codex 始终支持；链式每跳独立）；文件/附件相关错误、已上传文件/pinned 与故障切换见 §3.15。**v68 起远程上游权限改为用户级**：每跳使用对端用户的 API Key，且该跳管理员必须在 **`/admin/users`** 为所用 Key 的**所属用户**开启「允许作为远程上游」（该用户已有和未来新建的全部 Key 继承；`/admin/api-keys` 只读展示派生徽标，不再有按 Key 开关）；**v69 起可另设「远程上游不使用套餐/订阅」**：该用户作为远程上游的请求只扣余额、不消耗套餐/订阅，普通使用仍按套餐/订阅，余额不足会失败（402）；A 的 `/admin/gateway` 只服务本机 Codex 账号（纯远程/远程优先可保持未配置）。完整配置与规则见[上游接入点指南 §4](./upstream.md#4-远程-codex-web-ui-上游账号链式v67)。

| 现象 | 可能原因 | 处理 |
|---|---|---|
| 远程账号显示「待验证」/验证失败/不参与调度；健康条/`/healthz` 的 `error` 增加 | 未执行「验证接入点」；地址或 API Key 改过后未重验；B 的 Key 所属用户未在 `/admin/users` 开启「允许作为远程上游」；B/C 未升级到 v69+（v68 起用户级权限、v69 起套餐计费选项）；链末端未连接 XYHELPER 接入点、无可用 Codex 账号或额度/钱包不足；模型范围/网络问题 | 先「测试连接」确认地址/Key/用户权限；自下而上检查并验证（B 验证 C、A 验证 B）；确认 B 侧用户权限（`/admin/users`）、用户状态/余额/套餐/钱包、模型与末端接入点；修改地址/Key 后重新验证；未验证账号不参与调度，**不要靠重启解决** |
| 「测试连接」或「验证接入点」报「B 的该 API Key 所属用户未开启远程上游权限」（verify 末尾含「请在 B 的管理后台开启后重试」）/ B 返回 403「该用户未开启远程上游权限」 | B（或更下游）的 Key 所属用户未在 `/admin/users` 开启「允许作为远程上游」，或使用了普通客户端用户；若权限关闭在更下游，A 的测试连接只查 B 的 `/v1/models` 可能不覆盖下游而通过，整链验证会失败，错误文案可能仍以 B 指代被校验的对端；旧 v67 B 的旧文案「API Key 未开启远程上游权限」也会映射为同一提示 | 自下而上核对每一跳（B、C…）所用 Key 的所属用户是否在 `/admin/users` 开启「允许作为远程上游」；在对应下游开启用户权限或改用其他已开启用户的 Key；在 A 侧重试/重新验证；普通客户端使用同一用户 Key 不受影响；轮换 Key 无需重开用户权限。v69 未改变该 403/文案 |
| 测试连接报「B 的该 API Key 无效或已撤销」/「远程 API Key 无效、已撤销，或对应用户已被禁用」/「远程站点未开启 API Key 功能或无权访问」 | Key 错误/已撤销、B 用户被禁用、B 关闭了 API Key 功能或 Key 无权限 | 在 B 确认 API Key 功能开启、用户为 active、Key 有效；必要时生成新 Key 并在 A 更新远程账号后重新测试/验证 |
| 验证接入点报「B 的账户余额不足或额度已用尽」/「B 触发限流」/「B 地址不支持远程验证」/「B 服务暂时不可用（HTTP 5xx）」/「连接 B 的接入点失败」/「B 未通过 XYHELPER 接入点校验」 | 对端用户余额/套餐/钱包不足（开启「不使用套餐」时按钱包预占，套餐有额度也可能不足）；限流；地址路径/版本不对；B 或下游故障；网络不可达；链上某跳未正确连接 XYHELPER 接入点/末端无可用账号 | 按报错逐项检查 B/C 余额/套餐/钱包、限流/并发、地址（可带路径，末尾 `/v1` 自动去除，需 v69+；至少 v68+ 才支持用户级权限）、网络与各跳接入点/账号；修复后重试/重验 |
| 聊天报「当前没有可用的上游账号」或通用上游错误 | 链上某跳直接 401/402（Key 被撤销、用户被禁用、余额不足）使该跳账号异常/无可用账号，并可能以 5xx/无可用账号传到上层（上层冷却/错误）；429/5xx/网络；全部账号不可用 | 自下而上查看各跳 `/admin/accounts` 状态、用户余额、Key 状态与 `/admin/users` 权限、日志；修复后清除错误/冷却并自下而上重新验证；不要把上游不可用误判为 A 本机问题 |
| 运行中请求返回 403「该用户未开启远程上游权限」（旧 v67 B 为「API Key 未开启远程上游权限」） | B 或更下游关闭了所用 Key 所属用户的「允许作为远程上游」；关闭后该用户全部 Key 失效 | 403 会逐跳透传：不自动换号、不标错/冷却账号、不计 A 用量；在对应下游 `/admin/users` 重新开启该用户权限或改用其他已开启用户的 Key 后重试/验证即可（普通客户端不受影响；轮换 Key 无需重开用户权限）。v69 未改变该 403/文案 |
| 远程链反复失败/提示无可用上游账号，B 有套餐仍 402；或验证接入点提示「B 的账户余额不足或额度已用尽，请检查 B 的余额」 | B 用户开启「远程上游不使用套餐/订阅」且**钱包余额不足**（peer 请求只扣余额、不消耗套餐/订阅，所以套餐有额度也会 402）；或未开启时套餐 5 小时/7 天额度用尽/余额不足。A 把远程 402 标为账号异常/切换，用户可能看到「当前没有可用的上游账号」或通用错误；测试连接不扣费（不受影响） | 到 B 的 `/admin/users` 检查该用户的「不使用套餐」开关与钱包/套餐：给钱包充值/补足余额，或关闭「不使用套餐」改用套餐（若套餐有额度；新请求生效）；核对 B 钱包流水与用量；修复后在 A 侧重新验证/清除错误。开启「不使用套餐」后套餐限额不再限制 peer 流量，请监控钱包余额并控制充值 |
| 聊天报「当前没有支持该模型的上游账号」 | 远程账号模型范围不包含该模型，且没有其他可用账号；A 不会自动同步对端模型 | 调整 A 的远程账号模型范围（留空=全部）或在 B/C 配置对应模型；核对 A 的模型价格/用户可用模型；模型范围不匹配时不重试、不计费 |
| 提示「远程上游链路过深，请检查是否配置了循环上游」，或循环链请求失败/受限 | 配置了循环（如 A→B→A、B→C→B）或超过 8 跳；末端有可用 Codex 时可能在该处终止并有限成功，末端无可用 Codex 时通常返回链路过深，也可能表现为受限的通用上游错误 | **不要配置或依赖循环**；检查各跳远程账号指向并移除循环；超限/成环会在 8 跳内被拒绝或在末端终止；移除后清除可能的错误/冷却并自下而上重新验证 |
| 纯远程/远程优先时听写返回 503「当前没有可用的 Codex 账号，请稍后重试」 | 听写只使用本机 Codex 账号，远程账号不提供听写 | 属预期；需要听写时保留/恢复本机 Codex 账号（混合部署）；远程链不会处理听写请求 |
| 远程文件/附件上传失败 | 上传发起方（A 或 API Key 客户端）访问不到返回的上传地址；各跳访问不到其直接上游；文件保留期/上游过期；模型范围过窄；反代请求体/超时限制；**v72：所有远程账号关闭了文件接口且无本机 Codex 兜底（见 §3.15）** | 确认上传地址对发起方可达、各跳网络与直接上游可达；检查各跳文件保留期/对象存储与反代限制；多模型 + 附件建议模型范围留空；重试或重新上传；v72 文件接口错误见 §3.15 |
| 远程账号操作报「远程 Codex Web UI 账号不支持该操作」/「不支持该设置」 | 对远程账号执行了用量查询/重置卡/OAuth/重新授权/刷新凭据/额度自动暂停等仅本机 Codex 账号支持的操作 | 属预期；请到对应下游实例查看其 Codex 账号用量/授权；远程账号只支持测试/验证/编辑/清错/启停/删除等 |
| 远程链重复扣费/额度消耗异常 | 每跳向该跳 API Key 所属用户计费；验证、失败、重试、多级转发与工具调用多轮请求都会消耗各跳额度；跨跳不自动退款 | 按 A/B/C 各实例的用量、额度流水与请求日志分别核对；为远程上游使用专用用户/Key 并单独设限；避免无意义重试与循环链 |
| 远程链在透明反代/自定义网关后失败 | 中间层改写了鉴权信息、缓冲/改写了流式响应、拦截了 `upload_url`，或使用了未接入 XYHELPER 接入点的兼容网关/普通代理 | 透明反代须原样透传鉴权与流式响应；多级透明反代不计入 8 跳；从 A 容器检查到 B、B 到 C、末端到 XYHELPER 接入点的连通性；未接入接入点的兼容网关/其他代理不受支持，改用 v69+ Codex Web UI 实例 |

> 排查远程链请**自下而上**：末端 `/admin/gateway` 与 Codex 账号/余额 → 各跳 `/admin/users` 中 Key 所属用户的远程上游权限/计费选项（v68 权限、v69「不使用套餐」；该用户全部 Key 继承）与用户额度/套餐/钱包/限流 → 各跳 Key 有效性与远程账号验证状态 → 网络/透明反代 → A 的远程账号验证与真实聊天。远程账号显示「异常」时，修复原因后可清除错误/重新验证；修改地址或 API Key 会重置验证，需重新验证；Key 轮换无需重开用户权限/计费方式。详见[上游接入点指南 §4、§6](./upstream.md#4-远程-codex-web-ui-上游账号链式v67)与[管理后台配置指南](./admin.md)。

### 3.13 Share 对接（v70：使用码登录、首次绑定、套餐同步、结束对接）

完整配置、首次绑定、同步/转换、关停 runbook 与 FAQ 见 [Share 对接指南](./share.md)。常见症状：

| 现象 | 可能原因/处理 |
|---|---|
| 登录页无「Share 使用码」 | 对接未启用/未允许登录/已结束/Share 地址或 APIAUTH 或默认套餐未配置（`share_login_enabled=false`）；到 `/admin/share` 补齐并测试连接后启用；查看 `/api/auth/config`。 |
| 保存配置被拒 | 按提示：`请先填写 Share 地址`/`Share 地址必须为 http(s) URL`/`请先配置 Share APIAUTH`/`请先选择默认套餐映射`/`请先启用 Share 对接`/`同步间隔必须在 60 到 86400 秒之间`/`绑定邮箱必须验证时需要先启用邮件发送`/`所选套餐不存在`；改 Share 地址且旧地址有绑定需确认重置（`更改 Share 地址会重置现有对接关系，请确认后重试`；会删除旧绑定，见指南 §3.4）。 |
| 测试连接失败 | 核对 Share 地址/APIAUTH/网络/Share 管理接口；安全错误：`APIAUTH 校验失败，请检查 Share 的 APIAUTH 配置`、`无法连接 Share 服务，请检查地址与网络`、`Share 管理接口不可用，请确认 Share 已启用 API 对接`、`Share 返回数据异常，请确认 Share 版本`。 |
| Share 登录报 `Share 服务暂不可用，请稍后重试`（503） | Share 离线/APIAUTH 错误/接口异常；已绑定用户可先用邮箱+密码；修复 Share/APIAUTH 后重试/同步；长期离线按指南 §8.4 **离线结束对接**（不要用回滚 v69 代替）。 |
| 空使用码 / 无效使用码 / 已绑定但过期 / 记录被删除 | 空：401 `请输入 Share 使用码`；无效或不存在：401 `Share 使用码无效或已过期`；已绑定且记录仍在但到期：401 `Share 使用码已过期，请使用邮箱和密码登录`；已绑定用户的 Share 记录被删除/撤销：同样返回通用 `Share 使用码无效或已过期`（后台同步会标记撤销并取消 Share 同步套餐）；重复使用码：409 `Share 使用码对应多个用户，无法登录，请联系管理员`。 |
| 首次绑定失败 | 绑定票据 10 分钟/一次性：过期 → `绑定已过期，请重新使用 Share 使用码登录`；邮箱冲突 → 409 `该邮箱已被使用，请更换邮箱或直接登录已有账号`（不自动合并）；弱密码/验证码错误按提示；验证码发送失败/邮件未启用 → 检查 `/admin/email` 与发送队列（`required` 模式要求邮件已启用）；`当前无需邮箱验证码` = 票据未要求验证码；重复提交已绑定 → 409 `该 Share 账号已完成绑定，请直接登录`。 |
| 绑定/修改配置后「运行中」但不显示未绑定/进度 | 运行中且 Share 可达才实时列未绑定；Share 不可达时列表/导出失败（503）或仅本地绑定；检查 `share_reachable` 与测试连接。 |
| 同步 `partial`/`error` | Share 不可达/限流/单用户映射缺失/APIAUTH；查看最近同步错误与用户同步状态；修复后手动同步；一次失败不取消现有订阅、不判撤销（仅完整扫描缺失才判撤销）；映射缺失 503 `Share 对接套餐未配置，请联系管理员`。 |
| Share 同步套餐不能升级/自动续费/取消，或删除套餐被拒 | 设计限制（指南 §7.3）；购买本地套餐即转本地管理后可升级/自动续费；管理员取消被拒可停用账号或等 Share 到期；被 Share 引用的套餐先调整映射/覆盖再删。 |
| 未验证邮箱的 Share 用户不能忘记密码/邮箱验证码登录 | 未验证邮箱仅支持密码/Share 登录；管理员在 `/admin/users` 标记已验证（「Share 用户」徽标/未验证提示）；Share 账号允许未验证密码/Share 登录与已有会话。 |
| 结束对接报 409 `仍有 N 个 Share 用户未绑定，请确认后重试` | 运行中且 Share 可达且有未绑定；先通知绑定/导出 CSV；勾选确认后重试（`acknowledge_unbound=true`）；或 Share 离线时离线结束（不校验未绑定数，但无法再绑定）。 |
| 结束后仍尝试 Share 登录/找不到入口 | 预期：Share 登录入口隐藏、直接登录 403 `Share 对接已结束，请使用邮箱和密码登录`；已绑定用户用邮箱+密码；原 Share 同步套餐已转本地管理（保留到期/用量）；未绑定用户无本地账号（重新接入后再绑定）。 |
| 结束后原 Share 套餐变钱包/消失 | 检查结束摘要与订阅：仅生效/排期 Share 同步套餐被转换为本地管理员订阅；已过期/已取消历史不转换；到期/用量保留；若异常核对摘要/备份。 |
| 重新接入后 Share 套餐未立即恢复 | 转本地管理的套餐在本地生效/排期期间不被覆盖；本地订阅全部结束且 Share 有效后，下次同步/登录自动恢复；可手动同步确认。 |
| 改 Share 地址后旧用户无法 Share 登录/邮箱冲突 | 确认重置已删除旧绑定（剩余 Share 同步套餐已本地化保留、本地账号保留）；原用户用邮箱+密码；同邮箱再绑定 409；不保证恢复原关联；非必要不改地址，计划内关停用结束对接。 |
| 回滚 v69 后 Share 配置/登录/绑定消失 | 预期（迁移 70 down 删除 Share 表/列与账号来源标记；Share 同步套餐转本地管理员订阅；本地账号/密码保留）；优先结束对接而非回滚（指南 §10.3）。 |

### 3.14 版本与更新（v71）

完整说明见[升级与回滚 §3](./upgrade.md#3-版本与更新检查v71)与[管理后台配置指南](./admin.md#版本与更新adminabout)。常见症状：

| 现象 | 可能原因/处理 |
|---|---|
| 后台顶栏/`/admin/about` 显示 `dev` 或「无法比较」 | 镜像未注入构建元数据（本地 `go build`/自定义 Docker 构建）或当前为自定义/领先构建；页面仍会显示最新官方版本信息但不提示可更新，属正常；使用官方 `publish-ghcr.sh` 构建/发布镜像后可比较。 |
| 更新检查显示「检查失败」+ 错误码 | 服务器访问 GHCR 失败：`timeout`/检查超时（10 秒）、`network`/网络错误（DNS/网络/代理）、`http_status`/上游返回异常状态（GHCR 限流/5xx/源响应异常）、`invalid_response`/上游响应异常（manifest/config 无法解析/缺标签）、`source_invalid`/更新源无效；检查服务器出站/DNS/HTTPS 代理（遵循 `HTTPS_PROXY` 等标准 Go 代理变量）、稍后点「立即检查」；离线/内网可在 `/admin/about` 关闭自动检查。失败不会阻塞登录/聊天/管理，检查接口仍 HTTP 200 并在页面显示安全错误。 |
| 检查失败后横幅消失/不弹 | 设计如此：最近一次检查失败时保留上次最新信息但暂不弹横幅，避免用旧数据催升级；下次成功检查后恢复；`/admin/about` 仍显示上次最新版本与错误码。 |
| 有可用更新但看不到横幅 | 已忽略该版本（`/admin/about` 点「取消忽略」）；或最近检查失败；或自动检查关闭且尚未手动检查；或当前为 `uncomparable`；导航「版本」提示点只在可提示时显示。忽略状态存于服务端，所有管理员/浏览器一致；出现更新版本会重新提示。 |
| 想关闭自动检查/离线/内网 | `/admin/about` → 更新检查设置关闭「启用自动检查」；关闭后后台 worker 不再访问 GHCR，**手动「立即检查」仍可用**；失败只记录安全警告、不影响使用；已有最新信息/忽略状态保留。不会因关闭而停止核心功能。 |
| 自建/私有镜像源 | 默认只查官方公开 GHCR；自建/测试公开镜像源由运维在 `.env` 设 `UPDATE_CHECK_SOURCE`（格式 `http(s)://host[:port]/<owner>/<repo>`；非 loopback 必须 HTTPS；不可含凭据/查询参数/片段；不支持需认证的私有 registry；非法值**启动失败**）；改后 `./deploy.sh` 或 `docker compose up -d app`；后台不可编辑 URL，如源不可匿名读取请关闭自动检查/忽略提示。 |
| 启动失败并提示更新源非法 | `UPDATE_CHECK_SOURCE` 格式不对（缺 owner/repo、带凭据/query/fragment、非 loopback 用了 http 等）；按 3.3/升级文档修正 `.env` 为 `http(s)://host[:port]/<owner>/<repo>`（非 loopback 用 HTTPS）或留空回官方源后重建应用。 |
| 版本页提示「迁移版本落后」/迁移警告 | 当前二进制预期迁移版本（76）大于数据库已应用版本：`AUTO_MIGRATE=false`、迁移失败/未重启；看 `docker compose logs app`、`goose_db_version` 与磁盘/数据库连接；确认 `AUTO_MIGRATE=true` 后重建应用或按升级流程处理；版本页不会自动执行迁移。 |
| 升级后仍显示旧版本/没有更新提示 | 确认已拉取新镜像并重建（`docker compose images app`、镜像 tag）；页面每 5 分钟刷新，可点「立即检查」或刷新浏览器；比较基于当前运行二进制实时计算，不会因旧缓存误报；旧版本（< v71）没有 `/admin/about`，需升级后才有。 |
| 发现更新但想自动升级 | v71 只提示，不下载镜像、不重启、不修改 tag、不接入 watchtower；请按 `./deploy.sh --backup` 或固定 `CODEX_WEB_UI_TAG` 受控升级。watchtower 仍为独立可选组件（风险见升级文档），与更新检查互不替代。 |
| 多实例共享同一数据库时自动检查/提示不一致 | 每个实例各自运行后台检查 worker（单实例假设）；更新检查设置/忽略版本/最近结果共享同一数据库，但各实例按自身运行版本计算提示；本部署不提供多实例/HA 协调，生产按单实例使用。 |
| 回滚到 v70 后版本页/横幅消失 | 预期：v70 无该页面；迁移 71 仅新增更新检查设置，v70 不读取，通常无需回滚数据库；忽略/检查设置保留但不生效。 |

### 3.15 远程上游文件接口开关（v72）

v72 只新增远程账号「支持文件接口（/v1/files）」开关（默认开启；本机 Codex 始终支持；其他能力无开关、默认按上游支持处理）；完整说明见[上游接入点指南 §4.5](./upstream.md#45-文件接口开关v72)与[管理后台配置指南](./admin.md#codex-账号adminaccounts)。

| 现象 | 可能原因/处理 |
|---|---|
| 文件/附件报 400 `当前没有支持文件接口的上游账号` | 没有任何可用账号支持文件接口：全部远程账号关闭了「支持文件接口」、无可用本机 Codex，或支持文件接口的账号均未验证/停用/异常/冷却/不可调度；纯远程且无 CHATPROXY 时同样会出现。到 `/admin/accounts` 检查本机 Codex 与远程账号开关/状态，开启至少一个支持文件接口的账号（本机 Codex 始终支持）后重试；该错误不调用上游、不写用量、不改账号状态。若存在支持文件接口的账号但暂时不可用（冷却/并发/故障），会显示既有「当前没有可用的上游账号」/上游 502，不会误报文件能力错误。 |
| 原生文件引用/完成报 400 `文件所属的上游账号不支持文件接口，请重新上传或联系管理员`（pinned） | 该已上传文件所属的远程账号随后被关闭了文件接口；原生 `/v1/responses` 引用该文件或 `/v1/files/{id}/uploaded` 不切账号，直接报此错误（不改账号状态/验证/文件映射）。重新开启该账号文件接口（原文件映射可继续使用，无需重新验证）或重新上传到支持文件接口的账号/本机 Codex；聊天附件会尝试故障切换重传，无支持账号时返回「当前没有支持文件接口的上游账号」。 |
| 保存远程账号/接口报 400 `文件接口开关不合法`；对 Codex 账号提交报「该账号不是远程 Codex Web UI 账号」 | 文件接口开关只接受布尔值（非布尔/错误 JSON 类型非法）；管理页面开关正常不会触发，API/脚本请传布尔值（添加省略=默认开启、编辑省略=保持）；本机 Codex 恒支持、不可设置该开关。修正请求或使用管理页面。 |
| 关闭文件接口后带附件失败、普通聊天正常 | 预期：关闭只排除该账号参与文件/附件/pin，普通聊天/无文件/无 pin 的 Responses（含图片/联网/工具/MCP）仍走该账号；带附件请求改选其他支持文件接口账号，无可用则报「当前没有支持文件接口的上游账号」。保留至少一个支持文件接口的账号（本机 Codex 或其他远程账号）或在 A 侧开启该账号开关。 |
| 已上传文件在关闭开关后失败/重新开启能否恢复 | 见上：原生 pinned 报「文件所属的上游账号不支持文件接口…」；聊天附件尝试故障切换重传；重新开启开关后**原文件映射可继续使用**，无需重新上传或重新验证。 |
| 链式（A→B→C）文件失败/某跳配置 | 每跳独立：A 的远程 B 账号开关只控制 A 是否向 B 发 `/v1/files` 请求；B 按自己的账号池/各远程账号开关继续转发 C。按端到端文件支持情况配置 A 侧（B 实际无法转发文件时关闭 A 侧 B 账号的文件接口）；B/C 无需为文件接口开关升级；逐跳检查文件接口开关、账号状态、版本与末端账号。 |
| 修改「支持文件接口」后验证状态被重置？ | 不应重置：仅改名称/备注/模型范围/文件接口开关/优先级/并发/可调度/启停保留验证；修改上游地址或对端 API Key 仍会清除验证并需重验。若验证被重置，请核对是否同时修改了地址/Key。 |
| 回滚到 v71 后开关/徽标消失、远程账号都支持文件 | 预期：v71 不读取该开关；迁移 72 为纯新增，v71 可在迁移 72 库上运行（通常无需回滚数据库；可选手工迁移 72 down，已关闭的开关信息丢失）；回滚后所有远程账号按支持文件处理。 |

### 3.16 Cloudflare Email Service 发信（v73）

v73 起 `/admin/email`「发信服务」可在 **SMTP（默认）** 与 **Cloudflare Email Service（REST）** 间选择；SMTP 配置/行为与既有版本一致。Cloudflare 侧为 Beta（接口/错误码以 2026-12 官方文档为准），本部署**未用真实 Cloudflare 凭据在 CI/生产验证发信**（协议/错误映射由本地 fake API/E2E 验证）；真实账户需管理员配置后以「发送测试邮件」与 Cloudflare Activity log/Outbox 为准。完整说明见[管理后台配置指南 §邮件与通知](./admin.md#邮件与通知adminemail)。

#### 配置/校验与测试

| 现象 | 可能原因/处理 |
|---|---|
| 保存报 `邮件服务类型必须为 smtp 或 cloudflare` | 服务提供商非法；仅支持 `SMTP` 或 `Cloudflare Email Service`；旧客户端/脚本不传服务提供商时按 SMTP 处理 |
| 保存报 `Cloudflare Account ID 不能为空` / `Cloudflare Account ID 格式不正确` | Cloudflare 模式启用时必填；Account ID 须为 32 位十六进制（去空白、转小写）；在 Cloudflare 控制台账户首页/URL 获取 |
| 保存报 `Cloudflare API Token 不能为空` / `Cloudflare API Token 格式不正确` / `Cloudflare API Token 不能超过 4096 个字符` / `Cloudflare API Token 无法解密，请重新填写` | Token 只写：未配置且启用、含空白/控制字符/超长、旧密文无法解密都会报错；重新填写或清除后保存；不要更换 `CREDENTIALS_ENCRYPTION_KEY`（更换会使已存 Token/SMTP 密码/Outbox 正文不可解密） |
| 「测试连接」通过但「发送测试邮件」失败 | 预期：Cloudflare 模式「测试连接」只校验 Token 是否有效（账户级 Token 校验，401/403 时回退用户级校验），**不校验发信权限/域名 onboard/目标地址/额度、不发信**；「发送测试邮件」按当前提供商真实发信并暴露 403/10102、403/10204、403/10208、429/10004 等；配置/切换后先测试连接再发送测试邮件 |
| 测试连接报 `Cloudflare 连接校验失败：Cloudflare API Token 无效或已过期` 等 | Token 过期/撤销/错误、账号不匹配、网络/代理/超时；确认 Account ID 与 Token 归属同一账户、Token 有效；测试连接仅验证 Token 自身，不验证发信权限/域名/套餐；检查出站到 `api.cloudflare.com`（或 `CLOUDFLARE_EMAIL_API_BASE` 指定地址）与代理 |
| 保存后启用邮件失败/仍提示未启用 | 启用要求**当前提供商**完整：Cloudflare 需 Account ID + 发件人 + Public Base URL + 已存且可解密的 Token；SMTP 需 host + 发件人 + Public Base URL + 用户名/密码配对（或既有免认证配置）；禁用时可保存不完整配置，但不会发信 |
| 旧客户端/脚本保存后服务提供商变为 SMTP | v73 保存为全量替换；请求不传服务提供商时按 `smtp` 处理（兼容）；请显式传 `cloudflare`（UI 选择 Cloudflare Email Service 即会发送） |

#### Cloudflare 发信错误与安全文案（管理员可见；不会原样回显 Cloudflare 响应体）

| HTTP / code | 安全文案 | 处理 |
|---|---|---|
| 400 / 10001 | `Cloudflare 邮件请求格式不正确` | 应用侧请求异常/版本不匹配；查看 app 日志，勿修改请求体绕过 |
| 400 / 10200 | `邮件超过 Cloudflare 大小限制` | 附件/内容过大；本应用无附件、模板通常远小于限制 |
| 400 / 10201、10202 | `Cloudflare 邮件请求无效` | 请求无效；检查收件人/发件人格式 |
| 400 / 10205 | `收件人或发件人被 Cloudflare 抑制` | 检查地址或 Cloudflare 抑制名单；此类失败不自动重试 |
| 401 / 10101 | `Cloudflare API Token 无效或已过期` | 重新创建/填写 Token；测试连接可辅助确认 |
| 401 / 10103 | `Cloudflare API Token 类型不适用于该接口` | 使用具备 Email Sending: Edit 的 API Token（账户级推荐/用户级亦可） |
| 403 / 10102 | `Cloudflare API Token 缺少发信权限（需要 Email Sending: Edit）` | 为 Token 授予 **Email Sending: Edit** 后重试 |
| 403 / 10105 | `Cloudflare 账户未开通 Email Service 发信` | 在 Cloudflare 控制台开通 Email Service |
| 403 / 10203 | `Cloudflare 已对该域名或账户禁用了发信` | 检查 Cloudflare 账户/域名发信状态 |
| 403 / 10204 | `发件人域名未在 Cloudflare Email Service 中配置（需先完成域名 onboard）` | 完成 Email Sending 域名 onboard（添加 MX/SPF/DKIM/DMARC 并等待生效）；确认 Token 属发信域名所在账户 |
| 403 / 10207 | `Cloudflare 账户的发信已被暂停` | 检查 Cloudflare 账户状态/账单/风控 |
| 403 / 10208 | `当前 Cloudflare 套餐仅允许发送到已验证的目标地址` | 免费套餐：在 Cloudflare 添加 Verified Destination Addresses；或升级 Workers 套餐 |
| 404 / 10000 | `Cloudflare 资源不存在（请检查 Account ID）` | 核对 Account ID 与 Token 所属账户 |
| 409 / 10206 | `Cloudflare Email Service 尚未就绪，请稍后重试` | 域名 onboard 仍在进行/服务未就绪；可重试（自动退避） |
| 429 / 10004 | `Cloudflare 触发限流，请稍后重试` | 达到每日额度/突发限流；自动退避重试；在 Cloudflare 查看/申请额度 |
| 500 / 10002 | `Cloudflare 服务暂时不可用` | 自动重试；持续失败联系 Cloudflare |
| 500 / 10003 | `Cloudflare 服务暂不支持该操作` | 自动重试；检查 Cloudflare Beta 接口/操作支持 |
| 503 / 10100 | `Cloudflare 认证服务暂时不可用` | 自动重试 |
| 网络/超时/响应异常 | `无法连接 Cloudflare API` / `Cloudflare API 请求超时` / `Cloudflare API 返回数据异常` | 自动重试；检查出站网络/DNS/代理/API 基础地址；`CLOUDFLARE_EMAIL_API_BASE` 仅运维 bootstrap 设置（默认官方，非法启动失败） |
| 其他 HTTP | `Cloudflare API 请求失败（HTTP <status>）`（有 code 时附 `，代码 <code>`） | 按 HTTP 状态与 Cloudflare 文档排查；自动重试取决于状态分类（见下） |
| 200 收件人结果 | `收件人被 Cloudflare 永久拒收` / `收件人被 Cloudflare 抑制` | 收件人仅在 permanent_bounces/suppressed_recipients 且不在 delivered/queued 时失败；**不自动重试**；核对地址/抑制名单 |

#### Outbox 重试与手动处理

- **自动重试（可重试）**：`409/10206`、`429/10004`、`500/10002`、`500/10003`、`503/10100`、网络/超时/响应异常，按 Outbox 退避重试（受最大重试次数/每分钟发送上限约束）；SMTP 失败保持既有全部重试行为。
- **不自动重试（failed）**：`400`、`401`、`403`、`404`、永久退信/收件人被抑制、配置不完整/Token 无法解密；`400/401/403/404` 与配置类需管理员修复后，在 `/admin/email` 队列**手动重试**；永久退信/抑制通常需修正收件人/抑制名单后重发。
- **切换提供商**：不清空另一套配置/凭据；已入队未发送/重试中的邮件按**发送时当前提供商**发出；切换后请按实际配置核对/手动重试失败行；`notifications_since` 不重置（不会补发历史通知）。
- **安全**：Token 绝不写入日志/错误/Outbox/API 响应（只显示掩码/是否已配置）；错误只保存上表安全文案；不保存 Authorization 或 Cloudflare 原始响应体；Cloudflare 200 仅表示接受，不保证最终送达；成功时 Outbox 记录 `message_id`（若有）。
- **SMTP 替代路径（Cloudflare SMTP）**：继续使用 SMTP 模式，主机 `smtp.mx.cloudflare.net`、端口 `465`、加密 `tls`、用户名 `api_token`、密码为 Cloudflare API Token；Cloudflare 仅支持 465 隐式 TLS + AUTH PLAIN/LOGIN，不支持 587/STARTTLS；此路径不依赖 v73 Cloudflare REST 字段；本部署既有 SMTP 发送器已覆盖隐式 TLS/PLAIN/LOGIN，但**未用真实 Cloudflare 账户验证该路径**。错误处理/重试按 SMTP 既有规则（全部重试），不套用 Cloudflare REST 错误码/非重试分类。
- **边界**：单收件人、无 CC/BCC/附件/自定义 Header；Cloudflare 单邮件限制（收件人合计 ≤50、主题 ≤998 字符、总大小 ≤25 MiB）以官方为准；本应用不自动配置域名/DNS/DKIM/SPF/DMARC、抑制名单、目标地址验证、额度，也不做 Workers binding/Email Routing/自动 provider fallback；免费套餐目标地址限制、域名 onboard、Token 权限均需在 Cloudflare 侧配置。
- **回滚 v72**：回滚前先在 `/admin/email` 切回 SMTP 并配置/验证 SMTP（v72 忽略 Cloudflare 配置、按 SMTP 字段发送，否则邮件可能不可用）；迁移 73 可保持向前（v72 不读取新列）；如执行迁移 73 Down 会删除 Cloudflare 配置（服务提供商/Account ID/Token），SMTP 配置保留；详见[升级与回滚](./upgrade.md)。

### 3.17 站点信息与品牌（v74）

v74 起 `/admin/site`「站点信息」可自定义站点名称/短名称/描述、LOGO（亮/暗）、Favicon、页脚文本与链接；默认保持 `Codex Web UI`/`Codex`/内置图标/默认 `/favicon.svg`/空页脚；单实例全局、仅管理员可改；无新增环境变量；品牌文本与图片存数据库并随数据库备份。完整字段/限制见[管理后台配置指南 §站点信息](./admin.md#站点信息adminsite)。

| 现象 | 可能原因/处理 |
|---|---|
| 保存报错（站点名称/短名称/描述/页脚/链接） | 按提示修正：名称 1–60、短名称 1–24、描述 ≤200、页脚文本 ≤500、链接 ≤5 条（名称 ≤40、地址 ≤500）；名称/短名/描述/链接名称/地址为单行（不允许换行/控制字符），页脚文本允许换行；链接仅允许 `http(s)://`（需主机）、`mailto:`、`tel:`、站内单 `/`（禁止 `//`、`javascript:`、`data:`、`file:` 等）；错误如 `站点名称不能为空`、`站点名称不能超过 60 个字符`、`站点名称不能包含换行或控制字符`、`站点短名称不能为空`、`站点短名称不能超过 24 个字符`、`页脚内容不能超过 500 个字符`、`页脚链接不能超过 5 个`、`页脚链接名称不能为空`、`页脚链接地址格式不正确`；`请求参数不合法` 表示 JSON 类型/结构错误 |
| LOGO/深色 LOGO/Favicon 上传失败 | 仅接受：LOGO/深色 LOGO **PNG/JPEG/WebP ≤1 MiB**；Favicon **PNG/ICO ≤256 KiB**；服务端按文件魔数识别，拒绝 **SVG**、空文件、错误类型/MIME、超限（超限 413）；常见安全错误：`Logo 图片不能超过 1 MiB`、`深色 Logo 图片不能超过 1 MiB`、`Favicon 不能超过 256 KiB`、`Logo 必须为 PNG、JPEG 或 WebP 图片`、`深色 Logo 必须为 PNG、JPEG 或 WebP 图片`、`Favicon 必须为 PNG 或 ICO 图片`、`图片内容为空`、`站点资源类型不正确`；上传失败不会破坏已保存资源；不支持裁剪/压缩/转码/SVG/外部 URL，请先用图片工具处理合适尺寸/透明底后上传 |
| 改了 LOGO/Favicon/名称但页面没变 | 当前管理标签页在保存/上传/删除/重置后立即刷新；**其他已打开页面/标签页需刷新或重新进入**（无 WebSocket/SSE 推送）；浏览器/反代/Service Worker 可能缓存旧 LOGO/Favicon——强制刷新或清缓存；资源 URL 通过 `?v=<revision>` 缓存破坏（仅当前 revision 长期缓存，旧 `?v` 回退 no-cache）；确认保存成功且 revision 递增；确认访问的是当前部署域名/未回滚到 v73 |
| Favicon 仍是默认 `/favicon.svg` 或旧图标 | 未上传自定义 Favicon 时使用默认 `/favicon.svg`；上传后为 PNG/ICO 并带 `?v=<revision>`；浏览器对 favicon 缓存较强，请强制刷新/清站点数据/新开无痕窗口；确认上传成功（页面预览显示新图标）且未点「恢复默认并清除资源」 |
| 页脚不显示/链接点击异常 | 页脚文本/链接为空时不显示自定义页脚（聊天侧栏仅在配置了自定义页脚时显示紧凑版，收起 rail 不显示；404/403/公开分享/认证页/管理后台底部按配置显示）；外链仅 `http(s)` 且新窗口 `noopener noreferrer`，站内链接仅单 `/...`（`//...` 会被拒绝）；页脚为纯文本，不解析 HTML，内容按文本转义显示；「恢复默认并清除资源」会清空页脚与链接 |
| 登录页/公开分享/浏览器标题品牌不对 | 站点名称用于认证页品牌与基础标题；聊天/公开分享页标题为 `标题 · 短名称`；模型/产品名（Codex 账号、询问 Codex、Codex Desktop 等）不会随品牌变化；其他已打开页面需刷新；若刚修改站点名称，邮件/页面新请求生效，旧页面刷新后生效 |
| 邮件 `{{site_name}}` 与站点名称/发件人名称不一致 | 优先级：**站点名称 → 邮件「发件人名称」→ `Codex Web UI`**；`发件人名称`仅作为发件人显示名，不会覆盖站点名称；升级 v74 时站点名称默认继承升级时的发件人名称（之后两者独立）；预览/测试发送/通知/Share 模板统一；品牌查询失败/为空回退发件人名称/默认值，不阻塞发信；已入队邮件按入队时渲染内容发出；修改后请发送测试邮件核对主题/正文 |
| 上传/保存后公开接口/资源行为 | `GET /api/public/site` 无鉴权、no-cache + ETag/304，仅返回品牌文本/图片 URL/revision，不含更新者/内部路径；`/api/public/site/logo`、`/logo-dark`、`/favicon` 无资源 404；自定义资源带 `?v=<revision>`；管理接口仅管理员（匿名 401、普通用户 403）；不暴露图片字节/路径；「恢复默认并清除资源」后旧资源 URL 立即 404、revision 递增；重建/恢复数据库后按 revision 生效 |
| 回滚到 v73 后品牌/页脚/邮件站名变化 | 预期：v73 忽略站点信息——页面回退 `Codex Web UI`/`Codex`/内置图标/默认 favicon、无自定义页脚；邮件 `{{site_name}}` 回退发件人名称/`Codex Web UI`；品牌文本与图片仍保留在 DB（未执行迁移 74 down 时再升级 v74 会恢复）；迁移 74 可保持向前；如手工 down 74 会删除品牌文本与图片，SMTP/Cloudflare 等配置保留；回滚前备份数据库（品牌资产随 DB） |
| 品牌/页脚显示疑似 HTML 或脚本被执行 | 预期：所有品牌文本/描述/页脚文本与链接名称按纯文本渲染并转义，不解析 HTML/CSS/JS；页脚链接仅白名单 scheme；如仍见异常，检查是否被反代/自定义主题/旧缓存注入，抓取 `/api/public/site` 与页面源码核对；不要尝试通过输入 HTML 实现富文本（不支持） |

### 3.18 官方新版 Codex 图片生成（Images API，v75）

v75 新增官方新版 Codex 客户端链路：客户端在 `/responses` 声明本地 `image_gen.imagegen` 工具后，调用 `POST /v1/images/generations`、`POST /v1/images/edits`（根别名 `POST /images/generations`、`POST /images/edits`）；图片由客户端从 JSON 响应取用并本地保存，本应用不保存图片/不写聊天图片库/不展示历史。图片上游二选一：**无任何远程账号开启「支持 Images API」时**，使用本地 Codex 账号经 `/admin/gateway` 配置的 **CHATPROXY**；**有任一远程账号开启「支持 Images API（/v1/images）」时**，图片**只**从已标记远程 Codex Web UI 上游账号调度（需已验证/可调度；对端须实现 Images API 并通过应用的远程上游信任校验；无可用 → 503、不回退本地；取消全部标记恢复本地）。仅支持官方 Codex JSON Images API；**与网页聊天/原始 `/v1/responses` 的图片生成是两条路径**。无新增环境变量/管理页。完整说明、客户端配置、远程开关与部署/回滚顺序见 [README 官方新版 Codex 图片生成](../../README.md#官方新版-codex-图片生成v75)、[远程账号图片开关](../../README.md#远程账号图片开关v75) 与[管理后台配置指南 §图片生成](./admin.md#图片生成adminimages)。

| 现象 | 可能原因/处理 |
|---|---|
| 官方新版 Codex 生图/编辑返回 404 | ① 部署仍是 v74 或更早（无 `/v1/images/*`）：升级到 v75；② 反代未把 `/v1/images/...` 或根别名 `/images/...` 转发到应用（只转发 `/v1/` 或交给静态站点）；③ 客户端 `base_url` 未指向本部署；④ 客户端调用路径/方法不是 `POST /v1/images/generations|edits`（或 `/images/...`）。确认 `/admin/about` 为 v75；确认反代与客户端配置；网页聊天/旧 `/v1/responses` 图片不受影响。若错误文案是 `图片上游接口不可用`（上游 404），表示本地 CHATPROXY 或远程上游对端未实现 Images API 路径：检查本地 CHATPROXY 版本/配置或远程上游对端是否已升级到支持 Images API 的版本（远端 404 不会回退本地） |
| 官方客户端没有 `image_gen` 工具、不调用 Images API | 官方客户端只有在 provider 允许 actor 授权并满足账号/套餐/model 等条件时才暴露本地 `image_gen`；在客户端 provider 配置 `http_headers = { "x-openai-actor-authorization" = "local-image-extension" }`（或官方等价配置）并开启 `[features] image_generation = true`；确认 `/v1/responses` 请求 `tools` 含 `namespace image_gen`；确认使用用户 API Key/会话且 API Key 功能已开启；Free 套餐等客户端限制以官方客户端为准；`x-openai-actor-authorization` 是客户端静态标记，不是 API Key/不写日志/不用于认证 |
| `/v1/images/*` 返回 401 | 分两类：① 用户侧未带有效会话/API Key、API Key 被撤销/用户被禁用/API Key 功能未开启（文案如 `登录状态已失效，请重新登录`）；管理员无特殊图片权限，用有效用户 API Key 或会话重试；② 上游侧 401 `图片上游账号鉴权失败`：本地 Codex 账号凭据/状态或远程账号 Key/对端鉴权异常，检查 `/admin/accounts` 账号健康/凭据与对端配置；此时不是你的用户 API Key 无效 |
| `/v1/images/*` 返回 403 | 分三类：① `image_generation_not_allowed`：`/admin/images` 中 `gpt-image-2` 或全局/用户图片生成策略关闭；按 **用户 > 模型 > 全局 > 系统默认**（`/admin/settings` 图片生成开关）开启；用户/全局显式覆盖可开启；**聊天模型上的图片开关只控制网页聊天/原始 `/v1/responses`，不拦截官方本地 `image_gen`，但全局/用户关闭仍阻止**；策略在并发/预占/上游之前判定，不产生预占/上游；② `账号已被禁用`：用户被禁用，联系管理员恢复；③ 上游 403 `图片生成请求被图片上游拒绝`：本地/远程上游账号权限/套餐/策略拒绝，检查账号、远程上游对端与上游策略（不泄露上游响应体） |
| `/v1/images/*` 返回 503 | 分两种情况：① **有远程账号开启「支持 Images API（/v1/images）」**：图片只走已标记远程账号，当前没有已验证/可调度的已标记账号即 503 `当前没有可用的远程图片上游`，**不回退本地**；检查已标记账号是否已验证/未暂停/允许调度、远程上游对端是否已升级到支持 Images API 与远程上游信任校验的版本；如要恢复本地生图，**在 `/admin/accounts` 取消全部远程账号的 Images 开关**（立即恢复本地路径）；② **没有任何远程图片标记**（文案 `当前没有可用的本地 Codex 图片上游`）：部署没有可调度的**本地 Codex 账号**（`/admin/accounts` 本机导入/授权），或 `/admin/gateway` 的 **CHATPROXY** 未配置/不可用；未标记远程账号不参与，不能替代；另：上游自身 503 的文案是 `图片上游服务暂时不可用`，不是“无可用上游”；导入/恢复本地账号、检查账号健康/冷却、CHATPROXY 与出站连通后重试。两种路径的 503 均无预占/无上游；文本聊天与远程 Responses 链不受影响 |
| 远程账号开启「支持 Images API」报错/不生效 | 开关位于 `/admin/accounts` 远程账号弹窗 **「支持 Images API（/v1/images）」**（默认关闭；仅远程 Codex Web UI 账号可设；本地 Codex 账号误传报 `该账号不是远程 Codex Web UI 账号`；严格布尔校验，非法值报 `图片接口开关不合法`）；开启后列表显示 **「支持图片接口」** 徽标；切换开关不重置接入点验证（修改地址/API Key 仍会重置）；「验证接入点」**只测试 Responses，不验证 Images API 可用性**；开启后若存在任一标记，全部图片请求只走已标记远程账号（不再走本地）；如标记后未生效/仍走本地，确认开关已保存、账号未删除且列表徽标显示；如要恢复本地，取消全部标记并确认无剩余标记 |
| 远程图片请求被拒绝/信任校验未通过/直连第三方端点不可用 | 安全文案 502 `图片上游响应校验失败`；已标记远程账号的 2xx 图片响应必须通过应用的远程上游信任校验；缺失/无效校验会被应用拒绝（不结算、释放预占、安全错误）；**不提供直连第三方图片服务的配置**；未实现 Images API 或未通过远程上游信任校验的直连第三方/通用 Images 上游会被拒绝；请仅将开启 Images 的远程账号指向实现 Images API 的远程上游对端，并确认远程上游对端已部署/升级到支持 Images API 与远程上游信任校验的版本；多跳链中间实例也需为 v75 并支持图片/远程上游信任校验/转发（当前以直接远程→受支持的远程上游对端为主）；接入点验证成功不代表图片路径可用；不自动重试/不换号/不回退本地 |
| 远程图片与本地 Codex 的切换/部署与回滚顺序 | 选择规则：有任一远程标记 → 只走已标记远程（不可用 503、不回退本地）；无标记 → 本地 Codex + CHATPROXY；取消全部标记立即恢复本地。**部署顺序**：先部署/升级受支持的远程上游对端（实现 Images API 并通过远程上游信任校验）→ 再部署本应用 v75 → 最后打开远程账号的 Images 开关；用测试账号/小请求分别验证文本与图片路径。**回滚顺序**：回滚远程上游对端前先在 `/admin/accounts` 取消全部远程图片标记（或回滚本应用），否则已标记远程不可用会持续 503 且不回退本地；回滚 v74 后 `/v1/images/*` 404，文本与旧图片生成/远程 Responses 链正常；迁移 75 可保持向前（v74 忽略远程标记）；手工迁移 75 Down 会删除远程图片标记与隐藏模型/价格种子（改过价格/策略需评估） |
| 返回 400：`当前仅支持 gpt-image-2 图片模型` / `prompt 不能为空` / `当前仅支持单张图片请求` / `images 不能为空` / `请求参数不合法` | 按提示修正：`model` 仅 `gpt-image-2`；`prompt` 非空字符串；`n` 缺省或 1（不支持多图）；编辑 `images` 必须为非空数组；畸形/类型错误 JSON 返回 `请求参数不合法`；其余字段原样透传；官方客户端当前固定 `gpt-image-2`，不要改用其他模型名 |
| 返回 415 `仅支持 JSON 请求` | 本接口仅支持官方 Codex JSON Images；不接受 multipart/表单/非 JSON；编辑请用 `images` 数组（不是文件上传表单）；检查客户端/反代是否改写 Content-Type 或请求体 |
| 返回 413（请求/响应过大） | 文案 `请求体不能超过 64 MiB`；应用请求/响应上限 **64 MiB**；图片编辑的 `images` base64 可能较大；反代 `client_max_body_size` 需 **≥64m**（默认/示例 40m 可能先被反代拒绝），并确认反代未二次限制响应大小；减小图片/压缩后重试；区分反代 413 与应用 413 |
| 返回 402 | 分两类：① 用户侧 402（`可用额度不足，无法预占本次请求预计费用`、`5 小时套餐额度已用尽，请稍后再试`、`7 天套餐额度已用尽，请稍后再试`、`当前套餐不可用，请检查套餐状态`）：按现有计费规则充值/调整额度/套餐（`/admin/users`、`/admin/plans`、`/admin/payments`）；图片按张固定价（`/admin/settings` 单张价格，默认 `$0.05`/张）；开启图片生成时价格必须 > 0；API Key 用户沿用其用户钱包/套餐/额度；② 上游 402 `图片上游账号额度不足`：本地/远程上游账号余额不足，检查 `/admin/accounts` 账号/对端上游额度；不是用户自身余额问题 |
| 返回 429 | 两类：用户并发槽占满（长耗时图片生成占用现有用户并发槽，最长 300 秒；既有并发 429 形状）或上游限流 `图片生成请求过于频繁，请稍后重试`（本地/远程对端）；等待后重试或调整用户并发/账号容量/上游限额；**本地与远程路径均不自动重试/不换号/不回退本地**，避免重复生成/重复计费；区别于 402 余额不足 |
| 返回 502/503（上游/本地或远程图片通道异常） | 安全文案：上游 503 `图片上游服务暂时不可用`；上游 5xx/异常 502 `图片上游服务暂时不可用`；无效响应 502 `图片上游返回了无效响应`；远程上游信任校验失败 502 `图片上游响应校验失败`；本地/远程无可用上游 503 `当前没有可用的本地 Codex 图片上游` / `当前没有可用的远程图片上游`。上游、本地 Codex 或已标记远程图片通道异常；本地路径检查 `/admin/accounts` 账号健康/冷却、`/admin/gateway` CHATPROXY、出站网络与反代；远程路径检查已标记远程账号状态、远程上游对端升级与信任校验、链/网络；上游 401/402/429/5xx 会被记录账号错误/冷却并直接返回安全错误（不泄露上游响应体/URL/凭据）；若 503 按上一行区分“已标记远程不可用/无本地图片上游”；不自动重试/不换号/不回退本地 |
| 返回 504（超时） | 文案 `图片生成超时，请稍后重试`；应用上游超时固定 **300 秒**（本地与远程路径均适用；上游 504/408 也映射此文案）；超时已释放预占（不结算），但上游可能已生成/产生成本；反代读/写超时需 **≥300s**（否则反代先 504）；**不自动重试/不换号/不回退本地**，确认无重复请求后再手动重试；检查上游、远程上游对端、账号健康与网络 |
| 生成成功但应用里看不到图片/图片历史 | **预期**：v75 Images API 不保存图片、不写聊天图片库、不在应用内展示；图片由官方客户端从 JSON 响应中取出并本地保存；应用只在请求日志记安全元数据（路径、用户/API Key ID、模型、状态、耗时、图片数、账号 ID），**不记录 prompt、图片 base64、`images` 引用正文、Authorization/API Key**，所以日志也看不到 prompt/图片；计费/用量可在 `/admin/users`、usage/ledger 查看（模型 `gpt-image-2`、`image_count`/`image_cost`，0 张结算 0） |
| 计费/预占异常（扣费不符、预占未释放、0 张图） | 按张固定价（非 token）；预占 1 张→按上游返回 `data` 图片数结算（0 张结算 0）→上游错误/超时/无效 JSON/取消释放；不重复结算；`/responses` 中本地 `image_gen.imagegen` 只按文本 token，不触发旧图片策略/预占/图片计费，图片在 `/v1/images/*` 才计费；确认 `/admin/settings` 单张价格与 `/admin/images` `gpt-image-2` 策略；如上游超时但上游已产生成本，应用侧释放预占不等于上游不计费；核对 usage/ledger 与请求日志元数据 |
| 编辑（`/v1/images/edits`）失败/不兼容 | 仅 JSON：`images` 非空数组 + `prompt` + `model=gpt-image-2`；不支持 multipart/文件表单；请求 ≤64 MiB（含反代 ≥64m）；上游/官方客户端对 JSON edits 的兼容性以真实联调/发布记录为准；上游 4xx/5xx 映射安全错误（不泄露响应体/URL/凭据）；不自动重试；如客户端发送非 JSON/超限请求，按 415/413 处理 |
| 官方客户端第一次 `/v1/responses` 未按图片计费/未触发图片策略 | **预期**：`image_gen.imagegen` 是客户端本地工具命名空间，不是旧网页聊天/原始 `/v1/responses` 的 `image_generation`；该次 `/responses` 仅按文本 token，不触发旧图片策略/预占/图片计费；图片在随后 `/v1/images/*` 按 `gpt-image-2` 策略与按张计费；**旧网页聊天/原始 `/v1/responses` 的 `type=image_generation` 行为不变**；排查时分别看 `/responses` 与 `/v1/images` 两次请求 |
| `/admin/images` 有 `gpt-image-2` 但 `/v1/models`/聊天里没有 | **预期**：`gpt-image-2` 是隐藏图片模型（仅用于官方 Images API 策略/计费）；`/v1/models` 不展示、聊天模型不可选；只能在 `/admin/images` 配置策略；不要试图在聊天中选择/调用它 |
| 回滚到 v74 后官方新版生图 404/旧功能正常 | 预期：v74 没有 `/v1/images/*`；官方新版客户端图片调用 404，但文本聊天、网页聊天/原始 `/v1/responses` 图片生成、远程 Responses 链仍正常；v74 忽略远程账号「支持 Images API」标记；迁移 75 可保持向前（隐藏 `gpt-image-2` 不出现在 v74 `/v1/models`）；**回滚受支持的远程上游对端前先取消全部远程图片标记（或回滚本应用）**；如手工迁移 75 Down 会删除远程图片标记与隐藏模型/价格种子（改过其价格/策略需评估），不影响账号/CHATPROXY/文本；回滚前备份数据库；再升级 v75 无需重新迁移（未 Down 时远程标记保留；Down 后需重新开启并验证）；官方客户端恢复生图需回到 v75 |

### 3.19 使用记录（`/admin/usage`，v76）

v76 新增独立只读页 `/admin/usage`「使用记录」（导航位于请求日志附近；管理页 21；保留 `/admin/request-logs` 不变）：3 个 Tab——使用记录（用量/费用/图片/账号/模型核对、统计卡/趋势与分布图、筛选/排序/分页/详情、CSV 导出）、错误请求（请求日志错误条件独立统计/筛选/导出）、用户排行（指标切换、点击用户回填）；chat/responses 详情可跳转提示词审计（同用户+模型±120 秒）。无新增环境变量/表/字段/权限；迁移 76 仅查询索引。完整口径见[管理后台配置指南 §使用记录](./admin.md#使用记录adminusage)与 [README 使用记录](../../README.md#使用记录adminusagev76)。

| 现象 | 可能原因/处理 |
|---|---|
| 使用记录页无数据/统计为 0 | ① 时间范围（默认最近 7 天）无请求，或筛选（用户/API Key/模型/账号/请求类型/关键词）过窄；② 用量在请求完成/结算后才写入；标题生成/对话压缩等内部调用也可能有无请求日志的用量；③ 误看「错误请求」Tab（仅请求日志错误条件，不等于全部用量）；④ 统计为 0 即该范围无用量；放宽时间/清除筛选后刷新；迁移 76 不回填历史数据，但既有用量/请求日志本就可查。 |
| 行详情提示「请求详情不可用（请求日志已过期或无请求日志）；仍显示用量与计费信息。」/API Key、IP、HTTP 状态、耗时为空 | 该行**没有关联请求日志**：标题生成/上下文压缩等内部调用、请求日志采集被关闭、或日志已过保留期（默认 30 天）；用量/Token/费用/图片数仍完整准确（0 仍显示 0）；**API Key 仅来自请求日志**（用量记录不保存 API Key），按 API Key 筛选只匹配有日志的用量；请求日志过期只影响元数据与错误请求，不影响总额；如需更多元数据请检查 `/admin/request-logs` 采集/保留设置（仅影响新请求）；不要为恢复元数据删除用量或改库。 |
| 错误请求 Tab 为空/与使用记录不一致 | 错误请求来自请求日志错误条件（HTTP 状态 ≥400 或带错误码/错误信息，含 API/Web/认证/支付等入口），**与使用记录分开统计、不重复计数**；无错误、请求日志关闭/过期、筛选过窄（状态码分组/状态码/入口/认证/流式/关键词）都会为空；用量可保留而错误记录随日志过期消失，属预期；检查 `/admin/request-logs` 设置与时间范围；并非所有失败都产生用量或请求日志。 |
| 提示词审计链接无事件/出现其他请求 | 入口仅对**聊天/Responses**记录（使用记录或错误请求详情）显示；按**同用户+同模型+请求时间±120 秒**带入内容审计筛选，**不是精确请求 ID**（输入提示词审计事件在计费请求 ID 生成前创建，通常无计费请求 ID）；可能包含同窗口其他请求，或审计关闭/保留期过期/延迟导致无事件；内容审计页显示「已按使用记录带入用户、模型与时间窗筛选，可继续调整或清除。」，可调整/「清除带入筛选」；图片/标题生成/标题建议/对话压缩不显示按钮；输出审计如已有计费请求 ID 可在审计页按其筛选；提示词正文只在内容审计页查看。 |
| CSV 导出失败/过大/公式注入/缺内容 | 导出为**当前 Tab + 当前筛选**全部匹配行（忽略分页），同步下载（无异步任务/后台文件）；最多 **50,000 行**，超出提示缩小时间范围/筛选；UTF-8 BOM+CRLF 便于 Excel；文本字段以 `= + - @` 开头前置单引号防公式注入；不含请求正文/提示词/响应/图片/Header/Authorization/API Key 明文；文件名 `usage-records-<UTC>.csv`/`usage-errors-<UTC>.csv`；无列设置/Excel/异步导出；浏览器/反代拦截或超时请检查下载权限与反代超时；不要期望导出包含提示词或 Key。 |
| 时间/分桶/分页/参数报错 | 自定义时间需同时给开始与结束（`开始时间和结束时间必须同时提供`），开始不能晚于结束（`开始时间不能晚于结束时间`），时间须 RFC3339（界面本地时间自动转换），非法时间报 `时间格式不正确`；趋势桶 >1000 报 `时间范围过大，请缩小时间范围`；非法分桶报 `分桶粒度不合法`；导出超限报 `导出记录过多，请缩小时间范围或筛选条件`；分页 1–100（`每页数量必须在 1 到 100 之间`）、`排序字段不合法`/`排序方向不合法`/`分页参数不合法`/`排行指标不合法`/`导出类型不合法`/`用户 ID 不合法`/`API Key ID 不合法`/`账号 ID 不合法`/`模型名称不合法`/`请求类型不合法`/`状态码分组不合法`/`状态码不合法`/`stream 参数不合法`/`surface 参数不合法`/`auth_type 参数不合法` 等；图表桶按 UTC 对齐（≤48h 小时桶、否则日桶、空桶补零），前端按本地时区展示；按提示调整时间/筛选/分页。 |
| 排行榜/点击用户/指标/条数 | 排行仅按**用量记录**聚合用户，指标请求数/Tokens/费用/图片（默认 Tokens），条数默认 10、最大 50，降序、同值按用户 ID；点击用户会回填用户筛选并切回「使用记录」Tab（保留当前时间范围）；受时间/用户/模型/账号/请求类型筛选；无数据显示空态；错误请求不参与排行。 |
| 使用记录与请求日志的区别/数据保留 | 使用记录以用量/计费记录为主（长期保留、**不自动清理**），请求日志为 HTTP 请求元数据（默认开启、保留 **30 天**，可在 `/admin/request-logs` 调 1–365 天/关闭采集；不含标题生成/对话压缩等内部调用及 `/api/admin/*` 等排除项）；`/admin/request-logs` 保留不变、仍用于全量 HTTP 排查；`/admin/usage` 不替代它；关闭采集后新请求仍写入用量但无元数据；请求日志过期只影响请求元数据与错误请求，不影响用量/费用/图片数总额；无清理/删除/异步导出/列设置/轮询/按管理员分权。 |
| 回滚 v75 后页面消失/索引是否要删 | 预期：v75 无 `/admin/usage` 页面/新接口，导航恢复 20 页；使用记录/错误请求/排行/CSV/提示词审计跳转不可用；但 `/admin/request-logs`、用量/计费数据完整保留；迁移 76 **仅查询索引**，可保持向前（v75 忽略，仅性能）或手工迁移 76 Down 删除索引（不丢数据）；通常无需回滚数据库/恢复备份；再升级 v76 自动重建索引；不改请求日志页面/设置/保留期。 |
| 权限/只读/安全边界 | 仅管理员会话或 `ADMIN_API_KEY` 可访问；沿用现有管理员鉴权，无新增权限/角色/按管理员分权；页面/接口只读（不写请求日志/用量、不改保留设置、不删除/清理、不产生审计事件）；不采集/展示请求正文、提示词、响应内容、图片数据、Header、Authorization/API Key 明文；CSV 不含正文/Key/Header；关键词 LIKE 转义/参数化；无列设置/异步导出/Excel/清理/轮询；无新增环境变量/表/字段；迁移 76 仅索引。 |

### 3.20 Responses Lite 与网页聊天本地工具（v77）

- **网页聊天/官方 Lite 客户端报上游工具声明错误**（如 `Invalid Value: 'tools'. Function 'image_gen.imagegen' is reserved ... must match the configured schema` 或 `web.run ... must match the configured schema`）：先确认应用为修复后的 v77（当前发布镜像版本 `v20261228-abe702d` 或更新）且接入点/CHATPROXY 已升级到支持 Lite 的版本；应用使用上游接受的规范化工具声明，并在 `/v1/models` 能力中过滤不被上游接受的 `literature_search_query`。不要手工修改工具声明、不要添加 `literature_search_query`、不要把旧应用与旧接入点混用；Lite 失败不会静默降级为旧 hosted 工具。
- **网页聊天图片生成失败 / 401 / 403 / 503**：检查 `/admin/images` 的图片生成开关与模型/用户覆盖是否生效、单张价格 > 0（`/admin/settings`）、当前模型是否可用；无远程图片标记时应由本地 Codex 账号 + `/admin/gateway` 的 CHATPROXY 执行，需接入点支持 Codex Images 端点；有远程图片标记时只走已标记且已验证的远程账号，远程不可用会 503 且不回退本地；检查账号冷却/错误与接入点日志（不记录 prompt/图片/凭据）。图片生成会保存到聊天图片库并按张计费，检查 `/admin/usage` 的 `gpt-image-2` 行。
- **联网搜索 404 / 502 / 503 或网页聊天无搜索来源**：检查 `/admin/settings` 的联网搜索开关与模式、当前模型对用户是否可用、本地 Codex 账号是否可用；v78 起如已开启远程账号搜索，也检查该远程账号是否已验证/可调度、`remote_models` 是否包含搜索模型、远程对端是否支持搜索并通过应用的远程上游信任校验（未开启搜索的远程账号不参与；远程失败会轮换候选，不修改账号健康）；确认接入点/CHATPROXY 支持 Codex 搜索端点（`/backend-api/codex/alpha/search`，自建接入点时先升级）；接入点不支持时返回安全错误，不降级；`POST /v1/alpha/search` 成功只写请求日志、不写 usage/不扣费；网页聊天的搜索成功次数会合并到下一轮 Responses usage 的 `web_search_requests`，文本 Responses 仍按 token 计费。
- **文献检索（`literature_search_query`）或远程账号搜索**：文献检索在 v77/v78 仍不支持——不被上游预留工具声明接受，故应用不声明也不接受该命令。远程账号搜索在 v77 不支持（仅本地 Codex + 接入点）；v78 起仅对已开启「支持联网搜索（/v1/alpha/search）」且通过验证的远程账号开放，未开启的远程账号不参与；remote-only 且无可用搜索账号时返回安全错误、不静默退回 hosted 搜索。
- **回滚 v76**：无迁移；回滚后独立搜索/文献检索不可用、网页聊天恢复 hosted 工具；图片/搜索历史与用量数据不变，无需还原数据库；已升级接入点可保留（向前兼容旧应用）。


### 3.21 远程账号联网搜索（v78）

- **开启后搜索却没有走远程 / 仍走本地**：搜索不是“一开远程就独占”，而是本地 Codex 与已开启搜索且 `remote_models` 匹配的远程账号共同按优先级/会话粘性/健康调度；若远程账号优先级较低、冷却/停用/未验证/不在可调度状态，或 `remote_models` 不含当前模型，会继续选本地账号。检查远程账号状态、优先级、模型范围与远程对端搜索能力；远程-only 时如无可用搜索账号会安全失败（不静默退回 hosted 搜索）。
- **远程搜索 404 / 502 / 503 / 网页聊天无来源**：确认远程对端已升级到支持搜索并通过应用的远程上游信任校验、远程账号已验证/可调度且 `remote_models` 包含搜索模型；远程对端未实现搜索（404）或响应校验失败只轮换候选、不会标记账号异常，若本地可用会回落本地；401/402/429/5xx/网络按远程上游策略处理；`/v1/alpha/search` 成功只写请求日志、不写 usage/不扣费；网页聊天搜索成功次数计入下一轮 Responses usage 的 `web_search_requests`。
- **远程搜索费用/额度**：本应用不写 usage、不按次收费、不显示/不代扣远程费用；远程对端可能按其自身规则对搜索计费或扣减额度（按次或按 token，取决于对端配置）。开启前请与远程上游管理员确认计费与额度；网页聊天仍按文本 Responses token 计费。
- **开关与验证**：远程账号「支持联网搜索（/v1/alpha/search）」默认关闭；修改开关不重置接入点验证；远程账号地址或 API Key 变更仍会重置验证。开关只在本地验证通过后才会被调度。
- **升级/回滚**：升级前备份；先升级远程上游对端到支持搜索的版本，再部署本应用 v78；回滚 v77 时迁移 77 可保持向前（v77 忽略该列），关闭远程搜索开关即可恢复本地搜索路径，账号/历史/usage 不变；不要手工删改远程搜索标记或跨版本混用旧应用与旧对端后仍期待远程搜索。


## 4. 明确不要做

- **不要更换 `CREDENTIALS_ENCRYPTION_KEY`**（已有账号/凭据/SMTP/支付/存储配置/邮件队列后）；不要删除 `.env`，也不要在已有数据目录上重新生成密钥。
- **不要删除 `data/` 或 `.env`**（包括 `data/postgres`、`data/objects` 与 `backups/`）；不要为了"重来"清空数据目录。旧命名卷部署不要执行 `docker compose down -v` 或 `docker volume rm`；不要使用 `docker system prune --volumes`。`docker compose down -v` 不会删除当前绑定数据目录，但旧命名卷部署执行它会删除旧命名卷。
- **不要把 `8002` 明文暴露到公网**；不要在没有 HTTPS 时设置 `HSTS_MAX_AGE`；不要用 `APP_ENV=test` 或测试覆盖变量绕过生产配置。
- **不要通过重启容器"修复"零可用账号/接入点不可用或上游请求失败/数据库异常**：重启不能恢复账号、不能恢复接入点可用性，还会打断进行中的生成与审批。
- **不要在未备份时升级/回滚数据库**；不要跳过恢复前的 dry-run；不要混用不同时间点的 DB 与 `data/objects`。
- **不要粘贴密钥/凭据/完整 `.env`** 到工单、聊天、截图或日志；排障命令只读取 `ADMIN_API_KEY_ENABLED` 等非敏感项，验证机器密钥时不要在命令行回显密钥。
- **不要配置循环链/远程上游环**（如 A→B→A、B→C→B），也不要依赖环的“有限成功”；超限/成环在 8 跳内受限，可能影响账号状态。
- **不要把未接入 XYHELPER 接入点的兼容网关/普通代理当作远程上游**，也不要让透明反代改写鉴权或缓冲流式响应；v68 起远程上游权限是**用户级**，不要给管理员或普通用户开启「允许作为远程上游」（其全部 API Key 都会继承；确需作为远程上游时用专用 peer 用户），也不要在 `/admin/api-keys` 寻找按 Key 开关。v69 起「远程上游不使用套餐/订阅」同样是用户级：开启后套餐限额不再限制 peer 流量，不要在大额钱包/共用用户上随意开启，需以有限钱包余额/充值控制并监控；该选项仅在 peer 权限开启时生效。
- **不要把 v77 的 Lite/本地工具当旧 hosted 路径或通用工具开关**：v77 网页聊天图片/搜索由应用声明并执行，不提供逐项工具开关/剥离；文献检索不被上游预留声明接受，不要添加；v77 时远程账号不参与独立搜索；v78 起仅有已开启搜索的远程账号参与，未开启的仍不参与；接入点/CHATPROXY 不支持 Lite 或搜索/Images 端点时相关请求安全失败，不会静默降级；不要手工改工具声明或用旧应用/旧接入点混搭；`/v1/alpha/search` 不写 usage/不扣费是预期行为。
- **不要把 v78 远程搜索开关当“远程独占”或“远程计费开关”**：开启后本地 Codex 仍参与调度，远程账号需已验证/可调度且模型范围匹配；未开启的远程账号不参与；远程对端可能按其规则计费，本应用不展示/不代扣；远程校验失败/未实现搜索只轮换候选、不标账号异常；无可用搜索账号时安全失败，不静默退回 hosted 搜索；不要为省成本/绕过计费而关闭校验或直连不兼容的第三方搜索服务。
- **不要把 v72 文件接口开关当作通用能力开关**：它只控制远程账号是否参与文件/附件/pin；关闭后普通聊天、图片/联网/工具/MCP 仍按上游支持处理（v72 不做工具剥离/请求重建），不要期待关闭它来屏蔽其他能力；不要对本机 Codex 账号设置该开关（恒支持）；不要把「当前没有支持文件接口的上游账号」误判为账号故障去清错/重验（该错误不调用上游、不改账号状态，应先开启支持文件接口的账号/本机 Codex）；已上传文件所属账号关闭后原生 pinned 报错不会自动切号，重新开启可恢复原文件映射；链式需按端到端支持逐跳配置。
- **不要手工删除/修改 Share 表或直接改账号来源/Share 同步标记**（除官方回滚/文档流程且有备份）；不要用回滚 v69 代替「结束 Share 对接」；不要为 Share 临时故障随意改 Share 地址（会重置旧绑定）；不要在未备份时结束对接/回滚；不要把 Share 使用码/APIAUTH 粘贴到工单/聊天/截图/日志（本应用不保存使用码、不写日志；管理页不回显 APIAUTH）。
- **不要指望自动升级或把更新横幅当作升级完成**：v71 只提示（不下载镜像/不重启/不改 tag）；升级仍用 `./deploy.sh --backup` 或固定 tag；不要给 `UPDATE_CHECK_SOURCE` 填凭据/查询参数/私网 HTTP（非 loopback 必须 HTTPS），不要把需认证的私有 registry 当作更新源；不要手工改更新检查设置/缓存（除官方回滚且有备份）；不要把更新源配置进管理后台或暴露 `/admin/about` 给普通用户；更新检查只访问公开 GHCR 元数据，不要据此认为会发送站点/用户数据或自动升级。
- **不要把使用记录当请求日志或全量采集/正文字段**：`/admin/usage` 只读、以用量/计费为主；请求元数据/错误请求依赖请求日志（默认保留 30 天，可调/关闭），请求日志过期或关闭采集后无请求元数据的用量记录仍保留 Tokens/费用/图片数（API Key/IP/HTTP/耗时不可用）；API Key 仅来自请求日志，按 API Key 筛选只匹配有日志用量；错误请求来自请求日志错误条件、与使用记录分开统计；用量记录不自动清理，不要尝试在本页清理/删除；不要把使用记录导出当可信输入/绕过权限；提示词审计跳转仅在 chat/responses、按同用户+模型±120 秒时间窗（非精确请求 ID，可能包含同窗口其他事件/无事件），不要声称精确关联或在本页展示提示词/正文；CSV 上限 50,000 行、同步导出、不含正文/Key/Header、公式注入防护；无异步导出/Excel/列设置/轮询/按管理员分权；不要用回滚 v75 当清理数据（页面消失但数据保留；索引可保留或 Down 删除）；不要直接改库删除/伪造用量或请求日志。
- **不要把官方新版 Codex 图片生成当作通用/第三方图片代理或旧图片生成的替代**：v75 仅支持官方 Codex JSON Images API（`/v1/images/generations|edits` 与根别名），图片上游为**本地 Codex 账号 + CHATPROXY**，或已标记「支持 Images API（/v1/images）」的受支持远程 Codex Web UI 账号（须实现 Images API 并通过应用的远程上游信任校验）；有任一远程标记时只走已标记远程账号，不可用 503、不回退本地，取消全部标记恢复本地；未标记远程/未实现 Images API 或未通过远程上游信任校验的直连第三方 Images 上游会被拒绝；不支持 multipart/流式/异步/`n>1`/自动重试/换号/图片存储/历史/审核；不要试图通过 `/v1/images/*` 访问远程 Responses 链或绕过图片策略；不要让反代 limit 小于 64 MiB 或超时小于 300 秒；不要在日志/工单/截图粘贴 prompt、图片 base64、API Key/Authorization；不要把 `x-openai-actor-authorization` 当作密钥/认证；不要混淆「验证接入点」（只测 Responses）与 Images API 可用性；不要在未升级受支持的远程上游对端前标记远程账号，也不要未取消远程标记就回滚远程上游对端；不要声称已完成真实官方客户端/远程上游对端联调 smoke（以发布记录为准）；不要期望回滚 v74 后 `/v1/images/*` 仍可用；不要通过直接改库伪造隐藏模型/价格/策略或远程图片标记（除官方维护流程）。
- **不要把站点品牌当富文本/HTML/外部图片配置，也不要把 LOGO/Favicon 当敏感数据/密钥**：v74 只支持纯文本（自动转义）+ 白名单链接 + PNG/JPEG/WebP/ICO 上传（魔数校验、拒绝 SVG/外部 URL/裁剪转码/HTML/CSS/JS）；最大 LOGO 1 MiB、Favicon 256 KiB；品牌资产存数据库并随数据库备份（不依赖对象存储/`CREDENTIALS_ENCRYPTION_KEY`，公开可读）；`/admin/site` 仅管理员；回滚 v73 前知悉品牌/自定义页脚不显示、邮件站名回退发件人名称；不要通过直接改库/文件系统伪造品牌资源（除官方备份恢复/回滚流程）；修改站点名称会影响邮件 `{{site_name}}`，发件人显示名仍由邮件「发件人名称」控制。
- **不要用真实 Cloudflare 凭据在 CI/共享环境做无谓测试，也不要把 API Token 粘贴到工单/聊天/截图/日志**：Token 只写存储、页面只显示掩码；排障用「测试连接/发送测试邮件」与 Outbox 安全文案（不记录 Token/Authorization/原始响应体）；不要用「测试连接通过」推断发信权限/域名 onboard/目标地址合规（仅校验 Token，需发送测试邮件）。
- **不要把 `CLOUDFLARE_EMAIL_API_BASE` 当产品设置或在后台配置**：它是运维 bootstrap（默认官方、通常不设、仅 E2E/自建/私有网关；必须绝对 http(s)、无凭据/查询/片段、非 loopback 必须 HTTPS，非法启动失败）；不要在启用 Cloudflare 发信时直接回滚 v72（先切回 SMTP 并验证；v72 不识别 Cloudflare 提供商）；不要期待本应用自动做 Cloudflare DNS/onboard/抑制名单/目标地址/额度/其他发信能力或自动 provider fallback。
- **不要在管理后台之外直接改数据库设置**（除官方脚本/文档明确的应急步骤）；不要用旧环境变量覆盖产品设置。
- **不要在排查时使用 `--force` 升级或启用 watchtower 自动更新**，除非已确认可以接受中断进行中的生成。
