# NcatBot 日常使用

> 第一次部署、安装 SnowLuma / DTK / 插件见 [DEPLOY.md](./DEPLOY.md)。  
> 本文只讲日常启动、命令、维护和排障。  
> 最后更新：2026-12-14

## 1. 启动顺序（TL;DR）

### 一键启动脚本（推荐）

```powershell
cd E:\python_product\NcatBot-main\NcatBot
.\scripts\start.ps1
```

脚本会启动 DTK、等待 `/readyz` 返回 200，然后执行 `uv run ncatbot run`。

可选参数：

```powershell
.\scripts\start.ps1 -SkipDtk              # 不启动 DTK
.\scripts\start.ps1 -NoHealthWait         # 启动 DTK 后不等待就绪
.\scripts\start.ps1 -HealthTimeoutSeconds 90
```

### 手动启动

```powershell
# 1. 启动 DTK（抖音解析）
cd E:\python_product\NcatBot-main\.downloads\dtk\src\Douyin_TikTok_Download_API-main
docker compose -p dtk -f docker/compose.yml up -d --no-build

# 2. 确认 DTK 就绪
curl http://127.0.0.1:8000/readyz

# 3. 启动机器人
cd E:\python_product\NcatBot-main\NcatBot
$env:UV_LINK_MODE = "copy"
uv run ncatbot run
```

如果 SnowLuma 已经在运行，第 3 步会直接复用现有 WS；否则会自动 UAC 启动 SnowLuma 并拉起 QQ。

首次启动或 SnowLuma 重启后，注入 QQ 可能需要 **1～3 分钟**，等待日志出现 `WebSocket 已连接` 即可。

## 2. 健康检查

```powershell
# DTK 容器
cd E:\python_product\NcatBot-main\.downloads\dtk\src\Douyin_TikTok_Download_API-main
docker compose -p dtk -f docker/compose.yml ps

# DTK API 就绪（200）
curl http://127.0.0.1:8000/readyz

# NcatBot 最近日志
Get-Content E:\python_product\NcatBot-main\NcatBot\logs\bot.log -Tail 50

# SnowLuma 最近日志
Get-Content E:\python_product\NcatBot-main\NcatBot\snowluma\logs\snowluma-*.log -Tail 50
```

## 3. 命令速查

命令同时支持 `~` 前缀和不带前缀。

| 命令 | 别名 | 说明 |
|---|---|---|
| `hello` | — | 模板回复 `hi` |
| `~bili <BV/链接>` | `~bilibili` `~bv` | 下载 B 站视频并发送 |
| `~bili-info <BV/链接>` | `~bvinfo` | 查看 B 站视频信息 |
| `~bili-clear` | `~清理视频` | 清理 B 站视频缓存 |
| `~dy <链接>` | `~douyin` `~抖音` | 下载抖音视频/图文并发送 |
| `~dy-clear` | `~抖音清理` | 清理抖音缓存 |

示例：

```
~bili BV1AECxzTEbv
~bili-info BV1AECxzTEbv
~dy https://v.douyin.com/xxxxxx/
```

## 4. 自动解析

| 平台 | 触发方式 |
|---|---|
| B 站 | 转发 B 站视频卡片；或消息中含 `bilibili.com` / `b23.tv` / `bili2233.cn` 链接 |
| 抖音 | 发送抖音分享文本；或消息中含 `v.douyin.com` / `douyin.com/video` / `douyin.com/note` 链接 |

规则：

- 以命令名开头的消息（如 `~bili`、`~dy`）交给命令处理，不会被自动解析重复下载；
- B 站卡片无链接时按标题搜索兜底，最多等待 10 秒；
- 抖音解析优先走 DTK，DTK 失败才回退网页抓取（通常会被反爬拦截）。

## 5. 日志位置

| 日志 | 路径 |
|---|---|
| NcatBot | `NcatBot\logs\bot.log` |
| SnowLuma | `NcatBot\snowluma\logs\snowluma-YYYY-MM-DD.log` |
| DTK API | `docker compose -p dtk -f docker/compose.yml logs -f api` |
| DTK Worker | `docker compose -p dtk -f docker/compose.yml logs -f worker` |

## 6. 停止

```powershell
# 1. NcatBot 窗口 Ctrl+C
# 2. 关闭 SnowLuma 的 cmd 窗口；或退出 QQ（托盘右键 → 退出）
# 3. 可选：停止 DTK（数据保留）
cd E:\python_product\NcatBot-main\.downloads\dtk\src\Douyin_TikTok_Download_API-main
docker compose -p dtk -f docker/compose.yml down
```

⚠️ 不要执行 `docker compose down -v`：会删除 Postgres 卷，DTK 管理员、API key、身份全部丢失。

## 7. DTK 日常维护

### 7.1 控制台

- 地址：`http://127.0.0.1:8000`
- 用户名：`admin`
- 密码：`E:\python_product\NcatBot-main\dtk-service\admin-password.txt`

### 7.2 常见错误

