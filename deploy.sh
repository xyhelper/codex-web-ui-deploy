#!/usr/bin/env bash
# Codex Web UI 部署/升级脚本（首次安装会自动生成缺失的 .env 密钥）。
#
# 设计原则：
#   * 只拉取 GHCR 镜像并重建容器，绝不执行 git 命令、不覆盖 .env 与 ./data 数据目录；
#   * 升级前可 --backup 备份；默认等待进行中的生成结束（streaming=0）再重建；
#   * 缺 .env 时自动生成随机密钥；已有真实密钥绝不重新生成/替换；
#   * 不打印任何密钥或数据库连接串。
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

ENV_FILE="$ROOT/.env"
# 数据全部落在部署目录下的相对路径 ./data（postgres/objects），便于整目录打包迁移。
DATA_DIR="$ROOT/data"
POSTGRES_DATA_DIR="$DATA_DIR/postgres"
OBJECTS_DATA_DIR="$DATA_DIR/objects"
COMPOSE=(docker compose -f "$ROOT/docker-compose.yml")
FORCE=0
NO_PULL=0
DO_BACKUP=0
WAIT_SECONDS="${DEPLOY_WAIT_SECONDS:-180}"

info() { printf '[deploy] %s\n' "$*"; }
warn() { printf '[deploy] 警告：%s\n' "$*" >&2; }
die() { printf '[deploy] 错误：%s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'USAGE'
用法：./deploy.sh [选项]

选项：
  --backup             升级前先执行 scripts/backup.sh（数据库 + ./data/objects）
  --force              跳过“等待进行中的生成结束”（streaming=0）检查
  --wait-seconds N     等待生成结束的最长秒数（默认 180，也可用 DEPLOY_WAIT_SECONDS）
  --no-pull            不拉取镜像（使用本机已有镜像，调试/离线场景）
  --help               显示本帮助

环境变量：
  DEPLOY_WAIT_SECONDS  同 --wait-seconds
  APP_BIND_IP/APP_PORT/CODEX_WEB_UI_TAG/PROD_DATABASE_URL 等
                       命令行环境变量优先于 .env（与 docker compose 行为一致）
  UPDATE_CHECK_SOURCE  可选：版本更新检查源（默认官方公开 GHCR；仅测试/自建公开镜像源覆盖；见 docs/config/upgrade.md）

说明：
  * 全新安装：缺少 .env 时会从 .env.example 生成并写入随机 POSTGRES_PASSWORD、
    ADMIN_API_KEY、CREDENTIALS_ENCRYPTION_KEY（文件权限 600）。
  * 已有部署：保留 .env 中所有真实值，仅补全空/占位项；不会重新生成已有密钥。
  * 数据目录：./data/postgres（数据库）与 ./data/objects（本地对象存储），使用相对路径
    绑定挂载；停止服务后可将整个部署目录（含 .env、data/、backups/）打包迁移。
  * 外部数据库（.env 中设置 PROD_DATABASE_URL）：只启动 app（--no-deps），
    跳过内置 postgres 与 streaming 等待；请自行确认无进行中的生成。
  * 升级不会自动执行数据库降级；回滚镜像前请先备份，详见 docs/config/upgrade.md。
USAGE
}

while [ $# -gt 0 ]; do
  case "$1" in
    --backup) DO_BACKUP=1; shift ;;
    --force) FORCE=1; shift ;;
    --no-pull) NO_PULL=1; shift ;;
    --wait-seconds)
      [ $# -ge 2 ] || die "--wait-seconds 需要一个整数参数"
      WAIT_SECONDS="$2"; shift 2 ;;
    --wait-seconds=*) WAIT_SECONDS="${1#*=}"; shift ;;
    --help|-h) usage; exit 0 ;;
    *) die "未知参数：$1（使用 --help 查看用法）" ;;
  esac
done
case "$WAIT_SECONDS" in ''|*[!0-9]*) die "等待秒数必须是非负整数：$WAIT_SECONDS" ;; esac

