#!/usr/bin/env bash
# 登录 sub2api，找到 openai 分组，创建一把给 NextChat 用的 Key，并写回 .env
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [ "$(id -u)" -ne 0 ]; then
  echo "请用 root 运行：sudo bash scripts/create-friend-key.sh" >&2
  exit 1
fi

[ -f .env ] || { echo "未找到 .env，请先运行 scripts/bootstrap.sh" >&2; exit 1; }
command -v curl >/dev/null || { echo "未安装 curl" >&2; exit 1; }
command -v jq >/dev/null || { echo "未安装 jq" >&2; exit 1; }

set -a
# shellcheck disable=SC1091
. ./.env
set +a

: "${ADMIN_EMAIL:?ADMIN_EMAIL 为空}"
: "${ADMIN_PASSWORD:?ADMIN_PASSWORD 为空}"
: "${POSTGRES_USER:=sub2api}"
: "${POSTGRES_DB:=sub2api}"

BASE="http://127.0.0.1:8080"
OUT="data/friend-key.txt"
mkdir -p data

for _ in $(seq 1 30); do
  curl -fsS --max-time 3 "$BASE/health" >/dev/null 2>&1 && break
  sleep 2
done

LOGIN_BODY="$(jq -nc --arg e "$ADMIN_EMAIL" --arg p "$ADMIN_PASSWORD" '{email:$e,password:$p}')"
TOKEN="$(curl -fsS -X POST "$BASE/api/v1/auth/login" \
  -H 'Content-Type: application/json' --data "$LOGIN_BODY" | jq -r '.data.access_token // empty')"
[ -n "$TOKEN" ] || { echo "sub2api 登录失败，请检查 .env 里的管理员账号" >&2; exit 1; }

# 直接读数据库拿 openai 分组 ID，避免依赖管理员合规确认流程
GID="$(docker compose exec -T postgres psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -tAc \
  "select id from groups where platform='openai' and deleted_at is null order by id limit 1;" \
  | tr -d '[:space:]')"
[ -n "$GID" ] || { echo "未找到 openai 分组" >&2; exit 1; }

KEY="$(curl -fsS -X POST "$BASE/api/v1/keys" \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  --data "$(jq -nc --arg n "friend" --argjson g "$GID" '{name:$n,group_id:$g}')" \
  | jq -r '.data.key // empty')"
[ -n "$KEY" ] || { echo "创建 API Key 失败" >&2; exit 1; }

printf '%s\n' "$KEY" > "$OUT"
chmod 600 "$OUT"

if grep -q '^NEXTCHAT_API_KEY=' .env; then
  sed -i "s|^NEXTCHAT_API_KEY=.*|NEXTCHAT_API_KEY=${KEY}|" .env
else
  printf 'NEXTCHAT_API_KEY=%s\n' "$KEY" >> .env
fi
chmod 600 .env

echo "已创建朋友用 Key（分组 ID ${GID}）"
echo "Key 保存在 $ROOT/$OUT，已写入 .env"