| 错误 | 含义 | 处理 |
|---|---|---|
| `UPSTREAM_RISK_CONTROL` | 当前身份被抖音标记为自动化流量 | 等待冷却（默认 60s）；或导入登录态 Cookie |
| `IDENTITY_POOL_EXHAUSTED` | 没有可用身份，或身份 reserved | 见下方 rotation |
| `INVALID_PARAM max=30` | `wait` 超过 30 | 保持 `.env` 的 `DTK_WAIT_SECONDS=25` |
| `INVALID_URL` | 短链失效/不是受支持链接 | 重新复制分享链接 |
| `401` / `403` | API key 无效或权限不足 | 在控制台重建 `douyin:read` key 并更新 `.env` |

### 7.3 身份 rotation（解决池耗尽）

导入身份时如果勾了 **reserved**，它只服务点名请求，不参与轮换。在控制台把该身份的 rotation 设为 **all endpoints**，或调用 API：

```powershell
$id = "<身份 UUID>"
curl -b "E:\python_product\NcatBot-main\dtk-service\cookies.txt" `
  -X POST "http://127.0.0.1:8000/api/v1/admin/identities/$id/rotation" `
  -H "content-type: application/json" -d '{"endpoints":null}'
```

`null` = 全部端点；`[]` = 仅点名请求；也可传具体端点名，如 `["douyin.content_detail"]`。

查看身份池：

```powershell
cd E:\python_product\NcatBot-main\.downloads\dtk\src\Douyin_TikTok_Download_API-main
docker compose -p dtk -f docker/compose.yml exec api dtk identity list
```

### 7.4 轮换 API key

1. DTK 控制台 → **API keys → Create key**，勾选 `douyin:read`；
2. 把新 key 写入 `NcatBot\.env` 的 `DTK_API_KEY`；
3. 让插件重载：

```powershell
cd E:\python_product\NcatBot-main\NcatBot
touch plugins\DouyinPlugin\main.py
```

Windows PowerShell 没有 `touch` 时可用：

```powershell
(Get-Item plugins\DouyinPlugin\main.py).LastWriteTime = Get-Date
```

## 8. 插件热重载

NcatBot 会监听 `plugins/` 下的文件变化，自动重载插件。修改插件后等待日志出现：

```
插件 xxx 重载成功
```

新增插件需要：

1. 目录下存在 `manifest.toml`；
2. `main` 与 `entry_class` 指向正确；
3. 依赖用 `[pip_dependencies]` 表格写法；
4. 入口类继承 `ncatbot.plugin.NcatBotPlugin`；
5. 使用 `@registrar.qq.on_command(...)` 等 5.x API。

查看插件是否加载：

```powershell
Get-Content NcatBot\logs\bot.log -Tail 50 | Select-String "插件加载成功|插件.*失败"
```

## 9. 常见运行问题

### SnowLuma 报“首次连接超时（60 秒）”

通常是同时跑了两个 SnowLuma 实例，重复注入同一个 QQ：

1. 关闭 SnowLuma 的 cmd 窗口（或任务管理器结束对应 `node.exe`）；
2. 完全退出 QQ（托盘 → 退出）；
3. 只启动一个 `uv run ncatbot run`。

### WS 401

`config.yaml` 的 `ws_token` 与 SnowLuma 的 `onebot_<uin>.json` → `networks.wsServers[0].accessToken` 不一致。复制正确值后重启 NcatBot。

### aiohttp 再次损坏

```powershell
cd E:\python_product\NcatBot-main\NcatBot
Remove-Item -Recurse -Force .venv\Lib\site-packages\aiohttp
Remove-Item -Recurse -Force .venv\Lib\site-packages\aiohttp-3.13.5.dist-info
.venv\Scripts\python.exe -m pip install --no-deps --no-cache-dir aiohttp==3.13.5
```

长期设置 `$env:UV_LINK_MODE = "copy"`。

### B 站短链 `b23.tv` 解析失败

在 `plugins/BilibiliVideoPlugin/config.yaml` 填代理：

```yaml
b23_proxy: "http://127.0.0.1:7890"
```

`bili2233.cn` 短链不需要代理。

### 抖音一直失败

1. 确认 `curl http://127.0.0.1:8000/readyz` 返回 200；
2. 确认身份池里有 `auth=yes` 的 active 身份；
3. 确认该身份 rotation 为 all endpoints；
4. 看 `docker compose logs worker` 是否出现 `UPSTREAM_RISK_CONTROL`；
5. 必要时重新导入新的登录态 Cookie。

## 10. 更新 NcatBot

```powershell
cd E:\python_product\NcatBot-main\NcatBot
git fetch upstream
git merge upstream/main
git push
uv sync
```

升级后重新确认已迁移插件（BilibiliVideoPlugin / DouyinPlugin）的 API 兼容性。

## 11. 备份与安全

建议定期备份：

- `NcatBot\.env`（密钥）
- `NcatBot\config.yaml`（适配器与 token）
- `NcatBot\plugins\`（自写/迁移插件）
- `dtk-service\admin-password.txt`
- DTK 数据：`docker compose ... exec api dtk backup create`（若需要）

安全：

- 所有服务只监听 `127.0.0.1`，不要暴露公网；
- 不提交 `.env`、Cookie、API key 到 git；
- 协议端和登录态 Cookie 都有账号风险，使用测试账号。