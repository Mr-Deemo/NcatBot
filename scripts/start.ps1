#Requires -Version 5.1
<#
.SYNOPSIS
    一键启动 NcatBot（DTK + NcatBot）。

.DESCRIPTION
    1. 启动 DTK Docker 栈（抖音解析服务）
    2. 等待 http://127.0.0.1:8000/readyz 返回 200
    3. 在仓库根目录执行 uv run ncatbot run
       SnowLuma / QQ 由 NcatBot 自动拉起；首次启动需要 UAC 提权和扫码登录。

.PARAMETER SkipDtk
    跳过 DTK 启动与健康检查（抖音解析将不可用）。

.PARAMETER NoHealthWait
    启动 DTK 后不等待就绪，直接启动 NcatBot。

.PARAMETER HealthTimeoutSeconds
    等待 DTK 就绪的最长秒数，默认 60。

.EXAMPLE
    .\scripts\start.ps1

.EXAMPLE
    .\scripts\start.ps1 -SkipDtk
#>
[CmdletBinding()]
param(
    [switch]$SkipDtk,
    [switch]$NoHealthWait,
    [int]$HealthTimeoutSeconds = 60
)

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot  = Split-Path -Parent $ScriptDir
$Workspace = Split-Path -Parent $RepoRoot
$DtkDir    = Join-Path $Workspace ".downloads\dtk\src\Douyin_TikTok_Download_API-main"
$Compose   = Join-Path $DtkDir "docker\compose.yml"
$ReadyUrl  = "http://127.0.0.1:8000/readyz"

function Step($message) { Write-Host "`n==> $message" -ForegroundColor Cyan }
function Ok($message)   { Write-Host "    $message" -ForegroundColor Green }
function Warn($message) { Write-Host "    $message" -ForegroundColor Yellow }

Write-Host "NcatBot 一键启动" -ForegroundColor White

if (-not (Get-Command uv -ErrorAction SilentlyContinue)) {
    throw "未找到 uv，请先安装：https://docs.astral.sh/uv/"
}

if ($SkipDtk) {
    Warn "已跳过 DTK 启动（抖音解析不可用）"
}
else {
    Step "检查 Docker"
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
        throw "未找到 docker，请先安装并启动 Docker Desktop。"
    }

    docker info *> $null
    if ($LASTEXITCODE -ne 0) {
        throw "Docker Desktop 未启动，请先打开 Docker Desktop。"
    }
    Ok "Docker 正在运行"

    if (-not (Test-Path $Compose)) {
        throw "找不到 DTK compose 文件：$Compose`n请先按 DEPLOY.md 部署 DTK。"
    }

    Step "启动 DTK"
    Push-Location $DtkDir
    try {
        docker compose -p dtk -f .\docker\compose.yml up -d --no-build
        if ($LASTEXITCODE -ne 0) {
            throw "docker compose up 失败，请检查 DTK 日志。"
        }
    }
    finally {
        Pop-Location
    }
    Ok "DTK 容器已启动"

    if (-not $NoHealthWait) {
        Step "等待 DTK 就绪（最长 $HealthTimeoutSeconds 秒）"
        $deadline = (Get-Date).AddSeconds($HealthTimeoutSeconds)
        $ready = $false

        while ((Get-Date) -lt $deadline) {
            try {
                $response = Invoke-WebRequest -UseBasicParsing -Uri $ReadyUrl -TimeoutSec 3
                if ($response.StatusCode -eq 200) {
                    $ready = $true
                    break
                }
            }
            catch {
                # 容器仍在启动，继续等待
            }
            Start-Sleep -Seconds 2
        }

        if ($ready) {
            Ok "DTK 已就绪"
        }
        else {
            Warn "DTK 未在限定时间内就绪：$ReadyUrl"
            Warn "查看日志：docker compose -p dtk -f `"$Compose`" logs --tail=50 api"
            Warn "仍会启动 NcatBot；抖音解析可能暂时不可用。"
        }
    }
}

Step "启动 NcatBot"
Write-Host "    首次启动会弹出 UAC 启动 SnowLuma；首次登录需要扫码。" -ForegroundColor DarkGray
Write-Host "    退出机器人请按 Ctrl+C（SnowLuma 不会自动退出）。" -ForegroundColor DarkGray

Push-Location $RepoRoot
try {
    if (-not $env:UV_LINK_MODE) {
        $env:UV_LINK_MODE = "copy"
    }
    uv run ncatbot run
}
finally {
    Pop-Location
}