#Requires AutoHotkey v2.0
#SingleInstance Force
SendMode "Input"
#UseHook

; =============================================================
;  编译指令（Ahk2Exe 读取，运行时是普通注释）
;
;  把四个托盘图标打进 exe 资源。不这么做的话，编译出来的 exe 还得到处
;  找 .ico 文件，就不是「一个文件双击即用」了。
;  资源 ID：10 浅色 / 11 深色 / 12 浅色-暂停 / 13 深色-暂停。
;  路径相对本文件（src\），所以用 ..\assets\。
; =============================================================
;@Ahk2Exe-SetName OneHand
;@Ahk2Exe-SetVersion 1.3.3
;@Ahk2Exe-SetFileVersion 1.3.3.0
;@Ahk2Exe-SetDescription OneHand - 鼠标优先输入
;@Ahk2Exe-SetCopyright MIT License
;@Ahk2Exe-AddResource ..\assets\icon-light.ico, 10
;@Ahk2Exe-AddResource ..\assets\icon-dark.ico, 11
;@Ahk2Exe-AddResource ..\assets\icon-light-paused.ico, 12
;@Ahk2Exe-AddResource ..\assets\icon-dark-paused.ico, 13
;@Ahk2Exe-ExeName OneHand

; =============================================================
;  OneHand — 鼠标优先输入
;  目标：右手不动，左手可以插兜 / 脱离键盘
;
;  它不内置语音识别引擎，只做「扳机」：
;  调用你已经在用的中文输入法（搜狗 / 微信）的语音功能。
;  所以不需要换输入法、不需要 API Key、不需要下载模型。
;
;  为什么不支持讯飞（v1 明确排除，不是遗漏）：
;    讯飞的 PC 语音快捷键是「点一下开始、再点一下结束」，且停顿五六秒就自动
;    停录。自动停录后用户再点一次，toggle 语义直接失配 —— 本意是"结束"，
;    实际开了新一段录音。脚本无法感知"它已经自己停了"，所以这个问题在
;    我们的架构里无解。等讯飞支持长按说话再说。
;    因此 v1 只支持两种交互模型：按住说话（搜狗右 Ctrl）、按住说话（微信
;    Ctrl+Win）。两家都是 hold 语义，这是本项目能成立的前提。
;
;  按键映射：
;    中键按住       IME 语音输入（按住说话）
;    前进键单击     中文逗号「，」
;    前进键双击     换行（Shift+Enter，微信里不会误发）
;    前进键长按     截图（微信在跑走微信，否则系统截图）
;    后退键单击     退格
;    后退键长按     连续删除
;
;  两个侧键分工不同，劫持范围也不同：
;    前进键 = 输入键，所有应用统一接管（浏览器里也能打逗号）
;    后退键 = 删除键，浏览器 / 资源管理器里让位给原生 back
;  这样浏览器刚需的「后退」保住了，而「前进」本来就是低频功能，
;  拿它换「打逗号在所有地方都能用」，划算。
;
;  ⚠️ 换行发的是 Shift+Enter，不是裸 Enter。
;     微信 / QQ / 钉钉里裸 Enter 是「直接发送消息」，
;     语音输入还没说完就发出去是灾难。别改成 {Enter}。
;
;  ⚠️ 截图放在长按（不是双击），是因为换行需要连发。
;     连换两行 = 连点 4 下（每两下凑一次双击），双击换行的手感正好符合"再来一次"。
;     截图是低频操作，长按需要刻意按住，不容易在犹豫或手滑时误弹截图框。
;
;  ⚠️ 中键单击=回车的取舍：
;     中键是"按下即发语音"，要做单击判定就必须延迟语音启动（约 120ms）。
;     打开 MButtonToEnter 会明显感觉语音启动变钝，默认关闭。
; =============================================================

; ==================== 语音输入：要发给输入法的键 ====================
; OneHand 不内置语音引擎，它只是替你按「你自己输入法的语音快捷键」。
; 所以这里必须填成你当前输入法的真实快捷键，否则按中键不会有任何反应。
;
; 去哪看真实值：输入法状态栏右键 -> 属性设置 / 设置中心 -> 快捷键 -> 语音输入
;
; ⚠️ 别抄别人的值。各家输入法的语音快捷键完全不同，而且互相抢占：
;    微信输入法把 Ctrl+Win 注册成了全局热键，所以发这个组合会把输入法
;    强行切回微信输入法，不管你现在用的是哪一个。这就是把它换掉的原因。
;
; 两种触发方式，二选一：
;
;   "hold"   按住说话。按下发 VoiceKeyDown，松开发 VoiceKeyUp。
;            注意：按住期间修饰键一直处于按下状态，此时点击鼠标等于
;            Ctrl+点击（可能在新标签页打开链接），滚轮等于缩放。
;            说话时别乱动鼠标。
;
;   "toggle" 按一下开始、再按一下结束。每次按下中键发一次 VoiceKeyTap。
;            更安全（不长时间按住修饰键），但需要输入法的语音快捷键本身
;            就是「切换」语义。
; ==================== 配置区 ====================
; 搜狗拼音的语音输入有两种唤起方式（实测，2026-11）：
;   a) 右 Ctrl 单键      <- 本脚本默认用这个
;   b) 左 Ctrl + Space
;
; 为什么选 a 不选 b：Ctrl+Space 是 Windows 历史悠久的「切换输入法」热键，
; 容易和系统行为撞车；右 Ctrl 单键没这个包袱，也不需要组合键的时间判定。

; ---- 单实例（跨路径、跨版本）：同一会话只允许一个 OneHand ----
; #SingleInstance Force 只认「同一个脚本路径」：同一份 exe 拷到两个目录
; （比如 dist\ 和 Downloads\）各双击一次，AHK 会当两个脚本，两个都跑 ->
; 托盘冒出两个图标、两套热键抢同一组键。所以再用系统命名互斥体兜一道：
; 不管 exe 放哪、是 exe 还是脚本版，同一会话只活一个。
; 抢到的继续启动；没抢到的提示一句就退出，不抢热键。
hSingle := DllCall("CreateMutexW", "Ptr", 0, "Int", 0, "Str", "Local\OneHand_SingleInstance", "Ptr")
if (!hSingle || A_LastError = 183) {   ; 183 = ERROR_ALREADY_EXISTS
    ToolTip "OneHand 已经在运行了，看右下角托盘。"
    Sleep 1800
    ToolTip
    ExitApp
}

