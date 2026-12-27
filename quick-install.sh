#!/usr/bin/env bash
# Codex Web UI 一键安装脚本（Linux x86_64；需要 Docker Compose v2 / git / openssl / curl）。
#
# 用法：
#   curl -sSfL https://raw.githubusercontent.com/xyhelper/codex-web-ui-deploy/main/quick-install.sh | bash
# 或：
#   bash quick-install.sh
#
# 可选环境变量：
#   INSTALL_DIR           安装目录（默认 ./codex-web-ui）
#   APP_BIND_IP           监听地址（默认 127.0.0.1；临时对外测试可设 0.0.0.0，不推荐明文公网）
#   APP_PORT              宿主机端口（默认 8002）
#   CODEX_WEB_UI_TAG      镜像 tag（默认 latest；可固定为 GHCR 版本 tag）
#   UPDATE_CHECK_SOURCE   可选：版本更新检查源（默认官方公开 GHCR；仅测试/自建公开镜像源覆盖）
#   CODEX_WEB_UI_REPO_URL 部署仓库地址（默认 GitHub 官方地址；测试/镜像可覆盖）
#   CODEX_WEB_UI_BRANCH   分支（默认 main）
set -Eeuo pipefail

INSTALL_DIR="${INSTALL_DIR:-codex-web-ui}"
REPO_URL="${CODEX_WEB_UI_REPO_URL:-https://github.com/xyhelper/codex-web-ui-deploy.git}"
BRANCH="${CODEX_WEB_UI_BRANCH:-main}"

info() { printf '[install] %s\n' "$*"; }
warn() { printf '[install] 警告：%s\n' "$*" >&2; }
die() { printf '[install] 错误：%s\n' "$*" >&2; exit 1; }

command -v git >/dev/null 2>&1 || die "未找到 git，请先安装（如 apt-get install -y git）"
command -v docker >/dev/null 2>&1 || die "未找到 docker，请先安装 Docker Engine：https://docs.docker.com/engine/install/"
docker compose version >/dev/null 2>&1 || die "未找到 docker compose v2 插件；请安装 Docker Compose v2（使用 docker compose，而不是旧 docker-compose）"
command -v openssl >/dev/null 2>&1 || die "未找到 openssl，请先安装（如 apt-get install -y openssl）"
command -v curl >/dev/null 2>&1 || die "未找到 curl，请先安装（如 apt-get install -y curl）"
command -v python3 >/dev/null 2>&1 || warn "未找到 python3：安装/升级本身不受影响，但备份恢复脚本（scripts/backup.sh / restore.sh）需要 python3。"

if [ -e "$INSTALL_DIR" ] && [ -n "$(ls -A "$INSTALL_DIR" 2>/dev/null || true)" ]; then
  die "目录 $INSTALL_DIR 已存在且非空。为避免覆盖已有配置/数据，已中止。
  - 如果这是已安装的部署，请进入该目录执行升级：cd $INSTALL_DIR && ./deploy.sh（可加 --backup）
  - 如果要全新安装到别处，请指定另一个目录：INSTALL_DIR=codex-web-ui-new"
fi

info "克隆部署仓库：$REPO_URL（分支 $BRANCH）→ $INSTALL_DIR"
git clone --depth=1 --branch "$BRANCH" "$REPO_URL" "$INSTALL_DIR"

cd "$INSTALL_DIR"

# 把调用方显式指定的网络/镜像参数写入 .env（空值留给 deploy.sh 自动生成密钥）。
overrides=()
[ -n "${APP_BIND_IP:-}" ] && overrides+=("APP_BIND_IP")
[ -n "${APP_PORT:-}" ] && overrides+=("APP_PORT")
[ -n "${CODEX_WEB_UI_TAG:-}" ] && overrides+=("CODEX_WEB_UI_TAG")
if [ "${#overrides[@]}" -gt 0 ]; then
  [ -f .env ] || { cp .env.example .env; chmod 600 .env; }
  for key in "${overrides[@]}"; do
    value="${!key}"
    tmp="$(mktemp)"
    awk -v k="$key" -v v="$value" '
      BEGIN { done = 0 }
      index($0, k "=") == 1 && !done { print k "=" v; done = 1; next }
      { print }
      END { if (!done) print k "=" v }
    ' .env >"$tmp"
    mv "$tmp" .env
    chmod 600 .env
  done
  info "已写入自定义参数：${overrides[*]}"
