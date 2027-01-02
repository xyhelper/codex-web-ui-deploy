# 部署配置

本仓库的 `.env` **只包含启动引导、基础设施与安全项**；所有产品/业务设置（上游网关、图片价格、联网搜索、压缩、功能开关、OAuth、调度、自动续费、请求日志、注册/邮件、SMTP、支付、S3/R2、并发、MCP、内容审计、告警等）都在管理后台配置并保存到数据库。旧版产品环境变量（`CHATPROXY`、`IMAGE_GENERATION_*`、`WEB_SEARCH_*`、`AUTO_COMPACT_*`、`SMTP_*`、`REGISTRATION_*`、`PAYMENT_*`、`S3_*` 等）**不会被读取**。

- 管理后台逐项说明见 [管理后台配置指南](./admin.md)
- 上游接入点（XYHELPER 接入点）见 [上游接入点指南](./upstream.md)
- 备份/恢复见 [备份与恢复](./backup.md)
- 升级/回滚见 [升级与回滚](./upgrade.md)

## 1. 环境变量总表

`.env` 由 `./deploy.sh` / `quick-install.sh` 自动生成并补齐缺失密钥；也可从 [`.env.example`](../../.env.example) 手动创建（空值会被 compose 的 `:?` 校验拒绝启动）。文件权限应为 `600`，**不要提交 `.env`**。