VoiceMode    := "hold"
VoiceKeyDown := "{RCtrl down}"    ; 按住右 Ctrl 说话
VoiceKeyUp   := "{RCtrl up}"      ; 必须和上面成对（左 Ctrl 就都写 L）
VoiceKeyTap  := "^{Space}"        ; 仅 VoiceMode = "toggle" 时使用（左 Ctrl+Space）

; ---- 如果你想改用 b) 左 Ctrl + Space，把上面三行换成： ----
; VoiceMode   := "toggle"
; VoiceKeyTap := "^{Space}"
;
; ---- 如果搜狗的右 Ctrl 是「点一下开始、再点一下结束」而不是按住，用这个： ----
; VoiceMode   := "toggle"
; VoiceKeyTap := "{RCtrl}"
;
; ⚠️ hold 模式按住期间右 Ctrl 一直按着，此时点鼠标等于 Ctrl+点击
;    （链接可能在新标签页打开）。说话时别乱点。
;    用 toggle 模式就没有这个问题。
;
; ⚠️ 下面三行只在「语音键 = 自定义」时生效。
;    如果托盘菜单里选了搜狗 / 微信，启动时会被预设覆盖 —— 这是故意的，
;    因为大多数用户不会去编辑源码，让他们点菜单更现实。想用自己写的值，
;    就在托盘菜单里选「自定义」。

MButtonToEnter := false     ; true = 中键单击发 Shift+Enter（语音启动会延迟 120ms）
DoubleClickMs  := 350       ; 双击判定窗口（毫秒）。连换两行 = 连点 4 下，节奏要落在这窗口内
TapDelayMs     := 200       ; 单击逗号的延迟输出（毫秒）。用来换「双击时不闪逗号」：
                            ; 松开后先等这么久再上屏，这期间来了第二次按下就直接换行。
                            ; 代价是单击的逗号会晚 200ms 出现。调到 350 以上单击明显发木；
                            ; 调到 80 以下手快也可能双击闪一下——这个值是折中，别再往上加。
LongPressMs    := 480       ; 前进键长按判定 = 截图，到点就触发（不等松开）。
                            ; 480ms 是刻意按住的门槛，太短会让手滑、犹豫一下就弹截图框。
                            ; 不等松开已经比原来快了「松手」那一下，别再降门槛。
gTapPending    := false     ; 单击的逗号是否还在延迟队列里（还没上屏）
gPaused        := false     ; 暂停状态。必须定义在所有 #HotIf 之前
gIconRes       := 0         ; FindIcon 用的图标资源 ID（编译版从 exe 内取图标）

; 记住用户选的语音键预设。位置见 ResolveIniPath()：
; 编译成 exe 之后程序可能被放在任何地方，Program Files 下没有写权限，
; 所以默认写 %APPDATA%\OneHand\，只有 exe 旁边已经放了 ini 时才认旁边那个（便携模式）。
; 用 UTF-8 纯文本而不是 AHK 自带的 IniWrite —— 后者新建文件时会写成 UTF-16，
; 用户拿记事本打开是一堆怪字符，出问题时也没法直接贴给我看。
IniPath := ResolveIniPath()

; 后退键模式（三档，见 ShouldHijackBackButton 上方的说明）。
; 在这里就赋值：托盘子菜单在 SetupTray 里要读它，晚一步就会读到「未赋值」。
BrowserBackButton := LoadBackMode()

; 预置项。只列实测过的值 —— 填错的表现是"按中键毫无反应"，用户会以为软件坏了。
; v1 只放 hold 语义的两家。讯飞是 toggle + 自动停录，脚本治不了，已排除。
VoicePresetList := [
    ["wechat",  "微信输入法（Ctrl+Win）"],
    ["sogou",   "搜狗拼音（右 Ctrl）"],
    ["custom",  "自定义（用配置区的值）"]
]

; 备份配置区的原始值，供托盘菜单「自定义」还原
SrcVoiceMode := VoiceMode
SrcVoiceDown := VoiceKeyDown
SrcVoiceUp   := VoiceKeyUp
SrcVoiceTap  := VoiceKeyTap

; ---- 按保存的预设初始化语音键（必须在 SetupTray 之前，菜单才能显示正确勾选）----
gVoiceMenu := ""
gVoicePreset := LoadVoicePreset()
ApplyVoicePreset(gVoicePreset)

; ---- 注册表路径：必须在任何弹窗/热键条件求值之前赋值 ----
; 首次运行引导里的 SetAutoStart / FirstRunCheck、托盘菜单的 IsAutoStartOn 都要读。
; 以前定义在后面（FirstRunCheck 调用之后），未赋值抛错被 try 吞掉——自启因此写不进去。
REG_ROOT := "HKCU\Software\OneHand"
REG_RUN  := "HKCU\Software\Microsoft\Windows\CurrentVersion\Run"

; ---- 侧键两张表：必须在任何弹窗/热键条件求值之前赋值 ----
; #HotIf 的条件会在「首次运行」MsgBox 弹着时、任何键盘事件进来就求值。
; 表如果放在后面（原第 800 行附近），此时还没执行到 -> AHK v2 对未赋值全局变量
; 直接抛错，弹模态错误框（v1.3.2 实测：首次引导里按一下回车就炸）。
; ⚠️ Map 的键区分大小写，这里全部小写，比较前把进程名也转小写。
SideButtonForceList := Map(
    "code.exe",       1,
    "code - insiders.exe", 1,
    "wechat.exe",     1,
    "weixin.exe",     1,
    "wechatappex.exe", 1,
    "typora.exe",     1,
    "winword.exe",    1,
    "notepad.exe",    1,
    "obsidian.exe",   1,
    "wps.exe",        1,
    "et.exe",         1,
    "wpp.exe",        1
)

; 放行名单：这些应用的「后退键」有原生用途（浏览器回到上一页、文件管理器向上）。
SideButtonPassList := Map(
    "chrome.exe",   1,
    "msedge.exe",   1,
    "firefox.exe",  1,
    "360se.exe",    1,
    "360chrome.exe", 1,
    "qqbrowser.exe", 1,
    "explorer.exe", 1
)

; ---- 托盘图标与菜单 ----
SetupTray()

; ---- 收编旧脚本 / 旧版本实例 ----
; 改名遗留：老版本叫 VibeMouse.ahk，不关掉会和新实例同时挂钩，打两个逗号
CloseLegacyScript("VibeMouse.ahk")
CloseLegacyScript("WeChatVoice.ahk")
; 旧版（< 1.3.1）没有互斥体：同名的 exe 旧副本、安装脚本版 OneHand.ahk
; 都可能正跑着。启动新实例时顺手把它们请出去，避免升级后仍有两个图标。
CloseLegacyScript("OneHand")

