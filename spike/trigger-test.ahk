#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent

; ============================================================
;  OneHand 输入法适配测试工具
;  用途：验证「用程序模拟按键，能否触发当前输入法的语音输入」
;  已在搜狗拼音（右 Ctrl）和微信输入法（Ctrl+Win）上验证通过。
;  想新增一家输入法适配时，先用这个脚本跑通，再写进 src/Hotkeys.v2.ahk 的 VoicePresetList。
;  注意：能触发只是第一步，该输入法的语音还必须是「按住说话」语义才能进 OneHand。
; ============================================================

; ---------- 配置区：填你自己输入法的语音快捷键 ----------
; 搜狗 - 点按式（推荐 Ctrl+Space）        ->  "^Space"
; 搜狗 - 长按式（右 Ctrl）                ->  HoldMode := true
; 讯飞 - 唤起语音条 F6                    ->  "{F6}"
; 讯飞 - Ctrl+Shift+Space                 ->  "^+Space"
; 微软拼音 - 系统听写 Win+H               ->  "#h"
VoiceHotkey := "^Space"

; true = 模拟「按住某个键说话，松开结束」（搜狗右Ctrl / 讯飞长按型）
HoldMode  := false
HoldKey   := "RControl"
HoldMs    := 2000

LongPressMs := 800      ; 中键按住多久算长按

; ---------- 日志 ----------
LogPath := A_ScriptDir "\trigger-test.log"

Log(text) {
    global LogPath
    FileAppend(FormatTime(A_Now, "HH:mm:ss") "`t" text "`n", LogPath, "UTF-8")
}

Log("==============================================")
Log("启动 | VoiceHotkey=" VoiceHotkey " | HoldMode=" HoldMode)
Log("F8 = 手动触发一次   F9 = 查看当前日志位置   Esc = 退出")
Log("==============================================")

; ---------- 核心：触发语音 ----------
TriggerVoice() {
    global
    if (HoldMode) {
        Log("模拟长按 " HoldKey " 持续 " HoldMs "ms")
        Send "{" HoldKey " down}"
        Sleep HoldMs
        Send "{" HoldKey " up}"
    } else {
        Log("模拟点按 " VoiceHotkey)
        Send VoiceHotkey
    }
}

; ---------- 测试入口 1：F8 手动触发 ----------
F8::{
    Log("--- F8 手动触发 ---")
    TriggerVoice()
}

; ---------- 测试入口 2：中键长按 ----------
; 注意：这里为了验证不加任何上下文判断，正式版必须加
MButton::{
    if !KeyWait("MButton", "T" LongPressMs / 1000) {
        ; 超时未松开 = 长按成立
        Log("中键长按 -> 触发语音")
        TriggerVoice()
        KeyWait "MButton"
    } else {
        ; 短按
        Log("中键短按 -> 回车")
        Send "{Enter}"
    }
}

; ---------- 辅助 ----------
F9::{
    Log("日志文件：" LogPath)
    MsgBox "日志路径：`n" LogPath "`n`n内容会实时追加，用记事本打开即可。"
}

Esc::ExitApp
