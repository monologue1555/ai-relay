#!/usr/bin/env bash
# 首次部署：生成配置，启动 sub2api，创建朋友 Key，再启动 NextChat/Caddy/Tunnel
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [ "$(id -u)" -ne 0 ]; then
  echo "请用 root 运行：sudo bash scripts/bootstrap.sh" >&2
  exit 1
fi

command -v docker >/dev/null || { echo "未安装 Docker" >&2; exit 1; }
docker compose version >/dev/null || { echo "未安装 Docker Compose v2" >&2; exit 1; }
command -v openssl >/dev/null || { echo "未安装 openssl" >&2; exit 1; }
command -v curl >/dev/null || { echo "未安装 curl" >&2; exit 1; }
command -v jq >/dev/null || { echo "未安装 jq" >&2; exit 1; }

if [ ! -f .env ]; then
  cp .env.template .env
  chmod 600 .env
fi

set_kv() {
  local key="$1" value="$2"
  if grep -q "^${key}=" .env; then
    sed -i "s|^${key}=.*|${key}=${value}|" .env
  else
    printf '%s=%s\n' "$key" "$value" >> .env
  fi
}

read_env() {
  grep -E "^$1=" .env | head -n 1 | cut -d= -f2- || true
}

ensure_secret() {
  local key="$1" value="$2"
  local current
  current="$(read_env "$key")"
  if [ -z "$current" ]; then
    set_kv "$key" "$value"
  fi
}

ensure_secret POSTGRES_PASSWORD "$(openssl rand -hex 24)"
ensure_secret REDIS_PASSWORD "$(openssl rand -hex 24)"
ensure_secret JWT_SECRET "$(openssl rand -hex 32)"
ensure_secret TOTP_ENCRYPTION_KEY "$(openssl rand -hex 32)"
ensure_secret ADMIN_PASSWORD "$(openssl rand -base64 24 | tr -d '/+=' | cut -c1-20)"
if [ -z "$(read_env ADMIN_EMAIL)" ]; then
  set_kv ADMIN_EMAIL "admin-$(openssl rand -hex 4)@ai-relay.local"
fi
ensure_secret NEXTCHAT_ACCESS_CODE "$(openssl rand -hex 12)"

# 这两项必须由部署者按上游实际模型填写
for key in NEXTCHAT_DEFAULT_MODEL NEXTCHAT_CUSTOM_MODELS; do
  if [ -z "$(read_env "$key")" ]; then
    echo "请在 .env 中设置 $key（按你的上游模型填写）" >&2
    exit 1
  fi
done

mkdir -p data/sub2api data/postgres data/redis data/caddy data/caddy_config

echo "==> 启动 PostgreSQL / Redis / sub2api"
docker compose up -d postgres redis sub2api

echo "==> 等待 sub2api 健康检查"
for _ in $(seq 1 60); do
  if curl -fsS --max-time 3 http://127.0.0.1:8080/health >/dev/null 2>&1; then
    break
  fi
  sleep 2
done
curl -fsS --max-time 5 http://127.0.0.1:8080/health >/dev/null || {
  echo "sub2api 未就绪，查看：docker compose logs --tail=100 sub2api" >&2
  exit 1
}

if [ -z "$(read_env NEXTCHAT_API_KEY)" ]; then
  echo "==> 创建朋友用 sub2api Key"
  bash scripts/create-friend-key.sh
fi

echo "==> 启动 NextChat / Caddy / Cloudflare Tunnel"
docker compose up -d

echo
echo "==> 完成"
echo "访问码：$(grep '^NEXTCHAT_ACCESS_CODE=' .env | cut -d= -f2-)"
echo "管理员账号：$(grep '^ADMIN_EMAIL=' .env | cut -d= -f2-)"
echo "管理员密码：已写入 $ROOT/.env（chmod 600）"
echo "sub2api 后台：ssh -L 8080:127.0.0.1:8080 <user>@<server>，再打开 http://127.0.0.1:8080"
echo
echo "==> Cloudflare Tunnel 地址（最多等 60 秒）"
TUNNEL_URL=""
for _ in $(seq 1 30); do
  TUNNEL_URL="$(docker compose logs --no-color tunnel 2>/dev/null | grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' | tail -1 || true)"
  [ -n "$TUNNEL_URL" ] && break
  sleep 2
done
if [ -n "$TUNNEL_URL" ]; then
  echo "$TUNNEL_URL"
else
  echo "暂未获取到，稍后运行：docker compose logs --tail=50 tunnel"
fi