; ---- 首次运行：选输入法 -> 确认「它在你机器上真的能用」-> 问开机自启 ----
; 放在最后，因为前面失败的话不该进入引导。
FirstRunCheck()

; ==================== 功能 1：中键语音 ====================
; 暂停时整段失效，中键恢复原生滚动
#HotIf !gPaused
MButton:: {
    global MButtonToEnter, VoiceMode, VoiceKeyDown, VoiceKeyUp, VoiceKeyTap

    if MButtonToEnter {
        ; 120ms 内松开 = 单击 -> 换行（Shift+Enter，微信里不误发）
        if KeyWait("MButton", "T0.12") {
            Send "+{Enter}"
            return
        }
    }

    ; 按一下切换：发一次完整的按键组合，开始 / 结束各一次
    if (VoiceMode = "toggle") {
        Send VoiceKeyTap
        return
    }

    ; 按住说话：按下发快捷键，松开发结束键
    Send VoiceKeyDown
    KeyWait "MButton"
    Send VoiceKeyUp
}
#HotIf

; ==================== 功能 2：截图 ====================
;   "auto"    微信在跑就用微信，否则系统截图（默认）
;   "wechat"  强制走微信（和 IM 打通，截完能直接拖进聊天窗口）
;   "system"  只用系统截图
;
; 只调度用户系统上已有的截图能力，不绑定任何第三方商业软件。
; 原因不是"不做广告"，而是三条硬约束：
;   1. 绑定别人的私有接口 = 对方改版你就坏，且你无法修
;   2. 程序去枚举并自动拉起另一家厂商的 exe，是杀软的高危特征
;   3. 引用商业软件名容易被视为背书或关联，开源项目没必要背这个
;
; ⚠️ 这里故意不注册 Alt+A 热键。
;    微信自己全局占用 Alt+A，你再注册就会互相拦截，甚至 Send 递归。
;    键盘入口交给微信/系统原生的快捷键，本脚本只管鼠标。
ShotBackend    := "auto"
WeChatShotKey  := "!a"      ; 微信截图快捷键，如果你在微信里改过，这里同步改

; 鼠标入口：前进键双击（在下方 XButton2 内处理）
DoShot() {
    global ShotBackend, WeChatShotKey

    backend := (ShotBackend = "auto") ? DetectShotBackend() : ShotBackend

    if (backend = "wechat") {
        ; 微信没在跑时，Alt+A 会被前台程序吃掉，触发别的功能（比如编辑器菜单）
        if !IsWeChatRunning() {
            Send "#+s"
            return
        }
        Send WeChatShotKey
        return
    }

    Send "#+s"
}

; 老版微信 WeChat.exe，4.x 改名 Weixin.exe，两个都要认
IsWeChatRunning() {
    return ProcessExist("WeChat.exe") || ProcessExist("Weixin.exe")
}

; 只有两层：微信（在跑）-> 系统截图。
DetectShotBackend() {
    return IsWeChatRunning() ? "wechat" : "system"
}

; ==================== 功能 3：鼠标侧键 ====================
; 两个侧键分工不同，所以劫持条件也不同：
;
;   前进键 = 输入键  -> 所有应用统一接管，浏览器里也照打不误
;   后退键 = 删除键  -> 浏览器/资源管理器里让位给原生 back
;
; 为什么这么分：浏览器的「后退」是刚需（用鼠标侧键的频率极高），
; 「前进」低频得多。用一个低频的原生功能换「打逗号在所有地方都能用」，
; 这笔交易划算。而且它让两个键有了清晰的专职，好记。

; ---- 前进键：输入键，全局接管 ----
#HotIf !gPaused

; 前进键(XButton2)：
;   单击 -> 中文逗号「，」（延迟 TapDelayMs 才上屏，见下）
;   双击 -> 换行（Shift+Enter；一个逗号都不会出现）
;   长按 -> 截图（按住到 LongPressMs 就弹，不等松开）
;
; 为什么换行放双击、截图放长按：
;   换行是高频且经常连发（连换两行 = 连点 4 下），双击天然符合"再来一次"的手感；
;   截图是低频且开界面会打断手头的事，长按需要刻意按住，误触率低。
;
; 为什么单击要延迟 200ms 才发逗号（v1.3 改动）：
;   原来松开立刻发，双击时就必然先在屏幕上闪一个「，」再被 Backspace 删掉。
;   人眼对这个残留很敏感，看起来像手抖。改成松开后等 TapDelayMs：
;     窗口内来了第二次按下 -> 定时器直接取消，屏幕上从头到尾没有逗号；
;     窗口过了            -> 正常上屏逗号。
;   代价写清楚：单击打逗号会晚 200ms 出现。这是唯一能做到「不闪」的办法——
;   键盘钩子拿不到未来，不延迟就只能在输出之后再撤销。
XButton2:: {
    static lastPress := 0
    global DoubleClickMs, LongPressMs, TapDelayMs, gTapPending

    now := A_TickCount
    if (now - lastPress < DoubleClickMs) {
        lastPress := 0
        if gTapPending {
            ; 逗号还在队列里没上屏 -> 取消，双击全程不出现逗号
            SetTimer(EmitComma, 0)
            gTapPending := false
        } else {
            ; 点得慢，逗号已经上屏了 -> 只能撤回（这是兜底，不是主路径）
            Send "{Backspace}"
        }
        Send "+{Enter}"             ; 双击 -> 换行（不是回车，微信里不会发出去）
        return
    }
    lastPress := now

    if KeyWait("XButton2", "T" LongPressMs / 1000) {
        ; 单击 -> 延后发逗号，给双击留出「反悔」的窗口
        gTapPending := true
        SetTimer(EmitComma, -TapDelayMs)
    } else {
        lastPress := 0              ; 长按后清空，避免松开立刻单击被误判成双击
        DoShot()                    ; 长按 -> 截图，到点就触发，不等松开
    }
}

; 单击逗号的定时器回调。用顶层函数 + 全局标志，而不是 XButton2 里的 static：
; 定时器只能按同一个函数对象取消（SetTimer EmitComma, 0），闭包拿不到。
EmitComma(*) {
    global gTapPending
    if !gTapPending
        return
    gTapPending := false
    SendText "，"
}
#HotIf

; ---- 后退键：删除键，浏览器里让位给原生 back ----
#HotIf !gPaused && ShouldHijackBackButton()

