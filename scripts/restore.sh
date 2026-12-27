#!/usr/bin/env bash
# 恢复由 scripts/backup.sh 生成的备份（数据库 + 本地对象目录 ./data/objects）。
#
# 安全默认：
#   * 不带 --apply：只校验 manifest/sha256/db.dump/objects.tgz 并打印恢复计划，不改动任何数据。
#   * --apply 必须同时 --yes（或 RESTORE_CONFIRM=yes）：先做一次升级前安全备份，再停 app、
#     恢复数据库与对象目录、启动 app 并做健康检查；任何失败都会尽量重新启动 app。
#   * 恢复前请确认 .env（尤其 CREDENTIALS_ENCRYPTION_KEY）与备份时一致，否则加密数据无法解密。
#   * 目标对象目录为部署目录下的 ./data/objects（相对路径绑定挂载）；也可用 DATA_DIR 覆盖。
#   * 使用 S3/R2 时本脚本只恢复数据库；对象桶需按同一时间点另行恢复。
#   * 建议以 root 运行（读取/恢复 ./data 与 chown 10001:101 需要权限）。
set -Eeuo pipefail
umask 077

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
COMPOSE_FILE="${COMPOSE_FILE:-$ROOT/docker-compose.yml}"
COMPOSE=(docker compose -f "$COMPOSE_FILE")
BACKUP_DIR="${BACKUP_DIR:-$ROOT/backups}"
case "$BACKUP_DIR" in /*) ;; *) BACKUP_DIR="$ROOT/$BACKUP_DIR" ;; esac
HELPER_IMAGE="${HELPER_IMAGE:-postgres:17-alpine}"
DATA_DIR="${DATA_DIR:-$ROOT/data}"

info() { printf '[restore] %s\n' "$*"; }
warn() { printf '[restore] 警告：%s\n' "$*" >&2; }
die() { printf '[restore] 错误：%s\n' "$*" >&2; exit 1; }
usage() {
  cat <<'USAGE'
用法：scripts/restore.sh --backup <备份目录|时间戳> [选项]

必填：
  --backup PATH         备份目录（如 backups/20261227-031500）或时间戳（如 20261227-031500）

选项：
  --apply               执行恢复（默认只校验并打印计划，不做任何修改）
  --yes                 确认执行（--apply 时必需；或用 RESTORE_CONFIRM=yes）
  --db-only             只恢复数据库
  --objects-only        只恢复本地对象目录（./data/objects）
  --no-objects          恢复数据库但跳过对象目录（S3/R2 场景）
  --no-safety-backup    恢复前不做安全备份（不推荐）
  --help                显示本帮助

环境变量：
  BACKUP_DIR            备份根目录（默认 ./backups）
  COMPOSE_FILE          compose 文件（默认 ./docker-compose.yml）
  PROD_DATABASE_URL     外部 PostgreSQL DSN（默认读取 .env；留空则使用内置 postgres）
  DATA_DIR              数据目录（默认 ./data；对象目录为 $DATA_DIR/objects）
  HELPER_IMAGE          辅助镜像（默认 postgres:17-alpine）
  RESTORE_CONFIRM=yes   等价于 --yes
USAGE
}

BACKUP_ARG=""
APPLY=0
YES=0
DB_ONLY=0
OBJECTS_ONLY=0
NO_OBJECTS=0
SAFETY_BACKUP=1

while [ $# -gt 0 ]; do
  case "$1" in
    --backup)
      [ $# -ge 2 ] || die "--backup 需要备份目录或时间戳"
      BACKUP_ARG="$2"; shift 2 ;;
    --backup=*) BACKUP_ARG="${1#*=}"; shift ;;
    --apply) APPLY=1; shift ;;
    --yes) YES=1; shift ;;
    --db-only) DB_ONLY=1; shift ;;
    --objects-only) OBJECTS_ONLY=1; shift ;;
    --no-objects) NO_OBJECTS=1; shift ;;
    --no-safety-backup) SAFETY_BACKUP=0; shift ;;
    --help|-h) usage; exit 0 ;;
    *) die "未知参数：$1（使用 --help 查看用法）" ;;
  esac
done
[ -n "$BACKUP_ARG" ] || { usage >&2; die "必须用 --backup 指定备份目录或时间戳"; }
if [ "$DB_ONLY" = "1" ] && [ "$OBJECTS_ONLY" = "1" ]; then die "--db-only 与 --objects-only 不能同时使用"; fi
[ "${RESTORE_CONFIRM:-}" = "yes" ] && YES=1

command -v docker >/dev/null 2>&1 || die "未找到 docker"
docker compose version >/dev/null 2>&1 || die "未找到 docker compose v2"
command -v python3 >/dev/null 2>&1 || die "未找到 python3（校验备份清单需要）"
command -v curl >/dev/null 2>&1 || die "未找到 curl"
command -v tar >/dev/null 2>&1 || die "未找到 tar（解包对象目录需要）"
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
APP_BIND_IP_EFF="$(effective APP_BIND_IP '127.0.0.1')"
APP_PORT_EFF="$(effective APP_PORT '8002')"
EXTERNAL_DB=0
[ -n "$PROD_DSN" ] && EXTERNAL_DB=1

# ---- 定位备份目录 ----
if [ -d "$BACKUP_ARG" ]; then
  DIR="$(cd "$BACKUP_ARG" && pwd)"
elif [ -d "$BACKUP_DIR/$BACKUP_ARG" ]; then
  DIR="$BACKUP_DIR/$BACKUP_ARG"
else
  die "找不到备份目录：$BACKUP_ARG（也不是 $BACKUP_DIR 下的时间戳）"
fi
[ -f "$DIR/manifest.json" ] || die "备份目录缺少 manifest.json：$DIR"
[ -f "$DIR/db.dump" ] || die "备份目录缺少 db.dump：$DIR"

# ---- 校验备份 ----
info "校验备份：$DIR"
python3 - "$DIR" <<'PY' || exit 1
import hashlib, json, os, sys
d = sys.argv[1]
with open(os.path.join(d, "manifest.json"), encoding="utf-8") as f:
    m = json.load(f)
if m.get("format_version") != 1:
    raise SystemExit(f"不支持的备份格式版本：{m.get('format_version')!r}")
files = m.get("files") or {}
for name in ("db.dump", "objects.tgz"):
    path = os.path.join(d, name)
    if name not in files:
        continue
    if not os.path.isfile(path):
        raise SystemExit(f"备份文件缺失：{name}")
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 1024), b""):
            h.update(chunk)
    if h.hexdigest() != files[name].get("sha256"):
        raise SystemExit(f"sha256 校验失败：{name}")
    if os.path.getsize(path) != files[name].get("size"):
        raise SystemExit(f"文件大小不匹配：{name}")
print(f"备份时间：{m.get('created_at')}；镜像：{m.get('app_image')}；迁移版本：{m.get('migration_version') or '未知'}；数据库模式：{m.get('database_mode')}")
print(f"对象目录：{'包含（备份记录：' + str((m.get('objects') or {}).get('dir') or (m.get('objects') or {}).get('volume') or 'data/objects') + '）' if (m.get('objects') or {}).get('included') else '不包含'}")
PY

ensure_helper() {
  if ! docker image inspect "$HELPER_IMAGE" >/dev/null 2>&1; then
    info "拉取辅助镜像 $HELPER_IMAGE ..."
    docker pull "$HELPER_IMAGE" >/dev/null || die "无法拉取辅助镜像 $HELPER_IMAGE"
  fi
}
ensure_helper
docker run --rm -i "$HELPER_IMAGE" pg_restore --list <"$DIR/db.dump" >/dev/null 2>&1 \
  || die "db.dump 无法被 pg_restore 读取，拒绝恢复"

OBJECT_INCLUDED="$(python3 - "$DIR/manifest.json" <<'PY'
import json, sys
m = json.load(open(sys.argv[1], encoding="utf-8"))
print("1" if (m.get("objects") or {}).get("included") and "objects.tgz" in (m.get("files") or {}) else "0")
PY
)"
OBJECT_BACKUP_DIR="$(python3 - "$DIR/manifest.json" <<'PY'
import json, sys
m = json.load(open(sys.argv[1], encoding="utf-8"))
o = m.get("objects") or {}
print(o.get("dir") or o.get("volume") or "data/objects")
PY
)"
if [ "$OBJECT_INCLUDED" = "1" ]; then
  tar -tzf "$DIR/objects.tgz" >/dev/null 2>&1 \
    || die "objects.tgz 校验失败，拒绝恢复"
fi

RESTORE_DB=1
if [ "$OBJECTS_ONLY" = "1" ]; then RESTORE_DB=0; fi
RESTORE_OBJECTS=1
if [ "$DB_ONLY" = "1" ] || [ "$NO_OBJECTS" = "1" ] || [ "$OBJECT_INCLUDED" != "1" ]; then RESTORE_OBJECTS=0; fi

# ---- 计划 ----
echo
echo "================ 恢复计划 ================"
echo "备份目录        ：$DIR"
echo "数据库          ：$([ "$RESTORE_DB" = "1" ] && echo "恢复（当前目标：$([ "$EXTERNAL_DB" = "1" ] && echo '外部 PostgreSQL' || echo '内置 postgres')）" || echo "跳过")"
echo "本地对象目录    ：$([ "$RESTORE_OBJECTS" = "1" ] && echo "恢复 → data/objects（$OBJECTS_DATA_DIR；备份记录：$OBJECT_BACKUP_DIR）" || echo "跳过/不包含")"
echo "恢复前安全备份  ：$([ "$SAFETY_BACKUP" = "1" ] && echo '是（自动备份当前 DB+对象目录）' || echo '否（--no-safety-backup）')"
echo "影响            ：将停止 app、覆盖目标数据库与 data/objects 目录，然后重新启动 app"
echo "⚠️ 前提：.env 的 CREDENTIALS_ENCRYPTION_KEY 必须与备份时一致；S3/R2 请另行恢复对象桶。"
echo "=========================================="

if [ "$APPLY" != "1" ]; then
  echo
  info "仅校验（dry-run），未做任何修改。确认无误后执行："
  echo "  scripts/restore.sh --backup $DIR --apply --yes"
  exit 0
fi
if [ "$YES" != "1" ]; then
  die "正式恢复需要 --yes 确认（或 RESTORE_CONFIRM=yes）；也可以先不带 --apply 做 dry-run 校验。"
fi

# ---- 加锁 ----
mkdir -p "$BACKUP_DIR"; chmod 700 "$BACKUP_DIR" 2>/dev/null || true
LOCK_DIR="$BACKUP_DIR/.lock"
if ! mkdir "$LOCK_DIR" 2>/dev/null; then
  die "另一个备份/恢复任务正在运行（$LOCK_DIR）。如确认无任务，请删除该锁目录后重试。"
fi
NEED_RESTART=0

restart_app() {
  if [ "$EXTERNAL_DB" = "1" ]; then
    "${COMPOSE[@]}" up -d --remove-orphans --no-deps app >/dev/null 2>&1 || true
  else
    "${COMPOSE[@]}" up -d --remove-orphans >/dev/null 2>&1 || true
  fi
}
health_host() {
  local h="$APP_BIND_IP_EFF"
  case "$h" in ''|0.0.0.0|::|'[::]') h="127.0.0.1" ;; esac
  printf '%s' "$h"
}
wait_health() {
  local url="http://$(health_host):${APP_PORT_EFF}/healthz" i
  for i in $(seq 1 120); do
    if curl -fsS --max-time 5 "$url" >/dev/null 2>&1; then return 0; fi
    sleep 1
  done
  return 1
}
cleanup() {
  local rc=$?
  if [ "$NEED_RESTART" = "1" ]; then
    warn "恢复未正常完成，正在尝试重新启动 app 以恢复服务..."
    restart_app || true
  fi
  rmdir "$LOCK_DIR" 2>/dev/null || true
  exit "$rc"
}
trap cleanup EXIT

# ---- 1. 安全备份（在停 app 前，保证即使恢复失败也有当前状态副本） ----
SAFETY_DIR=""
if [ "$SAFETY_BACKUP" = "1" ]; then
  info "恢复前安全备份当前状态（scripts/backup.sh）..."
  BACKUP_LOCK=0 BACKUP_DIR="$BACKUP_DIR" "$ROOT/scripts/backup.sh" || die "恢复前安全备份失败，已中止（未改动数据）。确认当前数据库/data 目录正常，或使用 --no-safety-backup 跳过（不推荐）。"
  SAFETY_DIR="$(find "$BACKUP_DIR" -mindepth 1 -maxdepth 1 -type d -name '20*' -printf '%T@ %p\n' 2>/dev/null | sort -nr | head -1 | awk '{print $2}')"
  [ -n "$SAFETY_DIR" ] && info "安全备份：$SAFETY_DIR"
fi

# ---- 2. 准备数据库 ----
if [ "$RESTORE_DB" = "1" ] && [ "$EXTERNAL_DB" != "1" ]; then
  info "确保内置 postgres 运行..."
  "${COMPOSE[@]}" up -d postgres >/dev/null
  local_ready=0
  for _ in $(seq 1 60); do
    if "${COMPOSE[@]}" exec -T postgres pg_isready -U "$PG_USER" -d "$PG_DB" >/dev/null 2>&1; then local_ready=1; break; fi
    sleep 1
  done
  [ "$local_ready" = "1" ] || die "内置 postgres 未就绪，无法恢复（查看 docker compose logs postgres）"
fi

# ---- 3. 停止 app ----
info "停止 app..."
"${COMPOSE[@]}" stop app >/dev/null 2>&1 || true
NEED_RESTART=1

# ---- 4. 恢复数据库 ----
if [ "$RESTORE_DB" = "1" ]; then
  info "恢复数据库（覆盖目标库）..."
  if [ "$EXTERNAL_DB" = "1" ]; then
    ensure_helper
    docker run --rm -i --network host "$HELPER_IMAGE" pg_restore \
      --clean --if-exists --no-owner --no-privileges --single-transaction -d "$PROD_DSN" <"$DIR/db.dump" \
      || die "pg_restore 外部数据库失败（查看上方错误；可用安全备份回退）"
  else
    "${COMPOSE[@]}" exec -T postgres sh -c \
      'pg_restore -U "$POSTGRES_USER" -d "$POSTGRES_DB" --clean --if-exists --no-owner --no-privileges --single-transaction' <"$DIR/db.dump" \
      || die "pg_restore 内置数据库失败（查看上方错误；可用安全备份回退）"
  fi
  info "数据库恢复完成"
fi

# ---- 5. 恢复对象目录（./data/objects） ----
if [ "$RESTORE_OBJECTS" = "1" ]; then
  info "恢复本地对象目录 data/objects ..."
  mkdir -p "$OBJECTS_DATA_DIR"
  find "$OBJECTS_DATA_DIR" -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null || true
  tar -xzf "$DIR/objects.tgz" -C "$OBJECTS_DATA_DIR" \
    || die "对象目录恢复失败（目标：$OBJECTS_DATA_DIR；建议以 root 运行）"
  # 对象目录必须归容器用户 app(10001:101) 所有；root 解包后显式修正，避免只读根文件系统下无法写入。
  if ! chown -R 10001:101 "$OBJECTS_DATA_DIR" 2>/dev/null; then
    warn "无法把 data/objects 属主设为 10001:101；请以 root 运行 restore.sh 或手动执行：chown -R 10001:101 data/objects"
  fi
  info "对象目录恢复完成"
fi

# ---- 6. 重启 app 并验证 ----
info "重新启动 app..."
restart_app
if ! wait_health; then
  "${COMPOSE[@]}" logs --tail=80 app >&2 || true
  die "恢复后 app 未通过健康检查（http://$(health_host):${APP_PORT_EFF}/healthz）；请查看日志，必要时用安全备份回退。"
fi
NEED_RESTART=0
MIGRATION_AFTER=""
if [ "$EXTERNAL_DB" = "1" ]; then
  MIGRATION_AFTER="$(docker run --rm --network host "$HELPER_IMAGE" psql "$PROD_DSN" -tAc "SELECT max(version_id) FROM goose_db_version" 2>/dev/null | tr -d '[:space:]' || true)"
else
  MIGRATION_AFTER="$("${COMPOSE[@]}" exec -T postgres psql -U "$PG_USER" -d "$PG_DB" -tAc "SELECT max(version_id) FROM goose_db_version" 2>/dev/null | tr -d '[:space:]' || true)"
fi
echo
info "恢复完成，app 健康检查通过（migration=${MIGRATION_AFTER:-未知}）。"
[ -n "$SAFETY_DIR" ] && echo "  恢复前安全备份：$SAFETY_DIR（如需回退当前恢复，可用它再次恢复）"
echo "  建议：登录管理后台检查用户/账号/设置，并验证一次聊天与附件读取；S3/R2 请确认桶已同步恢复。"
echo "  提示：如需整目录迁移，请先停服务，再打包整个部署目录（含 .env、data/、backups/），见 docs/config/upgrade.md#整目录迁移。"
