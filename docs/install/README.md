# 安装指南

本指南面向首次部署 Codex Web UI 的服务器管理员；只想最快跑起来可直接看 [README 快速部署](../../README.md#快速部署)。升级、备份与排障见 [升级与回滚](../config/upgrade.md)、[备份与恢复](../config/backup.md)、[故障排查](../config/troubleshooting.md)。

## 1. 前置条件

- **服务器**：Linux x86_64（镜像当前仅 `linux/amd64`），建议 2C4G 起步、磁盘 ≥10GB。当前为单实例应用 + PostgreSQL，不需要 Redis。
- **Docker**：Docker Engine + Docker Compose v2（命令为 `docker compose`，不是旧 `docker-compose`）。参考 [Docker 官方安装](https://docs.docker.com/engine/install/)。
- **基础工具**：`git`、`curl`、`openssl`；备份/恢复脚本另需 `python3`（Ubuntu/Debian 默认自带）。
- **网络**：服务器需能拉取 `ghcr.io` 与 Docker Hub 镜像；能访问你选择的上游网关；对外服务需要域名 + TLS（推荐 Caddy 自动证书）。
- **XYHELPER 接入点**：本机 Codex 账号与远程 Codex Web UI 上游链的末端**仅支持 XYHELPER 接入点**（从 xyhelper 官方渠道获取）；本机 Codex 账号在管理后台 `/admin/gateway` 配置接入点地址；使用链式远程上游时，A 的 `/admin/gateway` 只服务本机 Codex 账号，纯远程可保持未配置，但链末端必须连接 XYHELPER 接入点。不支持其他代理/自建反代/第三方中转；实例之间的多级透明反代须原样透传鉴权与流式响应；未接入 XYHELPER 接入点的兼容网关不受支持。详见 [上游接入点指南](../config/upstream.md)。
- **Codex 账号**：`auth.json` / accessToken / OAuth 授权链接；或**远程 Codex Web UI 上游账号**（v67 起；推荐对端 v69+；需对端用户在 `/admin/users` 开启「允许作为远程上游」，该用户全部 API Key 继承；v69 起还可开启「远程上游不使用套餐/订阅」使 peer 请求只扣余额）；在管理后台导入/添加。
- （可选）**Share 对接（v70）**：准备 chatgpt-share-server（Share）实例的管理端 API 地址/APIAUTH、用于映射的本地套餐（默认/PLUS）与按需邮件服务（SMTP 或 v73 Cloudflare Email Service）；在 `/admin/share` 配置并启用。不启用时默认关闭、不影响既有部署；关停/离线结束对接见 [Share 对接指南](../config/share.md)。
- **管理员权限**：建议以 `root` 运行安装/升级/备份/迁移（`data/objects` 需设为容器用户 `10001:101`；`tar` 整目录迁移需保留属主）；`APP_PORT` 默认 8002（仅本机）。
- **数据持久化**：全部位于部署目录 `./data/`（`data/postgres/`、`data/objects/`，相对路径绑定挂载，不使用 Docker 命名卷）；停止服务后可直接打包整个部署目录迁移，见 [数据目录与整目录迁移](../../README.md#数据目录与整目录迁移)。

> 本部署包不包含上游网关、Codex 账号、远程 Codex Web UI 上游实例、域名/证书、SMTP/Cloudflare 账户与发信额度、支付渠道或 S3/R2 存储；这些需自行准备并在管理后台配置。

## 2. 系统准备（推荐）

### 时间同步与时区

```bash
timedatectl set-timezone Asia/Shanghai
# 确保系统时间准确（影响登录会话、支付订单、邮件链接等）
timedatectl status
```

### 文件描述符与 inotify（可选，规模较大时）

```bash
cat >>/etc/sysctl.conf <<'SYSCTL_EOF'
fs.inotify.max_user_instances=5120
fs.inotify.max_user_watches=2621440
fs.file-max=65535
SYSCTL_EOF
sysctl -p
```

### Docker 日志轮转（可选）

服务已为容器配置 `json-file` 10MB × 3；如系统还有其他容器，可全局设置：

```bash
mkdir -p /etc/docker
cat >/etc/docker/daemon.json <<'DOCKER_EOF'
{
  "log-driver": "json-file",
  "log-opts": { "max-size": "10m", "max-file": "3" }
}
DOCKER_EOF
systemctl restart docker
```

> 修改 Docker daemon 配置并重启 Docker 会重启该主机上的所有容器（包括生产服务），请先确认影响并在维护窗口执行；单纯部署本应用不需要改这里。

### 防火墙

只放行 SSH、HTTP/HTTPS；**不要**对公网开放 8002（默认仅本机监听）和 5432（未映射）：

```bash
ufw allow 22/tcp
ufw allow 80/tcp
ufw allow 443/tcp
ufw enable
```

> 如需临时直接访问 `http://服务器IP:8002` 测试，可在 `.env` 设 `APP_BIND_IP=0.0.0.0` 并 `./deploy.sh`；测试完请改回 `127.0.0.1` 并配置 HTTPS，切勿长期明文暴露。

## 3. 安装

### 方式一：一键安装

```bash
curl -sSfL https://raw.githubusercontent.com/xyhelper/codex-web-ui-deploy/main/quick-install.sh | bash
```

- 默认安装到当前目录下 `codex-web-ui/`；可用 `INSTALL_DIR=/opt/codex-web-ui` 指定目录。
- 自动生成 `.env`（随机 `POSTGRES_PASSWORD`、`ADMIN_API_KEY`、`CREDENTIALS_ENCRYPTION_KEY`，权限 600），拉取镜像并启动，等待 `/healthz` 通过。
- 目标目录已存在且非空时脚本会拒绝覆盖；升级请进入已有目录执行 `./deploy.sh`。

### 方式二：手动安装

```bash
git clone --depth=1 -b main https://github.com/xyhelper/codex-web-ui-deploy.git codex-web-ui
cd codex-web-ui
./deploy.sh
```

也可先 `cp .env.example .env` 并手动填入密钥（空值会被 compose 拒绝启动）：

```bash
cp .env.example .env
chmod 600 .env
sed -i "s|^POSTGRES_PASSWORD=.*|POSTGRES_PASSWORD=$(openssl rand -hex 24)|" .env
sed -i "s|^ADMIN_API_KEY=.*|ADMIN_API_KEY=$(openssl rand -hex 32)|" .env
sed -i "s|^CREDENTIALS_ENCRYPTION_KEY=.*|CREDENTIALS_ENCRYPTION_KEY=$(openssl rand -base64 32)|" .env
./deploy.sh
```

### 验证启动

```bash
curl -fsS http://127.0.0.1:8002/healthz
# {"status":"ok","accounts":{"usable":0,"total":0,"error":0,"next_unpause_at":null}}
docker compose ps
docker compose logs --tail=50 app
```

首次启动会自动执行数据库迁移（当前镜像 **v76** 对应迁移 **76**；v67 新增远程上游账号，v68 将远程上游权限改为用户级并迁移旧按 Key 权限，v69 新增用户级「远程上游不使用套餐/订阅」，v70 新增 Share 对接表/列，v71 新增更新检查设置，v72 新增远程账号文件接口开关，v73 新增 Cloudflare Email Service 发信设置，v74 新增站点信息/品牌设置，v75 新增隐藏图片模型 `gpt-image-2` 与远程账号「支持 Images API」标记；v76 仅新增使用记录查询索引（无新表/字段/数据回填）；无新增应用环境变量，仅可选 bootstrap `UPDATE_CHECK_SOURCE` 与 `CLOUDFLARE_EMAIL_API_BASE`），并创建 `./data/postgres` 与 `./data/objects`。可检查：

```bash
ls -ld data data/postgres data/objects
# data/postgres 应为 postgres 用户（如 70:0）；data/objects 应为 10001:101（容器 app 用户）
```

日志中应看到：

- `runtime settings: source=db ...`
- `email delivery: enabled=false (admin-managed; /admin/email; no env)`
- `chatproxy: configured=false (admin-managed; ...)`（尚未配置上游时）

## 4. 创建第一个管理员

系统没有默认管理员，也不开放自助注册。使用 `.env` 中的机器密钥创建：

```bash
cd codex-web-ui
ADMIN_API_KEY=$(grep '^ADMIN_API_KEY=' .env | cut -d= -f2-)
curl -X POST "http://127.0.0.1:8002/api/admin/users" \
  -H "X-Admin-Key: $ADMIN_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"email":"admin@example.com","password":"replace-with-a-strong-password","display_name":"Admin","role":"admin"}'
```

- 若修改过 `APP_PORT`，把 `8002` 换成实际端口；若通过反代访问，可用 `https://你的域名`。
- 登录：`http://127.0.0.1:8002/login`（或反代域名）；管理后台在 `/admin/users` 等 `/admin/*` 页面。
- 确认管理员登录正常后，在 `.env` 设 `ADMIN_API_KEY_ENABLED=false` 并执行 `./deploy.sh`，关闭机器密钥（`/api/admin` 只接受管理员登录会话）。忘记管理员密码时可临时改回 `true` 重启，用机器密钥创建/修复管理员后再关闭。
- 不要用机器密钥做日常管理；生产建议每个管理员独立账号。

## 5. 反向代理与 HTTPS

应用只提供 HTTP；请用 Caddy/Nginx 终止 TLS，并反向代理到 `127.0.0.1:8002`。**SSE（`/api/chat/stream`、`/v1/responses`）必须关闭缓冲并设置长超时**。

### Caddy（推荐，自动 HTTPS）

安装 Caddy（见 [官方文档](https://caddyserver.com/docs/install)），`/etc/caddy/Caddyfile`：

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

```bash
systemctl reload caddy
```

### Nginx

```nginx
server {
    listen 80;
    server_name app.example.com;
    return 301 https://$host$request_uri;
}

server {
    listen 443 ssl http2;
    server_name app.example.com;
    ssl_certificate     /etc/ssl/app/fullchain.pem;
    ssl_certificate_key /etc/ssl/app/privkey.pem;

    # 附件/听写/上传需求；应用服务端请求体上限约 40MiB
    client_max_body_size 64m;  # 附件/官方 Images API（上限 64 MiB）

    location / {
        proxy_pass http://127.0.0.1:8002;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;

        # SSE / 流式响应
        proxy_buffering off;
        proxy_cache off;
        proxy_read_timeout 300s;
        proxy_send_timeout 300s;
    }
}
```

```bash
nginx -t && systemctl reload nginx
```

### 启用 HSTS

确认 HTTPS 正常后，在 `.env` 设置：

```bash
HSTS_MAX_AGE=31536000
```

执行 `./deploy.sh` 生效；应用会返回 `Strict-Transport-Security`，CSP 同时加入 `upgrade-insecure-requests`。**不要在 HTTPS 未稳定前启用**。

### 注意事项

- 前端与 API **必须同源**；应用不发送 CORS 头。不要尝试把前端放到其他域名。
- 反代必须保留 `Host`、`X-Forwarded-For`、`X-Forwarded-Proto`；不要改写 `/api/*`、`/v1/*` 路径。
- 上游接入点请直接使用 xyhelper 官方提供的 **XYHELPER 接入点**地址；本部署不支持把其他代理、自建反代或第三方中转作为接入点，详见 [上游接入点指南](../config/upstream.md)。
- 上传失败/413：检查反代 `client_max_body_size`（附件建议 ≥40m；官方 Images API 请求/响应上限 64 MiB，图片相关/全局建议 ≥64m）和超时；官方新版 Codex 图片生成（v75）的 `/v1/images/generations|edits`（及根别名 `/images/...`）上游超时 300 秒，反代读/写超时需 ≥300s（Caddy `read_timeout/write_timeout 300s`；Nginx `proxy_read_timeout/proxy_send_timeout 300s`），否则会先收到反代 413/504。
- 语音听写依赖浏览器麦克风，必须 HTTPS 安全上下文。
- 邮件中的验证/重置/审核链接来自 `/admin/email` 的 `public_base_url`，请填正式 HTTPS 域名。

## 6. 首次配置与上线

按 [管理后台配置指南](../config/admin.md) 完成：上游网关 → Codex 账号 → 模型/价格 → 用户/额度 → 系统设置 → （可选）注册/邮件、支付/套餐、对象存储。最小上线清单：

1. 反代 + HTTPS 可用，`HSTS_MAX_AGE` 按需启用；
2. 创建管理员并关闭机器密钥；
3. `/admin/gateway` 配置 XYHELPER 接入点，并发送真实聊天确认可用（纯远程/远程优先可保持未配置，链末端仍必须连接 XYHELPER 接入点）；
4. `/admin/accounts` 至少一个可用账号（本机 Codex 或已验证的远程上游账号）；
5. `/admin/users` 创建用户/额度（或开启注册前先在 `/admin/email` 配好发信服务：默认 SMTP，v73 可选 Cloudflare Email Service）；
6. 备份 `.env`（尤其 `CREDENTIALS_ENCRYPTION_KEY`）与 `data/`（DB 与 `data/objects`），或停止服务后整目录打包；
7. 验证：登录 → 聊天 → 用量/额度 → 上传附件 → 管理员告警/日志；可选打开 `/admin/about`「版本与更新」确认版本/迁移版本 76 与检查状态；如使用使用记录，打开 `/admin/usage` 核对使用记录/错误请求/用户排行、统计图、详情、CSV 导出与 chat/responses 提示词审计跳转（`/admin/request-logs` 保留不变；无新增 env/表/权限；迁移 76 仅索引）；如使用官方新版 Codex 图片生成，核对 `/admin/images` 隐藏 `gpt-image-2`、`/admin/accounts` 远程图片开关/徽标与本地或已标记远程图片路径（真实官方客户端联调以发布记录为准）；链式远程上游可在 `/admin/accounts` 核对远程账号「支持文件接口（/v1/files）」开关/「不支持文件接口」徽标与文件/附件行为；邮件可在 `/admin/email` 核对发信服务提供商/配置与测试连接/发送测试邮件；站点品牌可在 `/admin/site` 核对/自定义并在登录页/聊天侧栏/管理后台/公开分享查看。

**链式远程上游（可选，v67 起；v68 用户级权限；v69 套餐计费选项；v72 文件接口开关）**：如需把另一套 Codex Web UI 实例作为远程上游账号（A→B→C…，最多 8 跳 Codex Web UI 远程转发；不要配置循环）：先将下游升级到 **v69+** → 各下游管理员在 **`/admin/users`** 为专用 peer 用户开启「允许作为远程上游」（该用户已有和未来新建的全部 API Key 继承；`/admin/api-keys` 只读展示；轮换 Key 无需重开；不要与管理员/普通用户共用）；如需 peer 请求只扣余额、不消耗套餐/订阅，同时开启 **「远程上游不使用套餐/订阅」**（仅 peer 请求生效；钱包余额不足会 402；请准备并监控钱包余额）→ 自下而上在 B 添加/验证 C、在 A 添加/验证 B → A 发起真实聊天确认（开启该选项的跳应看到钱包扣费且套餐用量不变）。无新增环境变量，迁移 69 自动执行；v67→v68 升级会把旧按 Key 权限合并到所属用户，升级后请在 `/admin/users` 复核；v68→v69 仅新增默认关闭的计费选项；**v72（A 需 v72+）** 可在 `/admin/accounts` 按对端/端到端文件支持情况设置远程账号 **「支持文件接口（/v1/files）」** 开关（默认开启；关闭后该账号不参与文件/附件/pin，普通聊天/图片/联网/工具/MCP 不受影响；本机 Codex 始终支持；修改开关不重置验证；链式每跳独立；其他能力无开关、默认按上游支持处理；迁移 72 自动执行，B/C 无需为该开关升级）。A 的 `/admin/gateway` 只服务本机 Codex 账号，纯远程/链式可保持未配置，链末端必须连接 XYHELPER 接入点。循环/超限会在 8 跳内被拒绝或在末端终止，不要依赖环；详见[上游接入点指南 §4](../config/upstream.md#4-远程-codex-web-ui-上游账号链式v67)与[§4.5 文件接口开关](../config/upstream.md#45-文件接口开关v72)。

**发信服务（v73）**：`/admin/email`「发信服务」默认 **SMTP**（可继续用现有 SMTP，或使用 Cloudflare SMTP：`smtp.mx.cloudflare.net` / `465` / `tls` / 用户名 `api_token` / 密码 API Token；仅 465 隐式 TLS，不支持 587/STARTTLS）；也可选 **Cloudflare Email Service（REST）**：填写 32 位十六进制 Account ID、只写 API Token（需 `Email Sending: Edit`）、发件人/Reply-To；需先在 Cloudflare 完成域名 onboard，免费套餐先验证目标地址。先「测试连接」（Cloudflare 模式仅校验 Token，不验证发信权限/域名/目标地址）→「发送测试邮件」（真实发信）→ 启用邮件服务；未在 CI/生产用真实 Cloudflare 凭据验证发信，真实账户以发送测试邮件/Cloudflare Activity log 为准。`CLOUDFLARE_EMAIL_API_BASE` 仅测试/私有网关可选（默认官方、通常不设、后台不可改）；回滚 v72 前先切回 SMTP 并验证；详见[故障排查 §3.16](../config/troubleshooting.md#316-cloudflare-email-service-发信v73)。

**Share 对接（可选，v70）**：如需让 chatgpt-share-server 用户用 Share 使用码登录并同步套餐：`/admin/plans` 准备默认/PLUS 套餐 → 按需 `/admin/email` 配置发信服务（SMTP 或 Cloudflare Email Service）→ `/admin/share` 填写 Share 地址/APIAUTH、首次绑定邮箱验证模式、套餐映射与同步间隔 → 测试连接 → 保存并启用「Share 对接」与「允许 Share 使用码登录」→ 用测试 Share 使用码验证首次绑定（邮箱+密码+按需验证码）/双登录/套餐到期=Share 到期。无新增环境变量，迁移 70 自动执行；默认关闭；APIAUTH 加密只写、Share 使用码不保存不写日志；计划内关停用 **结束 Share 对接**（可离线；保留本地账号/套餐/到期/用量并可重新接入），优先于回滚 v69；详见[Share 对接指南](../config/share.md)。

**站点信息与品牌（可选，v74）**：`/admin/site` 可设置站点名称/短名称/描述、LOGO（亮/暗，PNG/JPEG/WebP ≤1 MiB）、Favicon（PNG/ICO ≤256 KiB）、页脚文本与最多 5 条链接；保存/上传后登录/注册、公开分享、聊天侧栏、管理后台、浏览器标题/favicon/页脚生效，并影响邮件 `{{site_name}}`（优先级：站点名称→邮件发件人名称→`Codex Web UI`；发件人显示名仍取邮件「发件人名称」）；「恢复默认并清除资源」清空自定义页脚/资源；默认 `Codex Web UI`/`Codex`/内置图标/默认 favicon/空页脚；升级时站点名称优先继承现有邮件发件人名称；无新增环境变量，品牌资产存数据库并随数据库备份；回滚 v73 后品牌/页脚不显示、邮件站名回退发件人名称；详见[故障排查 §3.17](../config/troubleshooting.md#317-站点信息与品牌v74)。

**官方新版 Codex 图片生成（可选，v75）**：官方新版 Codex 客户端（本地 `image_gen.imagegen` 工具 + Images API）可经本应用生成/编辑图片，接口为 `/v1/images/generations|edits`（根别名 `/images/...`）；客户端需配置本部署 `base_url`、用户 API Key 与 actor 头（`x-openai-actor-authorization`）并启用 `image_generation` 功能。图片上游默认本地 Codex 账号 + `/admin/gateway` CHATPROXY；也可在 `/admin/accounts` 远程账号弹窗开启「支持 Images API（/v1/images）」（默认关；有任一标记时只走已标记远程账号、不可用 503 `当前没有可用的远程图片上游` 不回退本地、信任校验未通过 502 `图片上游响应校验失败`、取消全部标记恢复本地；对端须实现 Images API 并通过应用的远程上游信任校验；**先部署/升级受支持的远程上游对端 → 再部署本应用 v75 → 最后标记账号**；回滚远程上游对端前先取消全部远程标记或回滚应用）。`/admin/images` 自动列出隐藏 `gpt-image-2` 策略（`/v1/models` 不展示、聊天不可选；本地无账号/CHATPROXY 时 503 `当前没有可用的本地 Codex 图片上游`）；按张计费（沿用 `/admin/settings` 图片价格，默认 `$0.05`/张）、不保存图片/不展示历史、不自动重试/不换号/300 秒超时、仅 JSON（≤64 MiB）；无需新增环境变量/管理页；真实官方客户端/账号及受支持的远程上游对端联调以发布记录为准；详见[故障排查 §3.18](../config/troubleshooting.md#318-官方新版-codex-图片生成images-apiv75)。

**使用记录与错误排查（可选，v76）**：`/admin/usage` 独立只读页（导航「使用记录」，保留 `/admin/request-logs`；管理页 21）：使用记录/错误请求/用户排行 3 Tab，支持统计卡/趋势与分布图、筛选/排序/分页、详情、CSV 导出（当前筛选、上限 50,000 行、UTF-8 BOM+CRLF、公式注入防护、不含正文/Key/Header）与 chat/responses 提示词审计跳转（同用户+模型±120 秒时间窗，非精确请求 ID）；以用量/计费记录为主、按请求 ID 关联请求日志；无请求日志的用量记录仍显示 Token/费用/图片数但请求元数据不可用；错误请求来自请求日志错误条件、受保留期限制（默认 30 天，`/admin/request-logs` 可调/关闭）；用量记录不自动清理；无新增环境变量/表/权限；迁移 76 仅查询索引；回滚 v75 后页面/接口消失、数据不变、索引可保留或 down 删除；预览截图 5 张已加入（测试环境 E2E）；E2E spec 38 5/5（legacy + strict）；完整回归/真实生产验证以发布记录为准；详见[故障排查 §3.19](../config/troubleshooting.md#319-使用记录adminusagev76)。

**版本与更新（默认开启，v71）**：安装完成后可通过顶栏版本链接或 `/admin/about`「版本与更新」查看当前镜像版本/提交/构建时间/数据库迁移版本（76）；默认每 6 小时检查公开 GHCR `latest`（只读标签元数据、不下载镜像、不自动升级），有新版本时在管理后台显示横幅/导航提示，可「忽略此版本」或关闭自动检查（手动检查仍可用）。离线/内网可关闭自动检查，不影响使用；测试/自建公开镜像源才需在 `.env` 设 `UPDATE_CHECK_SOURCE`（默认 `https://ghcr.io/xyhelper/codex-web-ui`；格式 `http(s)://host[:port]/<owner>/<repo>`；非 loopback 必须 HTTPS；不可含凭据；不支持需认证的私有 registry；非法值启动失败）。升级仍用 `./deploy.sh --backup`；详见[升级与回滚 §3](../config/upgrade.md#3-版本与更新检查v71)与[管理后台配置指南](../config/admin.md#版本与更新adminabout)。

## 7. 常用管理命令

以下命令在部署目录（`codex-web-ui/`）执行：

```bash
docker compose ps                       # 容器状态与健康
docker compose logs -f app              # 应用日志
docker compose logs -f postgres         # 数据库日志
curl -fsS http://127.0.0.1:8002/healthz # 健康检查（DB + 可用账号计数）
docker compose exec app sh -c 'wget -qO- http://127.0.0.1:8002/healthz'
docker compose exec postgres psql -U "$(grep '^POSTGRES_USER=' .env | cut -d= -f2-)" -d "$(grep '^POSTGRES_DB=' .env | cut -d= -f2-)"   # 进入 psql
docker compose restart app              # 重启应用（升级请用 ./deploy.sh）
./deploy.sh                             # 拉取镜像并安全重建（保留 .env/数据）
./deploy.sh --backup                    # 升级前备份 + 安全重建
./deploy.sh --help                      # 查看全部选项
scripts/backup.sh                       # 备份 DB + ./data/objects
scripts/restore.sh --backup backups/<时间戳>                 # 校验/演练
scripts/restore.sh --backup backups/<时间戳> --apply --yes   # 正式恢复

# 整目录打包迁移（先停服务；root 执行；归档含 .env 密钥与业务数据，请妥善保管）
docker compose down
tar -czpf /root/codex-web-ui-$(date -u +%Y%m%d-%H%M%S).tgz -C "$(dirname "$PWD")" "$(basename "$PWD")"
# 新主机：tar -xzpf ... -C /opt && cd /opt/codex-web-ui && ./deploy.sh
```

- 升级/回滚详见 [升级与回滚](../config/upgrade.md)；备份/恢复详见 [备份与恢复](../config/backup.md)；整目录迁移与旧命名卷迁移见[升级与回滚](../config/upgrade.md#整目录迁移)与 [从自建部署迁移](../config/upgrade.md#从自建部署迁移)。
- 查看数据库/迁移版本：

```bash
docker compose exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -tAc "SELECT max(version_id) FROM goose_db_version"'
```

- 若更改过 `.env` 中的 `POSTGRES_USER`/`POSTGRES_DB`，上述命令中的 `-U`/`-d` 需对应替换。
