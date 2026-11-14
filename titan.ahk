; titan.ahk - Titan farming: the Giant Dimension on Nightmare, played by the bot because Dimensions have no AUTO button.
; Observed 8.11: 11 enemies at the start, a second wave, 5 titans in a row at the top of the stairs, then one boss ("Plated Giant")
; shown with a purple HP bar and its distance ("443m") under it. A 10:00 timer; when it runs out: F rank, RETRY / LEAVE, lobby.
; Opening moves come from the user's Guts4.txt recording (key timing from second 21 of the file).

titanHudReset := true                             ; the 25 s without the HUD count from the start of a run
titanBossHit := 0                                 ; last time the boss was seen below full HP
titanArmed := 0                                   ; A_TickCount of Start / RETRY: the next fight is a fresh Titan run
titanFromStart := false                           ; the armed run was entered with Start (from the lobby), not RETRY
titanLeg := 0                                     ; route leg in progress; assists are saved for the recorded presses late in Curse
; titanFails, titanBenchUntil, TITAN_FAIL_MAX ... are set in RaidBot.ahk before the #Include lines: ui.ahk calls Target() while
; it loads, before this file's top runs (13.11: "global variable has not been assigned a value" at start)

; The walking of the user's Guts4.txt, cut into legs: [key, ms, dashes at these ms of the leg]. The game lags and enemies spawn late
; (8.11: the counter read 0, then 13 a few seconds later, and the bot had already left), so every leg ends with TitanClear.
TITAN_LEGS := [["w", 5720, []], ["d", 4370, []], ["w", 3660, []], ["a", 6300, []], ["a", 6310, [4700, 5120, 5660]],
    ["a", 7000, [1760, 5790, 6220, 6860]], ["a", 7000, [2110, 3620]], ["a", 7560, []], ["a", 2150, []], ["a", 3950, []],
    ["a", 5560, []], ["a", 1760, []], ["d", 280, []], ["a", 270, []], ["a", 1050, []], ["a", 3200, [1830, 2080]], ["d", 550, []]]
; Curse Dimension: the user's own run of 8.11 (S rank, 1:51). [keys, ms, dashes, stop]: stop = the user paused there to fight.
; "w d" = both keys held. The short legs near the end put the character on the TELEPORT pad.
; Optional 5th value: skill 3 (movement boost) first, then walk this many ms after pressing it. Without it leg 16 stopped short of the mini boss (9.11).
CURSE_LEGS := [["w", 3969, [], 1], ["w", 2610, [[2047, "1"]], 1], ["w", 1610, [], 0], ["a", 640, [], 1], ["w", 1125, [], 0], ["w d", 125, [], 0],
    ["d", 922, [], 0], ["w", 1328, [[625, "1"]], 1], ["a", 6219, [], 1], ["s", 1031, [], 0], ["a", 3188, [], 1], ["a", 187, [], 0], ["w", 640, [], 1],
    ["a", 2984, [], 0], ["s", 1156, [], 1], ["s", 2953, [], 1, 1828], ["a", 11094, [8781], 1], ["a", 1313, [], 1], ["a", 3375, [], 0],
    ["a w", 750, [], 0], ["a", 375, [], 0], ["a w", 125, [], 0], ["a", 922, [], 1], ["a", 2750, [], 0], ["w", 954, [], 0], ["w", 10516, [[1234, "1"], [2125, "1"], [2375, "1"], [2594, "1"], [2844, "1"], [3062, "1"], [3328, "1"], [3953, "1"], [4203, "1"], [4437, "1"], [4672, "1"], [4891, "1"], [5172, "1"], [5484, "1"], [5734, "1"], [5984, "1"], [6250, "1"], [10062, "e"]], 1, 578],
    ["s", 1219, [], 0], ["w", 406, [], 0], ["w", 2890, [[0, "r"]], 1], ["w", 1204, [], 0, 781], ["w", 203, [], 0], ["s", 312, [], 0], ["w", 375, [], 0],
    ["d", 219, [], 0], ["a", 94, [], 1], ["d", 5219, [], 1]]
TITAN_ROUTES := Map("Giant", TITAN_LEGS, "Curse", CURSE_LEGS)
TITAN_STEADY := 12000                             ; ENEMIES LEFT unchanged this long = this part is finished
; 13.11 evening, from 52 cleared Giant runs (stop length - leg walk - 12 s = when the count last changed): legs 1-10 settle in a
; median 0.5-4.9 s, after 8 s in about 1 stop of 4 runs; legs 11-12 (boss) change late more often. So legs 1-10 wait
; titanSteady ms (raid.ini [raid], default 8000; 12000 = as before), legs 11+ keep 12 s. About 40 s less per run.
TITAN_STEADY_FAST_LEGS := 10
TitanSteadyMs() => titanLeg >= 1 && titanLeg <= TITAN_STEADY_FAST_LEGS && cfg["titanDim"] = "Giant"
    ? (IsInteger(v := IniRead(INI, "raid", "titanSteady", "8000")) ? Integer(v) : 8000) : TITAN_STEADY
; 13.11 night, from 62 cleared Nightmare runs: the count each Giant stop ends with ("start->8", "8->2", "2->13" ...). Once a stop
; shows its usual end count (held TITAN_TARGET_HOLD ms, no boss bar), waiting out the steady time changes nothing: move on.
; ">=12" = the next wave has spawned (only after the previous one is dead); leg 8 ended on 13 in all 62; leg 7 ends 13 (no kill: steady wait), 11 or 10. The boss
; legs 11-12 keep the steady wait. raid.ini [raid] titanFastStops=0 turns this off.
; 14.11 03:06: leg 5 "<=1" removed: the count read 0 between the last of the wave and the boss (no bar yet), the stop ended
; and the boss was never reached (1 left to the 10:00 timeout). Leg 5 keeps the steady wait.
TITAN_LEG_TARGET := Map(1, "<=8", 2, "<=2", 3, ">=12", 4, "<=7", 6, ">=12", 7, "<=11", 8, ">=12", 9, "<=10", 10, "<=5", 11, "boss", 12, "boss")
TITAN_TARGET_HOLD := 1200
TITAN_BOSS_IDLE := 4000                           ; legs 11-12: boss HP unchanged this long (or no bar) with 1 left = move on
; 14.11 (user): on the Extreme Titan map the boss is much tankier and knocks the character around - a pause in its falling HP
; while the character is pushed away must not send the route on: 10 s there
TitanBossIdle() => DimKind() = "xdim" ? 10000 : TITAN_BOSS_IDLE
; lives: Hardcore (Halloween has none), and Extreme always (14.11 live: the resets ended an Extreme run 40 s later)
TitanLives() => DimKind() = "xdim" || cfg["titanHard"] = "1" && DimKind() != "halloween"
TitanAtTarget(t) {
    c := TitanCount()
    if c = "12-13"
        c := 13
    if !IsInteger(c)
        return false
    v := Integer(SubStr(t, 3))
    return SubStr(t, 1, 2) = "<=" ? c <= v : c >= v
}
TITAN_CLEAR_MAX := 45000
; EnemiesSig() of each count, from 620 recorded frames (the digits are drawn identically every time; 12 and 13 share a print)
TITAN_COUNTS := Map("33,17,30,23,14", "0", "15,20,26,24,12", "1", "28,18,29,23,14", "2", "28,17,29,23,13", "3", "26,17,31,24,14", "4",
    "29,18,29,23,13", "5", "33,18,31,24,14", "6", "25,18,30,24,11", "7", "36,17,30,23,14", "8", "33,18,30,24,13", "9",
    "48,12,35,24,13", "10", "30,15,30,23,12", "11", "44,13,34,24,13", "12-13", "46,13,35,24,13", "15", "49,12,35,24,13", "16", "41,12,34,23,12", "17", "52,12,35,24,13", "18", "61,10,37,23,14", "20", "43,14,33,23,13", "21",
    ; 12.11+ prints (bolder font), learned by OCR in the logs of 12-13.11
    "38,16,31,24,13", "11", "50,13,35,24,13", "10", "48,14,35,24,14", "12", "48,14,34,24,13", "13",
    ; single digits: OCR never reads one character, so these were "?" since 12.11 (read by eye from shots, 13.11 night)
    "29,18,30,24,14", "2", "26,18,30,24,11", "7", "19,21,27,25,13", "1", "27,17,31,24,15", "4",
    "33,18,31,24,13", "9", "30,18,30,24,13", "5", "31,17,30,23,14", "0", "29,18,29,24,13", "3",
    ; 14.11: read by OCR in the Death Dimension
    "52,13,35,24,13", "19")
