# 备份与恢复

本部署的数据全部位于部署目录内（不使用 Docker 命名卷），需要保护的内容分三部分：

1. **PostgreSQL 数据库**：位于 `./data/postgres/`；包含用户、会话、消息、Codex 账号密文、额度/账单、支付/订阅、模型价格、系统设置、注册/邮件 outbox 等。脚本用 `pg_dump` 做逻辑备份（得到 `db.dump`），不直接打包正在运行的数据库目录。
2. **本地对象目录**：`./data/objects/`（附件与生成图片）；若管理员已切换到 S3/R2，则改为备份对应桶。
3. **`.env`（尤其 `CREDENTIALS_ENCRYPTION_KEY`）**：不在数据库中，仓库脚本也不会自动备份。**没有原加密密钥，数据库里的账号令牌、SMTP/支付/存储凭据与邮件正文无法解密**。

> 重要：`CREDENTIALS_ENCRYPTION_KEY` 一旦导入账号/保存加密设置就**不可更换**。请把 `.env`（至少加密密钥与 `ADMIN_API_KEY`）保存在密码管理器或离线介质，并与数据库备份分开存放。

## 0. 两种迁移/备份方式

| 目标 | 推荐方式 |
| --- | --- |
| 日常/定时备份、单表/整库恢复演练 | `scripts/backup.sh` / `scripts/restore.sh`（DB 逻辑备份 + `./data/objects` 打包） |
| 整机/整目录迁移（连同 `.env`、`data/`、`backups/` 一起搬走） | 停止服务后直接打包整个部署目录，见 [升级与回滚 §整目录迁移](./upgrade.md#整目录迁移) |

脚本不会备份 `.env`；整目录打包则天然包含 `.env`、`data/postgres`、`data/objects`、`backups/`（归档含密钥与业务数据，请妥善保管）。

## 1. 使用脚本（推荐）

脚本位于 `scripts/`，在部署目录执行；需要 `python3`（清单/校验）、`tar` 与 Docker Compose v2；**建议以 root 运行**（读取 `data/objects`、修正属主）。

### 备份

```bash
# 数据库 + ./data/objects → backups/<UTC YYYYMMDD-HHMMSS>/{db.dump,objects.tgz?,manifest.json}
scripts/backup.sh

# 只备份数据库（使用 S3/R2 时；对象桶需另行备份）
scripts/backup.sh --no-objects

# 自定义保留天数（默认 14 天；0 = 不清理）与备份目录
scripts/backup.sh --retention-days 30
BACKUP_DIR=/mnt/backup/codex-web-ui scripts/backup.sh

# 自定义数据目录（默认 ./data；对象目录为 $DATA_DIR/objects）
DATA_DIR=/opt/codex-web-ui/data scripts/backup.sh
```

- `db.dump` 为 `pg_dump -Fc` custom 格式，可被 `pg_restore` 校验/恢复；`objects.tgz` 为 `./data/objects` 的打包（`tar` 在宿主机执行，保留文件属主）；`manifest.json` 记录 UTC 时间、镜像 tag、迁移版本、数据库模式、对象目录（`data/objects`）、文件大小与 sha256（**不含**任何密钥/DSN）。
- 备份先写入临时目录，校验通过后原子落盘；同一备份目录有锁（`backups/.lock`），防止并发备份/恢复。
- 备份文件权限受限（`umask 077`，目录 700）；**请复制到异机/加密介质**，不要放在 Web 根目录或 Git 仓库。
- 默认保留期清理只删除带 `manifest.json` 的旧时间戳目录；不会删除不是本脚本生成的目录。
- 支持内置 PostgreSQL 与外部 `PROD_DATABASE_URL`（通过一次性 `postgres:17-alpine` 容器连接；需宿主机能直连 DSN）。
- 对象目录默认 `./data/objects`；若为空（尚未上传/使用 S3/R2）会生成空 `objects.tgz`，仍可按同一时间点恢复。使用 S3/R2 时请加 `--no-objects` 并另行备份桶。
- 升级前备份可直接用：`./deploy.sh --backup`（在拉取镜像/重建前执行 `scripts/backup.sh`，失败则中止升级）。

### 恢复

```bash
# 1) 只校验并查看恢复计划（dry-run，不改动任何数据）
scripts/restore.sh --backup backups/20261227-031500

# 2) 正式恢复（--apply 需要 --yes 或 RESTORE_CONFIRM=yes）
scripts/restore.sh --backup backups/20261227-031500 --apply --yes

# 可选：仅 DB / 仅对象目录 / 跳过对象目录 / 跳过安全备份 / 指定备份根目录
scripts/restore.sh --backup 20261227-031500 --apply --yes --db-only
scripts/restore.sh --backup 20261227-031500 --apply --yes --objects-only
scripts/restore.sh --backup 20261227-031500 --apply --yes --no-objects
scripts/restore.sh --backup 20261227-031500 --apply --yes --no-safety-backup
BACKUP_DIR=/mnt/backup/codex-web-ui scripts/restore.sh --backup 20261227-031500 --apply --yes
```

恢复流程（`--apply`）：

1. 校验 `manifest.json`、文件大小与 sha256、`db.dump` 可读、`objects.tgz` 可解包；失败即拒绝。
2. **安全备份当前状态**（默认执行一次 `scripts/backup.sh`；失败则中止，`--no-safety-backup` 可跳过但不推荐）。
3. 确保内置 postgres 运行（外部库模式跳过）→ **停止 app**（避免写入竞争）。
4. `pg_restore --clean --if-exists --no-owner --no-privileges --single-transaction` 覆盖恢复数据库（内置或外部 DSN）。
5. 恢复本地对象目录 `./data/objects`：清空目标目录、解包 `objects.tgz`，并**修正属主为 `10001:101`**（`DATA_DIR` 可覆盖数据目录；备份未包含对象或 `--db-only/--no-objects` 时跳过）。
6. 重新启动 app，等待 `/healthz` 通过，并输出恢复后的迁移版本；失败时尽量重新启动 app 并保留安全备份路径。

前提与注意：

- **`.env` 的 `CREDENTIALS_ENCRYPTION_KEY` 必须与备份时一致**；数据库密码/`POSTGRES_USER`/`POSTGRES_DB` 需匹配目标环境。
- 备份的数据库与 `./data/objects` 应来自**同一时间点**；脚本在线备份时两者可能不是同一时刻，重要升级前建议低峰/停写执行。
- 恢复会覆盖目标数据库与 `./data/objects`。**不要对生产直接做未演练的恢复**；先在隔离环境演练。
- 新环境恢复时目标就是当前部署目录的 `./data/objects`（`DATA_DIR` 可覆盖）；无需 Docker 卷操作。脚本兼容读取旧版 manifest 中的对象卷记录（`objects.volume`），`objects.tgz` 内容格式一致。
- 使用 S3/R2 时脚本无法备份桶；请按同一时间点另行备份/恢复桶（可用 `--no-objects`）。
- `./data/postgres` 由 Postgres 管理；恢复数据库请用 `pg_restore`（脚本已做），不要手工替换运行中的 `data/postgres` 文件。

### 定时备份示例（cron）

```cron
# 每天 03:30 备份并保留 14 天（路径按实际部署目录修改）
30 3 * * * cd /opt/codex-web-ui && BACKUP_DIR=/mnt/backup/codex-web-ui scripts/backup.sh >>/var/log/codex-web-ui-backup.log 2>&1
```

建议同时对备份目录做异地同步/加密，并定期检查失败告警与磁盘空间。

## 2. 手动备份/恢复（脚本不可用时）

> 以下命令在部署目录执行（`./data` 为默认数据目录）；优先使用脚本以避免对象目录/权限/校验遗漏。Docker 数据目录文件属主为 `70:0`（postgres）与 `10001:101`（objects），请以 root 操作。

备份数据库（custom 格式）：

```bash
docker compose exec -T postgres sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" -Fc' > backup-$(date -u +%Y%m%d-%H%M%S).dump
```

备份本地对象目录（宿主机 `tar`，保留属主）：

```bash
TS=$(date -u +%Y%m%d-%H%M%S)
tar -C data/objects -czpf objects-$TS.tgz .
```

恢复（先停 app；DB 与对象需同一时间点）：

```bash
docker compose stop app

# 数据库（内置）
docker compose exec -T postgres sh -c 'pg_restore -U "$POSTGRES_USER" -d "$POSTGRES_DB" --clean --if-exists --no-owner --no-privileges --single-transaction' < backup-20261227-031500.dump

# 对象目录（清空后解包，并修正属主；只恢复本地对象存储时）
mkdir -p data/objects
find data/objects -mindepth 1 -maxdepth 1 -exec rm -rf {} +
tar -xzf objects-20261227-031500.tgz -C data/objects
chown -R 10001:101 data/objects

docker compose up -d
curl -fsS http://127.0.0.1:8002/healthz
```

外部 PostgreSQL 的手动备份/恢复请使用 `pg_dump`/`pg_restore` 连接 `PROD_DATABASE_URL`（或数据库厂商工具），对象目录方式相同。

## 3. 恢复后验证

1. `curl -fsS http://127.0.0.1:8002/healthz` 返回 200；`docker compose ps` 中 app/postgres 均 healthy。
2. 迁移版本与备份 manifest 中 `migration_version` 一致（如 `SELECT max(version_id) FROM goose_db_version` → 66）。
3. `stat -c '%u:%g %n' data/objects` 为 `10001:101`，`data/objects` 内文件存在且 app 可读写。
4. 管理员登录后台，检查：用户与额度、Codex 账号（能解密/显示，非错误）、模型价格、系统设置、注册/邮件设置、支付设置、对象存储设置。
5. 用户登录并验证一次：历史会话可见、发送聊天成功（上游与账号正常时）、附件/图片能打开（对象目录或 S3 桶恢复成功）。
6. 如使用邮件：`/admin/email` 队列/设置正常；必要时发测试邮件。
7. 记录恢复时间、使用的备份目录与安全备份位置；将最新备份复制到异地。

## 4. 常见失败与处理

| 现象 | 原因/处理 |
| --- | --- |
| `pg_dump`/`pg_restore` 认证失败 | `.env` 的 `POSTGRES_PASSWORD` 与 `data/postgres` 初始化时不一致；恢复原 `.env` 或备份，不要删除 `data/` |
| 恢复后账号/集成凭据报解密失败 | `CREDENTIALS_ENCRYPTION_KEY` 与备份时不一致；恢复原 `.env` 或备份，不可用新密钥解密 |
| `objects.tgz` 缺失/恢复后附件 404 | 备份时用了 `--no-objects`，或使用 S3/R2 未恢复桶；按同一时间点恢复对象 |
| 附件上传失败/无法写入对象目录 | `data/objects` 属主不是 `10001:101`；执行 `chown -R 10001:101 data/objects` 或重新 `./deploy.sh`（以 root） |
| 备份脚本提示已有锁 | 另一个备份/恢复正在运行；确认无任务后删除 `backups/.lock`（不要在有任务运行时删除） |
| 备份对象目录失败 | 未以 root 运行无法读取 `10001` 属主的对象文件；使用 root 或 `sudo` 执行 |
| 恢复后 app 未通过健康检查 | `docker compose logs --tail=100 app`；确认 DB 可用、加密密钥正确；失败时用安全备份再次恢复或回退升级前备份 |
| 磁盘满 | 清理旧备份（`--retention-days`）、清理悬空镜像（`docker image prune -f`）、检查 `data/objects` 与 `data/postgres` 占用；确保备份目录在足够容量的分区 |
| 外部库备份失败 | 确认宿主机可访问 `PROD_DATABASE_URL`（网络/白名单/TLS）；脚本用 `--network host` 的一次性容器连接 |

更多排障见 [故障排查](./troubleshooting.md)；升级/回滚见 [升级与回滚](./upgrade.md)；整目录迁移见 [升级与回滚 §整目录迁移](./upgrade.md#整目录迁移)。
