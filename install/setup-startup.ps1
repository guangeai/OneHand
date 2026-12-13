# =============================================================
#  OneHand 安装脚本
#  作用：部署脚本到 Scripts 目录、复制图标、切换开机自启项
#  所有改动均可回滚，末尾会打印回滚方式
# =============================================================

$ErrorActionPreference = "Stop"

# 全程录一份日志。窗口如果闪退，用户能从 setup-startup.bat 同目录的 install-log.txt
# 看出卡在哪一步——"双击没反应"最难排查的就是没有任何痕迹。
try {
    Start-Transcript -Path (Join-Path $PSScriptRoot "install-log.txt") -Force | Out-Null
    $transcriptOn = $true
} catch {
    $transcriptOn = $false   # 受限环境（某些企业策略）会禁用转录，不影响主流程
}

$projRoot   = Split-Path -Parent $PSScriptRoot   # install\ 的上一级 = 项目根
$srcScript  = Join-Path $projRoot "src\Hotkeys.v2.ahk"
$destDir    = Join-Path $env:USERPROFILE "Scripts"
$destScript = Join-Path $destDir "OneHand.ahk"
$startup    = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\Startup"

# AHK v2 的安装位置随安装方式不同：
#   官网安装器（用户级） -> %LOCALAPPDATA%\Programs\AutoHotkey\v2
#   官网安装器（机器级） -> C:\Program Files\AutoHotkey\v2
#   winget / scoop      -> 同上，或 scoop shims
# 写死一个路径会让一半用户第一步就失败，所以逐个探测。
function Find-Ahk {
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA "Programs\AutoHotkey\v2\AutoHotkey64.exe"),
        (Join-Path $env:ProgramFiles "AutoHotkey\v2\AutoHotkey64.exe"),
        (Join-Path ${env:ProgramFiles(x86)} "AutoHotkey\v2\AutoHotkey64.exe"),
        (Join-Path $env:USERPROFILE "scoop\shims\AutoHotkey64.exe")
    )
    foreach ($c in $candidates) {
        if ($c -and (Test-Path $c)) { return $c }
    }
    # 最后兜底：问 PATH
    $cmd = Get-Command "AutoHotkey64.exe" -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return $null
}

$ahk = Find-Ahk

Write-Host "=== OneHand 安装 ===" -ForegroundColor Cyan

# ---------- 1. 前置检查：缺 AutoHotkey 就自动装 ----------
# 只甩一句"请自己去装"是最差的设计：用户看到红字就关窗口，然后说这软件没用。
# 用户手动开命令行跑一遍 winget 就能成，说明机器条件是够的，缺的只是我们没替他按下去。
if (-not $ahk -or -not (Test-Path $ahk)) {
    Write-Host "未检测到 AutoHotkey v2，尝试自动安装..." -ForegroundColor Yellow

    $wg = Get-Command winget -ErrorAction SilentlyContinue
    if ($wg) {
        Write-Host "执行: winget install --id AutoHotkey.AutoHotkey"
        Write-Host "（可能会弹 UAC 授权框，点「是」；也可能要等一两分钟）"
        try {
            # 不加 --silent：让 winget 自己显示进度，用户才知道它没卡死
            & winget install --id AutoHotkey.AutoHotkey --accept-package-agreements --accept-source-agreements
        } catch {
            Write-Host "winget 调用失败：$($_.Exception.Message)" -ForegroundColor Red
        }
        Write-Host ""
        Write-Host "重新探测安装位置..."
        # 安装器可能还在收尾，重试几次再下结论，别过早判失败
        for ($i = 1; $i -le 6; $i++) {
            Start-Sleep -Seconds 2
            $ahk = Find-Ahk
            if ($ahk -and (Test-Path $ahk)) { break }
        }
    } else {
        Write-Host "本机没有 winget（旧系统或精简版），只能手动装。" -ForegroundColor Red
    }

    if (-not $ahk -or -not (Test-Path $ahk)) {
        Write-Host ""
        Write-Host "自动安装没成功，请手动装一次：" -ForegroundColor Red
        Write-Host "  1. 打开 https://www.autohotkey.com/"
        Write-Host "  2. 下载 v2 安装包（注意是 v2，不是 v1）"
        Write-Host "  3. 装完再双击一次 setup-startup.bat"
        Write-Host ""
        Write-Host "或者：开始菜单搜「终端」，打开后粘贴这一行"
        Write-Host "  winget install AutoHotkey.AutoHotkey"
        if ($transcriptOn) { try { Stop-Transcript | Out-Null } catch {} }
        exit 1
    }
}
Write-Host "AutoHotkey: $ahk" -ForegroundColor Green
if (-not (Test-Path $srcScript)) {
    Write-Host "找不到源脚本: $srcScript" -ForegroundColor Red
    Write-Host "请把整个压缩包解压后再运行，不要只拷出 bat 文件。" -ForegroundColor Yellow
    exit 1
}
if (-not (Test-Path $destDir)) {
    New-Item -ItemType Directory -Path $destDir | Out-Null
    Write-Host "已创建目录: $destDir"
}