TITAN_ZERO_WAIT := 7000                           ; 0 left for this long = really finished; 8.11 the next 13 came about 4 s after a 0
TITAN_BIG_SKILLS := ["e", "r", "z", "x"]           ; assists and fruit powers
CURSE_GATE_LEG := 29                              ; last stop before the TELEPORT legs: the count must be 0 here (user's run: 0 at this point)
CURSE_GATE_MAX := 20000
CURSE_MINI_LEG := 16                              ; leg 16 (skill 3 boost through the tunnel) ends at the mini boss Soul Shaper
CURSE_TP_LEG := 33                                ; 10.11: after this leg the TELEPORT label is beside the character; the timed legs
                                                  ; 34-36 walked past the pad twice, so the bot steers onto it by the label
CURSE_TP_GAPS := [[15, 0], [15, 1], [38, 2], [59, 3], [41, 4], [116, 4], [43, 5], [116, 5], [67, 6], [11, 7], [90, 7], [42, 8],
    [11, 9], [97, 9], [38, 10], [114, 10], [41, 11], [115, 11], [76, 12], [45, 13], [0, 14], [96, 14], [68, 15], [127, 15]]
CURSE_BOOST_SLOT := [1035, 960]                   ; skill 3 diamond: pink-red when ready, grey with the seconds while it cools down
CURSE_CHAR_X := 868                               ; screen x of the character (its name tag) with Shift Lock on
CURSE_SPAM_LEG := 25                              ; user, 9.11: only after the corner past the mini boss (legs 18-24 go left, 25 turns to W)
CURSE_SPAM := ["5", "4", "2", "1", "e", "r", "z", "x"]
TITAN_BIG_AFTER := 5000                           ; user, 9.11: only when a stop keeps missing enemies = count above 0, unchanged this long
TITAN_ROUTE_SKILLS := ["2", "1"]                  ; user, 8.11: every move has a big AOE, two are enough at each stop (his run used 1 and 2)
TITAN_MAX := 640000                               ; the game's timer is 10:00
TitanMaxMs() => DimKind() = "xdim" ? 920000 : TITAN_MAX   ; Extreme's timer is 15:00 (14.11: 14:07 left a minute in)

; Detail window of a dimension (Create visible): must be Giant Dimension on Nightmare. One step per tick.
TitanCreate(x, y) {
    global lastCreate
    if !InStr(OcrRegion([1070, 350, 190, 34]), DimWord()) {          ; dim_rec.ahk: the chosen Dimension's word (Giant, Halloween ...)
        SetStatus("Titan: wrong dimension open, going back to the list")
        ClickXY(1164, 776)
        ParkMouse()
        Sleep 1500
        return
    }
    ; 14.11 (user): Death has only one difficulty, Nightmare - never pick another row there, whatever titanDiff says for Giant
    diff := DimKind() = "death" ? "Nightmare" : cfg["titanDiff"], rowY := diff = "Easy" ? 602 : diff = "Hard" ? 653 : 700
    if !InStr(OcrRegion([1120, 412, 140, 30]), diff) {
        SetStatus("Titan: choosing " diff)
        ClickXY(808, rowY)
        ParkMouse()
        Sleep 1000
        if !InStr(OcrRegion([1120, 412, 140, 30]), diff)
            return
    }
    ; Hardcore sits one row (82 px) above Friends Only, same switch
    static hardAt := 0
    wantOff := cfg["titanHard"] != "1", isOff := FriendsOff(x, y - 82)
    ; upstream: the Halloween Hardcore button cannot be pressed - never click it there
    if wantOff != isOff && A_TickCount - hardAt > 20000 && DimKind() != "halloween" {
        hardAt := A_TickCount
        SetStatus("Titan: Hardcore " (wantOff ? "off" : "on"))
        ClickXY(x - 90, y + 25 - 82)
        ParkMouse()
        Sleep 800
        Log("  Titan: Hardcore now " (FriendsOff(x, y - 82) ? "OFF" : "ON"))
        return
    }
    SetStatus("Titan: pressing Create")
    ClickImg("create_final.png", x, y)
    ParkMouse()
    lastCreate := A_TickCount
    Sleep 1500
}

PickTitan() {
    static retryAt := 0
    if A_TickCount < retryAt
        return false
    global xdimMapNow := ""                           ; a plain Dimension now: the Extreme map of an earlier run is done
    if PickRaidByName(DimRd(), false)                 ; dim_rec.ahk: Giant / Curse (titanDim) or the recorded one (dimName)
        return true
    retryAt := A_TickCount + 30000
    return false
}

; the purple HP bar of the boss: its left end stays full longest
TitanBossBar() {
    n := 0
    for x in [790, 805, 820] {
        c := Integer(PixelGetColor(x, 197))
        r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF
        n += b > 225 && g < 125 && r > 130 && r < 200
    }
    return n >= 2
}

; 10.11 09:00: a living Soul Shaper (mini boss) has the same purple bar; the final boss is only the one named King of Curses
CurseKingUp() => TitanBossBar() && InStr(OcrRegion([780, 156, 260, 36]), "King")

; the respawn point at the two pillars before the stairs (camera fixed after a respawn; sampled on 5 frames, 5 others differ)
TitanPillars() {
    Dark(x, y) {
        c := Integer(PixelGetColor(x, y))
        return (c >> 16 & 0xFF) < 100 && (c >> 8 & 0xFF) < 100
    }
    Loop 8 {
        c := Integer(PixelGetColor(960, 110))
        if Dark(1600, 500) && Dark(1560, 300) && (c >> 16 & 0xFF) > 190
            return true
        Sleep 400
    }
    return false
}

; distance to the boss in metres, -1 if not read
TitanBossDist() => RegExMatch(OcrRegion([880, 210, 160, 40]), "(\d+)\s*m", &m) ? Integer(m[1]) : -1

; the dark Time diamond of the fight HUD: 4 points around its text. Checked on 200 fight frames incl. white flashes; lobby and menus differ
TitanHud() {
    n := 0
    for p in [[1795, 880], [1795, 958], [1757, 922], [1833, 922]] {
        c := Integer(PixelGetColor(p[1], p[2]))
        hi := Max(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF), lo := Min(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF)
        n += hi >= 32 && hi < 90 && hi - lo <= 16        ; neutral grey: the dimmed menus are darker or tinted (8.11: a menu counted as a fight)
    }
    return n >= 3
}

; 8.11: the basic attack clicks where the mouse is; parked on the title bar the clicks were double-clicks and maximized Roblox,
; which moved the whole HUD. So the mouse stays over the game, and a changed window is put back at once.
TitanMouse() {
    MouseGetPos &mx, &my
    if Abs(mx - 960) > 60 || Abs(my - 500) > 60
        MouseMove 960, 500, 0
    if WinGetMinMax(GAME) != 0 {
        Log("  Titan: Roblox window was maximized - putting it back")
        ReleaseKeys()
        FitGameWindow()
    }
}

; Shift Lock (user, 8.11): "forward" follows the camera, so skills that turn the character cannot bend the route. It also holds the
; cursor at the middle of the window, which is how it is detected: a 12 px nudge comes back to the middle. The nudge is undone.
TitanLocked() {
    WinGetClientPos &cx, &cy, &cw, &ch, GAME
    mx := cx + cw // 2, my := cy + ch // 2
    MouseMove mx, my, 0
    Sleep 150
    MouseMove mx + 12, my, 0
    Sleep 300
    MouseGetPos &x, &y
    locked := Abs(x - mx) <= 4
    if locked
        MouseMove mx - 12, my, 0
    return locked
}

TitanLock(want) {
    if !WinExist(GAME)
        return
    try WinActivate GAME
    Sleep 100
    if TitanLocked() != want {
        Send "{LShift down}"
        Sleep 120
        Send "{LShift up}"
        Sleep 700
        Log("  Titan: Shift Lock " (want ? "on" : "off"))
    }
}

; The distance pill ("222m") floats over the target. Read it in a left, middle and right part of the screen and turn the camera
; toward it (8.11: walking straight ahead cost 6 min against a house wall). Not read = keep the direction (it may hide behind the name).
TitanSteer() {
    static zones := [[520, 100, 310, 170, -25], [1090, 100, 530, 170, 25]]
    for z in zones {
        if RegExMatch(OcrRegion([z[1], z[2], z[3], z[4]]), "\b(\d{2,4})\s*m\b", &m) {
            Log("  Titan: marker " m[1] " m on the " (z[5] < 0 ? "left" : "right") " - turning")
            px := Round(z[5] / 45 * CamPx()), n := Max(1, Abs(px) // 60)     ; Shift Lock: plain mouse movement turns the camera
            Loop n {
                DllCall("mouse_event", "uint", 1, "int", px // n, "int", 0, "uint", 0, "ptr", 0)
                Sleep 15
            }
            return true
        }
    }
    return false
}

; the light panels of RETRY and LEAVE (corners outside the letters; 231-248 on every results shot of 13.11, dark in fights)
TitanResultPanels() {
    for p in [[665, 790], [940, 712], [1125, 790], [1420, 712]] {
        c := Integer(PixelGetColor(p[1], p[2]))
        r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF
        if Min(r, g, b) < 215 || Max(r, g, b) - Min(r, g, b) > 20
            return false
    }
    return true
}

; "" = still playing, "results" = RETRY / LEAVE, "lobby" = back in the lobby
TitanOver() {
    static playN := 0, at := 0, hudAt := 0
    ; 8.11 14:41: the run ended, the lobby came up in another window size so PLAY was not seen, and the bot "fought" in the
    ; lobby for 3 min. The ENEMIES LEFT panel is drawn over every effect: gone for 25 s = the run is over.
    h := ENEMIES_HOME
    if titanHudReset || TitanHud() || FindImg("enemies_left.png", &ex, &ey, h[1] - 12, h[2] - 12, h[1] + 66, h[2] + 38, "*80 *TransFF00FF") {
        hudAt := A_TickCount
        global titanHudReset := false
    } else if A_TickCount - hudAt > 25000 && !DimRecorded()   ; recorded Dimensions: their HUD may not be recognised (Extreme maps)
        return "gone"
    ; 8.11: leave.png is Infinity's picture and never matched here. The results screen dims the red count, so it is read only then
    ; 13.11 23:32: the results were missed (the dimmed 0 still read as red) and the game teleported to the lobby: 75 s lost.
    ; The results stay only a few seconds ("Teleporting in 3" at the first read), so the light RETRY / LEAVE panels open the read too
    static resAt := 0
    if (EnemiesSig() = "" || TitanResultPanels()) && A_TickCount - resAt > 700 {
        resAt := A_TickCount
        ; 14.11 01:01: the box began at x 700, inside the R of RETRY; on some backgrounds LEAVE read "7L..." and the results
        ; went unseen for 20 s (4 of 7 saved result screens failed the old box, all 7 pass this one)
        txt := OcrRegion([600, 700, 900, 110])
        if RegExMatch(txt, "i)LEAVE|want\s*to\s*retry")
            return "results"
    }
    ; 13.11 15:36: RETRY 22 s before "the raid is soon", the run failed for 10 min, the Group Finder queue for 15:45 was missed.
    ; The raid comes first: once it is the goal, a Hardcore run is ended (TitanRun spends the lives, the results give LEAVE)
    static goalAt := 0
    if !titanEnding && TitanLives() && A_TickCount - goalAt > 5000 {
        goalAt := A_TickCount
        ; 13.11 evening: "raid soon" alone does not end a run - it may go on until TITAN_CUT_LEAD s before infStop
        left := RaidLeft()
        if cfg["raid"] = "1" && left <= TITAN_CUT_LEAD
            return "raid"
        if Target() = "raid" && !(cfg["raid"] = "1" && left > TITAN_CUT_LEAD && left <= RaidSoonSec())
            return "raid"
    }
    ; 8.11 19:35: PLAY matched on a bright floor, a false "lobby" in the middle of a run. The HUD rules that out
    if !TitanHud() && FindImg("play.png", &x, &y, 1500, 800, 1920, 1060) {
        if A_TickCount - at > 3000
            playN := 0
        at := A_TickCount
        if ++playN >= 3
            return (playN := 0, "lobby")
    } else
        playN := 0
    return ""
}

; 1 and 2 are enough for Giant. In Curse, a stop that keeps missing enemies also gets the assists and fruit powers, which reach further (user, 9.11).
; stuck = TitanClear saw the same count for TITAN_BIG_AFTER. A count of 0 or an unreadable one never fires them.
TitanKeys(stuck := false) {
    if cfg["titanDim"] = "Curse" && titanLeg >= CURSE_SPAM_LEG
        return CURSE_SPAM
    keys := TITAN_ROUTE_SKILLS.Clone()
    ; 14.11 10:00: the leg 2 deaths look random (the same walk ends short, long or right). A skill that lunges at its target moves
    ; the character by where the enemies stand (user: "leg 1 goes too far ahead"). Legs 1-2 use titanLeg12Skills (raid.ini)
    if cfg["titanDim"] = "Giant" && titanLeg >= 1 && titanLeg <= 2
        keys := StrSplit(IniRead(INI, "raid", "titanLeg12Skills", TITAN_LEG12_SKILLS), ",", " ")
    n := EnemiesSig()
    if cfg["titanDim"] = "Curse" && stuck && n != "" && TITAN_COUNTS.Get(n, "") != "0"
        keys.Push(TITAN_BIG_SKILLS*)
    return keys
}

; 12.11: after a game/Roblox update the count is drawn a little bolder ("11" = 38,16,31,24,13, was 30,15,30,23,12), every
; signature became "?" and the bot spent Hardcore lives on resets. An unknown signature is now read by OCR (red -> black)
; once and remembered for the session; the log line gives the pair for TITAN_COUNTS.
titanLearned := Map()                              ; prints read by OCR this session (also used by dim_rec.ahk's checkpoints)
TitanCount() {
    static failAt := Map()
    learned := titanLearned
    sig := EnemiesSig()
    if sig = ""
        return "?"
    if TITAN_COUNTS.Has(sig)
        return TITAN_COUNTS[sig]
    if learned.Has(sig)
        return learned[sig]
    if failAt.Has(sig) && A_TickCount - failAt[sig] < 3000
        return "?"
    b := ENEMIES_NUM, txt := ""
    try FileDelete OCR2_OUT
    if SaveRegion(OCR2_IN, b[1], b[2], b[3], b[4]) = 0 {
        OcrCall(OCR2_IN, OCR2_OUT, "-Red")
        try txt := Trim(FileRead(OCR2_OUT, "UTF-8"), " `t`r`n")
        try FileDelete OCR2_OUT
    }
    txt := StrReplace(StrReplace(txt, "O", "0"), "o", "0")
    if RegExMatch(txt, "^\d{1,2}$") && Integer(txt) <= 40 {
        n := String(Integer(txt))
        if EnemiesSig() = sig {                                 ; the count did not change while it was read
            learned[sig] := n
            Log("  Titan: count " n " read by OCR - signature " sig)
        }
        return n
    }
    if !failAt.Has(sig) {                                       ; once per print: a shot to read it by eye for TITAN_COUNTS
        Log("  Titan: count print " sig " not known and not read by OCR")
        Screenshot("count_" StrReplace(sig, ",", "_"))
    }
    failAt[sig] := A_TickCount
    return "?"
}

; "Game ends in N, Revive to continue": REVIVE costs 50 gems and attack clicks land mid-screen, so no click goes out while it shows
TitanRevive() {
    static at := 0, seen := false
    if A_TickCount - at < 700
        return seen
    at := A_TickCount
    seen := RegExMatch(OcrRegion([300, 150, 1320, 760]), "i)revive|game ends") > 0
    if seen
        Log("  Titan: Revive screen - no clicks")
    return seen
}

; waits ms; false as soon as the bot is stopped or the run is over
TitanWait(ms, &over) {
    t := A_TickCount
    while A_TickCount - t < ms {
        if !running
            return false
        if !WinActive(GAME) {
            ReleaseKeys()
            try WinActivate GAME
        }
        over := TitanOver()
        if over != ""
            return false
        Sleep 150
    }
    return true
}

; 8.11 (user): basic attacks turn the character toward enemies, so "forward" changes and it walks into walls. Bosses die to the same
; two AOE skills as everything else, so there are no clicks at all: nothing can land on the Revive button either.
TitanAttack(&over) {
    TitanMouse()
    for k in TitanKeys() {
        if !running
            return false
        Send "{" k " down}"
        Sleep 60
        Send "{" k " up}"
        Sleep 40
        Sleep 40
    }
    over := TitanOver()
    return over = ""
}

TitanReset() {
    if TitanRevive()                                  ; Enter would press the selected button
        return
    HoldKey("Esc", 150)
    Sleep 1000
    HoldKey("r", 150)
    Sleep 800
    HoldKey("Enter", 150)
}

; stands and uses skill 2 and the assists (they do not move the character, so the route stays true) until the count holds steady
TitanClear(&over, target := "") {
    global titanTargetHit
    sig := "", sameAt := A_TickCount, t1 := A_TickCount, cap := TITAN_CLEAR_MAX, zeroAt := 0, steady := TitanSteadyMs()
    lastHp := "", hpAt := 0, hpLogged := false, tgtAt := 0, titanTargetHit := false, firstSig := "", moved := false
    while running && A_TickCount - t1 < cap && A_TickCount - sameAt < steady {
        TitanMouse()
        n := EnemiesSig()
        if n != "" && n != sig
            sig := n, sameAt := A_TickCount
        if n != "" && firstSig = ""
            firstSig := n
        else if n != "" && n != firstSig
            moved := true                             ; the target counts only after this stop changed the count (not on arrival)
        if target = "boss" {
            ; legs 11-12: only the boss is left (count 1) and it is usually not in reach yet. Its HP not changing for
            ; TITAN_BOSS_IDLE = move on toward it; while its HP goes down the stop stays (hpAt is updated below)
            if !TitanAtTarget("<=1") || TitanBossBar() && A_TickCount - Max(hpAt, t1) < TitanBossIdle()
                tgtAt := 0
            else if !tgtAt
                tgtAt := A_TickCount
            else if A_TickCount - tgtAt >= TITAN_TARGET_HOLD {
                titanTargetHit := true
                return true
            }
        } else if target != "" {
            if !moved || TitanBossBar() || !TitanAtTarget(target)
                tgtAt := 0
            else if !tgtAt
                tgtAt := A_TickCount
            else if A_TickCount - tgtAt >= TITAN_TARGET_HOLD {
                titanTargetHit := true
                return true
            }
        }
        if TITAN_COUNTS.Get(n, "") = "0" {
            if !zeroAt
                zeroAt := A_TickCount
            else if A_TickCount - zeroAt >= TITAN_ZERO_WAIT
                return true
        } else if n != ""
            zeroAt := 0
        for k in TitanKeys(A_TickCount - sameAt >= TITAN_BIG_AFTER && (titanLeg < 13 || titanLeg >= 29)) {  ; no basic attack: it turns the character, and Revive sits mid-screen
            Send "{" k " down}"
            Sleep 60
            Send "{" k " up}"
            Sleep 50
        }
        over := TitanOver()
        if over != ""
            return false
        ; its count stays 1, so a steady count says nothing: stay until it is dead - but only while its HP goes down.
        ; 13.11 18:56: legs 11 and 12 stood 155 + 152 s (the 150 s cap) next to a hurt boss; 14 of 50 cleared runs had such a
        ; long leg 12. HP unchanged 15 s = not in reach: move on (the later legs and TitanRun's boss walk get there)
        if TitanBossHurt() {
            if titanBossHp != lastHp
                lastHp := titanBossHp, hpAt := A_TickCount
            if A_TickCount - hpAt < 15000
                sameAt := A_TickCount, cap := 150000
            else if !hpLogged
                hpLogged := true, Log("  Titan: boss HP " titanBossHp " unchanged for 15 s - moving on (leg " titanLeg ")")
        }
        Sleep 350
    }
    return running
}

; 8.11: the boss bar appears at leg 5 of 17 and the boss dies around leg 6; the next stage (13 more) follows at the same spot and
; the remaining legs lead on from there. So the route is never cut short by the boss: TitanClear stays while it takes damage.
titanBossHp := ""                                 ; last boss HP read by TitanBossHurt ("cur/max")
titanDeadEnd := false, titanDeadRow := 0          ; the run was ended as dead by the bot / such runs in a row
TITAN_LEG1_TRY := [0]                             ; titanLeg1Extra cycling is off since TitanLeg1Walk times leg 1 from the first movement
TITAN_STAIRS_SEARCH := false
TITAN_LEG12_SKILLS := "2,1"                     ; skills at the stops of legs 1-2 (14.11 10:19-10:33 "2" alone: 6 of 6 still died)
TITAN_LEG1_MOVE := false
TITAN_MOVE_DIFF := 18                             ; mean grey change on the sample grid that means the view is moving
TITAN_DEAD_MAX := 12                               ; night rate of dead runs reaches 75% (14.11 03:00+); a bench gains nothing without Infinity
titanTargetHit := false                           ; the last TitanClear ended on its leg's usual end count (TITAN_LEG_TARGET)
TitanBossHurt() {
    global titanBossHit, titanBossHp
    if !TitanBossBar()
        return false
    if (hp := TitanBossHpRead()) && hp[1] != hp[2] {
        titanBossHit := A_TickCount, titanBossHp := hp[1] "/" hp[2]
        return true
    }
    return false
}

; Extreme Titan boss at a route stop: every skill until its bar is gone 5 s (a flash can hide it for a moment). Knocked away
; (user: the tanky boss pushes the character around) = its HP not falling for 8 s: steer to a distance marker if one shows and
; step forward. At most 5 min; false = the run ended meanwhile (over) or the bot was stopped
titanXHit := false                                 ; TitanXBoss: the boss was in reach (hit) - false = walk on with the route
titanXLooks := 0
TitanXBoss(&over, leg, lookMs := 12000) {
    global titanXHit := false
    global titanXLooks := titanXLooks + 1
    ; user 14.11 17:28 (watching): the character just missed the boss - at the 2nd check (after leg 6) the giant stood right
    ; beside it. From the 2nd check on: wait there up to 45 s and search, instead of walking on after 5 s
    search := titanXLooks >= 2
    if search
        lookMs := Max(lookMs, 45000)
    t := A_TickCount, hpAt := A_TickCount, last := "", goneAt := 0, steps := 0, hpReadAt := 0, first := "", hitAt := 0, shot20 := false, lowPrev := ""
    nxt := leg < TITAN_LEGS.Length ? TITAN_LEGS[leg + 1][1] : "a"
    stepKey := InStr(" w a s d ", " " nxt " ") ? nxt : "a"      ; the next leg's direction
    Log("  Titan: leg " leg ": boss bar up - is it in reach? (Extreme)")
    static shotLegs := ""
    if !InStr(shotLegs, "|" leg "|")                      ; one picture per leg and session (it was out of reach at every stop)
        shotLegs .= "|" leg "|", Screenshot("xboss_leg" leg)
    ; 14.11 16:23-16:37 (live): from the stops at legs 5-7 the boss was never in reach (HP full for 3 x 5 min). Not hit in
    ; 45 s = go on with the route (the reset + walk after the route killed it once, 16:09); once hit, fight it to the end
    while running && A_TickCount - t < 300000 {
        ; user 14.11 (watching): the boss is reached by the long A legs after the first waves; standing at a stop it is out of
        ; reach - so not hit in 12 s = the route goes on (its next leg walks on toward it)
        if !hitAt && A_TickCount - t > lookMs {
            Log("  Titan: boss not in reach after leg " leg " - walking on (" TitanCount() " left)")
            return running
        }
        if TitanRevive() {
            if !TitanWait(1500, &over)
                return false
            continue
        }
        if !TitanBossBar() {
            goneAt := goneAt || A_TickCount
            if A_TickCount - goneAt >= 5000
                break
        } else
            goneAt := 0
        if A_TickCount - hpReadAt >= 1500 {
            hpReadAt := A_TickCount
            if (hp := TitanBossHpRead()) && hp[1] != last {
                ; a real hit: lower than the first reading (OCR flips 8 and 0 now and then: 687.50M read as 607.50M or 0M)
                if first = "" && hp[1] = hp[2]
                    first := hp[1]
                ; a real hit = two different readings below the full HP, the second lower (a misread repeats one value)
                low := first != "" && hp[1] != "0M" && StrLen(hp[1]) = StrLen(first) && StrCompare(hp[1], first) < 0
                if low && lowPrev != "" && StrCompare(hp[1], lowPrev) < 0
                    hitNow := true
                else
                    hitNow := false
                if low
                    lowPrev := hp[1]
                if !hitAt && hitNow {
                    hitAt := A_TickCount, titanXHit := true
                    Log("  Titan: boss hit at leg " leg " (" hp[1] " of " hp[2] ", " (A_TickCount - t) // 1000 " s)")
                    Screenshot("xboss_hit_leg" leg)
                }
                last := hp[1], hpAt := A_TickCount
            }
        }
        ; knocked away from it (HP not falling 8 s after it was hit): a step the way the route goes on (user: W walked straight
        ; into the railing - with Shift Lock on W is the camera's front, the path goes left, A)
        ; user 14.11: the boss can push the character where left alone does not get back - the HP not changing for 6 s (8 s once
        ; it was hit): a short step, in turn the route's way (A), front (W) and back (S)
        if (hitAt || search) && goneAt = 0 && A_TickCount - hpAt > (hitAt ? 8000 : 6000) {
            k := [stepKey, "w", "s"][Mod(steps, 3) + 1]
            steps++
            SetStatus("Titan: boss not hit - stepping " k " (" steps ")")
            HoldKey(k, 900)
            hpAt := A_TickCount
        } else
            SetStatus("Titan: boss at leg " leg " (" (A_TickCount - t) // 1000 " s, HP " (last != "" ? last : "?") ")")
        for k in SKILL_KEYS {
            if !running
                return false
            Send "{" k " down}"
            Sleep 50
            Send "{" k " up}"
            Sleep 40
        }
        over := TitanOver()
        if over != ""
            return false
    }
    Log("  Titan: boss " (!running ? "check stopped (bot stopped)" : TitanBossBar() ? "still up after 5 min" : "dead") " at leg " leg " (" (A_TickCount - t) // 1000 " s, " steps " steps toward it)")
    return running
}

; the boss HP text under its bar: [cur, max] as shown, or 0. 14.11 live (Extreme Titan): the bar reads "687.50M/687.50M" -
; the old digits-only pattern never matched, so the bot took the boss as never hit, kept "walking on" past it and skipped it
TitanBossHpRead() {
    if RegExMatch(OcrRegion([880, 182, 220, 32]), "i)(\d[\d.,]*\s*[KMBT]?)\s*/\s*(\d[\d.,]*\s*[KMBT]?)", &m)
        return [RegExReplace(m[1], "[\s,]"), RegExReplace(m[2], "[\s,]")]
    return 0
}

; user, 9.11: after the mini boss enemies stand on the sides too, so everything is used while walking. Not skill 3: its boost must be ready
; for legs 26 and 30, or they fall short. Legs under 900 ms (the steps onto the TELEPORT pad) stay free of it.
TitanWalkWait(t0, endAt, legMs) {
    static n := 0
    spam := cfg["titanDim"] = "Curse" && titanLeg >= CURSE_SPAM_LEG && legMs >= 900
    while A_TickCount - t0 < endAt {
        if !spam {
            Sleep 10
            continue
        }
        k := CURSE_SPAM[Mod(n++, CURSE_SPAM.Length) + 1]
        Send "{" k " down}"
        Sleep 30
        Send "{" k " up}"
        Sleep 30
    }
}

TitanOpening(&over) {
    legs := TITAN_ROUTES[cfg["titanDim"]]
    for i, leg in legs {
        if !running
            return false
        global titanLeg := i
        SetStatus("Titan: route leg " i "/" legs.Length)
        ; 14.11 night: in dead runs leg 1 (the same 5.7 s of W) ended short, still beside the walkway wall, and leg 2's D hit
        ; the wall. raid.ini [raid] titanLeg1Extra = ms added to leg 1 (0 = as recorded)
        if i = 1 && cfg["titanDim"] = "Giant" && IsInteger(x := IniRead(INI, "raid", "titanLeg1Extra", "0")) && x != 0 {
            leg := [leg[1], leg[2] + Integer(x), leg[3]]
            Log("  Titan: leg 1 walks " leg[2] " ms (titanLeg1Extra " x ")")
        }
        ; 14.11 06:36-07:17: the movement start always came 360-390 ms after W (no varying freeze), so it only made leg 1 longer: off
        t0 := i = 1 && cfg["titanDim"] = "Giant" && TITAN_LEG1_MOVE ? TitanLeg1Walk(leg) : TitanLegWalk(leg)
        if cfg["titanDim"] = "Curse" && i = CURSE_TP_LEG && CurseKingUp() && TitanToTeleport()
            break                                     ; through the TELEPORT: the boss fight takes over
        if leg.Length >= 4 ? !leg[4] : leg[2] < 1500  ; small corrections: no need to stop
            continue
        ; 10.11: the 17 were gone before leg 29 and King of Curses' bar was up (count 1). The stop and the gate waited 93 s for
        ; a 0 that never comes, the fight there moved the character and the TELEPORT legs walked past the pad (user saw it).
        ; Boss bar up at the gate = every section is cleared: walk straight on as in the user's run.
        if cfg["titanDim"] = "Curse" && i = CURSE_GATE_LEG && CurseKingUp() {
            Log("  Titan: leg " i ": boss bar up, " TitanCount() " left - no stop, on to the TELEPORT")
            continue
        }
        ; Extreme Titan (user 14.11: "the boss must be reached first" - the long A legs after the first waves lead to it): while its
        ; bar is up and it is not in reach, no count stop - a 5 s look with every skill (TitanXBoss), then straight on to the next
        ; leg. In reach (its HP falls): fought to the end there, then the normal stop and the route go on
        if DimXTitan() && TitanBossBar() {
            if !TitanXBoss(&over, i, 5000)
                return false
            if !titanXHit
                continue
        }
        SetStatus("Titan: clearing after leg " i)
        tgt := cfg["titanDim"] = "Giant" && IniRead(INI, "raid", "titanFastStops", "1") = "1" ? TITAN_LEG_TARGET.Get(i, "") : ""
        if !TitanClear(&over, tgt)
            return false
        ; 14.11 16:06 (live): the boss bar can come during this stop (leg 5): the same look / fight before the next leg
        if DimXTitan() && TitanBossBar() && !titanXHit && !TitanXBoss(&over, i, 5000)
            return false
        prevCnt := stopCnt ?? "", stopCnt := TitanCount()
        Log("  Titan: leg " i " done, " stopCnt " left (" (A_TickCount - t0) // 1000 " s at this stop" (titanTargetHit ? ", target " tgt : "") ")")
        for d in TITAN_DIAG_LEGS
            if titanDiag && d = i
                Screenshot("titan_leg" i)
        ; 13.11: some runs never get the group of 8 on the bridge down - the count stays 8 at every stop and the run times out
        ; (F, no rewards, 10 min lost). In every cleared run the next wave (13) is up by leg 3 or 4. 8 or unreadable at legs 1-4
        ; with 8 read at least twice = a dead run: end it at once (Hardcore lives) and RETRY
        ; Dead runs (Giant, Hardcore: ending one costs the lives, about 1:40 in all). 13.11 04:00-08:00 and 14.11 from 03:00
        ; leg 2 ended on 8 (against the wall short of the stairs, the bridge group out of reach) in most runs; the old fix (a step
        ; W 1200 + D 2500) brought none of 8 such runs to a clear that night, it only led to 10:00 timeouts. So:
        ; - leg 2 on 8: dead at once
        ; - legs 3-12: 8 or 9 left and the same as at the stop before (no kills): dead (cleared runs never repeat 8/9; 13 does)
        ; - leg 4 on 8+ with no kill at leg 4 (13.11 / 14.11 01:55)
        ; 14.11 06:00-06:15: leg 2 died at every titanLeg1Extra (+250..+1000): where leg 1 ends varies from run to run. The
        ; count is the only sure sign of reaching the stairs (the bridge group starts dying), so leg 2 on 8 searches: short
        ; steps forward-right (the usual case: against the wall short of the stairs), then back-right (overshot into the tunnel)
        ; 14.11 07:05: the search reached the group (4 left) only off the route; the runs then sat at 4 to the 10:00 timeout. Off
        if cfg["titanDim"] = "Giant" && i = 2 && stopCnt = "8" && TITAN_STAIRS_SEARCH {
            n := TitanStairsSearch(&over)
            if over != ""
                return false
            if n != "" {                                  ; found: finish the bridge group as a normal stop would
                if !TitanClear(&over, "<=2")
                    return false
                stopCnt := TitanCount()
                Log("  Titan: leg 2 after the search: " stopCnt " left")
            }
        }
        ; (Giant Dimension only: the counts were learned on Giant Nightmare; the Extreme Titan map has other waves)
        if cfg["titanDim"] = "Giant" && cfg["titanHard"] = "1" && DimKind() = "giant" && i <= 12 {
            global titanDead
            c := stopCnt = "12-13" ? 13 : IsInteger(stopCnt) ? Integer(stopCnt) : -1
            cp := prevCnt = "12-13" ? 13 : IsInteger(prevCnt) ? Integer(prevCnt) : -1
            static cpp := -1
            if i <= 2
                cpp := -1
            why := i = 2 && c = 8 ? "8 left after leg 2 (short of the stairs)"
                : i >= 4 && c >= 2 && c != 12 && c != 13 && c = cp && cp = cpp ? c " left at three stops in a row (legs " i - 2 "-" i ")"
                : i >= 3 && (c = 8 || c = 9) && c = cp ? c " left after legs " i - 1 " and " i " (no kills)"
                : i = 4 && c >= 8 && cp >= 0 && c >= cp ? c " left after leg 4 (cleared runs have 7 or fewer)" : ""
            ; leg 1's reach drifts over the day (14.11: +0 fine until 03:00, then short; +1000 overshot into the tunnel, +500 cleared).
            ; Two leg-2 deaths in a row at one titanLeg1Extra move it to the next of TITAN_LEG1_TRY; a pass keeps it
            static leg1Fails := 0
            if i = 2 && c >= 0 && c <= 2
                leg1Fails := 0
            else if i = 2 && c = 8 && ++leg1Fails >= 2 {
                leg1Fails := 0
                cur := IniRead(INI, "raid", "titanLeg1Extra", "0"), nxt := TITAN_LEG1_TRY[1]
                for k, v in TITAN_LEG1_TRY
                    if v = cur
                        nxt := TITAN_LEG1_TRY[Mod(k, TITAN_LEG1_TRY.Length) + 1]
                IniWrite nxt, INI, "raid", "titanLeg1Extra"
                Log("  Titan: leg 2 died twice with leg 1 +" cur " ms - trying +" nxt " ms")
            }
            cpp := cp
            if why != "" {
                titanDead := true
                Log("WARNING: Titan: " why " - ending this run")
                Screenshot("titan_dead")
                return true
            }
        }
        ; user, 9.11: the final boss waits for every section to be cleared, so the teleport is not taken with enemies left
        ; 10.11: 2 of 4 runs drifted against the left canal wall before leg 16, never got through the tunnel, and the 5 left and
        ; everything after them never came: the count stayed at 5 from leg 15 on. A falling count is fine (08:57: 5, 3, 2, then the
        ; boss came; walking leg 16 again then overshot the tunnel). Retry only when leg 16 killed nothing: no bar, same count.
        if cfg["titanDim"] = "Curse" && i = CURSE_MINI_LEG {
            tries := 0
            while running && tries < 2 && !TitanBossBar() && IsInteger(c := TitanCount()) && c >= 2 && c = prevCnt {
                tries++
                Log("  Titan: leg " i ": no mini boss (" c " left) - stepping right, leg " i " again (" tries ")")
                Send "{d down}"
                Sleep 700
                Send "{d up}"
                TitanLegWalk(leg)
                if !TitanClear(&over)
                    return false
                Log("  Titan: leg " i " again: " TitanCount() " left" (TitanBossBar() ? ", boss bar up" : ""))
            }
        }
        if cfg["titanDim"] = "Curse" && i = CURSE_GATE_LEG && TitanCount() != "0" && !CurseKingUp()
            if !CurseSweep(&over)
                return false
        if cfg["titanDim"] = "Curse" && i = CURSE_GATE_LEG && TitanCount() != "0" {
            tg := A_TickCount
            while running && TitanCount() != "0" && !CurseKingUp() && A_TickCount - tg < CURSE_GATE_MAX
                if !TitanClear(&over)
                    return false
            Log("  Titan: teleport gate: " TitanCount() " left after " (A_TickCount - tg) // 1000 " s more")
        }
    }
    return true
}

; 10.11: in 3 of 7 runs where Soul Shaper died, 3-7 of the wave of 21 were still left at the gate and never came; from the
; gate only a wall is in sight, and they were last fought along leg 26. Walk back that way in steps (S keeps the Shift Lock
; heading; the spam runs while walking), clear after each step, stop at 0 or King's bar, then walk forward the same time.
CurseSweep(&over) {
    back := 0, c0 := TitanCount()
    for ms in [2000, 2000, 2500, 2500] {
        if !running || TitanCount() = "0" || CurseKingUp()
            break
        TitanLegWalk(["s", ms, [], 0])
        back += ms
        if !TitanClear(&over)
            return false
        Log("  Titan: sweep back " back " ms: " TitanCount() " left")
    }
    if back
        TitanLegWalk(["w", back, [], 0])
    Log("  Titan: sweep done (" c0 " -> " TitanCount() " left" (CurseKingUp() ? ", King of Curses up" : "") ")")
    return true
}

; The white TELEPORT label floats over the pad (curse_teleport.png = its letters, cut at the distance the route ends at).
; White flashes match the letters too, so a hit counts only when the gaps between the letters are not white.
TitanTeleportX() {
    x1 := 200
    Loop 6 {
        if !FindImg("curse_teleport.png", &x, &y, x1, 280, 1600, 345, "*60 *TransFF00FF")
            return -1
        dark := 0
        for g in CURSE_TP_GAPS {
            c := Integer(PixelGetColor(x + g[1], y + g[2]))
            dark += Min(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF) < 150
        }
        if dark >= 17
            return x + 64
        x1 := x + 8
    }
    return -1
}

; Strafe toward the label (Shift Lock: A/D move sideways), walk on when it is straight ahead, stand still while it is not seen
; (a flash). Gone for 2.5 s after being seen = teleported. true = through; false = never seen, the timed legs go on.
; 10.11 12:01: with the leg 30 boost working the character stands at the front of the pad; the label is twice the size of the
; template and right overhead, and the timed legs 34-36 walked away from it. OCR reads the big label (3 of 3 clear frames), so
; a big label = the pad is straight ahead: walk in.
TitanToTeleport() {
    t0 := A_TickCount, seen := 0, lostAt := 0, steps := 0
    while running && A_TickCount - t0 < 15000 {
        lx := TitanTeleportX()
        if lx < 0 && RegExMatch(OcrRegion([300, 220, 1300, 180]), "i)TEL.?.?P|EPORT|LEPO")
            lx := CURSE_CHAR_X                        ; close: straight ahead
        if lx < 0 {
            if !seen && A_TickCount - t0 > 6000
                break
            if seen && !lostAt
                lostAt := A_TickCount
            if lostAt && A_TickCount - lostAt > 2500 {
                Log("  Titan: TELEPORT taken (" steps " steps, " (A_TickCount - t0) // 1000 " s)")
                return true
            }
            Sleep 150
            continue
        }
        seen++, lostAt := 0, steps++
        dx := lx - CURSE_CHAR_X
        k := dx > 60 ? "d" : dx < -60 ? "a" : "w"
        Send "{" k " down}"
        Sleep 250
        Send "{" k " up}"
    }
    Log("  Titan: TELEPORT " (seen ? "label still seen after " steps " steps" : "label not found") " - timed legs go on")
    return false
}

; leg 2 ended on 8 (short of the stairs or past them): probe until the count drops. Returns the new count ("" = not found)
TitanStairsSearch(&over) {
    t0 := A_TickCount
    ; user, 14.11: leg 1 often goes too far and leg 2 bumps the wall, so back-right first, then forward-right
    probes := [["s", 400, "d", 700], ["s", 400, "d", 700], ["s", 500, "d", 700], ["w", 1300, "", 0],
               ["w", 400, "d", 700], ["w", 400, "d", 700], ["w", 500, "d", 700]]
    for k, p in probes {
        TitanLegWalk([p[1], p[2], []])
        if p[3] != ""
            TitanLegWalk([p[3], p[4], []])
        w := A_TickCount
        while running && A_TickCount - w < 2500 {             ; the skills reach about as far as at a stop
            if !TitanAttack(&over)
                return ""
            Sleep 200
        }
        c := TitanCount()
        if IsInteger(c) && c < 8 {
            Log("  Titan: leg 2 search: " c " left after probe " k " (" (A_TickCount - t0) // 1000 " s)")
            return c
        }
    }
    Log("  Titan: leg 2 search: still " TitanCount() " after " probes.Length " probes")
    return ""
}

; 14.11 06:31: with the same leg 1 time some runs ended short, some long, and leg 2 died. Upstream (11.11): after RETRY the HUD
; shows before the character can walk, for a varying time. So leg 1 holds W, waits until the scene moves (the view right of the
; character, sampled on a grid, changes against the first frame), and holds W for the leg's time from that moment.
TitanLeg1Walk(leg) {
    static pts := ""
    if pts = "" {
        pts := []
        Loop 10 {
            x := 1150 + A_Index * 65
            Loop 8
                pts.Push([x, 230 + A_Index * 50])
        }
    }
    Sample() {
        px := GrabPixels(1150, 230, 700, 420), a := []
        for p in pts {
            c := NumGet(px, ((p[2] - 230) * 700 + (p[1] - 1150)) * 4, "uint")
            a.Push(((c >> 16 & 0xFF) + (c >> 8 & 0xFF) + (c & 0xFF)) // 3)
        }
        return a
    }
    base := Sample()
    t0 := A_TickCount
    Send "{w down}"
    moved := 0, lastD := 0
    while A_TickCount - t0 < 4000 {
        Sleep 40
        s := Sample(), d := 0
        for k, v in s
            d += Abs(v - base[k])
        d := d // s.Length, lastD := d
        if d >= TITAN_MOVE_DIFF {
            moved := A_TickCount
            break
        }
    }
    start := moved ? moved - 60 : t0                  ; the scene moves a frame or two after the walk starts
    while A_TickCount - start < leg[2]
        Sleep 10
    Send "{w up}"
    Log("  Titan: leg 1 started moving after " (moved ? moved - t0 " ms (diff " lastD ")" : "- no movement seen in 4 s (diff " lastD ")"))
    return t0
}

; One route leg: optional skill 3 boost first (5th value), keys held for leg[2] ms, presses at their ms. Returns the walk's start.
TitanLegWalk(leg) {
    if leg.Length >= 5 {
        pressAt := TitanBoost()                       ; the walk starts leg[5] ms after the press, as in the recording
        Sleep Max(0, leg[5] - (A_TickCount - (pressAt ? pressAt : A_TickCount)))
    }
    t0 := A_TickCount
    keys := StrSplit(leg[1], " ")
    for k in keys
        Send "{" k " down}"
    for d in leg[3] {                             ; a number = dash at that ms; [ms, key] = press that key (user's recording)
        at := d is Array ? d[1] : d, pk := d is Array ? d[2] : "q"
        TitanWalkWait(t0, at, leg[2])
        Send "{" pk " down}"
        Sleep 80
        Send "{" pk " up}"
    }
    TitanWalkWait(t0, leg[2], leg[2])
    for k in keys
        Send "{" k " up}"
    return t0
}

; Skill 3 slot: "ready", "cool" (grey: cooling down, or locked while another skill plays) or "" (a flash covers it).
; Checked on 8 recordings: ready 36-64 red points, cooling 0-11 red and 42-77 grey of 77.
SkillSlotState(cx, cy) {
    red := 0, grey := 0
    px := GrabPixels(cx - 50, cy - 30, 101, 61)       ; one grab: 77 PixelGetColor calls took 320 ms
    x := 0
    while x <= 100 {
        y := 0
        while y <= 60 {
            c := NumGet(px, (y * 101 + x) * 4, "uint")
            r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF
            if r > 120 && r - g > 60 && r - b > 40
                red++
            else if r < 170 && Abs(r - g) < 30 && Abs(r - b) < 30
                grey++
            y += 10
        }
        x += 10
    }
    return red >= 25 ? "ready" : grey >= 40 ? "cool" : ""
}

; 10.11: the run recorded at 08:16 never fired the leg 16 boost (skill 3 stayed ready in every frame), stopped at the canal short
; of Soul Shaper, and so did every run after the first one of each bot start; the leg 30 boost (to the TELEPORT) was lost in most
; runs too. A key pressed while skill 1 or 2 still plays is dropped. So: wait until the slot is ready on two reads, press, and
; count it only when the slot is grey 0.3 s and 0.55 s later (a real cooldown lasts about 14 s). Returns the press tick, 0 = failed.
TitanBoost() {
    t0 := A_TickCount
    Loop 10 {
        tw := A_TickCount, ok := 0
        while running && ok < 2 && A_TickCount - tw < 16000 {
            Sleep 150
            ok := SkillSlotState(CURSE_BOOST_SLOT*) = "ready" ? ok + 1 : 0
        }
        if !running
            return false
        pressAt := A_TickCount
        Send "{3 down}"
        Sleep 120
        Send "{3 up}"
        Sleep 180
        s1 := SkillSlotState(CURSE_BOOST_SLOT*)
        Sleep 250
        if s1 = "cool" && SkillSlotState(CURSE_BOOST_SLOT*) = "cool" {
            Log("  Titan: leg " titanLeg ": boost fired (press " A_Index ", " A_TickCount - t0 " ms)")
            return pressAt
        }
    }
    Log("  Titan: leg " titanLeg ": boost (skill 3) did not fire after 10 presses")
    return 0
}

; walk at the boss until it is close; distance is re-read while walking. false if the run ended
TitanWalk(&over) {
    SetStatus("Titan: walking to the boss")
    Send "{w down}"
    last := 99999, same := 0, lost := 0, t0 := A_TickCount
    while running && A_TickCount - t0 < 45000 {
        over := TitanOver()
        if over != ""
            break
        if !TitanBossBar() && ++lost >= 6
            break
        d := TitanBossDist()
        if d >= 0 {
            lost := 0
            if d <= 18
                break
            same := d >= last - 1 ? same + 1 : 0
            last := d
            if same >= 3 {                            ; stuck on something: dash and jump
                Log("  Titan: stuck at " d " m, dashing")
                Send "{q down}"
                Sleep 80
                Send "{q up}"
                Send "{Space down}"
                Sleep 150
                Send "{Space up}"
                same := 0
            }
        }
        Sleep 200
    }
    Send "{w up}"
    return running && over = ""
}

; One run, start to end. fresh = the bot pressed Start or RETRY itself, so the character is at the spawn
; 13.11 (user: high level, everything is one-shot, only the moves must land where the enemies are): replay of the upstream
; author's keyboard-only Giant runs (dimension\giant3\log.txt = 43 s, giant = 42 s; Recorder format "sec,kd|ku|kp,vkXXscYYY,
; char,hold ms"). Played with Shift Lock off and the mouse still, from the spawn camera, as recorded. Whatever is left when the
; timeline ends is handled by TitanRun's usual clear / boss / reset logic. raid.ini [raid]: titanMethod=replay|route,
; titanReplay=giant3|giant.
TitanReplayFile() => A_ScriptDir "\dimension\" IniRead(INI, "raid", "titanReplay", "giant3") "\log.txt"
TitanUseReplay() => cfg["titanDim"] = "Giant" && IniRead(INI, "raid", "titanMethod", "route") = "replay" && FileExist(TitanReplayFile())

TitanReplay(&over) {
    ev := []                                          ; [ms, "down"/"up", key]
    for ln in StrSplit(FileRead(TitanReplayFile(), "UTF-8"), "`n", "`r") {
        f := StrSplit(ln, ",")
        if f.Length < 3 || !IsNumber(f[1]) || !RegExMatch(f[3], "^vk[0-9A-Fa-f]{2}sc[0-9A-Fa-f]{3}$")
            continue
        ms := Round(f[1] * 1000)
        if f[2] = "kd"
            ev.Push([ms, "down", f[3]])
        else if f[2] = "ku"
            ev.Push([ms, "up", f[3]])
        else if f[2] = "kp"
            ev.Push([ms, "down", f[3]]), ev.Push([ms + (f.Length >= 5 && IsInteger(f[5]) ? Integer(f[5]) : 90), "up", f[3]])
    }
    if !ev.Length {
        Log("  Titan: replay file empty - " TitanReplayFile())
        return true
    }
    ; stable sort by time (a press's "up" may come after later events)
    n := ev.Length
    Loop n - 1 {
        i := A_Index + 1, e := ev[i], j := i - 1
        while j >= 1 && ev[j][1] > e[1]
            ev[j + 1] := ev[j], j--
        ev[j + 1] := e
    }
    held := Map()
    Log("  Titan: replaying " RegExReplace(TitanReplayFile(), ".*\\dimension\\") " (" ev.Length " key events, " Round(ev[ev.Length][1] / 1000, 1) " s)")
    DllCall("winmm\timeBeginPeriod", "uint", 1)
    t0 := A_TickCount, lastChk := 0
    try {
        for e in ev {
            while running && A_TickCount - t0 < e[1] {
                if A_TickCount - lastChk > 1000 {     ; results or lobby mid-replay: stop at once
                    lastChk := A_TickCount
                    over := TitanOver()
                    if over != ""
                        return false
                }
                Sleep 1
            }
            if !running
                return false
            SendInput "{" e[3] " " e[2] "}"
            if e[2] = "down"
                held[e[3]] := 1
            else if held.Has(e[3])
                held.Delete(e[3])
        }
    } finally {
        for k in held
            SendInput "{" k " up}"
        DllCall("winmm\timeEndPeriod", "uint", 1)
    }
    Log("  Titan: replay done at " (A_TickCount - t0) // 1000 " s, " TitanCount() " left" (TitanBossBar() ? ", boss bar up" : ""))
    return true
}

TitanRun(fresh) {
    global titanArmed, lastFight, fightSince, infDrop, titanBossHit
    if DimRecorded() {                                ; dim_rec.ahk: a recorded Dimension or Extreme
        DimRecRun(fresh)
        return
    }
    titanBossHit := 0
    global titanLeg := 0
    global titanXLooks := 0                           ; Extreme Titan: boss checks in this run (TitanXBoss)
    global titanHudReset := true
    titanArmed := 0, infDrop := false, over := ""
    t0 := A_TickCount
    MouseMove 960, 500, 0
    ; 13.11: every run was shot while the "bridge group never comes" failure was studied; 14.11: off (7 shots a run filled
    ; the 100-shot folder in 15 min). Dead runs keep their own shot (titan_dead). raid.ini titanDiag=1 turns it on
    global titanDiag := fresh && IniRead(INI, "raid", "titanDiag", "0") = "1"
    global titanDead := false, titanDeadEnd := false
    global titanRunsHere := titanRunsHere + 1
    if titanDiag
        Screenshot("titan_start")
    replay := fresh && TitanUseReplay()
    TitanLock(!replay)                                ; the author's runs were recorded without Shift Lock
    Log("Titan: run begins" (fresh ? "" : " (already in progress - no route)"))
    ReleaseKeys()
    try {
        if replay {
            SetStatus("Titan: replaying the author's run")
            ; upstream: the recording starts 2 s after the first enemies show (ENEMIES LEFT), so the moves land where they stand
            w0 := A_TickCount, n := "?"
            while running && A_TickCount - w0 < 10000 && !(IsInteger(n := TitanCount()) && n > 0)
                Sleep 100
            Log("  Titan: enemies " n " after " (A_TickCount - w0) " ms - replay in 2 s")
            if !TitanWait(Integer(IniRead(INI, "raid", "titanReplayWait", 2000)), &over) {
                if over = ""
                    return
            } else if !TitanReplay(&over) && over = ""
                return
            TitanLock(true)                           ; the fallback below (clear, boss walk, resets) expects Shift Lock
        } else if fresh {
            SetStatus("Titan: opening route")
            Sleep 800
            ; 14.11: both dead runs of the night (01:55, 02:55: leg 2 short of the stairs, 8 left for good) were the first run
            ; after a raid, entered with Start; RETRY runs were fine. Upstream (11.11): after entering, the HUD shows before the
            ; character can walk. So a Start entry waits for the first enemies, then 2 s, like upstream's dimWait
            global titanFromStart
            if titanFromStart {
                titanFromStart := false, w0 := A_TickCount
                while running && A_TickCount - w0 < 10000 && !(IsInteger(n := TitanCount()) && n > 0)
                    Sleep 100
                Log("  Titan: entered with Start - enemies seen after " (A_TickCount - w0) " ms, route in 2 s")
                if !TitanWait(2000, &over) && over = ""
                    return
            }
            if over = "" && !TitanOpening(&over) && over = ""
                return
            if titanDead && over = "" {
                ; 14.11 03:20: three ended dead runs in a row would bench Titan for an hour, which costs far more than a
                ; 2-min dead run. They count on their own: TITAN_DEAD_MAX in a row (something broken) benches it
                global titanDeadEnd := true
                TitanEndRun(t0, "dead run", &over)
            }
            else
                Log("  Titan: route done at " (A_TickCount - t0) // 1000 " s" (TitanBossHurt() ? ", boss in reach" : ""))
        }
        ; The game moves the respawn point forward as the run progresses. Boss bar up (only the boss is left) -> walk to it and
        ; fight. No bar -> reset; from the pillars respawn the straight bridge leads through the last group to the boss.
        noBar := A_TickCount - (fresh ? 0 : 60000), bossHitAt := 0, bossSeenAt := 0, bossLogged := false, resets := TitanLives() ? 2 : 99
        while running && over = "" && A_TickCount - t0 < TitanMaxMs() {
            if TitanBossBar() {
                noBar := A_TickCount
                ; the distance pill overlaps the boss name and cannot be read; the HP can: full HP = not in reach yet, walk on
                hp := TitanBossHpRead()
                if hp && hp[1] != hp[2]
                    bossHitAt := A_TickCount, titanBossHit := A_TickCount
                if !bossSeenAt
                    bossSeenAt := A_TickCount
                ; 8.11 15:32-15:39: 7 min walking into a house wall, the boss never hit. A respawn point gives a new way in
                if A_TickCount - Max(bossHitAt, bossSeenAt) > 35000 && resets > 0 {
                    resets--
                    Log("  Titan: boss not hit for 35 s - reset, " resets " left (" (A_TickCount - t0) // 1000 " s)")
                    TitanReset()
                    if !TitanWait(13000, &over)
                        break
                    bossSeenAt := A_TickCount
                    continue
                }
                if A_TickCount - bossHitAt > 8000 {
                    SetStatus("Titan: boss not hit yet, walking on")
                    TitanSteer()
                    HoldKey("w", 3000)
                    HoldKey("q", 90)
                    if hp && !bossLogged
                        bossLogged := true, Log("  Titan: walking to the boss, HP " hp[1] "/" hp[2] " (" (A_TickCount - t0) // 1000 " s)")
                }
                SetStatus("Titan: boss (" (A_TickCount - t0) // 1000 " s)")
                Loop 3
                    if !TitanAttack(&over)
                        break
                continue
            }
            ; user, 8.11: Shift again after the boss. 5 s without the bar = it is dead, not hidden by a flash
            if bossSeenAt && A_TickCount - noBar > 5000 {
                bossSeenAt := 0, bossLogged := false
                Log("  Titan: boss bar gone at " (A_TickCount - t0) // 1000 " s - checking Shift Lock")
                TitanLock(true)
            }
            if A_TickCount - noBar < 15000 {              ; the bar is hidden by a flash or a wave is being fought
                SetStatus("Titan: fighting (" (A_TickCount - t0) // 1000 " s)")
                if !TitanAttack(&over)
                    break
                continue
            }
            if resets <= 0 {                              ; no lives to spend: only walk and fight
                SetStatus("Titan: walking on (no resets left)")
                TitanSteer()
                HoldKey("w", 2500)
                Loop 3
                    if !TitanAttack(&over)
                        break
                continue
            }
            ; 8.11: lives went on resets while enemies were still coming, or with none left. Finish what is here first
            if !TitanClear(&over)
                break
            left := TitanCount()
            if left = "0" {                               ; nothing to fight: the next part or the end of the run is coming
                noBar := A_TickCount
                continue
            }
            Log("  Titan: " left " left and not coming (" (A_TickCount - t0) // 1000 " s)")
            resets--
            SetStatus("Titan: reset (" resets " left)")
            TitanReset()
            if !TitanWait(13000, &over)
                break
            noBar := A_TickCount
            TitanLock(true)                               ; a respawn may drop it
            at := TitanPillars()
            Log("  Titan: reset: " (at ? "at the pillars" : "other respawn point") " (" (A_TickCount - t0) // 1000 " s)")
            if !at {                                      ; a big titan stands near the other respawn points: it takes ~30 s
                SetStatus("Titan: fighting at the respawn point")
                HoldKey("w", 4000)
                t1 := A_TickCount
                while running && over = "" && A_TickCount - t1 < 16000 && !TitanBossBar()
                    if !TitanAttack(&over)
                        break
                ; the next group stands further on: walk and fight in steps (standing still it was never reached, 8.11)
                Loop 4 {
                    if !running || over != "" || TitanBossBar()
                        break
                    HoldKey("w", 2500)
                    Loop 3
                        if !TitanAttack(&over)
                            break
                }
                noBar := A_TickCount - 60000
                continue
            }
            t1 := A_TickCount
            while running && over = "" && A_TickCount - t1 < 90000 && !TitanBossBar() {
                SetStatus("Titan: advancing (" (A_TickCount - t1) // 1000 " s)")
                HoldKey("w", 2500)
                Loop 3
                    if !TitanAttack(&over)
                        break
            }
            noBar := A_TickCount
        }
    } finally {
        ReleaseKeys()
        TitanLock(false)                              ; menus cannot be clicked with the cursor held
        Send "{w up}{a up}{s up}{d up}"
        lastFight := A_TickCount - FIGHT_STICKY
        fightSince := 0
    }
    if !running
        return
    if over = "raid" {
        global titanCut := true                       ; not a failed run: TitanResults leaves the fail count alone
        Log("Titan: the raid is due - ending this run (" (A_TickCount - t0) // 1000 " s)")
        over := ""
        TitanEndRun(t0, "run cut for the raid", &over)
        ReleaseKeys()
    }
    Log("Titan: run over after " (A_TickCount - t0) // 1000 " s (" (over = "" ? "time limit" : over) ")")
    if over = "" {
        RestartRoblox("Titan run did not end", , 60000)
        return
    }
    if over = "results"
        TitanResults()
}

; Hardcore: 3 resets use up the lives, the run ends in F and the results screen follows (RETRY or LEAVE by the goal).
; No click goes out while the Revive screen shows (TitanReset checks it: REVIVE costs 50 gems). titanEnding keeps TitanOver
; from answering "raid" again meanwhile.
TitanEndRun(t0, why, &over) {
    global titanEnding := true
    tk := A_TickCount
    try {
        while running && over = "" && A_TickCount - tk < 120000 {
            SetStatus("Titan: ending the run (" why ")")
            TitanReset()
            if !TitanWait(9000, &over)
                break
        }
    } finally
        titanEnding := false
    Log("  Titan: " why " ended after " (A_TickCount - t0) // 1000 " s (" (over = "" ? "still running" : over) ")")
}

; Titan benched after TITAN_FAIL_MAX failed runs in a row. When the bench time is over, one more run is tried: a failure
; benches it again at once (the count is left one short of the limit), a cleared run brings Titan back
TitanBenched() {
    global titanFails, titanBenchUntil
    if !titanBenchUntil
        return false
    if A_TickCount < titanBenchUntil
        return true
    titanBenchUntil := 0, titanFails := TITAN_FAIL_MAX - 1
    Log("Titan: bench time over - trying one run again")
    return false
}

; the results text and gem number are captured before RETRY / LEAVE ends the screen
TITAN_RES_IMG := A_Temp "\adbot_tres.png"
TITAN_GEM_IMG := A_Temp "\adbot_tgem.png"
OcrFile(img, opts) {
    out := img ".txt", txt := ""
    OcrCall(img, out, opts)
    try txt := FileRead(out, "UTF-8")
    try FileDelete out
    return txt
}

; upstream 10.11 (ported 14.11): Dimension results with only LEAVE and "Teleporting in 0" - the game's teleport hung (a
; player's bot waited 10 min). RETRY is missing there, so a RETRY click does nothing. Only LEAVE for 5 s (one OCR miss of
; RETRY must not press LEAVE) -> LEAVE (it sits at 1265,760 then); still there 25 s later -> restart Roblox.
; false = not that screen (one OCR); true = handled
TitanOnlyLeave() {
    box := [450, 730, 1150, 120]
    t0 := A_TickCount
    while A_TickCount - t0 < 5000 {
        txt := OcrRegion(box)
        if !RegExMatch(txt, "i)leave") || RegExMatch(txt, "i)retry")
            return false
        Sleep 700
    }
    global titanArmed := 0
    Log("Dimension results without RETRY (the game's teleport hung) - pressing LEAVE")
    ClickXY(1265, 760)
    ParkMouse()
    t1 := A_TickCount
    while running && A_TickCount - t1 < 25000 {
        Sleep 2000
        if !RegExMatch(OcrRegion(box), "i)leave") {
            Log("  the results screen closed after LEAVE")
            return true
        }
    }
    if running {
        Screenshot("dim_onlyleave")
        RestartRoblox("Dimension: results without RETRY, LEAVE did not help", , 60000)
    }
    return true
}

; RETRY keeps farming without the lobby; LEAVE when another mode is due
; 14.11 00:25: read 2.5 s after it was found, the screen was already "Teleporting"; and RETRY teleports at once (00:33), so
; nothing can be read after it. So: 1.2 s for the cards, the text and the gem number are captured to files, then RETRY / LEAVE
; is pressed, then the files are read by OCR.
TitanResults() {
    global titanArmed
    ParkMouse()
    Sleep 1200                                         ; rewards are drawn one by one
    SaveRegion(TITAN_RES_IMG, 300, 200, 1320, 520)
    gemImg := FindImg("card_gem.png", &gx, &gy, 850, 390, 1600, 540, "*110 *TransFF00FF")
    if gemImg {
        cb := CardRegion(gx, gy)
        gemImg := SaveRegion(TITAN_GEM_IMG, cb[1], cb[2], cb[3], cb[4]) = 0
    }
    global titanRetryCheck := true                    ; RaidSoonSec: a RETRY needs less time than an entry from the lobby
    try goal := Target()
    finally titanRetryCheck := false
    ; 14.11 04:29: after a Roblox restart (new Dimension server) 4 runs cleared, then every RETRY run died at leg 2 again.
    ; RETRY keeps the same Dimension server, so the second dead run in a row is LEAVE: a new one is created from the lobby
    global titanDeadEnd, titanDeadRow
    if goal = "titan" && titanDeadEnd && titanDeadRow >= 1 {
        Log("  Titan: 2 dead runs in a row - LEAVE to create a new Dimension instead of RETRY")
        goal := "lobby"
    }
    if goal = "titan" {
        SetStatus("Titan: RETRY")
        Log("  Titan: pressing RETRY")
        ClickXY(803, 770)
        titanArmed := A_TickCount
    } else {
        SetStatus("Titan: LEAVE (" goal " is next)")
        ClickXY(1260, 771)
    }
    ParkMouse()
    txt := RegExReplace(OcrFile(TITAN_RES_IMG, "-Scale 2"), "\s+", " ")
    Log("  Titan results: " txt)
    ; a cleared run shows "Best Time" and the ACCESSORY PITY bar; a failed one (time out, lives gone) only "Damage: N"
    global titanFails, titanBenchUntil, titanCut
    ; 13.11: the gem card (card_gem.png matches it at *110 at 100% and 150%; a failed run has no card, best miss ~1300 px).
    ; Its white number sits at the card's bottom-left (CardRegion, as for Speed Raid)
    if RegExMatch(txt, "i)Best\s*Time|PITY") {
        Stat("titanCleared")
        gems := 0
        if gemImg
            for opts in ["-White", "-White -Thresh 175"]
                if gems := CardParse(OcrFile(TITAN_GEM_IMG, opts))
                    break
        if gems && gems < 200
            Stat("titanGems", gems)
        Log("  Titan: gems " (gems ? gems : "? (card or number not found)") (RegExMatch(txt, "PITY\s*(\d+\s*/\s*\d+)", &pm) ? ", pity " pm[1] : ""))
    }
    if !RegExMatch(txt, "i)Best\s*Time|PITY")          ; not cleared: keep the results picture (cleared ones are not shot)
        try FileCopy TITAN_RES_IMG, SHOTDIR FormatTime(, "yyyyMMdd_HHmmss") "_titan_fail.png", 1
    global titanDeadEnd, titanDeadRow
    if titanCut
        titanCut := false                             ; the bot ended it for the raid
    else if RegExMatch(txt, "i)Best\s*Time|PITY")
        titanFails := 0, titanDeadRow := 0
    else if titanDeadEnd {
        titanDeadRow++
        Log("  Titan: dead run ended (" titanDeadRow " in a row; not counted as a failed run)")
        if titanDeadRow >= TITAN_DEAD_MAX {
            titanBenchUntil := A_TickCount + TITAN_BENCH, titanDeadRow := 0
            Log("WARNING: Titan: " TITAN_DEAD_MAX " dead runs in a row - benched for " TITAN_BENCH // 60000 " min")
        }
    }
    else if RegExMatch(txt, "i)Damage") {
        titanFails++
        Log("WARNING: Titan run failed - no rewards (" titanFails " in a row)")
        if titanFails >= TITAN_FAIL_MAX {
            titanBenchUntil := A_TickCount + TITAN_BENCH
            Log("WARNING: Titan failed " titanFails " runs in a row - farming Infinity instead for " TITAN_BENCH // 60000 " min")
        }
    }
    titanDeadEnd := false
    ; 14.11: from about 02:55 (Roblox started 23:18) most runs were dead; after the 04:10 restart every run cleared again.
    ; The failures follow the client's age, so 2 failed or dead runs in a row restart a Roblox that has run an hour or more
    if titanDeadRow + titanFails >= 2 && (age := RobloxAgeMin()) >= 60 {
        Log("WARNING: Titan: " titanDeadRow + titanFails " failed or dead runs in a row, Roblox running " age " min - restarting it")
        titanDeadRow := 0, titanFails := 0
        RestartRoblox("Titan runs failing, Roblox running " age " min", , 60000)
        return
    }
    if TitanOnlyLeave()                               ; the RETRY / LEAVE click left a results screen with only LEAVE
        return
    Sleep goal = "titan" ? 300 : 2000
}
