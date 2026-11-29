<div align="center">

<img src="assets/logo.svg" alt="ai-relay logo" width="96" />

# ai-relay

**给两三个人用的私有 AI 中转站**

*让不会翻墙的朋友，用一个网页安全地使用你自己的 AI 订阅额度。*

[![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white)](https://docs.docker.com/compose/)
[![NextChat](https://img.shields.io/badge/Chat-NextChat-10A37F)](https://github.com/ChatGPTNextWeb/ChatGPT-Next-Web)
[![sub2api](https://img.shields.io/badge/Gateway-sub2api-6366F1)](https://github.com/Wei-Shaw/sub2api)
[![Caddy](https://img.shields.io/badge/HTTPS-Caddy-1F88C4)](https://caddyserver.com/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

</div>

## ⚠️ 重要声明

- **不是官方项目**：ai-relay 是一套围绕 [sub2api](https://github.com/Wei-Shaw/sub2api) 和 [NextChat](https://github.com/ChatGPTNextWeb/ChatGPT-Next-Web) 的部署方案，不是它们的官方发行版，也不代表它们的维护者。
- **注意上游条款**：使用订阅型 Token Plan / Coding Plan 作为 API 上游，可能违反上游服务商的使用条款。请先阅读并确认相关协议。
- **合规使用**：请仅在遵守所在地法律法规和上游服务条款的前提下使用本项目。
- **不用于商业转售**：本项目面向个人和小范围自用，不构成公开 API 售卖、商业中转或任何形式的服务承诺。
- **风险自担**：因使用本项目导致的账号封禁、额度损失、服务中断或数据丢失，由部署者自行承担。

## 概览

朋友在国内，无法稳定访问海外 AI 服务，也不想把聊天内容交给来源不明的第三方中转。

`ai-relay` 把三个组件拼成一套可复制的小型自托管服务：

| 层 | 组件 | 解决的问题 |
|---|---|---|
| 聊天入口 | **NextChat** | 朋友打开网页就能聊天，不需要安装客户端、不需要配置 API Key |
| 网关 | **sub2api** | 管理上游账号、给朋友发独立 Key、统计用量、随时撤销访问 |
| 出口 | **Caddy / Cloudflare Tunnel** | 有域名时自动 HTTPS；服务器直连不稳定时走隧道兜底 |

它不是要做一个公开的 API 平台，而是**只给两三个人使用的私有入口**：

- 一个链接 + 一个访问码；
- 上游 Key 和账号由自己控制；
- 管理后台不暴露公网；
- 聊天记录留在朋友浏览器，不落服务器磁盘。

## 为什么不是直接用 sub2api？

因为 sub2api 是**网关**，不是面向普通朋友的聊天产品。

| 只用 sub2api | ai-relay |
|---|---|
| 有 API Key、分组、用量和账号池 | 保留 sub2api 的全部能力 |
| 没有面向朋友的聊天界面 | 用 NextChat 提供 ChatGPT 风格网页 |
| 需要自己处理 HTTPS 和公网入口 | Caddy 自动证书 + Cloudflare Tunnel 兜底 |
| 朋友需要理解 API 配置 | 朋友只需要访问码 |

反过来说，只用 NextChat 也不够：NextChat 不负责上游账号池、Key 分发和额度管理。两者组合，才是“朋友能用”的完整链路。

## 功能

- **两个人刚刚好** — 不做公开注册、不做支付、不做多租户，专注小范围自用
- **访问码保护** — NextChat 服务端校验访问码，不是纯前端隐藏
- **独立 Key** — 每个朋友一把 sub2api Key，可单独撤销、单独限额
- **管理面隐藏** — sub2api 只监听 `127.0.0.1:8080`，通过 SSH 隧道访问
- **日志安全** — NextChat 容器日志禁用，避免完整上游 Key 被打进日志
- **流式输出** — Caddy `flush_interval -1`，聊天回复逐字到达
- **隐私默认** — 聊天页 CSP 阻断 Google Analytics 等外部脚本，聊天记录仅存浏览器
- **一键初始化** — `bootstrap.sh` 自动生成密钥、创建朋友 Key、启动全部服务
- **可迁移** — 数据都在 `./data/`，打包目录即可搬到另一台服务器
- **可用性兜底** — Cloudflare Quick Tunnel 不依赖服务器入站端口

## 架构

```mermaid
flowchart LR
    F[朋友浏览器] -->|HTTPS| E[Caddy / Cloudflare Tunnel]
    E --> N[NextChat<br/>访问码 + 浏览器本地记录]
    N -->|OpenAI 兼容请求| S[sub2api<br/>Key / 账号池 / 分组 / 额度]
    S -->|API Key| U[上游 OpenAI 兼容 API]
    A[管理员] -.->|SSH 隧道 127.0.0.1:8080| S
```

请求链路：

1. 朋友打开 `https://...`，输入访问码；
2. NextChat 把聊天请求转发给 `http://sub2api:8080`；
3. sub2api 根据分组和调度选择上游账号；
4. 上游返回后，NextChat 以流式方式渲染到浏览器；
5. 聊天记录只写入浏览器 IndexedDB，服务端不保存消息内容。

更详细的设计取舍见 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)。

## 技术栈

| 组件 | 技术 |
|---|---|
| 聊天界面 | NextChat（`yidadaa/chatgpt-next-web`） |
| API 网关 | sub2api（`weishaw/sub2api`） |
| 反向代理 / HTTPS | Caddy 2 |
| 数据库 | PostgreSQL 18 |
| 缓存 | Redis 8 |
| 隧道 | Cloudflare Quick Tunnel（`cloudflared`） |
| 编排 | Docker Compose v2 |
| 脚本 | Bash + `jq` + `openssl` |

## 快速开始

### 前置条件

- Ubuntu 22.04 / 24.04（其他 Linux 发行版也可，需自行调整）
- Docker Engine + Docker Compose v2
- 一台有出网能力的 Linux 服务器
- 一个上游 OpenAI 兼容 API Key
- 可选：自己的域名；没有域名也可以先用 Cloudflare Quick Tunnel

### 1. 克隆并配置

```bash
git clone https://github.com/monologue1555/ai-relay.git
cd ai-relay
cp .env.template .env
chmod 600 .env
```

编辑 `.env`，按文件内注释填写所有空值。`NEXTCHAT_API_KEY` 可以留空，`bootstrap.sh` 会在 sub2api 启动后自动创建朋友 Key 并写回 `.env`。

### 2. 启动

```bash
sudo bash scripts/bootstrap.sh
```

脚本会：

1. 创建 `data/` 目录；
2. 启动 PostgreSQL、Redis、sub2api；
3. 等待 sub2api 健康检查；
4. 通过 sub2api 普通用户接口创建一把 `friend` Key；
5. 启动 NextChat、Caddy 和 Cloudflare Tunnel；
6. 输出访问码、管理员账号和隧道地址。

### 3. 添加上游账号

在服务器上建立 SSH 隧道：

```bash
ssh -L 8080:127.0.0.1:8080 <user>@<server>
```

浏览器打开 `http://127.0.0.1:8080`，登录 sub2api 管理后台：

1. 阅读并接受 Sub2API 的部署与运营合规承诺；
2. 进入「账号管理」→「添加账号」；
3. 平台选择 `OpenAI`，类型选择 `API Key`；
4. `base_url` 填入上游的 OpenAI 兼容地址；
5. 填入上游 `api_key`；
6. 绑定 `openai-default` 分组。

> 模型名以上游实际支持为准。

### 4. 访问

```bash
# 查看隧道地址
docker compose logs --tail=50 tunnel
```

- 有域名：访问配置的域名；
- 无域名：使用日志里输出的隧道地址；
- 第一次打开会提示输入访问码，输入 `NEXTCHAT_ACCESS_CODE`，之后浏览器会记住。

## 配置项

| 变量 | 必填 | 说明 |
|---|---|---|
| `DOMAIN` | 否 | Caddy 对外域名；留空使用本地默认值 |
| `ADMIN_EMAIL` | 否 | sub2api 管理员登录邮箱；留空自动生成 |
| `ADMIN_PASSWORD` | 否 | sub2api 管理员密码；留空自动生成 |
| `POSTGRES_PASSWORD` | 否 | PostgreSQL 密码；留空自动生成 |
| `REDIS_PASSWORD` | 否 | Redis 密码；留空自动生成 |
| `JWT_SECRET` | 否 | sub2api 会话签名密钥；留空自动生成 |
| `TOTP_ENCRYPTION_KEY` | 否 | sub2api 2FA 加密密钥；留空自动生成 |
| `NEXTCHAT_API_KEY` | 否 | NextChat 使用的 sub2api Key；留空自动生成 |
| `NEXTCHAT_ACCESS_CODE` | 否 | 朋友打开网页时输入的访问码；留空自动生成 |
| `NEXTCHAT_DEFAULT_MODEL` | 是 | 默认模型，按上游实际模型填写 |
| `NEXTCHAT_CUSTOM_MODELS` | 是 | 模型列表，按 NextChat 的 `CUSTOM_MODELS` 语法填写 |

## 运维

```bash
# 自检：容器、sub2api、NextChat、隧道
bash scripts/verify.sh

# 查看实时日志
docker compose logs -f sub2api
docker compose logs -f tunnel

# 更新镜像
docker compose pull
docker compose up -d

# 停止（保留数据）
docker compose down

# 备份
tar czf ai-relay-backup-$(date +%F).tar.gz .env data/
```

数据目录：

```text
data/
├── sub2api/        # sub2api 应用数据
├── postgres/       # PostgreSQL 数据
├── redis/          # Redis 数据
├── caddy/          # Caddy 证书
└── friend-key.txt  # 朋友用 Key（600）
```

## 安全

- 不要把 `.env`、`data/`、`friend-key.txt` 提交到 Git；
- sub2api 管理后台只监听回环地址，不开放公网 8080；
- NextChat 日志禁用：它会在启动和请求时打印完整 `OPENAI_API_KEY`；
- Caddy 对聊天页加 CSP，阻断 Google Analytics 等第三方脚本；
- Cloudflare Quick Tunnel 会在 Cloudflare 处终止 TLS，Cloudflare 可能接触流量；对隐私要求更高时请使用自己的域名 + Caddy 直连；
- 上游厂商仍然会看到发往其 API 的 prompt，自建中转不等于对上游匿名。

完整威胁模型和加固清单见 [docs/SECURITY.md](docs/SECURITY.md)。

## 常见问题

### 页面报 `empty access code`

还没有完成访问码验证。打开：

```text
https://<你的地址>/#/auth
```

输入 `NEXTCHAT_ACCESS_CODE` 中的访问码，确认后再回到聊天页。安装成 PWA 后，PWA 有独立本地存储，需要重新输入一次。

### 页面报 `ERR_CONNECTION_CLOSED`

通常是当前网络到服务器的直连被阻断。优先使用 Cloudflare Tunnel 地址；如果使用自己的域名，检查域名解析和服务器 80/443 端口。

### `No available compatible accounts`

sub2api 还没有可用上游账号，或账号没有绑定到 `openai-default` 分组。

### NextChat 一直提示出错

```bash
docker compose logs --tail=100 sub2api
docker compose ps
```

确认上游 API Key 有效、上游地址支持 OpenAI Chat Completions。

## 项目结构

```text
ai-relay/
├── assets/logo.svg
├── docker-compose.yml
├── Caddyfile
├── .env.template
├── LICENSE
├── scripts/
│   ├── bootstrap.sh
│   ├── create-friend-key.sh
│   └── verify.sh
└── docs/
    ├── ARCHITECTURE.md
    └── SECURITY.md
```

## 致谢

- [sub2api](https://github.com/Wei-Shaw/sub2api) — 上游 API 网关、账号池和 Key 管理
- [NextChat](https://github.com/ChatGPTNextWeb/ChatGPT-Next-Web) — 轻量网页聊天界面
- [Caddy](https://caddyserver.com/) — 自动 HTTPS 和反向代理
- [Cloudflare Tunnel](https://developers.cloudflare.com/cloudflare-one/connections/connect-apps/) — 出站隧道入口

## License

[MIT](LICENSE)