# ---------- 2. 复制脚本与图标 ----------
Copy-Item $srcScript $destScript -Force
foreach ($ico in @("icon-light.ico", "icon-dark.ico", "icon-light-paused.ico", "icon-dark-paused.ico", "icon.ico")) {
    $p = Join-Path $projRoot "assets\$ico"
    if (Test-Path $p) { Copy-Item $p $destDir -Force }
}
Write-Host "已部署: $destScript"
Write-Host "已复制图标到: $destDir"

# ---------- 2b. 清理旧版本遗留（改名 VibeMouse -> OneHand 后才有） ----------
$staleScript = Join-Path $destDir "VibeMouse.ahk"
if (Test-Path $staleScript) {
    $staleBak = Join-Path $destDir "VibeMouse.ahk.bak"
    if (Test-Path $staleBak) { Remove-Item $staleBak -Force }
    Rename-Item $staleScript "VibeMouse.ahk.bak" -Force
    Write-Host "已把旧的 VibeMouse.ahk 改名为 .bak（不删除，可回滚）" -ForegroundColor Yellow
}

# ---------- 3. 停用旧的启动项（重命名，不删除） ----------
$oldLnk = Join-Path $startup "Hotkeys.lnk"
if (Test-Path $oldLnk) {
    $disabled = Join-Path $startup "Hotkeys.lnk.disabled"
    if (Test-Path $disabled) { Remove-Item $disabled -Force }
    Rename-Item $oldLnk "Hotkeys.lnk.disabled" -Force
    Write-Host "已停用旧启动项: Hotkeys.lnk -> Hotkeys.lnk.disabled" -ForegroundColor Yellow
} else {
    Write-Host "旧启动项 Hotkeys.lnk 不存在，跳过"
}

# ---------- 4. 创建新的启动项 ----------
$oldNewLnk = Join-Path $startup "VibeMouse.lnk"
if (Test-Path $oldNewLnk) {
    Rename-Item $oldNewLnk "VibeMouse.lnk.disabled" -Force
    Write-Host "已停用改名前的启动项: VibeMouse.lnk" -ForegroundColor Yellow
}

$newLnk = Join-Path $startup "OneHand.lnk"
$wsh = New-Object -ComObject WScript.Shell
$sc = $wsh.CreateShortcut($newLnk)
$sc.TargetPath       = $ahk
$sc.Arguments        = "`"$destScript`""
$sc.WorkingDirectory = $destDir
$sc.IconLocation     = (Join-Path $destDir "icon-light.ico") + ",0"
$sc.Description      = "OneHand - 鼠标优先输入"
$sc.WindowStyle      = 7      # 最小化启动，避免任何窗口闪现
$sc.Save()
Write-Host "已创建启动项: $newLnk" -ForegroundColor Green

# ---------- 5. 立即启动 ----------
# 安装完不启动，等于让用户对着一个没反应的窗口猜自己是不是装错了。
Write-Host ""
Write-Host "正在启动 OneHand ..." -ForegroundColor Cyan
try {
    Start-Process -FilePath $ahk -ArgumentList "`"$destScript`"" -WorkingDirectory $destDir
} catch {
    Write-Host "自动启动失败：$($_.Exception.Message)" -ForegroundColor Red
    Write-Host "请手动双击：$destScript" -ForegroundColor Yellow
}
Start-Sleep -Milliseconds 1200

$running = Get-Process -Name "AutoHotkey64" -ErrorAction SilentlyContinue
if ($running) {
    Write-Host "已启动，右下角托盘应出现蓝色鼠标图标。" -ForegroundColor Green
} else {
    Write-Host "进程没有起来。脚本可能有语法错误——注意看屏幕上有没有 AHK 的报错弹窗。" -ForegroundColor Red
}

# ---------- 6. 提示 ----------
Write-Host ""
Write-Host "=== 完成 ===" -ForegroundColor Cyan
Write-Host "验证清单："
Write-Host "  1. 托盘出现蓝色鼠标图标（深色任务栏则是白色）"
Write-Host "  2. 记事本里按前进键 -> 打出「，」"
Write-Host "  3. 浏览器不在输入框时按后退 -> 应该是原生导航"
Write-Host "  4. 托盘右键 -> 暂停 -> 图标变灰+橙色圆点，侧键恢复原生"
Write-Host "  5. 托盘右键 -> 语音键 -> 选你用的输入法（默认微信输入法，用搜狗的改这一项）"
Write-Host ""
Write-Host "回滚方式："
Write-Host "  1. 删除启动项：$newLnk"
Write-Host "  2. 托盘右键退出，或任务管理器结束 AutoHotkey64.exe"
Write-Host "  3. 可选：删除 $destScript"
if (Test-Path (Join-Path $startup "Hotkeys.lnk.disabled")) {
    Write-Host "  4. 如需恢复你原来的旧脚本：把 Hotkeys.lnk.disabled 改回 Hotkeys.lnk" -ForegroundColor Yellow
}

if ($transcriptOn) {
    Write-Host ""
    Write-Host "日志已保存到：$(Join-Path $PSScriptRoot 'install-log.txt')"
    try { Stop-Transcript | Out-Null } catch {}
}
