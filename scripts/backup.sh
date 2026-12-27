#!/usr/bin/env bash
# 备份 Codex Web UI 的 PostgreSQL 数据库与本地对象目录（./data/objects）。
#
# 输出：backups/<UTC YYYYMMDD-HHMMSS>/{db.dump,objects.tgz?,manifest.json}
#  - db.dump：pg_dump custom 格式（-Fc），可用 pg_restore 校验/恢复
#  - objects.tgz：本地对象目录 ./data/objects 的打包（使用 S3/R2 时可 --no-objects 跳过）
#  - manifest.json：时间、镜像 tag、迁移版本、文件大小与 sha256（不含任何密钥/DSN）
#
# 注意：
#  - 必须同时备份 .env（尤其 CREDENTIALS_ENCRYPTION_KEY）；本脚本不会备份密钥。
#  - data/ 是部署目录内的相对路径绑定挂载；本脚本只备份其中对象部分（数据库另行 pg_dump）。
#    若要把整个部署目录打包迁移，请先停服务再打包（见 docs/config/upgrade.md「整目录迁移」）。
#  - 在线备份时数据库快照与对象目录可能不是同一时刻；重要升级前建议低峰/停写执行。
#  - 建议以 root（或对 data/、backups/ 有读写权限且可执行 docker 的用户）运行。
#  - 需要 python3（生成/校验 manifest）、tar、docker compose 等基础工具。
set -Eeuo pipefail
umask 077

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
COMPOSE_FILE="${COMPOSE_FILE:-$ROOT/docker-compose.yml}"
COMPOSE=(docker compose -f "$COMPOSE_FILE")
BACKUP_DIR="${BACKUP_DIR:-$ROOT/backups}"
case "$BACKUP_DIR" in /*) ;; *) BACKUP_DIR="$ROOT/$BACKUP_DIR" ;; esac
RETENTION_DAYS="${RETENTION_DAYS:-14}"
NO_OBJECTS="${NO_OBJECTS:-0}"
HELPER_IMAGE="${HELPER_IMAGE:-postgres:17-alpine}"
DATA_DIR="${DATA_DIR:-$ROOT/data}"
BACKUP_LOCK="${BACKUP_LOCK:-1}"

info() { printf '[backup] %s\n' "$*"; }
warn() { printf '[backup] 警告：%s\n' "$*" >&2; }
die() { printf '[backup] 错误：%s\n' "$*" >&2; exit 1; }
usage() {
  cat <<'USAGE'
用法：scripts/backup.sh [选项]

选项：
  --no-objects          只备份数据库（使用 S3/R2 或外部对象存储时必须另行备份桶）
  --retention-days N    自动清理超过 N 天的旧备份（默认 14；0 = 不清理）
  --help                显示本帮助

环境变量：
  BACKUP_DIR            备份根目录（默认 ./backups）
  COMPOSE_FILE          compose 文件（默认 ./docker-compose.yml）
  PROD_DATABASE_URL     外部 PostgreSQL DSN（默认读取 .env；留空则备份内置 postgres）
  DATA_DIR              数据目录（默认 ./data；对象目录为 $DATA_DIR/objects）
  HELPER_IMAGE          pg_dump/pg_restore 辅助镜像（默认 postgres:17-alpine）
  BACKUP_LOCK=0         不获取目录锁（仅 restore.sh 内部调用安全备份时使用）

输出：$BACKUP_DIR/<UTC YYYYMMDD-HHMMSS>/{db.dump,objects.tgz?,manifest.json}
USAGE
}

while [ $# -gt 0 ]; do
  case "$1" in
    --no-objects) NO_OBJECTS=1; shift ;;
    --retention-days)
      [ $# -ge 2 ] || die "--retention-days 需要整数参数"
      RETENTION_DAYS="$2"; shift 2 ;;
    --retention-days=*) RETENTION_DAYS="${1#*=}"; shift ;;
    --help|-h) usage; exit 0 ;;
    *) die "未知参数：$1（使用 --help 查看用法）" ;;
  esac
done
case "$RETENTION_DAYS" in ''|*[!0-9]*) die "保留天数必须是非负整数：$RETENTION_DAYS" ;; esac

command -v docker >/dev/null 2>&1 || die "未找到 docker"
docker compose version >/dev/null 2>&1 || die "未找到 docker compose v2"
command -v python3 >/dev/null 2>&1 || die "未找到 python3（备份清单/校验需要）"
command -v tar >/dev/null 2>&1 || die "未找到 tar（打包对象目录需要）"
[ -f "$COMPOSE_FILE" ] || die "缺少 compose 文件：$COMPOSE_FILE"
case "$DATA_DIR" in /*) ;; *) DATA_DIR="$ROOT/$DATA_DIR" ;; esac
OBJECTS_DATA_DIR="$DATA_DIR/objects"

trim_value() {
  local v="$1"; v="${v%$'\r'}"; v="${v#\"}"; v="${v%\"}"; v="${v#\'}"; v="${v%\'}"; printf '%s' "$v"
}
env_val() {
  local key="$1" line
  [ -f "$ROOT/.env" ] || { printf ''; return 0; }
  line="$(grep -m1 -E "^${key}=" "$ROOT/.env" 2>/dev/null || true)"
  [ -n "$line" ] || { printf ''; return 0; }
  trim_value "${line#*=}"
}
effective() {
  local key="$1" default="${2:-}" value
  value="${!key:-}"
  if [ -z "$value" ]; then value="$(env_val "$key")"; fi
  if [ -z "$value" ]; then value="$default"; fi
  printf '%s' "$value"
}

PROD_DSN="$(effective PROD_DATABASE_URL '')"
PG_USER="$(effective POSTGRES_USER 'codex')"
PG_DB="$(effective POSTGRES_DB 'codex_web_ui')"
APP_TAG="$(effective CODEX_WEB_UI_TAG 'latest')"
EXTERNAL_DB=0
[ -n "$PROD_DSN" ] && EXTERNAL_DB=1

ensure_helper() {
  if ! docker image inspect "$HELPER_IMAGE" >/dev/null 2>&1; then
    info "拉取辅助镜像 $HELPER_IMAGE ..."
    docker pull "$HELPER_IMAGE" >/dev/null || die "无法拉取辅助镜像 $HELPER_IMAGE"
  fi
}

mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR" 2>/dev/null || true
LOCK_DIR="$BACKUP_DIR/.lock"
if [ "$BACKUP_LOCK" = "1" ]; then
  if ! mkdir "$LOCK_DIR" 2>/dev/null; then
    die "另一个备份/恢复任务正在运行（$LOCK_DIR）。如确认无任务，请删除该锁目录后重试。"
  fi
fi
TMP_DIR=""
TS="$(date -u +%Y%m%d-%H%M%S)"
cleanup() {
  [ -n "$TMP_DIR" ] && [ -d "$TMP_DIR" ] && rm -rf "$TMP_DIR"
  if [ "$BACKUP_LOCK" = "1" ]; then rmdir "$LOCK_DIR" 2>/dev/null || true; fi
}
trap cleanup EXIT

TMP_DIR="$(mktemp -d "$BACKUP_DIR/.tmp-${TS}-XXXXXX")"
chmod 700 "$TMP_DIR"

info "开始备份（UTC ${TS}；数据库模式：$([ "$EXTERNAL_DB" = "1" ] && echo '外部 PostgreSQL' || echo '内置 postgres')）"

# ---- 1. 数据库 ----
if [ "$EXTERNAL_DB" = "1" ]; then
  ensure_helper
  info "pg_dump 外部数据库 → db.dump"
  docker run --rm --network host "$HELPER_IMAGE" pg_dump -Fc "$PROD_DSN" >"$TMP_DIR/db.dump" \
    || die "pg_dump 外部数据库失败（检查 PROD_DATABASE_URL、网络与权限）"
  MIGRATION="$(docker run --rm --network host "$HELPER_IMAGE" psql "$PROD_DSN" -tAc "SELECT max(version_id) FROM goose_db_version" 2>/dev/null | tr -d '[:space:]' || true)"
else
  if [ -z "$("${COMPOSE[@]}" ps -q postgres 2>/dev/null | head -1 || true)" ]; then
    die "内置 postgres 未运行；请先 ./deploy.sh 启动，或检查 COMPOSE_FILE"
  fi
  info "pg_dump 内置数据库 → db.dump"
  "${COMPOSE[@]}" exec -T postgres sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" -Fc' >"$TMP_DIR/db.dump" \
    || die "pg_dump 失败（查看 docker compose logs postgres）"
  MIGRATION="$("${COMPOSE[@]}" exec -T postgres psql -U "$PG_USER" -d "$PG_DB" -tAc "SELECT max(version_id) FROM goose_db_version" 2>/dev/null | tr -d '[:space:]' || true)"
fi
[ -s "$TMP_DIR/db.dump" ] || die "db.dump 为空，备份失败"
ensure_helper
docker run --rm -i "$HELPER_IMAGE" pg_restore --list <"$TMP_DIR/db.dump" >/dev/null 2>&1 \
  || die "db.dump 无法被 pg_restore 读取（备份可能损坏）"
info "数据库备份完成（migration=${MIGRATION:-未知}）"

# ---- 2. 本地对象目录（./data/objects） ----
OBJECT_INCLUDED=false
if [ "$NO_OBJECTS" = "1" ]; then
  info "按 --no-objects 跳过对象目录备份（如使用 S3/R2，请另行备份桶）"
else
  if [ ! -d "$OBJECTS_DATA_DIR" ]; then
    warn "未发现对象目录 $OBJECTS_DATA_DIR（可能尚未启动，或使用外部对象存储）；跳过对象备份"
  elif [ -z "$(ls -A "$OBJECTS_DATA_DIR" 2>/dev/null || true)" ]; then
    info "对象目录为空（可能尚未上传附件/生成图片，或使用 S3/R2）；仍生成空 objects.tgz 以便同时间点恢复"
    tar -C "$OBJECTS_DATA_DIR" -czf "$TMP_DIR/objects.tgz" . || die "生成空 objects.tgz 失败"
    OBJECT_INCLUDED=true
  else
    info "打包对象目录 data/objects → objects.tgz"
    tar -C "$OBJECTS_DATA_DIR" -czf "$TMP_DIR/objects.tgz" . \
      || die "对象目录备份失败（$OBJECTS_DATA_DIR；建议以 root 运行）"
    tar -tzf "$TMP_DIR/objects.tgz" >/dev/null 2>&1 \
      || die "objects.tgz 校验失败"
    OBJECT_INCLUDED=true
    info "对象目录备份完成"
  fi
fi

# ---- 3. manifest（不含密钥/DSN） ----
chmod 600 "$TMP_DIR/db.dump" 2>/dev/null || true
[ -f "$TMP_DIR/objects.tgz" ] && chmod 600 "$TMP_DIR/objects.tgz" 2>/dev/null || true
info "生成 manifest.json 与 sha256 校验..."
CREATED_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
CREATED_UNIX="$(date -u +%s)"
APP_IMAGE="ghcr.io/xyhelper/codex-web-ui:${APP_TAG}"
python3 - "$TMP_DIR" "$CREATED_AT" "$CREATED_UNIX" "$APP_IMAGE" "$MIGRATION" "$([ "$EXTERNAL_DB" = "1" ] && echo external || echo bundled)" "$OBJECT_INCLUDED" "data/objects" "$RETENTION_DAYS" <<'PY'
import hashlib, json, os, sys
out, created_at, created_unix, app_image, migration, db_mode, obj_included, obj_dir, retention = sys.argv[1:10]
files = {}
for name in ("db.dump", "objects.tgz"):
    path = os.path.join(out, name)
    if not os.path.isfile(path):
        continue
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    files[name] = {"size": os.path.getsize(path), "sha256": h.hexdigest()}
manifest = {
    "format_version": 1,
    "created_at": created_at,
    "created_at_unix": int(created_unix),
    "app_image": app_image,
    "migration_version": migration or "",
    "database_mode": db_mode,
    "retention_days": int(retention),
    "objects": {
        "included": obj_included == "true",
        "dir": obj_dir,
        "file": "objects.tgz" if obj_included == "true" else None,
    },
    "files": files,
}
with open(os.path.join(out, "manifest.json"), "w", encoding="utf-8") as f:
    json.dump(manifest, f, ensure_ascii=False, indent=2, sort_keys=True)
    f.write("\n")
PY
[ -s "$TMP_DIR/manifest.json" ] || die "manifest.json 生成失败"

# ---- 4. 原子落盘 ----
FINAL="$BACKUP_DIR/$TS"
if [ -e "$FINAL" ]; then FINAL="$BACKUP_DIR/${TS}-2"; fi
mv "$TMP_DIR" "$FINAL"
TMP_DIR=""

# ---- 5. 保留期清理（仅清理带 manifest 的旧备份目录） ----
if [ "$RETENTION_DAYS" -gt 0 ]; then
  while IFS= read -r old; do
    [ -n "$old" ] || continue
    [ -f "$old/manifest.json" ] || continue
    rm -rf "$old"
    info "已清理过期备份：$(basename "$old")（超过 ${RETENTION_DAYS} 天）"
  done < <(find "$BACKUP_DIR" -mindepth 1 -maxdepth 1 -type d -name '20*' -mtime +"$RETENTION_DAYS" 2>/dev/null | sort)
fi

SIZE="$(du -sh "$FINAL" 2>/dev/null | awk '{print $1}')"
echo
info "备份完成：$FINAL（${SIZE:-未知大小}）"
echo "  恢复演练（只校验，不改动）：scripts/restore.sh --backup $FINAL"
echo "  正式恢复（先停应用并自动安全备份）：scripts/restore.sh --backup $FINAL --apply --yes"
echo "  ⚠️ 请另行备份 .env（尤其 CREDENTIALS_ENCRYPTION_KEY）；没有它数据库中的账号令牌/集成凭据无法解密。"
if [ "$OBJECT_INCLUDED" = "false" ]; then
  echo "  提示：本次未包含本地对象目录；如使用 S3/R2，请确保数据库与桶来自同一时间点。"
fi
echo "  提示：如需整目录迁移，请先停服务，再打包整个部署目录（含 .env、data/、backups/），见 docs/config/upgrade.md#整目录迁移。"