command -v docker >/dev/null 2>&1 || die "未找到 docker，请先安装 Docker Engine：https://docs.docker.com/engine/install/"
docker compose version >/dev/null 2>&1 || die "未找到 docker compose v2 插件；请安装 Docker Compose v2（docker compose，而不是旧 docker-compose）"
command -v openssl >/dev/null 2>&1 || die "未找到 openssl，请先安装（如 apt-get install -y openssl）"
command -v curl >/dev/null 2>&1 || die "未找到 curl，请先安装（如 apt-get install -y curl）"
[ -f "$ROOT/docker-compose.yml" ] || die "缺少 docker-compose.yml"

# ---------------------------------------------------------------------------
# .env 读取/写入辅助（只处理本仓库的简单 KEY=VALUE；不 source 用户文件）
# ---------------------------------------------------------------------------
trim_value() {
  local v="$1"
  v="${v%$'\r'}"
  v="${v#\"}"; v="${v%\"}"
  v="${v#\'}"; v="${v%\'}"
  printf '%s' "$v"
}
env_val() {
  local key="$1" line
  [ -f "$ENV_FILE" ] || { printf ''; return 0; }
  line="$(grep -m1 -E "^${key}=" "$ENV_FILE" 2>/dev/null || true)"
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
set_env() {
  local key="$1" value="$2" tmp
  tmp="$(mktemp)"
  awk -v k="$key" -v v="$value" '
    BEGIN { done = 0 }
    index($0, k "=") == 1 && !done { print k "=" v; done = 1; next }
    { print }
    END { if (!done) print k "=" v }
  ' "$ENV_FILE" >"$tmp"
  mv "$tmp" "$ENV_FILE"
  chmod 600 "$ENV_FILE"
}
is_placeholder() {
  local v="$1"
  case "$v" in
    ''|change-me|changeme|CHANGE_ME|replace-me|REPLACE_ME|your-*|YOUR_*|xxx|XXX|todo|TODO) return 0 ;;
    *) return 1 ;;
  esac
}

gen_hex() { openssl rand -hex "$1"; }
gen_b64_32() { openssl rand -base64 32 | tr -d '\r\n'; }
valid_b64_32() {
  local v="$1" bytes
  bytes="$(printf '%s' "$v" | base64 -d 2>/dev/null | wc -c | tr -d '[:space:]' || true)"
  [ "$bytes" = "32" ]
}