fi

info "开始部署（首次会拉取镜像并生成 .env 密钥）..."
./deploy.sh

# 读取最终生效的参数展示（不显示任何密钥）。
env_val() {
  local key="$1" line
  line="$(grep -m1 -E "^${key}=" .env 2>/dev/null || true)"
  [ -n "$line" ] || return 0
  printf '%s' "${line#*=}" | tr -d '\r' | sed -e 's/^"//' -e 's/"$//' -e "s/^'//" -e "s/'$//"
}
EFF_BIND="${APP_BIND_IP:-$(env_val APP_BIND_IP)}"; EFF_BIND="${EFF_BIND:-127.0.0.1}"
EFF_PORT="${APP_PORT:-$(env_val APP_PORT)}"; EFF_PORT="${EFF_PORT:-8002}"
EFF_TAG="${CODEX_WEB_UI_TAG:-$(env_val CODEX_WEB_UI_TAG)}"; EFF_TAG="${EFF_TAG:-latest}"
EFF_DB_URL="${PROD_DATABASE_URL:-$(env_val PROD_DATABASE_URL)}"

echo
echo "============================================================"
echo " Codex Web UI 安装完成"
echo "============================================================"
if [ "$EFF_BIND" = "0.0.0.0" ] || [ "$EFF_BIND" = "::" ]; then
  echo "访问地址（本机验证）：http://127.0.0.1:${EFF_PORT}"
  echo "对外访问：http://<服务器IP>:${EFF_PORT}（建议立即配置 HTTPS 反向代理；不要长期明文暴露）"
else
  echo "访问地址（仅本机）：http://127.0.0.1:${EFF_PORT}"
  echo "对外提供服务：请用 Caddy/Nginx 反向代理 + HTTPS，见 docs/install/README.md"
fi
echo "部署目录：$(pwd)    镜像 tag：${EFF_TAG}    外部数据库：$([ -n "$EFF_DB_URL" ] && echo '是' || echo '否（内置 postgres）')"
echo "数据目录：$(pwd)/data（postgres/ 与 objects/；相对路径绑定挂载，无 Docker 命名卷）"
echo
echo "1) 创建首个管理员（把邮箱、密码换成你的强口令；密钥从 .env 读取，不在此显示）："
echo "   cd $(pwd)"
echo "   ADMIN_API_KEY=\$(grep '^ADMIN_API_KEY=' .env | cut -d= -f2-)"
echo "   curl -X POST \"http://127.0.0.1:${EFF_PORT}/api/admin/users\" \\"
echo "     -H \"X-Admin-Key: \$ADMIN_API_KEY\" -H 'Content-Type: application/json' \\"
echo "     -d '{\"email\":\"admin@example.com\",\"password\":\"replace-with-a-strong-password\",\"display_name\":\"Admin\",\"role\":\"admin\"}'"
echo "2) 用该邮箱登录：http://127.0.0.1:${EFF_PORT}/login （或经反代后的 https://你的域名/login）"
echo "3) 登录后按顺序配置：/admin/gateway（上游网关）→ /admin/accounts（Codex 账号）→ /admin/users（用户）"
echo "   注册/邮件默认关闭：先在 /admin/email 配好 SMTP 并测试发送，再到 /admin/registration 开启。"
echo "4) 配好并确认管理员登录正常后，可在 .env 设 ADMIN_API_KEY_ENABLED=false 关闭机器密钥并 ./deploy.sh 生效。"
echo "5) 立即备份 .env（尤其 CREDENTIALS_ENCRYPTION_KEY）与 data/ 数据目录；停止服务后可打包整个部署目录迁移：docs/config/backup.md"
echo
echo "整目录迁移：停止服务后打包整个部署目录（含 .env、data/、backups/），见 docs/config/upgrade.md#整目录迁移。"
echo "文档：README.md、docs/install/README.md、docs/config/admin.md、docs/config/upstream.md"
echo "提示：上游仅支持 XYHELPER 接入点（在 /admin/gateway 配置）；"
echo "      本部署包不包含 XYHELPER 接入点与 Codex 账号，详见 docs/config/upstream.md。"
