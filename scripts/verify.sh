#!/usr/bin/env bash
# 部署后自检：容器、sub2api、NextChat、隧道
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "== 容器 =="
docker compose ps

echo
echo "== sub2api =="
curl -sS --max-time 5 http://127.0.0.1:8080/health; echo

echo
echo "== NextChat（容器内） =="
docker compose exec -T nextchat wget -q -T 5 -O /dev/null http://127.0.0.1:3000/ && echo "NextChat HTTP OK"

echo
echo "== Cloudflare Tunnel =="
docker compose logs --no-color --tail=50 tunnel 2>/dev/null | grep -E 'https://[a-z0-9-]+\.trycloudflare\.com' | tail -1 || echo "未找到隧道地址"

echo
echo "== 资源 =="
free -h
df -h /
