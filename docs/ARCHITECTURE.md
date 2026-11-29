# 架构说明

## 请求链路

```text
浏览器（朋友）
   │  HTTPS
   ├─ 直连域名 → Caddy（80/443，自动 HTTPS）
   └─ 或 Cloudflare Quick Tunnel → NextChat:3000
                              │
                              ▼
                       NextChat
                  （访问码、浏览器本地记录）
                              │  http://sub2api:8080
                              ▼
                       sub2api
              （Key、账号池、分组、额度、调度）
                              │  HTTPS
                              ▼
                  上游 OpenAI 兼容 API
```

## 为什么需要四层

### NextChat

NextChat 负责“让朋友能像用 ChatGPT 一样用”，不用装客户端，不用配置 API Key。它把聊天记录存在浏览器 IndexedDB，服务端只做转发。

访问码在 NextChat 服务端校验，不是纯前端隐藏；未认证请求会被拒绝。

### sub2api

sub2api 解决“上游账号和下游使用者解耦”：

- 上游可以是一个或多个 OpenAI 兼容账号；
- 给朋友单独发一把 Key，不暴露上游 Key；
- 以后要换上游、加额度、撤销朋友访问，只动 sub2api；
- 管理后台可以看调用日志和用量。

### Caddy

有域名时，Caddy 负责：

- 自动申请和续期 Let's Encrypt 证书；
- 反向代理到 NextChat；
- 给聊天页加 CSP 等安全响应头；
- `flush_interval -1` 保证流式回复不被缓冲。

### Cloudflare Tunnel

某些网络到服务器的 443 直连会失败（常见于本地代理、ISP 路由或防火墙策略）。Cloudflare Quick Tunnel 从服务器主动出站建立连接，不依赖服务器入站端口，适合做临时兜底入口。

代价是 Cloudflare 会在中间终止 TLS，所以它不是“零信任”的隐私方案。

## 数据存放

| 数据 | 位置 |
|---|---|
| 聊天记录 | 朋友浏览器 IndexedDB，不在服务器 |
| sub2api 数据库 | `data/postgres/` |
| sub2api 应用数据 | `data/sub2api/` |
| Redis | `data/redis/` |
| Caddy 证书 | `data/caddy/` |
| 朋友 Key | `data/friend-key.txt`（600） |
| 配置/密钥 | `.env`（600，已被 gitignore） |

## 关键取舍

1. **不用公开的第三方中转**：减少“聊天内容被陌生中转看到”的风险，但上游厂商仍然能看到 prompt。
2. **NextChat 日志禁用**：NextChat 启动/请求时会把完整 `OPENAI_API_KEY` 打到日志里，必须用 `logging.driver: none` 关掉。
3. **管理后台只绑回环**：sub2api 的 8080 不暴露公网，管理操作走 SSH 隧道。
4. **Cloudflare Tunnel 是可用性优先**：它解决直连不通，但不等于端到端加密到服务器；隐私要求更高时用自己的域名 + Caddy 直连。
