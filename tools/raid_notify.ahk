#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent
; Raid reminder (8 Dec, user: "a raid notification for my laptop, so while I am working I can join it - not AFK farming").
; Clock only: no screen reading, no keys, no clicks in the game. Windows notifications only (user, 8 Dec: no popup, no alarm
; sound - "just the windows notif"):
;   - `lead` seconds before the raid opens ("opens in 3:00, at 15:45")
;   - when it opens ("open - create or join it in the next 9:59"; the game lets a raid be created only in its first ~10 min)
; Clicking a notification (or its "Open Roblox") opens the private server (serverLink as a roblox:// link, as the bot's restarts do).
; 8 Dec 15:42 / 16:42 (user, at the laptop: missed again): AHK's TrayTip is a tray balloon - gone after ~5 s, not kept in the
; notification centre, and dropped by Windows while a fullscreen app runs. Now tools\toast.ps1 shows a real toast with the
; "reminder" scenario: it stays on screen until dismissed and stays in the notification centre. Every send and every skip
; is written to tools\raid_notify.log with Windows' notification state (SHQueryUserNotificationState) for the next miss.
; The raid time is the bot's own: raidOfs in raid.ini [state] (read from the game by the bot; 2701 = :45:01).
; Silent while the bot is farming (heartbeat.txt "running" 1 and fresh): the bot does the raid then. It notifies while the
; bot is open but not farming (stopped with F2, or Roblox not running), not in its first 30 s.
; Started by RaidBot.ahk when it loads; closes itself 30 s after the bot is closed.
; Settings, raid.ini [notify]: lead (seconds, default 180). Tray menu: Test, Pause 2 h, Exit.
; Windows can hold notifications back (Do not disturb, fullscreen / gaming rules): Settings > System > Notifications.

DIR := RegExReplace(A_ScriptDir, "\\tools$")
INI := DIR "\raid.ini", HB := DIR "\heartbeat.txt"
ROBLOX := "ahk_exe RobloxPlayerBeta.exe"
RAID_NAMES := Map("xmas26", "Christmas 2026 Raid", "xmas21", "Christmas 2021 Raid", "divine", "Divine Guardian Raid",
    "sungomi", "Sun Gomi Raid", "tiger", "Tiger Raid", "dual", "Dual Wielder Raid", "monke", "Monke Raid",
    "esper", "Esper Raid", "combat", "Combat Giant Raid", "shinobi", "Shinobi Beast Raid")
CREATE_WINDOW := 600                                     ; the raid can be created in its first ~10 min

ofs := 2700, lead := 180, raidName := "Raid", readAt := -999999
warnedKey := "", openedKey := "", pauseUntil := 0

A_IconTip := "AD raid reminder"
A_TrayMenu.Delete()
A_TrayMenu.Add("Test the reminder", (*) => Notify("test"))
A_TrayMenu.Add("Pause 2 hours", TogglePause)
A_TrayMenu.Add()
A_TrayMenu.Add("Exit", (*) => ExitApp())
LOGF := A_ScriptDir "\raid_notify.log"
NLog("started")
SetTimer(Check, 1000)
Check()
if A_Args.Length && A_Args[1] = "test"                   ; raid_notify.ahk test: a notification at once
    Notify("test")

; seconds since this hour's raid opened (0..3599), as the bot's SecOfHour
SecOfHour() => Mod(Integer(A_Min) * 60 + Integer(A_Sec) - ofs + 3600, 3600)
NextKey() => FormatTime(DateAdd(A_Now, Mod(3600 - SecOfHour(), 3600), "Seconds"), "yyyyMMddHH")   ; the coming raid
OpenKey() => FormatTime(DateAdd(A_Now, -SecOfHour(), "Seconds"), "yyyyMMddHH")                     ; the one open now
Clock(s) => (s // 60) ":" Format("{:02}", Mod(s, 60))

ReadSettings() {
    global ofs, lead, raidName
    try ofs := Mod(Integer(IniRead(INI, "state", "raidOfs", "2700")), 3600)
    try lead := Max(30, Integer(IniRead(INI, "notify", "lead", "180")))
    try {
        k := IniRead(INI, "raid", "raidName", "divine")
        raidName := RAID_NAMES.Has(k) ? RAID_NAMES[k] : "Raid"
    }
}

BotFarming() {                                           ; heartbeat "yyyyMMddHHmmss|running|pid", written every 10 s
    try {
        p := StrSplit(Trim(FileRead(HB)), "|")
        return p.Length >= 2 && p[2] = "1" && DateDiff(A_Now, p[1], "Seconds") < 120
    }
    return false
}

; started by RaidBot.ahk: closes 30 s after the bot is gone (the gap covers an F3 / watchdog reload)
BotOpen() {
    DetectHiddenWindows true
    SetTitleMatchMode 2
    return WinExist("\RaidBot.ahk ahk_class AutoHotkey")
}

Check() {
    global readAt, warnedKey, openedKey
    static goneAt := 0, bornAt := A_TickCount
    ; 20.12: at 10:48:14 an "open" toast went out 2 s after the bot opened and 6 s before F1; it later held the focus
    ; and stalled the bot for 6 h. No send in the first 30 s (time to press F1); nothing is marked sent meanwhile.
    if A_TickCount - bornAt < 30000
        return
    if BotOpen()
        goneAt := 0
    else if !goneAt
        goneAt := A_TickCount
    else if A_TickCount - goneAt > 30000
        ExitApp
    if A_TickCount - readAt > 60000                       ; the bot may learn a new raid time
        readAt := A_TickCount, ReadSettings()
    sec := SecOfHour(), toOpen := Mod(3600 - sec, 3600)
    A_IconTip := "AD raid reminder`n" raidName " opens at " FormatTime(DateAdd(A_Now, toOpen, "Seconds"), "HH:mm:ss")
        . (pauseUntil > A_TickCount ? "`n(paused)" : "")
    kind := ""
    if toOpen > 0 && toOpen <= lead && warnedKey != NextKey()
        warnedKey := NextKey(), kind := "soon"
    ; at the opening (or on waking up later in the create window, while there is still time to make it)
    else if sec < CREATE_WINDOW - 120 && openedKey != OpenKey()
        openedKey := OpenKey(), kind := "open"
    if kind = ""
        return
    if pauseUntil > A_TickCount
        NLog(kind ": skipped (paused)")
    else if BotFarming()
        NLog(kind ": skipped (the bot is farming)")
    else {
        Sleep 3000                                        ; F1 may have just been pressed: look at the heartbeat once more
        if BotFarming()
            NLog(kind ": skipped (the bot started farming)")
        else
            Notify(kind)
    }
}

Notify(kind) {
    sec := SecOfHour(), toOpen := Mod(3600 - sec, 3600)
    at := FormatTime(DateAdd(A_Now, toOpen, "Seconds"), "HH:mm")
    if kind = "open"
        title := raidName " is open", text := "Create or join it in the next " Clock(CREATE_WINDOW - sec) "."
    else if kind = "soon"
        title := raidName " soon", text := "Opens in " Clock(toOpen) " (" at ")."
    else
        title := "Raid reminder (test)", text := raidName " - next opening at " at "."
    link := ""
    try link := IniRead(INI, "raid", "serverLink", "")
    launch := link != "" ? ProtoLink(link) : "roblox://"
    ; Windows' notification state now: 1 not present (locked / away), 2 busy (fullscreen), 3 fullscreen D3D game,
    ; 4 presentation, 5 accepts notifications, 6 quiet time (first hour after setup), 7 a Windows Store app fullscreen
    st := 0
    DllCall("shell32\SHQueryUserNotificationState", "int*", &st)
    out := A_Temp "\adbot_toast.txt"
    try FileDelete out
    cmd := 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' A_ScriptDir '\toast.ps1" -Title "' title '" -Text "' text '" -Launch "' launch '"'
    try {
        RunWait(A_ComSpec ' /c "' cmd ' > "' out '" 2>&1"', A_ScriptDir, "Hide")
        res := ""
        try res := Trim(StrReplace(FileRead(out), "`r`n", " "))
        NLog(kind ": sent (Windows state " st ") - " title " / " text " - toast.ps1: " res)
    } catch as e
        NLog(kind ": FAILED to run toast.ps1 - " e.Message)
}

NLog(s) {
    try FileAppend(FormatTime(, "dd.MM HH:mm:ss") "  " s "`n", LOGF, "UTF-8")
}

; the same as RaidBot.ahk ProtoLink: the Roblox app opens the private server itself, no browser tab
ProtoLink(link) {
    if RegExMatch(link, "i)roblox\.com/share\?code=(\w+)", &m)
        return "roblox://navigation/share_links?code=" m[1] "&type=Server"
    if RegExMatch(link, "i)roblox\.com/games/(\d+).*[?&]privateServerLinkCode=(\w+)", &m)
        return "roblox://experiences/start?placeId=" m[1] "&linkCode=" m[2]
    return link
}

TogglePause(item, *) {
    global pauseUntil
    if pauseUntil > A_TickCount {
        pauseUntil := 0
        A_TrayMenu.Rename(item, "Pause 2 hours")
    } else {
        pauseUntil := A_TickCount + 2 * 3600000
        A_TrayMenu.Rename(item, "Resume reminders")
    }
}