; 后退键(XButton1)：单击退格，按住连删
XButton1:: {
    Send "{Backspace}"
    Sleep 300
    Loop 120 {
        if !GetKeyState("XButton1", "P")
            break
        Send "{Backspace}"
        Sleep 50
    }
}

; 结束条件劫持区
#HotIf

; ==================== 工具函数 ====================

; ---- 配置与注册表 ----
; 本机状态（首次运行标记、开机自启）放注册表，不塞进 ini：
; ini 是「用户偏好」，会被 SaveVoicePreset 整体重写，混进去迟早被抹掉。
; ⚠️ REG_ROOT / REG_RUN 已挪到上方初始化区赋值——首次运行弹窗和托盘菜单
;    都会在顶层代码执行到此处之前就读它们；留在这里会抛「未赋值的全局变量」，
;    又被 try 吞掉，表现就是自启永远写不进去。

ResolveIniPath() {
    localIni := A_ScriptDir "\OneHand.ini"
    ; 便携模式：exe 旁边就有 ini，说明用户想拷着走，认它
    if FileExist(localIni)
        return localIni

    appDir := EnvGet("APPDATA") "\OneHand"
    appIni := appDir "\OneHand.ini"

    ; 老版本把 ini 写在脚本同目录（部署后是 %USERPROFILE%\Scripts\）。
    ; 升级上来的用户必须把旧选择带过去，否则他选过的输入法会被重置成默认值，
    ; 表现是「升级完按中键没反应」，很难自己联想到是预设丢了。
    if !FileExist(appIni) {
        legacy := EnvGet("USERPROFILE") "\Scripts\OneHand.ini"
        if FileExist(legacy) {
            try {
                DirCreate appDir
                FileCopy legacy, appIni, true
            }
        }
    }
    return appIni
}

; 开机自启写 HKCU\Run，不用启动文件夹的快捷方式：
; 一个键值，卸载时删掉就干净了，也不会在「启动」文件夹里留个说不清的 lnk。
SetAutoStart(enable) {
    global REG_RUN
    if (enable) {
        ; 编译版直接指向 exe；脚本版要把解释器一起写上，否则重启后打不开
        cmd := A_IsCompiled
            ? '"' A_ScriptFullPath '"'
            : '"' A_AhkPath '" "' A_ScriptFullPath '"'
        ; ⚠️ AHK v2 的 RegWrite 顺序是 (值, 类型, 键路径, 值名)，不是 v1 的 (类型, 键, 值名, 值)。
        ;    v1.3.1 及以前全写成了 RegWrite cmd, REG_RUN, "OneHand"，
        ;    每次抛「Parameter #2 is invalid」又被 try 吞掉 —— 界面报"已设置"，
        ;    实际 Run 键压根没写进去。教训：写失败必须让调用方知道，并且回读确认。
        try RegWrite(cmd, "REG_SZ", REG_RUN, "OneHand")
        catch
            return false
        ; 回读确认：安全软件可能不抛错，但把值改回去/删掉
        try {
            return RegRead(REG_RUN, "OneHand", "") = cmd
        } catch {
            return false
        }
    }
    try RegDelete REG_RUN, "OneHand"
    return !IsAutoStartOn()
}

IsAutoStartOn() {
    global REG_RUN
    try {
        v := RegRead(REG_RUN, "OneHand", "")
        return v != ""
    }
    return false
}

; ---- 首次运行引导 ----
; 为什么不做「检测你装没装搜狗/微信输入法」：
;   探测输入法要么翻注册表猜 CLSID，要么看安装目录猜路径，都会误判。
;   误判成「没装」把人挡在外面，比不提示更糟。
; 改成让用户自己按一下、自己回答 —— 这是行为验证，对任何输入法都成立，
; 包括以后新加的、和现在装着的组合。
FirstRunCheck() {
    global REG_ROOT
    try {
        if (RegRead(REG_ROOT, "FirstRun", "") != "")
            return
    }

    ; 第 1 步：让用户点选自己在用的输入法。
    ; 以前靠猜默认值（微信输入法），搜狗用户装完按中键毫无反应，以为软件坏了。
    ; 选完立即生效并写进 ini，不等用户去找托盘菜单。
    choice := PickInputMethod()
    if (choice = "sogou" || choice = "wechat") {
        SetVoicePreset(choice)
    } else if (choice = "none") {
        ShowUnsupportedIME()
    }
    ; 直接关窗则保持现有预设，验证步骤照走。

    ; 第 2 步：行为验证 —— 让用户自己按一下、自己回答（对任何输入法都成立）
    msg := "OneHand 已经启动了，右下角托盘会出现一个鼠标图标。`n`n"
        . "先花 20 秒确认它在你机器上能用：`n`n"
        . "  1. 打开记事本，把光标点进输入区`n"
        . "  2. 按住鼠标中键不放，说一句话，松手`n`n"
        . "出现语音输入框、文字上屏了吗？"
    ; 是 = 能用，进入自启询问；否 = 给排查
    if (MsgBox(msg, "OneHand 首次运行 · 第 2 步 / 共 2 步", "YesNo Icon") = "Yes") {
        AskAutoStart()
    } else {
        Troubleshoot()
    }

    ; v2 顺序是 (值, 类型, 键路径, 值名)。以前写反了被 try 吞掉，
    ; 导致 FirstRun 从来没落盘 —— 每次启动都在重弹「首次运行」引导。
    try RegWrite(1, "REG_DWORD", REG_ROOT, "FirstRun")
}

; 首次运行第 1 步：点选输入法。
; 用按钮而不是单选+确定：一次点击就定，少一步。
; 返回 "wechat" / "sogou" / "none"；直接关窗返回 ""。
PickInputMethod() {
    global gPickResult
    gPickResult := ""

    dlg := Gui("-MinimizeBox -MaximizeBox +AlwaysOnTop", "OneHand 首次运行 · 第 1 步 / 共 2 步")
    dlg.MarginX := 24
    dlg.MarginY := 18
    dlg.SetFont("s10", "Microsoft YaHei UI")

    dlg.Add("Text", "w440", "先选一下你在用的输入法：")
    dlg.Add("Text", "w440 y+8 c505050", "OneHand 自己不识别语音，它只是替你去按输入法的语音键。")
    dlg.Add("Text", "w440 y+2 c505050", "选错的话，按中键不会有任何反应。")

    btnSogou  := dlg.Add("Button", "w440 h40 y+16", "搜狗拼音（按住右 Ctrl 说话）")
    btnWechat := dlg.Add("Button", "w440 h40 y+8", "微信输入法（按住 Ctrl+Win 说话）")
    btnNone   := dlg.Add("Button", "w440 h32 y+12", "都不是（讯飞 / 微软拼音 / 百度……）")
    dlg.Add("Text", "w440 y+14 c808080", "以后也能在托盘右键 → 语音键 里随时改。")

    btnSogou.OnEvent("Click",  (*) => PickChoose(dlg, "sogou"))
    btnWechat.OnEvent("Click", (*) => PickChoose(dlg, "wechat"))
    btnNone.OnEvent("Click",   (*) => PickChoose(dlg, "none"))
    dlg.OnEvent("Close",  (*) => PickChoose(dlg, ""))
    dlg.OnEvent("Escape", (*) => PickChoose(dlg, ""))

    hwnd := dlg.Hwnd
    dlg.Show("AutoSize Center")
    WinWaitClose("ahk_id " hwnd)
    return gPickResult
}

