# NcatBot 首次部署

> 适用环境：Windows 10/11 + Docker Desktop + QQ NT  
> 本文只讲**第一次从零部署**；日常启动、命令和排障见 [USAGE.md](./USAGE.md)。  
> 最后更新：2026-12-14

## 0. 架构

```
QQ NT 客户端
   └─ SnowLuma 2.4.2（OneBot11 协议端，WS 127.0.0.1:3001）
        └─ NcatBot 5.5.11（Python 机器人框架）
             ├─ BilibiliVideoPlugin（5.x 迁移版）
             └─ DouyinPlugin（5.x 迁移版）
                  └─ DTK 5.2.0（Docker：Postgres + Redis + API + Worker）
```

> NapCatQQ 上游已停止发布（README 只剩 "Ending"，Releases 为空），因此使用 **SnowLuma** 作为 QQ 协议端。

## 1. 前置条件

| 项目 | 要求 |
|---|---|
| 系统 | Windows 10/11，建议 16GB 内存 |
| Python | 3.12（uv 可自动安装） |
| uv | 已安装 |
| Docker | Docker Desktop，Linux 容器模式 |
| QQ | 官方 QQ NT 桌面版 |
| QQ 账号 | **不重要的测试小号**（协议端有封号风险） |
| 网络 | 直连 GitHub 可能超时；准备好代理或镜像源 |

## 2. 目录规划

| 用途 | 路径 |
|---|---|
| NcatBot 仓库 | `E:\python_product\NcatBot-main\NcatBot` |
| SnowLuma | `E:\python_product\NcatBot-main\NcatBot\snowluma\` |
| NcatBot 配置 | `E:\python_product\NcatBot-main\NcatBot\config.yaml` |
| NcatBot 密钥 | `E:\python_product\NcatBot-main\NcatBot\.env`（gitignore） |
| DTK 部署目录 | `E:\python_product\NcatBot-main\.downloads\dtk\src\Douyin_TikTok_Download_API-main\` |
| DTK 管理密码 | `E:\python_product\NcatBot-main\dtk-service\admin-password.txt` |

`.env`、`config.yaml`、`snowluma/`、`plugins/` 都已被 `.gitignore` 忽略，不会提交。

## 3. 部署 NcatBot

```powershell
git clone https://github.com/<你的用户名>/NcatBot.git
cd NcatBot

# 建议固定复制模式，规避 uv 硬链接导致的包损坏
$env:UV_LINK_MODE = "copy"
uv sync
```

要求 Python ≥ 3.12；`uv sync` 会按 `uv.lock` 创建 `.venv` 并安装本仓库。

### aiohttp 已知问题

如果启动时报：

```
ModuleNotFoundError: No module named 'aiohttp._cookie_helpers'
```

说明 uv 缓存中的 aiohttp 安装不完整，执行：

```powershell
Remove-Item -Recurse -Force .venv\Lib\site-packages\aiohttp
Remove-Item -Recurse -Force .venv\Lib\site-packages\aiohttp-3.13.5.dist-info
.venv\Scripts\python.exe -m pip install --no-deps --no-cache-dir aiohttp==3.13.5
```

## 4. 安装 QQ NT

1. 从 https://im.qq.com 下载官方 Windows 桌面版并安装；
2. 用测试小号登录一次，确认客户端可正常启动；
3. 部署 SnowLuma 前建议先**退出 QQ**，由 SnowLuma 负责拉起。

## 5. 安装 SnowLuma

### 5.1 为什么不用 NapCat

`NapNeko/NapCatQQ` 已停止发布：README 只剩 "Ending"，GitHub Releases/tags 为空。NcatBot 的 NapCat 自动安装会拼出错误 URL 并 404。

### 5.2 下载 v2.4.2

社区归档中可用的发布在 `TomyJan/SnowLuma`。通过代理下载：

```powershell
# 任选一个可用的 GitHub 代理
curl -L -o SnowLuma.zip `
  "https://ghfast.top/https://github.com/TomyJan/SnowLuma/releases/download/v2.4.2/SnowLuma-v2.4.2-win-x64.zip"

# 校验
curl -L -o checksums.sha256 `
  "https://ghfast.top/https://github.com/TomyJan/SnowLuma/releases/download/v2.4.2/checksums.sha256"
Get-FileHash .\SnowLuma.zip -Algorithm SHA256
```

SHA256 必须与 `checksums.sha256` 中 `SnowLuma-v2.4.2-win-x64.zip` 一行一致。

### 5.3 解压到项目

```powershell
New-Item -ItemType Directory -Force .\snowluma | Out-Null
Expand-Archive .\SnowLuma.zip -DestinationPath .\snowluma -Force
```

目录根部必须包含：

```
index.mjs
launcher.bat
node.exe
package.json
```

> SnowLuma 2.4.2 是归档版本；QQ 客户端大版本更新后可能失效。保留好该目录，不要随意重新配置。

## 6. 基础配置

### 6.1 config.yaml

只启用 SnowLuma，禁用其他适配器：

```yaml
adapters:
  - type: ai        enabled: false
  - type: bilibili  enabled: false
  - type: github    enabled: false
  - type: napcat    enabled: false
  - type: snowluma  enabled: true