ensure_env() {
  local generated=()
  local existing_data=() data_display=""
  # 已有数据目录：./data/postgres 或 ./data/objects 非空。数据目录与 .env 必须成对保留。
  if [ -d "$POSTGRES_DATA_DIR" ] && [ -n "$(ls -A "$POSTGRES_DATA_DIR" 2>/dev/null || true)" ]; then existing_data+=("data/postgres"); fi
  if [ -d "$OBJECTS_DATA_DIR" ] && [ -n "$(ls -A "$OBJECTS_DATA_DIR" 2>/dev/null || true)" ]; then existing_data+=("data/objects"); fi
  if [ "${#existing_data[@]}" -gt 0 ]; then data_display="$(IFS=', '; printf '%s' "${existing_data[*]}")"; fi

  if [ ! -f "$ENV_FILE" ]; then
    # 缺 .env 但已有数据目录：极可能是误删/未带 .env 的升级；此时生成新密钥会让已有
    # 数据无法解密，直接中止并提示恢复备份。
    if [ "${#existing_data[@]}" -gt 0 ]; then
      die "检测到已有数据目录（${data_display}），但缺少 .env。请先恢复原 .env 备份（必须保留原 POSTGRES_PASSWORD 与 CREDENTIALS_ENCRYPTION_KEY）；不要重新生成密钥，否则已有数据无法解密。若确认要全新安装并丢弃旧数据，请先备份并把 data/ 目录改名/清空（例如 mv data data.bak-$(date +%Y%m%d-%H%M%S)）。"
    fi
    cp "$ROOT/.env.example" "$ENV_FILE"
    chmod 600 "$ENV_FILE"
    info "已根据 .env.example 创建 .env（权限 600）"
  fi

  local pg_pw admin_key enc_key needs_generation=0
  pg_pw="$(env_val POSTGRES_PASSWORD)"
  admin_key="$(env_val ADMIN_API_KEY)"
  enc_key="$(env_val CREDENTIALS_ENCRYPTION_KEY)"
  if is_placeholder "$pg_pw" || is_placeholder "$admin_key" || is_placeholder "$enc_key"; then needs_generation=1; fi
  if [ "$needs_generation" = "1" ] && [ "${#existing_data[@]}" -gt 0 ]; then
    die "检测到已有数据目录（${data_display}），但 .env 中仍有空/占位密钥。已有部署请恢复原 .env 备份（POSTGRES_PASSWORD 必须与既有数据库一致、CREDENTIALS_ENCRYPTION_KEY 必须与加密数据一致）；若确认是全新安装并要丢弃旧数据，请先备份并把 data/ 目录改名/清空。"
  fi
  if [ "${#existing_data[@]}" -gt 0 ]; then
    warn "检测到已有数据目录（${data_display}）：按已有部署/升级处理，保留 .env 中的真实密钥；不会重新生成。"
  fi
  if is_placeholder "$pg_pw"; then
    pg_pw="$(gen_hex 24)"; set_env POSTGRES_PASSWORD "$pg_pw"; generated+=("POSTGRES_PASSWORD")
  fi

  admin_key="$(env_val ADMIN_API_KEY)"
  if is_placeholder "$admin_key"; then
    admin_key="$(gen_hex 32)"; set_env ADMIN_API_KEY "$admin_key"; generated+=("ADMIN_API_KEY")
  elif [ "${#admin_key}" -lt 16 ]; then
    die ".env 中 ADMIN_API_KEY 少于 16 个字符。请改为强随机值（openssl rand -hex 32）或留空让脚本自动生成；不要使用弱密钥。"
  fi

  enc_key="$(env_val CREDENTIALS_ENCRYPTION_KEY)"
  if is_placeholder "$enc_key"; then
    enc_key="$(gen_b64_32)"; set_env CREDENTIALS_ENCRYPTION_KEY "$enc_key"; generated+=("CREDENTIALS_ENCRYPTION_KEY")
  elif ! valid_b64_32 "$enc_key"; then
    die ".env 中 CREDENTIALS_ENCRYPTION_KEY 不是 32 字节 base64。脚本不会自动替换已有密钥（更换会导致账号令牌/加密设置无法解密）；请恢复原密钥备份，或确认这是全新环境后删除该项让脚本重新生成。"
  fi

  chmod 600 "$ENV_FILE"
  if [ "${#generated[@]}" -gt 0 ]; then
    info "已生成随机密钥：${generated[*]}（值仅写入 .env，不在此显示）"
  fi
  info ".env 已就绪：$ENV_FILE（权限 600）"
}

prepare_data_dirs() {
  mkdir -p "$DATA_DIR"
  if [ "$EXTERNAL_DB" != "1" ]; then
    mkdir -p "$POSTGRES_DATA_DIR"
    chmod 700 "$POSTGRES_DATA_DIR" 2>/dev/null || true
  fi
  mkdir -p "$OBJECTS_DATA_DIR"
  chmod 700 "$OBJECTS_DATA_DIR" 2>/dev/null || true
  # 对象目录必须归容器用户 app(10001:101) 所有，否则只读根文件系统下的 app 无法写入。
  if chown -R 10001:101 "$OBJECTS_DATA_DIR" 2>/dev/null; then
    info "已准备数据目录：data/postgres（Postgres 启动时自动修正属主）、data/objects（10001:101）"
    return 0
  fi
  # 非 root 运行 deploy.sh 时，用已拉取的 app 镜像（root）修正绑定目录属主。
  local img="ghcr.io/xyhelper/codex-web-ui:${IMAGE_TAG_EFF}"
  if docker image inspect "$img" >/dev/null 2>&1 && \
     docker run --rm --user 0:0 --entrypoint chown -v "$OBJECTS_DATA_DIR":/data "$img" -R 10001:101 /data >/dev/null 2>&1; then
    info "已准备数据目录（通过容器修正 data/objects 属主为 10001:101）"
  else
    warn "无法把 data/objects 属主设为 10001:101（app 可能无法写入对象存储）。请以 root 运行 ./deploy.sh，或手动执行：chown -R 10001:101 data/objects"
  fi
}