PickChoose(dlg, choice) {
    global gPickResult
    gPickResult := choice
    try dlg.Destroy()
}

; 用户点了「都不是」：说清楚为什么不支持，别让人以为是安装失败。
ShowUnsupportedIME() {
    dlg := Gui("-MinimizeBox -MaximizeBox +AlwaysOnTop", "OneHand · 暂不支持这个输入法")
    dlg.MarginX := 24
    dlg.MarginY := 18
    dlg.SetFont("s10", "Microsoft YaHei UI")

    dlg.Add("Text", "w460", "OneHand 现在只接得住「按住说话」的输入法：搜狗拼音、微信输入法。")
    dlg.Add("Text", "w460 y+8 c404040", "· 讯飞：点一下开始、再点一下结束，还会自动停录，接不上。")
    dlg.Add("Text", "w460 y+2 c404040", "· 微软拼音 / 百度：没有可用的语音快捷键。")
    dlg.Add("Text", "w460 y+10", "装好搜狗或微信输入法之后，在托盘右键 → 语音键 里选一下就能用。")

    btnSogou  := dlg.Add("Button", "w220 h36 y+14", "打开搜狗输入法官网")
    btnWechat := dlg.Add("Button", "w220 h36 x+20 yp", "打开微信输入法官网")
    btnOk     := dlg.Add("Button", "w460 h34 y+12", "知道了")

    btnSogou.OnEvent("Click",  UrlAndClose.Bind("https://pinyin.sogou.com/", dlg))
    btnWechat.OnEvent("Click", UrlAndClose.Bind("https://z.weixin.qq.com/", dlg))
    btnOk.OnEvent("Click",     (*) => dlg.Destroy())
    dlg.OnEvent("Close",  (*) => dlg.Destroy())
    dlg.OnEvent("Escape", (*) => dlg.Destroy())

    hwnd := dlg.Hwnd
    dlg.Show("AutoSize Center")
    WinWaitClose("ahk_id " hwnd)
}

UrlAndClose(url, dlg, *) {
    Run url
    try dlg.Destroy()
}

AskAutoStart() {
    msg := "要让它开机自动启动吗？`n`n"
        . "建议选「是」：这东西忘了开就等于没装。`n"
        . "以后随时可以在托盘右键 →「开机自启」里开关。"
    if (MsgBox(msg, "OneHand 开机自启", "YesNo Icon") = "Yes") {
        if SetAutoStart(true) {
            MsgBox "已设置开机自启。`n`n"
                . "用鼠标：中键按住说话、前进键打标点/换行/截图、后退键删除。`n"
                . "托盘右键 → 使用说明，有完整键盘位。",
                "OneHand", "Icon"
        } else {
            MsgBox "开机自启没写进去——启动项被拒绝或被安全软件拦了。`n`n"
                . "可以稍后在托盘右键 →「开机自启」再试一次。`n"
                . "还不行就检查安全软件的启动项保护，或手动把这个程序放进 shell:startup 文件夹。",
                "OneHand", "Icon"
        }
    } else {
        SetAutoStart(false)
        MsgBox "好的，不自启。下次手动双击它就行（之后也能在托盘右键 →「开机自启」里打开）。", "OneHand", "Icon"
    }
}

Troubleshoot() {
    global gVoicePreset
    tip := "按中键没反应，九成是这两个原因，按顺序试：`n`n"
        . "① 语音键选错了（最常见）`n"
        . "   当前预设：" gVoicePreset "`n"
        . "   托盘右键 → 语音键 → 选你实际在用的那家（搜狗：右 Ctrl；微信：Ctrl+Win）。`n`n"
        . "② 压根没装支持语音的输入法`n"
        . "   OneHand 自己不识别声音，它只是替你去按输入法的语音键。`n"
        . "   需要先装搜狗拼音或微信输入法。`n`n"
        . "改完再按一次中键。托盘右键 → 测试语音触发，可以不按中键直接验证当前配置。"
    if (MsgBox(tip "`n`n要现在打开搜狗输入法官网吗？", "没反应怎么办", "YesNo Icon") = "Yes")
        Run "https://pinyin.sogou.com/"
}

; ---- 托盘 ----

SetupTray() {
    ico := FindIcon(gPaused)
    if (ico != "")
        try TraySetIcon(ico, gIconRes)
    A_IconTip := "OneHand - 鼠标优先输入"

    A_TrayMenu.Delete()

    ; 语音键子菜单：换输入法不用改源码，点一下就行
    vm := Menu()
    for pair in VoicePresetList
        vm.Add(pair[2], SetVoicePreset.Bind(pair[1]))
    global gVoiceMenu
    gVoiceMenu := vm

    ; 后退键子菜单：三种模式的差别是「浏览器/资源管理器里点后退键，删字还是返回」
    ; 这不是可有可无的选项——它是本工具唯一会跟别人的肌肉记忆打架的地方，
    ; 必须让用户一秒钟能改，而不是让他改源码。
    bm := Menu()
    bm.Add("浏览器也打退格，资源管理器让位(&B)", SetBackMode.Bind("browser"))
    bm.Add("全系统打退格，含资源管理器(&A)", SetBackMode.Bind("always"))
    bm.Add("都让位给原生后退(&N)", SetBackMode.Bind("native"))
    global gBackMenu
    gBackMenu := bm

    A_TrayMenu.Add("语音键(&V)", vm)
    A_TrayMenu.Add("后退键(&K)", bm)
    A_TrayMenu.Add("测试语音触发(&T)", TestVoiceKey)
    A_TrayMenu.Add()
    A_TrayMenu.Add("暂停 / 恢复(&P)", TogglePause)
    A_TrayMenu.Add((IsAutoStartOn() ? "开机自启(&S)：开（点此关闭）" : "开机自启(&S)：关（点此开启）"), ToggleAutoStart)
    A_TrayMenu.Add("编辑配置(&C)", (*) => Edit())
    A_TrayMenu.Add("重载(&R)", (*) => Reload())
    A_TrayMenu.Add("使用说明(&H)", ShowHelp)
    A_TrayMenu.Add("诊断当前窗口(&D)", ShowDiag)
    A_TrayMenu.Add()
    A_TrayMenu.Add("退出(&X)", (*) => ExitApp())

    RefreshVoiceMenu()
    RefreshBackMenu()
    SetTimer(RefreshTrayIcon, 60000)   ; 每分钟检查任务栏主题，变了就换图标
}

