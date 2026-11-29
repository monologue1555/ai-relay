# 安全说明

## 已经做的防护

### 入口

- NextChat 开启 `CODE` 访问码，服务端校验，不是纯前端隐藏；
- `HIDE_USER_API_KEY=1`，不允许访客自带 Key 绕过；
- 访问码只发给朋友，不公开链接；
- Caddy 对聊天页加 CSP，阻断 Google Analytics、外部插件脚本等第三方请求。

### 密钥

- 上游 API Key 只存在 sub2api 数据库和 `.env`，不进入浏览器；
- 朋友拿到的是 sub2api 生成的独立 Key，可以单独撤销；
- NextChat 容器日志禁用（NextChat 会把完整 `OPENAI_API_KEY` 打印到 stdout）；
- `.env`、`data/` 已加入 `.gitignore`，不要提交。

### 管理面

- sub2api 只监听 `127.0.0.1:8080`，不暴露公网；
- 管理后台通过 SSH 隧道访问：

  ```bash
  ssh -L 8080:127.0.0.1:8080 <user>@<server>
  ```

- PostgreSQL / Redis 不映射宿主机端口。

## 仍需知道的风险

### Cloudflare Tunnel

Cloudflare Quick Tunnel 会在 Cloudflare 边缘终止 TLS，Cloudflare 可以看到或处理经过的流量。它适合“先让朋友能用”，不适合“连 Cloudflare 都不能信任”的场景。

如果隐私要求更高：

1. 使用自己的域名 + Caddy 直连，不启用 `tunnel` 服务；
2. 或者使用自己控制的反向代理/专线。

### 上游厂商

无论用哪家中转或直连，上游 API 厂商都会看到发往其接口的 prompt。不要把“自建中转”误解为“对上游完全匿名”。

### 上游条款

部分 Token Plan / Coding Plan 对“共享、转 API、非官方客户端”有条款限制。请先阅读上游服务条款；本项目只是技术实现，不构成合规建议。

### 服务器本身

- 服务器管理员/云厂商仍然可以接触服务器内存和磁盘；
- 不要在不信任的服务器上放特别敏感的对话；
- 建议开启 SSH 密钥登录、关闭密码登录，并限制 22 端口来源。

## 建议的加固清单

- [ ] 把 `NEXTCHAT_ACCESS_CODE` 改成高强度随机值
- [ ] 给朋友单独建 sub2api Key，设置过期时间
- [ ] 定期轮换上游 Key 和访问码
- [ ] 不把 `.env`、`data/`、`deployment-credentials.txt` 提交到 Git
- [ ] 生产环境使用自己的域名 + Caddy，Cloudflare Tunnel 仅作备用
- [ ] 定期备份 `data/postgres/` 和 `data/sub2api/`