ensure_env

EXTERNAL_DB=0
PROD_DSN="$(effective PROD_DATABASE_URL '')"
if [ -n "$PROD_DSN" ]; then EXTERNAL_DB=1; fi

APP_BIND_IP_EFF="$(effective APP_BIND_IP '127.0.0.1')"
APP_PORT_EFF="$(effective APP_PORT '8002')"
IMAGE_TAG_EFF="$(effective CODEX_WEB_UI_TAG 'latest')"
PG_USER_EFF="$(effective POSTGRES_USER 'codex')"
PG_DB_EFF="$(effective POSTGRES_DB 'codex_web_ui')"

case "$APP_PORT_EFF" in ''|*[!0-9]*) die "APP_PORT 必须是整数：$APP_PORT_EFF" ;; esac

# ---------------------------------------------------------------------------
# 升级前备份（可选）
# ---------------------------------------------------------------------------
if [ "$DO_BACKUP" = "1" ]; then
  if [ "$EXTERNAL_DB" = "1" ] || [ -n "$("${COMPOSE[@]}" ps -q postgres 2>/dev/null | head -1 || true)" ]; then
    command -v python3 >/dev/null 2>&1 || die "--backup 需要 python3（用于生成/校验备份清单），请先安装 python3"
    info "升级前备份：scripts/backup.sh"
    "$ROOT/scripts/backup.sh" || die "升级前备份失败，已中止升级（未改动容器）。"
  else
    info "当前没有运行中的数据库，跳过 --backup（全新安装无需备份）"
  fi
fi

# ---------------------------------------------------------------------------
# 拉取镜像
# ---------------------------------------------------------------------------
if [ "$NO_PULL" = "0" ]; then
  if [ "$EXTERNAL_DB" = "1" ]; then
    info "拉取镜像：app（外部数据库模式，跳过内置 postgres）"
    "${COMPOSE[@]}" pull app
  else
    info "拉取镜像：app + postgres（镜像 tag：$IMAGE_TAG_EFF）"
    "${COMPOSE[@]}" pull
  fi
else
  info "跳过镜像拉取（--no-pull）"
fi

# ---------------------------------------------------------------------------
# 准备 ./data 数据目录与权限（相对路径绑定挂载；非命名卷）
# ---------------------------------------------------------------------------
prepare_data_dirs

# ---------------------------------------------------------------------------
# 等待进行中的生成结束（避免升级硬中断用户对话）
# ---------------------------------------------------------------------------
wait_for_idle() {
  if [ "$FORCE" = "1" ]; then
    info "跳过进行中生成等待（--force）"
    return 0
  fi
  if [ "$EXTERNAL_DB" = "1" ]; then
    warn "使用外部数据库：无法自动查询 streaming 状态；请确认没有进行中的生成后再升级。继续执行。"
    return 0
  fi
  if [ -z "$("${COMPOSE[@]}" ps -q postgres 2>/dev/null | head -1 || true)" ]; then
    return 0
  fi
  local count
  count="$("${COMPOSE[@]}" exec -T postgres psql -U "$PG_USER_EFF" -d "$PG_DB_EFF" -tAc \
    "SELECT count(*) FROM messages WHERE role = 'assistant' AND status = 'streaming'" 2>/dev/null | tr -d '[:space:]' || true)"
  case "$count" in
    ''|*[!0-9]*) return 0 ;; # 尚未建表/查询失败（全新安装）或无权限：不阻塞
  esac
  [ "$count" -eq 0 ] && return 0

  local deadline=$((SECONDS + WAIT_SECONDS)) announced=0
  while [ "$count" -gt 0 ]; do
    if [ "$SECONDS" -ge "$deadline" ]; then
      printf '[deploy] 错误：仍有 %s 个进行中的生成，等待已超过 %s 秒。\n' "$count" "$WAIT_SECONDS" >&2
      printf '[deploy] 请等待生成结束后重试，或使用 --force 强制升级（会中断进行中的生成）。\n' >&2
      exit 1
    fi
    if [ "$announced" -eq 0 ]; then
      info "检测到 $count 个进行中的生成；最多等待 ${WAIT_SECONDS}s（可 --force 跳过）..."
      announced=1
    fi
    sleep 3
    count="$("${COMPOSE[@]}" exec -T postgres psql -U "$PG_USER_EFF" -d "$PG_DB_EFF" -tAc \
      "SELECT count(*) FROM messages WHERE role = 'assistant' AND status = 'streaming'" 2>/dev/null | tr -d '[:space:]' || true)"
    case "$count" in ''|*[!0-9]*) count=0 ;; esac
  done
  info "进行中的生成已结束，继续升级。"
}
wait_for_idle