```

SnowLuma 配置至少包含：

```yaml
- type: snowluma
  platform: qq
  enabled: true
  config:
    configured: true
    skip_setup: false
    ws_uri: ws://127.0.0.1:3001
    ws_token: "<填写 SnowLuma 生成的 accessToken>"
    webui_uri: http://localhost:5099
```

`ws_token` 来源：首次启动 SnowLuma 后生成

```
snowluma\config\onebot_<机器人QQ>.json
→ networks.wsServers[0].accessToken
```

### 6.2 .env

在 NcatBot 仓库根目录创建 `.env`，至少包含：

```ini
BOT_QQ=<机器人测试小号>
ROOT_QQ=<管理员主号>

NAPCAT_WS_URI=ws://127.0.0.1:3001
NAPCAT_WS_TOKEN=<与 config.yaml 的 ws_token 一致>
NAPCAT_WEBUI_URI=http://127.0.0.1:5099
NAPCAT_WEBUI_TOKEN=

# 抖音 DTK（下一步生成）
DTK_ENABLED=true
DTK_BASE_URL=http://127.0.0.1:8000
DTK_API_KEY=
DTK_WAIT_SECONDS=25

# B 站（可选，提高画质/解除匿名限速）
BILI_SESSDATA=
BILI_JCT=
BILI_BUVID3=
BILI_DEDEUSERID=
BILI_MAX_QUALITY=720P
```

## 7. 部署 DTK（抖音解析）

### 7.1 获取源码

```powershell
New-Item -ItemType Directory -Force E:\python_product\NcatBot-main\.downloads\dtk | Out-Null
cd E:\python_product\NcatBot-main\.downloads\dtk

curl -L -o dtk-main.zip `
  "https://codeload.github.com/Evil0ctal/Douyin_TikTok_Download_API/zip/refs/heads/main"
Expand-Archive .\dtk-main.zip -DestinationPath .\src -Force

cd .\src\Douyin_TikTok_Download_API-main
```

### 7.2 拉取镜像

需要三个镜像：

| 镜像 | 用途 |
|---|---|
| `evil0ctal/douyin_tiktok_download_api:latest` | API + Worker + migrate |
| `redis:8-alpine` | 队列/缓存 |
| `timescale/timescaledb-ha:pg17` | Postgres + TimescaleDB |

Docker Hub 直连可能不通，使用可用镜像源：

```powershell
docker pull evil0ctal/douyin_tiktok_download_api:latest
docker pull redis:8-alpine

# TimescaleDB HA 走镜像源，再打回官方标签
docker pull --platform linux/amd64 hub.rat.dev/timescale/timescaledb-ha:pg17
docker tag hub.rat.dev/timescale/timescaledb-ha:pg17 timescale/timescaledb-ha:pg17
```

可用镜像源（按连通性选择）：`hub.rat.dev`、`docker.1ms.run`、`docker.1panel.live`、`docker.m.daocloud.io`。

如果出现 `failed to copy: invalid input: magic number mismatch`，是镜像源坏块，换源重试即可。

### 7.3 生成服务端 .env

在 DTK 仓库根目录生成 `.env`（**不要提交、不要泄露**）：

```powershell
$pg = -join ((1..48) | ForEach-Object { "{0:x}" -f (Get-Random -Max 16) })
$rd = -join ((1..48) | ForEach-Object { "{0:x}" -f (Get-Random -Max 16) })
$sk = [Convert]::ToBase64String((1..48 | ForEach-Object { Get-Random -Max 256 }))

@"
DTK_SECRET_KEY=$sk
POSTGRES_PASSWORD=$pg
REDIS_PASSWORD=$rd
DTK_DATABASE_URL=postgresql+asyncpg://dtk:$pg@postgres:5432/dtk
DTK_REDIS_URL=redis://:$rd@redis:6379/0
"@ | Set-Content .env -Encoding UTF8
```

同时在 `docker\.env` 指定使用已拉取的官方镜像：

```ini
DTK_IMAGE=evil0ctal/douyin_tiktok_download_api
DTK_IMAGE_TAG=latest
DTK_BIND_HOST=127.0.0.1
DTK_BIND_PORT=8000
```

### 7.4 启动

```powershell
docker compose -p dtk -f docker/compose.yml up -d --no-build
docker compose -p dtk -f docker/compose.yml ps
curl http://127.0.0.1:8000/readyz
```

预期 4 个容器 healthy，`readyz` 返回 200。`migrate` 是一次性容器，`Exited (0)` 属正常。

## 8. DTK 初始化

### 8.1 创建管理员

首次启动的 API 日志会打印 setup URL：

