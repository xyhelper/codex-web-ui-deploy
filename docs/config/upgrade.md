# 升级与回滚

升级只需要拉取新镜像并重建容器，**不会覆盖 `.env`、`docker-compose.yml` 或 `./data` 数据目录**；数据库迁移由应用启动时自动执行。日常升级请用 `./deploy.sh`，不要用 `git reset --hard`、删除 `data/` 等破坏性操作。

## 1. 升级前检查

1. **备份**：`./deploy.sh --backup`，或先手动 `scripts/backup.sh`；同时确认 `.env`（尤其 `CREDENTIALS_ENCRYPTION_KEY`）已单独保存。备份/恢复说明见 [备份与恢复](./backup.md)。
2. **阅读变更**：[CHANGELOG](../../CHANGELOG.md) 与当前 GHCR tag；关注默认值、配置项、升级注意事项。
3. **确认空闲**：升级会等待进行中的生成结束（默认最长 180 秒）；低峰执行。`--force` 会中断生成。
4. **确认磁盘**：镜像、备份、`data/` 与日志需要空间；可用 `df -h`、`du -sh data backups` 检查。
5. **确认 XYHELPER 接入点可用**：本机 Codex 账号与远程链末端仅支持 XYHELPER 接入点；升级前确认接入点地址可从容器访问（若接入点有变更，按 xyhelper 官方说明操作）；详见 [上游接入点指南](./upstream.md)。
6. **如使用链式远程上游（v67 起；v68 用户级权限；v69 套餐计费选项）**：v68 起远程上游权限改为用户级（迁移 68），v69 起可设置「远程上游不使用套餐/订阅」（迁移 69）。升级顺序建议 **先升级 A 到 v69**（或 A 与 B/C 同时升级），再将 B/C 等下游升级到 **v69+** 并确认链末端接入点/账号可用；升级不会自动创建/修改远程账号或开启用户权限/计费选项，已有远程账号、加密保存的对端 API Key、验证状态、用户级权限与 「不使用套餐」设置随数据库保留。**v67→v68 升级会把旧按 Key 权限合并到所属用户**（任一 Key 曾开启→用户开启→该用户全部 Key 继承），升级后请在 B/C 的 `/admin/users` 复核“远程上游”列并关闭不需要的用户；**v68→v69 只新增「远程上游不使用套餐/订阅」默认关闭列**，不改变既有行为。**启用该计费选项需 B/C 为 v69+**；开启后 peer 请求只扣 B/C 用户钱包、不消耗套餐/订阅，钱包余额不足会 402，请先在 B/C 准备并监控钱包余额。v69 未改变 B 的 403/文案；v68 A 可识别旧 v67 B 的权限拒绝提示；若 A 仍为 v67 而 B 已升 v68+，“测试连接”对权限错误可能显示为其他错误，建议先升级 A 或同步升级 A/B/C。升级后如对端升级、改地址或撤销 Key，请按[上游接入点指南 §4](./upstream.md#4-远程-codex-web-ui-上游账号链式v67)重新测试/验证或清除错误；Key 轮换/新建无需重新开启用户权限/计费方式。
7. **如使用 Share 对接（v70，迁移 70）**：升级前备份数据库/`./data`/`.env`；记录 `/admin/share` 配置/映射/绑定/未绑定与 `CREDENTIALS_ENCRYPTION_KEY`（APIAUTH 密文依赖它）；Share 迁移只新增表/列，默认关闭，不改变既有登录/套餐；升级后再到 `/admin/share` 复核配置并启用。**若计划关停 Share，优先在升级/停机窗口按 [Share 对接指南 §8](./share.md#8-结束-share-对接retire与独立运行-runbook) 执行结束对接（可离线），不要依赖回滚 v69。**

## 2. 标准升级

```bash
cd codex-web-ui
./deploy.sh --backup
```

`deploy.sh` 顺序：

1. 检查/补齐 `.env`（保留真实密钥；检测到已有 `data/` 数据目录但 `.env` 缺失或密钥为空/占位时会拒绝启动）；
2. 若指定 `--backup`：执行 `scripts/backup.sh`（失败则中止）；
3. 拉取 `CODEX_WEB_UI_TAG` 对应镜像（默认 `latest`；外部数据库只拉 app）；
4. 准备 `./data` 目录并修正 `data/objects` 属主（`10001:101`）；
5. 等待进行中的生成结束（查询 `messages` 中 `role='assistant' AND status='streaming'`；全新安装/外部库/`--force` 跳过或提示）；
6. `docker compose up -d --remove-orphans`（外部库 `--no-deps app`）；
7. 轮询 `http://<127.0.0.1 或 APP_BIND_IP>:APP_PORT/healthz`（最长 120 秒）；失败则打印 app 日志并退出非 0；
8. 清理悬空镜像并打印状态。

常用选项：

```bash
./deploy.sh                       # 升级（不预备份；推荐至少手动备份）
./deploy.sh --backup              # 升级前备份 DB + ./data/objects
./deploy.sh --wait-seconds 300    # 等待生成结束最长 300 秒
./deploy.sh --force               # 不等待，直接重建（会中断进行中的生成）
./deploy.sh --no-pull             # 不拉镜像（调试/离线）
./deploy.sh --help
```

升级后检查：

```bash
docker compose ps
curl -fsS http://127.0.0.1:8002/healthz
docker compose logs --tail=100 app
```

并在管理后台验证登录、用户/额度、Codex 账号、XYHELPER 接入点（发起真实聊天确认可用）以及关键业务（对话、附件、支付/邮件如启用）。如使用远程 Codex Web UI 上游账号（v69）：确认各跳远程账号仍为「已验证」；在 B/C 的 `/admin/users` 复核“远程上游”列（v67→v68 合并后的用户权限）与 v69「远程上游不使用套餐/订阅」设置、钱包/套餐余额；纯远程/远程优先时 A 的 `/admin/gateway` 可保持未配置，但链末端必须连接 XYHELPER 接入点；必要时自下而上重新测试/验证；Key 轮换无需重开用户权限/计费方式。

如使用 **Share 对接（v70）**：确认 `/admin/share` 配置/阶段（运行中/已结束）、Share 地址/APIAUTH 已配置（不回显）、套餐映射、最近同步状态/错误、已绑定/未绑定/Share 管理/本地管理；抽样已绑定用户邮箱+密码/Share 使用码登录与套餐到期；如升级前已结束对接或计划关停，确认结束摘要/已迁移账号与原 Share 同步套餐已本地化保留；Share 不可达时登录失败但邮箱+密码/本地功能应正常。

## 3. 固定版本与回滚

### 固定版本（推荐用于生产）

在 `.env` 中把 `CODEX_WEB_UI_TAG` 固定为具体 GHCR 版本 tag（例如 `v20261226-c93880a`），确认稳定后再升级到下一个版本：

```bash
# 查看当前运行镜像（部署目录执行）
docker compose images app

# 编辑 .env 固定版本后升级
CODEX_WEB_UI_TAG=v20261226-c93880a
./deploy.sh --backup
```

- GHCR 包页面或 `docker pull ghcr.io/xyhelper/codex-web-ui:<tag>` 可查看可用版本；`latest` 跟随最新发布。
- `./deploy.sh` 只清理悬空镜像，带 tag 的旧版本仍可从 GHCR 拉取；回滚时把 `CODEX_WEB_UI_TAG` 改回旧 tag 再 `./deploy.sh`。

### 回滚镜像

```bash
# 1) 如升级前已备份，先确认备份与加密密钥可用
# 2) 将 .env 的 CODEX_WEB_UI_TAG 改为旧版本 tag，重建应用
./deploy.sh
```

**重要限制**：

- 数据库迁移**只向前执行**，没有自动降级；新版本可能已修改表结构/数据。仅回滚镜像不一定安全，尤其是跨迁移版本回滚。
- 若新版本与旧版本数据库不兼容，使用升级前备份恢复：`scripts/restore.sh --backup backups/<升级前时间戳> --apply --yes`（会覆盖当前 DB 与 `./data/objects`；先确认已备份当前状态）；或者使用升级前整目录归档恢复。
- 回滚前先看 CHANGELOG/迁移说明，或在测试环境验证；不要在业务高峰执行。
- **远程上游账号、v68 用户级权限与 v69 计费选项**：远程 Codex Web UI 上游账号是 v67 新增能力，旧镜像（< v67）无法识别/使用；v68 起权限改为用户级（迁移 68）；v69 起新增「远程上游不使用套餐/订阅」（迁移 69，仅新增用户列）。回滚到 **v68** 时，迁移 69 down 会移除该计费设置（**设置丢失**），远程账号、用户级权限与验证状态保留；peer 请求恢复按套餐/订阅（若有效）或钱包；已发生费用不重算/不退还。回滚到 **v67** 时，再执行迁移 68 down 会把用户级权限写回该用户现有各 Key（用户开启时这些 Key 全部置 true；无 Key 的用户该标记不保留），远程账号与验证状态保留；回滚后 v67 新建 Key 默认无远程上游权限，需按 Key 重新开启。回滚到 **< v67** 仍会通过迁移 67 down 删除远程账号。回滚前先备份，优先使用升级前备份恢复；回滚后请确认远程账号、对端权限/计费状态、钱包/套餐余额，必要时重新配置/验证（回滚限制见下方）。
- **v70 Share 对接（迁移 70）**：v70 新增 Share 配置/绑定/票据/验证码与账号来源、Share 同步订阅标记。回滚到 **v69** 时，迁移 70 down 会：把 Share 同步订阅转为本地管理员订阅（保留到期/窗口/用量）、删除 Share 表与账号来源/同步标记列；本地账号/密码/本地套餐保留；Share 配置/APIAUTH/绑定关系/票据/来源标记**丢失**，v69 不识别 Share 登录/绑定/同步；回滚后再升级 v70 需重新配置且绑定关系不恢复（同邮箱再绑定会冲突）。**优先用「结束 Share 对接」而非回滚**（结束对接保留绑定/已迁移账号列表、可重新接入；改 Share 地址重置则删除旧绑定；详见 [Share 对接指南](./share.md)）。
- 回滚后再次确认：`/healthz`、管理员登录、账号解密、XYHELPER 接入点真实聊天、附件、支付/邮件；如使用远程上游，确认各跳远程账号验证、用户权限/计费方式、钱包/套餐余额与真实聊天正常；如从 v70 回滚，确认原 Share 账号可用邮箱+密码登录、原 Share 同步套餐已变成本地管理员订阅（到期/用量保留）、Share 登录/管理页消失。

## 4. 数据库迁移

- 镜像启动时自动执行 goose 迁移（`AUTO_MIGRATE=true`，保持默认）；当前镜像 v70 对应迁移版本 70（v67 新增远程 Codex Web UI 上游账号；v68 将远程上游权限改为用户级并迁移旧按 Key 权限；v69 新增用户级「远程上游不使用套餐/订阅」；v70 新增 Share 对接表/列；无新增环境变量）。
- 迁移在应用启动阶段执行，失败会导致 app 容器重启循环；查看 `docker compose logs app`/`postgres`。常见原因：数据库凭据不对、`data/postgres` 与 `.env` 不匹配、磁盘满、数据库不可达、迁移被手动改坏。
- 恢复迁移失败：**不要**删除 `data/`；先修数据库连接/磁盘；必要时用升级前备份恢复；必要时保留现场（`docker compose logs app > app.log`）。
- 生产不建议关闭 `AUTO_MIGRATE`；如确需手工控制，需自行执行迁移并在维护窗口验证，风险自负。
- 查看当前迁移版本：

```bash
docker compose exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -tAc "SELECT max(version_id) FROM goose_db_version"'
```

- 迁移前请先备份；升级后不要删除 `data/` 或 `data/postgres` 目录。

## 5. 自动更新（可选，不推荐生产）

本仓库**默认不启用**自动更新；推荐手动 `./deploy.sh --backup` 或用宿主机 cron：

```cron
# 每天 04:00 升级并备份（示例；生产请确认低峰与告警）
0 4 * * * cd /opt/codex-web-ui && ./deploy.sh --backup >>/var/log/codex-web-ui-deploy.log 2>&1
```

如确需 watchtower，可在 `.env` 设置 `COMPOSE_PROFILES=watchtower` 后执行 `./deploy.sh`：

- 仅更新带 `com.centurylinklabs.watchtower.scope=codex-web-ui` 标签的 `app` 服务（不会更新 postgres），每小时轮询 `latest`。
- **风险**：不会等待进行中的生成结束、不会自动备份、可能中断用户对话并直接触发数据库迁移；与固定 `CODEX_WEB_UI_TAG` 的受控升级不兼容（watchtower 只拉 `latest`）。
- 关闭：`.env` 清空 `COMPOSE_PROFILES`，执行 `docker compose --profile watchtower rm -sf watchtower`，再 `./deploy.sh`。

## 整目录迁移

本部署**不使用 Docker 命名卷**，数据（`./data/postgres`、`./data/objects`）、配置（`.env`）与备份（`backups/`）都在部署目录内；停止服务后可直接打包整个目录搬到新主机或新路径，无需逐项导入导出。

### 步骤

```bash
# 旧主机（部署目录示例：/opt/codex-web-ui）
cd /opt/codex-web-ui

# 1) 停止 app + postgres（只移除容器/网络；./data 保留在目录中）
docker compose down

# 2) 以 root 打包整个部署目录（保留 data/postgres 与 data/objects 的属主）
#    归档包含 .env（密钥）与业务数据，请妥善保管
tar -czpf /root/codex-web-ui-$(date -u +%Y%m%d-%H%M%S).tgz -C /opt codex-web-ui

# 3) 复制到新主机（scp/rsync 均可），在新主机解包；建议解包到同一路径
tar -xzpf codex-web-ui-*.tgz -C /opt
cd /opt/codex-web-ui

# 4) 直接启动（使用原 .env 与 ./data；自动迁移到当前镜像版本）
./deploy.sh --no-pull     # 若新主机还没有镜像，去掉 --no-pull 让脚本拉取
```

### 注意

- **迁移前先停服务**：运行中打包 `data/postgres` 可能得到不一致的数据库副本；`docker compose down` 即可（`./data` 不会被删除）。
- **属主/权限**：`data/postgres` 属主为 Postgres 用户（当前镜像如 `70:0`），`data/objects` 为 `10001:101`；请用 **root** 执行 `tar -czpf` / `tar -xzpf` 以保留属主。若用非 root 打包导致属主变化，启动前执行 `chown -R 10001:101 data/objects`（Postgres entrypoint 会修正 `data/postgres`；`./deploy.sh` 也会修正 `data/objects`）。
- **端口/域名/镜像 tag**：`.env` 会随目录带走（包括 `APP_PORT`、`CODEX_WEB_UI_TAG`、`APP_BIND_IP`、`HSTS_MAX_AGE`）；新主机如端口不同请先改 `.env`。反向代理/域名按新环境切换。
- **同一台主机**：先 `docker compose down` 旧目录（或给新目录设置不同的 `COMPOSE_PROJECT_NAME` 与 `APP_PORT`），否则容器/网络/端口会冲突；数据目录本身已按目录隔离。
- **归档安全**：归档包含 `.env`（数据库密码、`ADMIN_API_KEY`、`CREDENTIALS_ENCRYPTION_KEY`）与完整用户/账单数据；请限制文件权限（如 `chmod 600`）、加密保存、迁移后清理临时副本与旧归档。
- **验证**：启动后检查 `curl -fsS http://127.0.0.1:8002/healthz`、管理员登录、用户/额度、Codex 账号可解密、发起真实聊天确认 XYHELPER 接入点可用、附件/图片（`data/objects`）及邮件/支付（如启用）。如使用 Share 对接（v70）：Share 配置（APIAUTH 密文）、绑定记录、票据/验证码、账号来源与 Share 同步标记随数据库/加密密钥一并迁移；整目录迁移需保留 `.env`（`CREDENTIALS_ENCRYPTION_KEY` 用于解密 APIAUTH）；迁移后如 Share 地址/凭据变化需在 `/admin/share` 重新配置/测试；迁入前建议按 [Share 对接指南 §8](./share.md) 评估是否先结束对接。如使用远程 Codex Web UI 上游账号：用户级权限与「远程上游不使用套餐/订阅」（`/admin/users`）、远程账号、加密对端 Key 与验证状态随数据库保留；迁移后若 B/C 地址或端口变化，请在 A 更新对应远程账号并重新测试/验证；B/C 的 `/admin/users` 远程上游权限、计费选项、钱包/套餐与两跳验证状态需正常；链末端仍需连接 XYHELPER 接入点；Key 轮换无需重开用户权限/计费方式。
- **旧命名卷部署不适用**：若旧部署使用 Docker 命名卷（私有 `docker-compose.prod.yml` 或本仓库早期版本 `codex-web-ui_postgres_data`/`codex-web-ui_object_data`），数据不在部署目录中，请先按[从自建部署迁移](#从自建部署迁移)导出到 `./data/` 后再打包。
- **回退**：保留旧主机/旧归档直到新环境验证通过；如需回退，停新栈后在旧目录 `./deploy.sh` 或解包旧归档恢复（注意旧 `.env` 与端口）。

## 从自建部署迁移

已有自建/私有 Compose 部署（例如 `docker-compose.prod.yml`、项目名 `codex-web-ui-prod`、命名卷 `codex-web-ui-prod_postgres_prod_data` / `codex-web-ui-prod_object_data`），或本仓库早期使用命名卷 `codex-web-ui_postgres_data` / `codex-web-ui_object_data` 的版本，可迁移到当前绑定目录版本。核心原则：**保留原加密密钥与数据；先停写；不要同时让两套应用写同一个数据库**。

### 迁移前备份与停写（旧部署目录执行）

```bash
cd /opt/codex-web-ui-old     # 旧部署目录（按实际修改）
mkdir -p /root/codex-web-ui-migrate

# 1) 旧 .env / 密钥（最重要，尤其 CREDENTIALS_ENCRYPTION_KEY、ADMIN_API_KEY、POSTGRES_PASSWORD）
cp .env /root/codex-web-ui-migrate/old.env

# 2) 旧数据库（旧 compose 文件/服务名/项目名不同则按实际调整；外部库用 pg_dump 连接其 DSN）
docker compose -f docker-compose.prod.yml exec -T postgres \
  sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" -Fc' > /root/codex-web-ui-migrate/old-db.dump

# 3) 旧本地对象卷（卷名以 docker volume ls 为准；使用 S3/R2 则跳过，保留桶与凭据即可）
#    私有 compose 旧卷：codex-web-ui-prod_object_data
#    本仓库早期版本旧卷：codex-web-ui_object_data
docker run --rm -v codex-web-ui-prod_object_data:/from:ro -v /root/codex-web-ui-migrate:/backup postgres:17-alpine \
  tar -C /from -czf /backup/old-objects.tgz .

# 4) 停止旧应用写入（先不要删除旧容器/卷，保留回退路径）
docker compose -f docker-compose.prod.yml stop app
```

检查 `/root/codex-web-ui-migrate/old-db.dump` 非空且可用 `pg_restore --list` 读取；记录旧镜像版本、迁移版本、旧卷名。旧 `.env` 中的 `CHATPROXY`、`SMTP_*`、`PAYMENT_*`、`S3_*` 等产品变量**不会**被新部署读取（配置已在数据库中，无需重填）；如使用本机 Codex 账号，需在 `/admin/gateway` 重新保存可用的 XYHELPER 接入点；纯远程/链式 A 可保持未配置，但链末端必须连接 XYHELPER 接入点（v70 Share 配置/绑定/账号来源、v69 用户级权限/计费选项、远程账号、对端 Key 与验证状态若已在旧库中则随数据库/加密密钥一并迁移；从 v67 迁入时旧按 Key 权限会合并到所属用户，迁移后请复核 `/admin/users`；v69 计费选项需迁移 69、v70 Share 需迁移 70 后才会出现）。

> 本仓库早期使用命名卷的版本：把上文的旧 compose 文件/项目名/旧卷名替换为 `docker compose`（默认 `docker-compose.yml`，项目 `codex-web-ui`）与 `codex-web-ui_postgres_data` / `codex-web-ui_object_data`；旧对象卷打包命令改为 `-v codex-web-ui_object_data:/from:ro`。若旧版本仍在运行，先 `docker compose stop app`（不要 `down -v`）。

### 新部署准备（新目录执行）

```bash
git clone --depth=1 -b main https://github.com/xyhelper/codex-web-ui-deploy.git /opt/codex-web-ui
cd /opt/codex-web-ui

# 从 .env.example 生成新 .env，再填入旧部署的关键密钥；不要直接 cp old.env 覆盖（旧文件可能含无效/冲突项）
cp .env.example .env && chmod 600 .env
# 从 /root/codex-web-ui-migrate/old.env 或旧部署配置中取以下值填入新 .env：
#   POSTGRES_USER / POSTGRES_PASSWORD / POSTGRES_DB（如旧值不是 codex/codex_web_ui，保持一致）
#   ADMIN_API_KEY / ADMIN_API_KEY_ENABLED
#   CREDENTIALS_ENCRYPTION_KEY   ← 必须与旧部署完全一致，否则账号/集成凭据无法解密
#   SESSION_TTL 等按需
# 确保 PROD_DATABASE_URL 为空（旧部署使用内置 postgres 时）；若旧部署使用外部库，则填同一个 DSN
# APP_BIND_IP=127.0.0.1 / APP_PORT=8002 / CODEX_WEB_UI_TAG=latest 按需
```

> 安全提示：迁移期间旧 `.env` 含密钥，处理完请妥善保存/清理；不要把 `/root/codex-web-ui-migrate` 留在公开目录。

### 导入数据

**情况 A：旧部署使用内置 PostgreSQL 与本地对象卷（最常见）**

```bash
cd /opt/codex-web-ui

# 1) 先启动新栈，让 ./data/postgres、./data/objects 与迁移就绪
./deploy.sh

# 2) 停新应用，导入旧库（--clean 覆盖新库空结构/迁移记录；随后启动会自动迁移到当前版本）
docker compose stop app
docker compose exec -T postgres \
  sh -c 'pg_restore -U "$POSTGRES_USER" -d "$POSTGRES_DB" --clean --if-exists --no-owner --no-privileges --single-transaction' \
  < /root/codex-web-ui-migrate/old-db.dump

# 3) 恢复旧对象数据到新部署的 ./data/objects（旧备份为 tar；先清空再解包并修正属主）
find data/objects -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null || true
tar -xzpf /root/codex-web-ui-migrate/old-objects.tgz -C data/objects
chown -R 10001:101 data/objects

# 4) 启动应用（自动执行迁移），等待健康检查
./deploy.sh
```

> 也可用旧对象卷直接解包到 `data/objects`，不必先打成 tar：
> `docker run --rm -v codex-web-ui-prod_object_data:/from:ro -v "$PWD/data/objects":/to postgres:17-alpine sh -c 'cp -a /from/. /to/'`，随后 `chown -R 10001:101 data/objects`（本仓库早期版本把旧卷名换成 `codex-web-ui_object_data`）。旧 Postgres 卷也可在旧容器全部停止后直接 `cp -a` 到 `data/postgres`（需相同 PostgreSQL 大版本且确保已完整停库）；更稳妥的方式仍是本节的 `pg_dump`/`pg_restore`。

**情况 B：旧部署使用外部 PostgreSQL**

- 新 `.env` 填同一个 `PROD_DATABASE_URL`，执行 `./deploy.sh`（只启动 app）；无需 pg_restore，应用启动自动迁移；对象数据如仍在旧本地卷，按情况 A 第 3 步导出到 `data/objects`（或 `cp -a`）；如使用 S3/R2，保持同一桶与原凭据（配置在数据库中），无需搬桶。

**情况 C：旧部署使用 S3/R2 + 内置 DB**

- 按情况 A 迁移数据库；对象保持在原 S3/R2 桶（凭据已加密存于数据库，需保留原 `CREDENTIALS_ENCRYPTION_KEY` 才能解密）；无需恢复 `data/objects`。确认 `/admin/storage` 配置可读、附件正常。

### 迁移后验证与切换

1. `curl -fsS http://127.0.0.1:8002/healthz`；`docker compose ps` 均 healthy；迁移版本为当前最新（如 70）。
2. 管理员登录后台：用户/额度、Codex 账号（能解密，非“解密失败”）、模型价格、系统设置、支付/套餐、存储设置、注册/邮件设置；如使用远程上游，确认 B/C 的 `/admin/users` 远程上游权限（v67→v68 合并后复核）与 v69「远程上游不使用套餐/订阅」/钱包余额、远程账号、对端 Key 与验证状态正常；如使用 Share 对接，确认 `/admin/share` 配置/同步/绑定进度与已迁移状态正常、APIAUTH 可解密。
3. `/admin/gateway` 重新确认 XYHELPER 接入点地址；发起一次真实聊天，确认回复与用量正常、用户侧可用。纯远程/链式 A 可保持 `/admin/gateway` 未配置，但链末端必须连接 XYHELPER 接入点；远程账号必要时自下而上重新测试/验证。
4. 验证附件/图片读取（`data/objects` 或 S3/R2）、邮件发送（如启用）、支付/充值/退款（如启用）。
5. 将反向代理/域名指向新部署（若同机同端口，先停旧反代 upstream 或切换）；确认新栈稳定后，再停止/归档旧容器。**不要**对旧栈执行 `down -v` 或删除旧卷；保留旧卷与备份一段时间以便回退。
6. 建立新的备份基线：`scripts/backup.sh`，并保存新 `.env`（尤其加密密钥）；之后可直接使用整目录打包迁移。

### 回滚到旧部署

- 若新部署测试失败且旧栈未删除：停新 app、恢复旧反代/旧 compose 启动即可；若新版本已迁移数据库且旧版本不兼容新结构，则旧栈需使用迁移前的旧数据卷/备份（不要用已迁移的新库回退旧镜像）。
- 旧镜像（< v67）不支持远程 Codex Web UI 上游账号与远程上游权限；v67 镜像支持远程账号但使用旧按 Key 权限（v68 迁移回滚时会写回现有 Key）；v68 镜像支持用户级权限但无「远程上游不使用套餐/订阅」（回滚到 v68 会丢失该设置，peer 恢复套餐/钱包）；v69 镜像无 Share 对接（回滚到 v69 会移除 Share 配置/绑定/来源，Share 同步套餐转本地管理员订阅；优先用结束对接）；回退前备份，回退后需重新按旧版本能力配置上游/账号/计费/Share。
- 迁移前已用 `pg_dump` 备份旧库并打包旧对象卷；必要时恢复旧环境，避免数据不一致。

## 升级/迁移检查清单

- [ ] 已备份数据库、`./data/objects`（或桶）、`.env`/加密密钥，且验证备份可读/可恢复
- [ ] 已阅读 CHANGELOG 与上游兼容性要求
- [ ] 已确认低峰并等待进行中生成结束（或接受中断）
- [ ] 升级后 `/healthz` 通过，迁移版本符合预期，`data/objects` 属主正确
- [ ] 管理员登录、账号解密、XYHELPER 接入点真实聊天、附件、关键支付/邮件正常
- [ ] （如使用远程上游）各跳远程账号仍为已验证、真实聊天正常；B/C 的 `/admin/users` 用户级权限已复核（v67→v68 合并后）；v69「远程上游不使用套餐/订阅」设置与钱包/套餐余额已确认；链末端连接 XYHELPER 接入点；对端升级/改地址后已重新验证；Key 轮换无需重开用户权限/计费方式
- [ ] （如使用 Share 对接）`/admin/share` 配置/同步/绑定进度与已迁移状态已确认；已绑定用户邮箱+密码/Share 登录与套餐到期正常；Share 关闭/结束对接按 runbook 执行；`CREDENTIALS_ENCRYPTION_KEY` 与备份可用
- [ ] 新备份基线已建立并异地保存
- [ ] 旧部署已停止写入并保留回退路径（迁移场景）；整目录迁移已停服务、root 打包/解包
