; Freeze watch (ported 13.11 from upstream 0.4.0 watch.ahk, without the Discord webhook).
; 1. The game: its picture does not change at all for 3 min -> Tick restarts Roblox (GameFrozen). "Not Responding" is
;    handled in Tick itself (HUNG_MAX / HUNG_RAID). The top 60 px (the bot's own hotbar, its clock moves) are not looked at.
; 2. The bot inside: one Tick step runs for over 20 min (a loop that never ends) -> the bot starts itself again with "start".
; 3. The bot process: dead or blocked (no heartbeat for 2 min) -> tools\watchdog.ahk (own process, started by Start) kills it
;    and starts it again with "start". At most 3 times an hour, then it gives up and writes why into raid.log.
; heartbeat.txt = "yyyyMMddHHmmss|running(1/0)|pid", written every 10 s.

HB_FILE := A_ScriptDir "\heartbeat.txt"
busySince := 0                                            ; when the running Tick step began (0 = Tick idle)

GameFrozen() {
    static sig := "", since := 0, at := 0
    if A_TickCount - at < 10000
        return ""
    at := A_TickCount
    hw := WinExist(GAME)
    if !hw {
        sig := "", since := 0
        return ""
    }
    WinGetClientPos &x, &y, &w, &h, GAME
    y += 60, h -= 60
    if w < 100 || h < 100
        return ""
    ; the capture is in screen pixels; keep it on the part of the screen the bot works with
    w := Min(w, SCR_W - Max(x, 0)), h := Min(h, SCR_H - Max(y, 0)), x := Max(x, 0), y := Max(y, 0)
    px := GrabPixels(x, y, w, h), s := ""
    Loop 12 {                                             ; 24 x 12 points, colour of each
        r := (h * (2 * A_Index - 1)) // 24
        Loop 24
            s .= NumGet(px, (r * w + (w * (2 * A_Index - 1)) // 48) * 4, "uint") & 0xFFFFFF ","
    }
    if !RegExMatch(s, "[1-9]") {                          ; all black = Windows gives no picture (locked / minimised), a restart does not help
        sig := "", since := 0
        return ""
    }
    if s != sig {
        sig := s, since := A_TickCount
        return ""
    }
    if A_TickCount - since > 180000 {
        sig := "", since := 0
        return "the game picture has not changed for 3 min"
    }
    return ""
}

Heartbeat() {
    try {
        f := FileOpen(HB_FILE, "w", "UTF-8-RAW")
        f.Write(A_Now "|" (running ? 1 : 0) "|" DllCall("GetCurrentProcessId", "uint"))
        f.Close()
    }
    if running && busySince && A_TickCount - busySince > 1200000 {   ; one Tick step for 20 min: stuck inside the bot
        Log("ERROR: the bot hung inside one step for 20 min (status: " lastStatus ") - starting the bot again")
        try Run('"' A_AhkPath '" "' A_ScriptFullPath '" start', A_ScriptDir)   ; #SingleInstance: the new copy replaces this one
    }
}
SetTimer(Heartbeat, 10000)

; Start: the watchdog process (one copy; it ends by itself when the bot is stopped)
WatchdogStart() {
    Heartbeat()
    try Run('"' A_AhkPath '" "' A_ScriptDir '\tools\watchdog.ahk" "' A_ScriptFullPath '"', A_ScriptDir)
}

; 14.11: the night Titan failures (03:00-10:33, leg 2 against the wall) stopped when the user moved the game to the monitor.
; At night the laptop screen is turned off / dimmed (user: the light keeps them awake), and Roblox may time movement
; differently then. Windows reports the console display state; every change is logged to line it up with the runs.
DisplayStateWatch() {
    static guid := Buffer(16)
    DllCall("ole32\CLSIDFromString", "wstr", "{6FE69556-704A-47A0-8F24-C28D936FDA47}", "ptr", guid)   ; GUID_CONSOLE_DISPLAY_STATE
    DllCall("RegisterPowerSettingNotification", "ptr", A_ScriptHwnd, "ptr", guid, "uint", 0, "ptr")
    OnMessage(0x218, DisplayStateMsg)                     ; WM_POWERBROADCAST
}
DisplayStateMsg(wParam, lParam, *) {
    global displayState
    if wParam != 0x8013                                   ; PBT_POWERSETTINGCHANGE
        return
    v := NumGet(lParam, 20, "uint")                        ; POWERBROADCAST_SETTING: GUID (16), DataLength (4), Data
    displayState := v = 0 ? "off" : v = 2 ? "dimmed" : "on"
    Log("display " displayState)
    return true
}
displayState := "on"
DisplayStateWatch()