```powershell
docker compose -p dtk -f docker/compose.yml logs api
# 找到：http://127.0.0.1:8000/setup?token=...
```

浏览器打开该 URL，创建管理员账号：

- 用户名：`admin`
- 密码：生成后保存到 `E:\python_product\NcatBot-main\dtk-service\admin-password.txt`

### 8.2 创建 API key

1. 打开 `http://127.0.0.1:8000`，用管理员登录；
2. **API keys → Create key**；
3. 名称随意（如 `ncatbot`），scope 只勾选 **`douyin:read`**；
4. 完整 key 只显示一次，复制后写入 NcatBot `.env`：

```ini
DTK_API_KEY=dtk_...
```

插件使用 `X-API-Key` 请求头（v5）并兼容 `Authorization: Bearer`（v4）。

### 8.3 导入抖音身份

抖音解析需要至少一个登录态身份：

1. Chrome/Edge 登录 `https://www.douyin.com`；
2. F12 → Network → 任意 `douyin.com` 请求 → 复制 `Cookie` 头和 `User-Agent`；
3. DTK 控制台 → **Identities → Import cookies**，Platform 选 `douyin`，粘贴 Cookie 与 UA；
4. 导入时不要勾选 **reserved**；
5. 若解析报 `IDENTITY_POOL_EXHAUSTED`，在该身份的 rotation 里选择 **all endpoints**（见 USAGE.md）。

> 只有 `ttwid` 的游客身份会被抖音风控（`UPSTREAM_RISK_CONTROL`），必须使用登录态 Cookie。登录态 Cookie 等同于账号凭据，建议使用不重要的账号。

## 9. 安装已迁移插件

B 站与抖音插件已迁移到 NcatBot 5.x，位于：

```
plugins/BilibiliVideoPlugin/
plugins/DouyinPlugin/
```

每个插件目录包含：

```
manifest.toml      # name / version / main / entry_class / pip_dependencies
__init__.py
main.py
bilibili_downloader.py 或 douyin_downloader.py
```

注意事项：

- `manifest.toml` 的 `pip_dependencies` 必须用表格写法，数组写法在 5.x 有解析 bug：

```toml
[pip_dependencies]
bilibili-api-python = ">=17.4.2"
```

- QQ_ROBIT 仓库中其余插件（JmComic / Chat / Music / Youtube / Wiki / PluginController）仍使用 NcatBot 4.x API，**不能直接复制**，需要迁移后再放入 `plugins/`。

## 10. 首次启动与验收

```powershell
cd E:\python_product\NcatBot-main\NcatBot
$env:UV_LINK_MODE = "copy"
uv run ncatbot run
```

启动流程：

1. 如果 SnowLuma 未运行，UAC 提权启动 `snowluma\launcher.bat`；
2. SnowLuma 拉起 QQ NT；
3. 首次登录可能需要扫码（终端或 SnowLuma WebUI `http://localhost:5099`）；
4. NcatBot 连接 `ws://127.0.0.1:3001`；
5. 加载插件。

验收：

| 测试 | 发送 | 预期 |
|---|---|---|
| 基础 | `hello` | `hi` |
| B 站 | `~bili BV1AECxzTEbv` | 下载并发送视频 |
| 抖音 | 抖音分享文本 | 自动解析并发送视频/图片 |

> 首次部署完成后，日常启动可直接使用 `.\scripts\start.ps1`，详见 [USAGE.md](./USAGE.md)。

## 11. 首次部署常见问题

| 现象 | 原因 | 处理 |
|---|---|---|
| `aiohttp._cookie_helpers` 缺失 | uv 缓存损坏 | 按 §3 的 pip 修复命令重装 |
| NapCat 安装 404 | 上游已停止发布 | 改用 SnowLuma |
| SnowLuma 60 秒连接超时 | 两个实例重复注入 QQ | 关闭 SnowLuma cmd/node，退出 QQ，只启动一个 NcatBot |
| WS 401 | `ws_token` 不匹配 | 从 `snowluma\config\onebot_<uin>.json` 复制 token |
| DTK `magic number mismatch` | 镜像源坏块 | 换镜像源重拉 |
| DTK `IDENTITY_POOL_EXHAUSTED` | 无身份 / 身份 reserved | 导入登录态 Cookie，rotation 设为 all endpoints |
| DTK `UPSTREAM_RISK_CONTROL` | 游客身份被风控 | 导入登录态 Cookie，等待冷却 |
| 抖音网页抓取 403 | 抖音反爬 | 正常现象，以 DTK 为主路径 |

## 12. 安全

- 不要把 `.env`、`config.yaml`、`snowluma/`、`plugins/` 提交到 git；
- DTK 只监听 `127.0.0.1:8000`，不要暴露公网；
- SnowLuma WebUI/WS 也只监听本机；
- 协议端登录小号有封号风险，不要用主号；
- 登录态 Cookie 等同于账号密码，导入前确认账号风险。