; ==================== 语音键预设（实际应用逻辑） ====================
ApplyVoicePreset(name) {
    global VoiceMode, VoiceKeyDown, VoiceKeyUp, VoiceKeyTap
    global SrcVoiceMode, SrcVoiceDown, SrcVoiceUp, SrcVoiceTap

    if (name = "sogou") {
        VoiceMode := "hold"
        VoiceKeyDown := "{RCtrl down}"
        VoiceKeyUp := "{RCtrl up}"
        VoiceKeyTap := "^{Space}"
        return
    }
    if (name = "wechat") {
        ; ⚠️ Ctrl+Win 是微信输入法注册的全局热键，会把输入法强行切回微信。
        ;    非微信用户选了它，就会复现"输入法被劫持"的现象。菜单里保留这一项
        ;    是因为确实有微信用户需要它，但默认值不能是它。
        VoiceMode := "hold"
        VoiceKeyDown := "{LCtrl down}{LWin down}"
        VoiceKeyUp := "{LWin up}{LCtrl up}"
        VoiceKeyTap := "^{Space}"
        return
    }
    ; 没有 iflytek 分支是故意的。讯飞是「点一下开始 / 再点一下结束」，且停顿
    ; 五六秒自动停录 —— toggle 状态必然失配，我们的 hold 模型套不上。
    ; 老 ini 里残留的 iflytek 已在 LoadVoicePreset 里归一化成搜狗，不会走到这。

    ; "custom" 或任何未知值：还原配置区里写的
    VoiceMode := SrcVoiceMode
    VoiceKeyDown := SrcVoiceDown
    VoiceKeyUp := SrcVoiceUp
    VoiceKeyTap := SrcVoiceTap
}

SetVoicePreset(name, *) {
    global gVoicePreset
    ApplyVoicePreset(name)
    gVoicePreset := name
    SaveSettings()
    RefreshVoiceMenu()
}

SetBackMode(name, *) {
    global BrowserBackButton
    BrowserBackButton := name
    SaveSettings()
    RefreshBackMenu()
}

; 读写配置用纯文本 key=value，UTF-8。见配置区关于为什么不用 IniWrite 的说明。
; 读到的值必须过一遍白名单 —— 菜单的勾选状态依赖它。历史值（比如已移除的
; iflytek）留在这里会被原样返回，导致菜单一项都不打勾。归一化在入口做。
LoadVoicePreset() {
    global IniPath, VoicePresetList
    ; 默认给微信输入法（Ctrl+Win）。理由：作者本人日常用微信，开箱即用比理论最优
    ; 更重要。代价是没装微信输入法的人按中键会没反应 —— 去托盘「语音键」换一家即可，
    ; 见 README「已知代价」。
    default := "wechat"
    raw := ReadIniValue("preset", default)
    for pair in VoicePresetList {
        if (pair[1] = raw)
            return raw
    }
    ; 不在列表里（含已移除的 iflytek）→ 回到默认。
    ; 不用回写 ini：归一化是幂等的，下次启动同样走到这里，没必要多做一次磁盘写。
    return default
}

; ini 只有两三个设置项，统一在这里读写。
; 这里用 "w" 整体重写而不是追加：以前 SaveVoicePreset 只写 preset 一行，
; 加了 back 之后如果不一起写，改过后退键模式一换输入法就被抹掉。
SaveSettings() {
    global IniPath, gVoicePreset, BrowserBackButton
    try {
        ; 用 UTF-8-RAW：不写 BOM。带 BOM 的话首行 key 前面多了非空白字符，
        ; ReadIniValue 的 `^\s*key` 匹配不到，会静默回退默认值。
        f := FileOpen(IniPath, "w", "UTF-8-RAW")
        f.Write("preset=" . gVoicePreset . "`r`n")
        f.Write("back=" . BrowserBackButton . "`r`n")
        f.Close()
    }
}

; 读一个 key，没文件/没这一项就返回默认值。读失败一律当默认，不抛。
ReadIniValue(key, default) {
    global IniPath
    try {
        if FileExist(IniPath) {
            content := FileRead(IniPath, "UTF-8")
            if RegExMatch(content, "im)^\s*" key "\s*=\s*(\w+)", &m)
                return m[1]
        }
    }
    return default
}

; 后退键模式的白名单归一化：ini 里可能是旧值、手写错值，一律回默认。
; 用白名单是因为 ShouldHijackBackButton 拿它做字符串比较，错值会让判断静默走错分支。
LoadBackMode() {
    static modes := Map("always", 1, "browser", 1, "native", 1)
    raw := ReadIniValue("back", "browser")
    return modes.Has(raw) ? raw : "browser"
}

RefreshVoiceMenu() {
    global gVoiceMenu, gVoicePreset, VoicePresetList
    if !gVoiceMenu
        return
    for pair in VoicePresetList {
        try gVoiceMenu.Uncheck(pair[2])
        catch
        {
        }
        if (pair[1] = gVoicePreset) {
            try gVoiceMenu.Check(pair[2])
            catch
            {
            }
        }
    }
}

; 勾选状态按「位置」定位，不按文字：
; Menu.Uncheck("带 (&B) 的中文长名") 会去名字表里查，查不到就抛错，
; 实测这行会直接把启动挂住（模态错误框），而且 catch 抓不住。
; 位置是加菜单时的顺序，稳定且不依赖 AHK 怎么处理 & 符号。
RefreshBackMenu() {
    global gBackMenu, BrowserBackButton
    if !gBackMenu
        return
    for pair in [["browser", "浏览器也打退格，资源管理器让位(&B)"]
               , ["always",  "全系统打退格，含资源管理器(&A)"]
               , ["native",  "都让位给原生后退(&N)"]] {
        try gBackMenu.Uncheck(pair[2])
        catch
        {
        }
        if (pair[1] = BrowserBackButton) {
            try gBackMenu.Check(pair[2])
            catch
            {
            }
        }
    }
}