| 变量 | 默认 / 必填 | 说明 |
| --- | --- | --- |
| `POSTGRES_USER` | `codex` | 内置 PostgreSQL 用户；首次启动后不要随意修改 |
| `POSTGRES_PASSWORD` | **必填**（自动生成 hex 24） | 内置 PostgreSQL 密码；修改需同步数据库角色密码（或恢复备份），否则应用无法连接 |
| `POSTGRES_DB` | `codex_web_ui` | 内置数据库名；首次启动后不要随意修改 |
| `PROD_DATABASE_URL` | 空 | 外部 PostgreSQL DSN。填写后 `./deploy.sh` 只启动 `app`（`--no-deps`），不启动内置 `postgres` |
| `ADMIN_API_KEY` | **必填**（自动生成 hex 32，≥16 字符） | 管理员机器密钥（`X-Admin-Key`），仅首次创建管理员/应急恢复/自动化用 |
| `ADMIN_API_KEY_ENABLED` | `true` | 设为 `false` 后 `/api/admin` 只接受管理员登录会话，拒绝机器密钥；忘记密码时可临时改回 `true` |
| `CREDENTIALS_ENCRYPTION_KEY` | **必填**（自动生成 base64 32 字节） | 凭据加密根密钥；**导入账号/保存加密设置后不可更换**；丢失/更换后账号令牌、SMTP/支付/存储密码、邮件队列正文无法解密 |
| `APP_BIND_IP` | `127.0.0.1` | app 监听地址。默认仅本机，配合反代；仅临时/内网测试可设 `0.0.0.0` |
| `APP_PORT` | `8002` | app 宿主机端口 |
| `CODEX_WEB_UI_TAG` | `latest` | 镜像 tag；可固定为 GHCR 版本 tag（如 `v20261226-c93880a`）用于受控升级/回滚 |
| `UPDATE_CHECK_SOURCE` | 空（默认官方 `https://ghcr.io/xyhelper/codex-web-ui`） | 可选 bootstrap：版本与更新检查的公开镜像源，仅用于测试/自建公开镜像源；格式 `http(s)://host[:port]/<owner>/<repo>`，除 loopback 外必须 HTTPS，不可含凭据/查询参数/片段；不支持需认证的私有 registry；非法值启动失败；后台不可编辑（详见[升级与回滚](./upgrade.md)与 `.env.example`） |
| `CLOUDFLARE_EMAIL_API_BASE` | 空（默认官方 `https://api.cloudflare.com/client/v4`） | 可选 bootstrap（v73）：Cloudflare Email Service REST API 基础地址，通常无需设置；仅 E2E/自建/私有 API 网关覆盖；仅允许绝对 http(s)、无用户名/密码/查询参数/片段，除 loopback 外必须 HTTPS，尾部斜杠归一；非法值启动失败；**后台不可修改**（`/admin/email` 只配置 Account ID 与 Token；详见[管理后台配置指南](./admin.md#邮件与通知adminemail)与 `.env.example`） |
| `SESSION_TTL` | `168h` | 普通用户/管理员登录会话有效期（Go duration） |
| `AUTO_MIGRATE` | `true` | 启动时自动执行数据库迁移；保持 `true` |
| `HSTS_MAX_AGE` | `0` | HSTS 秒数；HTTPS 稳定后可设 `31536000` 并重启；启用后 CSP 加入 `upgrade-insecure-requests` |
| `METRICS_TOKEN` | 空 | 可选 Prometheus `/metrics` Bearer token；留空关闭（404）；启用后勿公开裸奔 |
| `OBJECT_STORAGE_DIR` | `/app/data/objects` | 本地对象存储目录（容器内 `/app/data/objects`，对应宿主机 `./data/objects`）；改用 S3/R2 在 `/admin/storage` 配置 |
| `TZ` | `Asia/Shanghai` | 容器本地时区（日志/展示辅助；数据库时间按 UTC 存储） |
| `COMPOSE_PROFILES` | 空 | 设为 `watchtower` 启用可选自动更新（默认不启用；生产不推荐，见升级文档） |
| `COMPOSE_FILE` / `BACKUP_DIR` / `DATA_DIR` / `HELPER_IMAGE` | 默认值 | 供备份/恢复脚本覆盖使用（`DATA_DIR` 默认 `./data`），通常无需写入 `.env` |

### 密钥生成

```bash
openssl rand -hex 24        # POSTGRES_PASSWORD
openssl rand -hex 32        # ADMIN_API_KEY（至少 16 字符）
openssl rand -base64 32     # CREDENTIALS_ENCRYPTION_KEY（必须解码为 32 字节）
```

`./deploy.sh` 行为：

- 无 `.env`：从 `.env.example` 生成 `.env`（600）并自动填入以上三个随机密钥；不打印密钥值。
- 已有 `.env`：保留所有真实值，仅补全空/占位项；`CREDENTIALS_ENCRYPTION_KEY` 非 32 字节 base64 时**中止**而不是替换；`ADMIN_API_KEY` 少于 16 字符时中止。
- 已有数据目录（`data/postgres` 或 `data/objects` 非空）但 `.env` 缺失或仍有空/占位密钥时**拒绝启动**，提示恢复原 `.env`/备份，防止误用新密钥连接旧数据。
- 生成后如需查看管理员密钥：`grep '^ADMIN_API_KEY=' .env`。

### 重要约束

- **不要更换 `CREDENTIALS_ENCRYPTION_KEY`**：它不在数据库里；更换后已保存的账号/渠道/存储/SMTP 密文与 outbox 正文均不可解密。请把该值单独保存在密码管理器/离线介质。
- **不要删除 `./data` 目录**：`docker compose down` 只移除容器/网络，`data/postgres` 与 `data/objects` 仍保留在部署目录；删除/覆盖 `data/` 会丢失数据库与对象数据。排障优先停 `app`，不要删数据目录。
- `POSTGRES_USER`/`POSTGRES_DB` 首次启动后保持稳定；如需迁移请用备份/恢复或整目录迁移。
- 已有 `data/postgres` 与 `.env` 密码不匹配时，应用会报 `password authentication failed`：恢复原 `.env` 或备份，不要通过删 `data/` “修复”。详见[故障排查](./troubleshooting.md)。

## 2. 外部 PostgreSQL

1. 准备一个可被 app 容器访问的 PostgreSQL（建议 17；至少 14+，数据库与用户已创建，字符集 UTF-8）。
2. 在 `.env` 设置：
   ```bash
   PROD_DATABASE_URL=postgres://user:password@db.example.com:5432/codex_web_ui?sslmode=require
   ```
3. 执行 `./deploy.sh`：脚本识别到外部库后只 `pull app`、跳过内置 `postgres` 与 streaming 等待，并 `up -d --remove-orphans --no-deps app`。
4. 首次启动自动迁移；之后 `docker compose ps` 只应看到 `app`（内置 `postgres` 未启动/未创建）。
5. 备份/恢复：`scripts/backup.sh` / `scripts/restore.sh` 通过一次性 `postgres:17-alpine` 容器连接 `PROD_DATABASE_URL`（`--network host`），需宿主机能直连该 DSN；对象仍在本地 `./data/objects`（或 S3/R2）；详见[备份与恢复](./backup.md)。
6. 也可以不设置 `PROD_DATABASE_URL`，直接 `docker compose up -d --no-deps app` 手动管理外部库；但推荐让 `deploy.sh` 识别，避免误启动内置 postgres。

> 外部数据库需自行负责高可用、备份、TLS/网络白名单与版本升级；应用不会自动创建数据库，只执行迁移。

## 3. 数据目录与持久化

本部署**不使用 Docker 命名卷**；所有持久化数据都位于部署目录下的相对路径 `./data/`（相对于 `docker-compose.yml` 所在目录）：

| 部署目录路径 | 容器内挂载 | 属主 / 权限 | 内容 |
| --- | --- | --- | --- |
| `./data/postgres/` | `postgres:/var/lib/postgresql/data` | Postgres 用户（当前镜像为 `70:0`，entrypoint 自动修正） | PostgreSQL 数据（用户、账号、会话、账单、设置、outbox 等） |
| `./data/objects/` | `app:/app/data/objects` | `10001:101`（容器 app 用户）；由 `./deploy.sh` 创建并 chown | 本地对象存储（附件/生成图片；`OBJECT_STORAGE_DIR=/app/data/objects`） |

- `./deploy.sh` 会创建 `data/`、`data/postgres`、`data/objects`，并修正 `data/objects` 属主；直接 `docker compose up` 不会处理权限，可能导致附件/图片写入失败。请始终用 `./deploy.sh` 安装/升级（或先手动 `mkdir -p data/postgres data/objects && chown -R 10001:101 data/objects`）。
- 停止服务用 `docker compose down`（只移除容器/网络，`./data` 保留）；**不要删除 `data/postgres` 或 `data/objects`**。本仓库无命名卷，`docker compose down -v` 不会删除 `./data`，但仍不建议使用；旧版使用命名卷的部署需按升级文档迁移。
- 整个部署目录（`.env` + `data/` + `backups/` + compose/脚本）可以停止后打包迁移到新主机；命令与注意见 [升级与回滚 §整目录迁移](./upgrade.md#整目录迁移) 与 [README 数据目录与整目录迁移](../../README.md#数据目录与整目录迁移)。
- 同一台主机运行多套部署：数据目录按部署目录自然隔离；容器/网络默认项目名 `codex-web-ui`，请为每套设置不同的 `APP_PORT` 与 `COMPOSE_PROJECT_NAME`。
- 改用 S3/R2 后对象在桶中，DB 的 `storage_key` 指向桶内对象；此时 DB 与桶必须同一时间点备份/恢复，`data/objects` 可保留作回滚（备份时加 `--no-objects`，并另行备份桶）。
- `data/` 已加入 `.gitignore`，不会被提交；归档/备份包含密钥与业务数据，请妥善保护。
- 迁移旧命名卷部署：`docker-compose.prod.yml` 的 `codex-web-ui-prod_*` 卷或本仓库早期版本（`codex-web-ui_postgres_data` / `codex-web-ui_object_data`）需先导出到 `./data/` 或 `pg_dump`/`pg_restore`，见 [升级与回滚 §从自建部署迁移](./upgrade.md#从自建部署迁移)。

## 4. 健康检查与可观测

- `GET /healthz`（无需登录）：返回 `{"status":"ok","accounts":{"usable":N,"total":N,"error":N,"next_unpause_at":...}}`；会 ping 数据库。
  - 数据库不可用 → **503**；**零可用账号仍返回 200**（仅 liveness；账号可用性告警在管理后台/告警中心）。
  - 可用于 Docker healthcheck、负载均衡探针、外部 uptime 监控。
- `GET /metrics`（Prometheus）：仅当 `METRICS_TOKEN` 非空时启用，需 `Authorization: Bearer <METRICS_TOKEN>`；留空返回 404。不要把 `/metrics` 暴露给公网或使用弱 token。
- 管理后台：`/admin/alerts`（Webhook/账号可用性告警，默认关闭）、`/admin/request-logs`（请求元数据，默认开启、保留 30 天）、`/admin/accounts` 健康条、`/admin/gateway` 接入点状态/提示、`/admin/email` 发送队列与统计。
- 容器日志：`docker compose logs -f app`；`json-file` 10MB × 3 自动轮转；生产建议外接日志采集或宿主机监控 `/healthz`。
- 应用自身不内置备份调度器；备份由 `scripts/backup.sh` + 宿主机 cron/systemd/外部定时任务触发（见[备份与恢复](./backup.md)）。

## 5. 安全边界

- 应用不内置 TLS、CORS、WAF、IP 白名单或登录限流以外的边界防护；由反向代理/防火墙/外部系统承担（登录有失败限流；管理密钥可关闭）。
- 默认仅本机监听；公网只暴露反代 443（80 仅跳转/ACME）。数据库不映射端口。
- 容器：非 root 镜像、`read_only`、`/tmp` tmpfs、`cap_drop: ALL`、`no-new-privileges`；唯一可写挂载为 `./data/objects`（容器 `/app/data/objects`）。
- 管理员 API 使用 `X-Admin-Key`（机器密钥）或管理员登录 Bearer；创建管理员后建议关闭机器密钥。
- `APP_ENV=production` 关闭错误栈；上游**仅支持 XYHELPER 接入点**（不提供关闭该限制的开关）。接入点异常时普通用户只见通用错误，请管理员查看管理端页面提示与日志。
- 备份/恢复文件、`data/` 与整目录归档均含敏感数据：`backups/` 仅本机受限访问（脚本设置 `umask 077`、目录 700）；请异地/加密保存，并单独保存 `.env`（尤其 `CREDENTIALS_ENCRYPTION_KEY`）。
- 不要把 `.env`、备份、数据库端口、`/metrics`、Postgres 端口暴露到公网或提交到 Git。

## 6. 与旧部署的差异速查

| 旧做法 | 现在 |
| --- | --- |
| `CHATPROXY` / `CHATPROXY_DOCKER` 环境变量 | `/admin/gateway` 后台配置 **XYHELPER 接入点**地址（保存即生效，存 DB；仅支持 XYHELPER 接入点） |
| `IMAGE_GENERATION_*`、`WEB_SEARCH_*`、`AUTO_COMPACT_*`、`ATTACHMENTS_ENABLED`、`DICTATION_ENABLED`、`SKILLS_ENABLED` 等 | `/admin/settings`（系统设置；热生效/重启生效按页面标注） |
| `REQUEST_LOG_*`、维护/调度/自动续费 env | `/admin/request-logs`、`/admin/settings` |
| `SMTP_*`、注册相关 env | `/admin/email`、`/admin/registration` |
| `PAYMENT_*` / `EASYPAY_*` / `ALIPAY_*` / `WXPAY_*` / `STRIPE_*` / `AIRWALLEX_*` | `/admin/payments`、`/admin/plans`（加密存 DB） |
| `S3_*` | `/admin/storage`（加密存 DB）；本地卷为默认 |
| 单机二进制 / 旧 compose | 本仓库 Compose：`app`（GHCR）+ `postgres`；`./deploy.sh` 管理升级 |
| Docker 命名卷（`postgres_prod_data` / `object_data`） | 部署目录相对路径绑定挂载：`./data/postgres`、`./data/objects`；整目录可打包迁移 |

迁移步骤见 [升级与回滚 §从自建部署迁移](./upgrade.md#从自建部署迁移) 与 [整目录迁移](./upgrade.md#整目录迁移)。