# ---------------------------------------------------------------------------
# 重建容器
# ---------------------------------------------------------------------------
if [ "$EXTERNAL_DB" = "1" ]; then
  info "启动 app（外部数据库模式，--no-deps）..."
  "${COMPOSE[@]}" up -d --remove-orphans --no-deps app
else
  info "启动 app + postgres..."
  "${COMPOSE[@]}" up -d --remove-orphans
fi

# ---------------------------------------------------------------------------
# 健康检查
# ---------------------------------------------------------------------------
HEALTH_HOST="$APP_BIND_IP_EFF"
case "$HEALTH_HOST" in
  ''|0.0.0.0|::|'[::]') HEALTH_HOST="127.0.0.1" ;;
esac
HEALTH_URL="http://${HEALTH_HOST}:${APP_PORT_EFF}/healthz"
info "等待健康检查：$HEALTH_URL"
healthy=0
for _ in $(seq 1 120); do
  if curl -fsS --max-time 5 "$HEALTH_URL" >/dev/null 2>&1; then healthy=1; break; fi
  sleep 1
done
if [ "$healthy" != "1" ]; then
  printf '[deploy] 错误：应用未在 120 秒内通过健康检查（%s）。\n' "$HEALTH_URL" >&2
  printf '[deploy] 最近 app 日志：\n' >&2
  "${COMPOSE[@]}" logs --tail=80 app >&2 || true
  printf '[deploy] 排查：docker compose ps；若使用外部数据库/新配置，请检查 .env 与 docs/config/troubleshooting.md。\n' >&2
  exit 1
fi

# 仅清理悬空镜像（不删除带 tag 的版本；回滚请按 docs/config/upgrade.md 拉取指定 tag）
if docker image prune -f >/dev/null 2>&1; then :; fi

echo
info "部署完成。当前镜像：ghcr.io/xyhelper/codex-web-ui:${IMAGE_TAG_EFF}"
echo "--- 服务状态 ---"
"${COMPOSE[@]}" ps || true
echo "--- 访问 ---"
if [ "$APP_BIND_IP_EFF" = "0.0.0.0" ] || [ "$APP_BIND_IP_EFF" = "::" ]; then
  echo "  本机健康检查：http://127.0.0.1:${APP_PORT_EFF}/healthz"
  echo "  对外地址：http://<服务器IP>:${APP_PORT_EFF}（建议尽快配置 HTTPS 反向代理，不要明文长期暴露）"
else
  echo "  本机地址：http://${HEALTH_HOST}:${APP_PORT_EFF}（默认仅监听本机；对外请配置 HTTPS 反向代理，见 docs/install/README.md）"
fi
echo
echo "下一步："
echo "  1) 查看管理员机器密钥：grep '^ADMIN_API_KEY=' .env"
echo "  2) 创建首个管理员：见 README「创建第一个管理员」或 docs/install/README.md"
echo "  3) 登录管理后台：/admin/gateway 配置上游网关 → /admin/accounts 导入 Codex 账号 → /admin/users 创建用户"
echo "  4) 备份 .env（尤其 CREDENTIALS_ENCRYPTION_KEY）与 data/ 数据目录；停止服务后可打包整个部署目录迁移，见 docs/config/backup.md 与 docs/config/upgrade.md"