BackModeLabel() {
    global BrowserBackButton
    if (BrowserBackButton = "always")
        return "全系统打退格（含资源管理器）"
    if (BrowserBackButton = "native")
        return "都走原生后退"
    return "浏览器打退格，资源管理器让位"
}

; 托盘图标要跟「任务栏主题」走，不是「应用主题」。
; 这两个值分开存在注册表里，很多人搞错，结果深色系统配浅色窗口时图标还是黑的。
IsTaskbarLight() {
    try
        return RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "SystemUsesLightTheme") = 1
    catch
        return true
}

RefreshTrayIcon(*) {
    static lastState := -1
    global gPaused
    ; 把「主题」和「暂停」编进同一个状态值，任一变化都重设图标
    state := (IsTaskbarLight() ? 1 : 0) + (gPaused ? 2 : 0)
    if (state = lastState)
        return
    lastState := state
    ico := FindIcon(gPaused)
    if (ico != "")
        try TraySetIcon(ico, gIconRes)
}

TogglePause(*) {
    global gPaused
    gPaused := !gPaused

    ; 这里刻意不用 Suspend()。
    ; Suspend 会在内部异步重建托盘图标，把我们设的自定义图标覆盖成内置绿色 H，
    ; 而且是延后发生的，Suspend 之后紧跟 TraySetIcon 也压不住。
    ; 改用 #HotIf 条件控制热键是否生效，图标和 tooltip 完全自己掌握。
    ico := FindIcon(gPaused)
    if (ico != "")
        try TraySetIcon(ico, gIconRes)

    A_IconTip := gPaused ? "OneHand（已暂停）" : "OneHand - 鼠标优先输入"
}

ToggleAutoStart(*) {
    on := !IsAutoStartOn()
    if SetAutoStart(on) {
        SetupTray()   ; 重建托盘菜单，刷新「开机自启：开/关」文字
    } else {
        MsgBox "开机自启设置失败。`n`n可能是安全软件拦截了启动项写入（注册表 HKCU 的 Run 项）。", "OneHand", "Icon"
    }
}

ShowHelp(*) {
    txt := "OneHand — 鼠标优先输入`n`n"
        . "【前进键】标点 + 换行 + 截图，所有应用通用`n"
        . "  单击      逗号「，」`n"
        . "  双击      换行（Shift+Enter，微信里不会误发）`n"
        . "  长按      截图（按住约半秒自动弹，不用等松开）`n`n"
        . "【后退键】删除键，所有地方含义一致`n"
        . "  单击      退格`n"
        . "  长按      连删`n"
        . "  浏览器里也打退格（前进/后退请用鼠标手势，右键拖）`n"
        . "  资源管理器里默认保留原生「后退」，否则回不了上级目录`n"
        . "  想改：托盘 -> 后退键 -> 三档任选，立刻生效并记住`n`n"
        . "【中键】按住说话（调用你输入法自己的语音功能）`n"
        . "  换输入法：托盘菜单 -> 语音键 -> 选你的输入法，立刻生效并记住`n"
        . "  支持搜狗拼音、微信输入法（都是按住说话）`n"
        . "  没反应：先点「测试语音触发」，再核对输入法设置里的真实快捷键`n`n"
        . "暂不支持讯飞：它是点一下开始、再点一下结束，`n"
        . "  且停顿五六秒自动停录，状态会错乱。等它支持按住说话再说。`n`n"
        . "截图后端：微信（在跑）→ 系统截图`n"
        . "键盘截图仍用微信自己的 Alt+A，本脚本不占用该热键。`n`n"
        . "Win+Shift+F12  诊断当前窗口（看后退键与语音触发配置）`n`n"
        . "右键菜单可暂停：玩游戏、用 CAD 时先暂停，否则侧键会被劫持。"
    MsgBox txt, "OneHand", "Icon"
}

FindIcon(paused := false) {
    global gIconRes
    gIconRes := 0
    light := IsTaskbarLight()
    base := light ? "icon-light" : "icon-dark"

    ; 三个候选目录：部署后的 Scripts\（图标在旁边）、仓库里直接跑 src\（图标在 ..\assets\）
    dirs := [A_ScriptDir "\assets\", A_ScriptDir "\", A_ScriptDir "\..\assets\"]

    ; 优先取对应状态的图标
    if (paused) {
        for d in dirs {
            if FileExist(d base "-paused.ico")
                return d base "-paused.ico"
        }
    }

    for d in dirs {
        if FileExist(d base ".ico")
            return d base ".ico"
    }

    ; 没找到主题版就退回旧文件
    for d in dirs {
        if FileExist(d "icon.ico")
            return d "icon.ico"
    }

    ; 编译版：图标已经打进 exe 资源（见文件头的 @Ahk2Exe-AddResource），
    ; 用负数告诉 TraySetIcon「这是资源 ID，不是图标序号」。
    if A_IsCompiled {
        gIconRes := paused
            ? (light ? -12 : -13)
            : (light ? -10 : -11)
        return A_ScriptFullPath
    }
    return ""
}

; ==================== 侧键劫持判断 ====================

; ⚠️ Map 的键区分大小写，这里全部小写，比较前把进程名也转小写。
; 踩过：写 "notepad.exe" 匹配不到实际的 "Notepad.exe"，功能静默失效。

; 强制接管：这些是 Electron / 自绘光标的应用，拿不到系统 caret，
; 但用户明确要在里面输入。
; ⚠️ 表已挪到上方初始化区（SetupTray 之前）赋值，原因见那儿。

; 放行名单：这些应用的「后退键」有原生用途（浏览器回到上一页、文件管理器向上）。
;
; ⚠️ 为什么这里不做「焦点在输入框就接管」的判断：
;    浏览器（Chromium/Edge/Firefox）的文本光标由渲染进程自己画，
;    UI 线程没有 Win32 caret，GetGUIThreadInfo 永远返回 0。
;    可行的替代是 UI Automation 查焦点元素类型，但那是每次按键一次跨进程
;    COM 调用，会触发 Chromium 懒加载无障碍树（页面变卡），且任一家浏览器
;    不配合就静默失效——放在「一按鼠标就出事」的路径上不划算。
;
; 🔁 v1.4 反转（作者实测一周后改的，初版判断是错的）：
;    初版把「浏览器里保住原生 back」当成保护刚需。真实体验正好相反：
;    用惯 OneHand 之后，手指在浏览器输入框里也会去点后退键要求「删一个字」，
;    结果页面退回去了 —— 这是「同一个键在不同地方含义不同」造成的手感断裂，
;    比失去原生后退更伤。而重度浏览器用户本来就有鼠标手势右键拖，原生后退是冗余的。
;    所以默认改成 browser（浏览器接管，资源管理器让位）。
;
;    为什么资源管理器还留着原生后退：它没有鼠标手势可替代，且里面几乎没有打字场景，
;    接管的收益接近 0、代价是「按后退回不了上级目录」。想全接管可以切 always。
;
; 注意：这个名单只影响「后退键」。前进键是全局输入键，不受这里管辖。
;
; 值已在配置区加载（BrowserBackButton := LoadBackMode()），这里只记录含义：
;   always  = 一律打退格（含资源管理器）
;   browser = 浏览器打退格，资源管理器走原生（默认）
;   native  = 都走原生（v1.3 及以前的默认）
;
; ⚠️ 表已挪到上方初始化区（SetupTray 之前）赋值：踩过的坑——
; #HotIf 条件在启动弹窗期间的任一按键事件就会求值，晚赋值 AHK v2 直接抛
; 「未赋值的全局变量」模态错误框（不是给空字符串），表现为卡住/报错。

ShouldHijackBackButton() {
    global SideButtonForceList, SideButtonPassList, BrowserBackButton

    try
        name := StrLower(WinGetProcessName("A"))
    catch
        return false

    if SideButtonForceList.Has(name)
        return true

    if SideButtonPassList.Has(name) {
        if (BrowserBackButton = "always")
            return true
        if (BrowserBackButton = "browser") {
            ; 资源管理器让位（没有手势能替代原生后退），浏览器接管
            if (name != "explorer.exe")
                return true
        }
        ; caret 非 0 才接管。对 Chromium 恒为 0（拿不到），
        ; 但对 IE 内核的老应用和少数自绘应用仍然有效，留着不吃亏。
        return GetCaretHwnd() != 0
    }

    ; 未知应用默认接管——宁可多管，也不要让功能静默失效
    return true
}

; 取前台窗口的插入光标句柄。非 0 说明当前位置有 caret，即可输入。
; GUITHREADINFO（64 位）布局，共 72 字节：
;   cbSize 0 | flags 4 | hwndActive 8 | hwndFocus 16
;   hwndCapture 24 | hwndMenuOwner 32 | hwndMoveSize 40
;   hwndCaret 48 | rcCaret 56
GetCaretHwnd() {
    try {
        hwnd := DllCall("GetForegroundWindow", "Ptr")
        if !hwnd
            return 0

        pid := 0
        tid := DllCall("GetWindowThreadProcessId", "Ptr", hwnd, "UInt*", &pid, "UInt")
        if !tid
            return 0

        buf := Buffer(72, 0)
        NumPut("UInt", 72, buf, 0)

        if !DllCall("GetGUIThreadInfo", "UInt", tid, "Ptr", buf)
            return 0

        return NumGet(buf, 48, "Ptr")
    } catch {
        return 0
    }
}

; 诊断：托盘菜单入口，不依赖键盘（F12 系各种驱动都在抢）
ShowDiag(*) {
    global BrowserBackButton, VoiceMode, VoiceKeyDown, VoiceKeyUp, VoiceKeyTap, gVoicePreset
    name := "(取不到)"
    try name := WinGetProcessName("A")
    caret := GetCaretHwnd()
    back := ShouldHijackBackButton()
    voice := (VoiceMode = "toggle") ? VoiceKeyTap : (VoiceKeyDown . " / " . VoiceKeyUp)
    txt := "窗口进程：" name
        . "`ncaret 句柄：" caret
        . "`n前进键：一律接管（，/ 双击换行 / 长按截图）"
        . "`n后退键：" (back ? "接管（退格 / 连删）" : "放行（原生 back，不打退格）")
        . "`n后退键模式：" BackModeLabel()
        . "`n语音键预设：" gVoicePreset
        . "`n语音触发（" VoiceMode "）：" voice
        . "`n`ncaret 恒为 0 且进程是浏览器时，说明是 Chromium 系"
        . "（光标由渲染进程绘制，Win32 拿不到），属正常现象。"
    MsgBox txt, "OneHand 诊断", "Icon"
}

; 测试语音触发：直接按一遍你在配置区填的快捷键，不用真的按住中键。
; 用来快速验证「这个组合到底是不是当前输入法的语音快捷键」。
TestVoiceKey(*) {
    global VoiceMode, VoiceKeyDown, VoiceKeyUp, VoiceKeyTap
    if (VoiceMode = "toggle") {
        Send VoiceKeyTap
        Sleep 150
        Send VoiceKeyTap      ; 开了立刻关，避免一直录
        txt := "已发送：" . VoiceKeyTap . "`n`n"
            . "语音窗口有反应 = 配置正确。`n"
            . "毫无反应 = 这个组合不是当前输入法的语音快捷键，"
            . "去「输入法设置 → 快捷键 → 语音输入」核对。"
        MsgBox txt, "OneHand 测试语音触发", "Icon"
        return
    }
    Send VoiceKeyDown
    Sleep 1500
    Send VoiceKeyUp
    txt := "已按住 1.5 秒后松开。`n`n"
        . "按下：" . VoiceKeyDown . "`n"
        . "松开：" . VoiceKeyUp . "`n`n"
        . "语音窗口有反应 = 配置正确。`n"
        . "毫无反应 = 换成另一种唤起方式，"
        . "或去「输入法设置 → 快捷键 → 语音输入」核对真实值。"
    MsgBox txt, "OneHand 测试语音触发", "Icon"
}

#+F12:: ShowDiag()

CloseLegacyScript(scriptName) {
    DetectHiddenWindows true
    self := DllCall("GetCurrentProcessId", "UInt")
    for hwnd in WinGetList("ahk_class AutoHotkey") {
        ; 按 PID 排除自己。不能拿「标题里含不含 A_ScriptName」来判：
        ; 编译版隐藏主窗口的标题不一定等于 exe 全名，误判会把自己关掉。
        if (WinGetPID("ahk_id " hwnd) = self)
            continue
        title := WinGetTitle("ahk_id " hwnd)
        if InStr(title, scriptName) {
            PostMessage 0x111, 65405, , , "ahk_id " hwnd
            Sleep 200
        }
    }
}
