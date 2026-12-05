; dim_rec.ahk - recorded Dimensions and Extreme Dimension (ported 14.11 from upstream 0.3.5-0.4.1, fitted to titan.ahk).
; Giant (and titan.ahk's Curse route, titanDim) stays on titan.ahk's live route. Every other Dimension of DIM_ORDER plays the
; player's own Recorder 2.0 run, dimension\<name>\log.txt; Extreme plays today's map, dimension\extreme_<map>\log.txt.
; A Dimension without a recording is not entered (logged once, Infinity instead). These runs use the Titan goal and
; lastEntered "titan" (so the Titan entry, Create window, loadout 2, results, RETRY/LEAVE, bench and Safe mode all apply);
; titan.ahk's TitanRun hands them to DimRecRun.
; Included before ui.ahk: Target() runs while ui.ahk loads and reads the constants below.

; the plain Dimensions in the Create list (title, OCR pattern for PickRaidByName). UI order = DIM_ORDER
; upstream 0.4.3 (02.12): Dimensions that left the game - kept in the code (they come back), hidden from the pickers; a saved one plays Giant
DIMS_OFF := " halloween "
DIM_ORDER := ["giant", "halloween", "demon", "curse", "villain", "sword", "ghoul", "fate", "gel", "devil", "pirate", "alien", "level", "death"]
DIMS := Map("giant", ["Giant Dimension", "i)Giant"], "halloween", ["Halloween Dimension", "i)Halloween\s*Dim"]
    , "demon", ["Demon Dimension", "i)Demon\s*Dim"], "curse", ["Curse Dimension", "i)Curse\s*Dim"]
    , "villain", ["Villain Dimension", "i)Villain\s*Dim"], "sword", ["Sword Dimension", "i)Sword\s*Dim"]
    , "ghoul", ["Ghoul Dimension", "i)Ghoul\s*Dim"], "fate", ["Fate Dimension", "i)Fate\s*Dim"]
    , "gel", ["Gel Dimension", "i)Gel\s*Dim"], "devil", ["Devil Dimension", "i)Devil\s*Dim"]
    , "pirate", ["Pirate Dimension", "i)Pirate\s*Dim"], "alien", ["Alien Dimension", "i)Alien\s*Dim"]
    , "level", ["Level Dimension", "i)Level\s*Dim"], "death", ["Death Dimension", "i)Death\s*Dim"])
xdimMapNow := ""                 ; Extreme: the map of the run being played (set at Start, kept for RETRY replays)
routePtrWas := ""                ; Windows pointer settings to put back after a recorded run
routeDown := Map()               ; keys a recorded run holds now (RouteCleanup releases them, also on exit)
dimWarned := ""                  ; DimWarnNoRun: "|kind|" of every warning already given
dimShiftOn := false              ; DimRoute: Shift Lock state the last parsed recording starts with (DimShiftStart)
dimHasCnt := false               ; DimRoute: the recording has enemy counts (fork Recorder): F7 was pressed as they showed
OnExit(DimRecExit)
DimRecExit(*) {
    RouteCleanup()                                        ; closed in the middle of a recorded run: keys, buttons, pointer settings
}

; which Dimension: Extreme while today's map has a run (or an Extreme run is being played), else dimName when Titan is on
DimKind() => cfg["xdim"] = "1" && (xdimMapNow != "" || cfg["titan"] != "1" || XdimReady()) ? "xdim"
    : DIMS.Has(cfg["dimName"]) && !InStr(DIMS_OFF, " " cfg["dimName"] " ") ? cfg["dimName"] : "giant"
; 14.11 (user): today's Extreme map Titan is the Giant map - titan.ahk's count-driven Giant route plays it (a replay drifted off
; it in 3 of 3 runs), no recording needed. Other Extreme maps and the other Dimensions play recordings
XdimMapCur() => xdimMapNow != "" ? xdimMapNow : XdimMap()
; user 14.11: a recording made with the fork's Recorder (it has "cnt" rows = fight checkpoints) is played instead of the route
DimXTitan() => DimKind() = "xdim" && XdimMapCur() = "titan" && !XdimTitanRecorded()
XdimTitanRecorded() {                                    ; checked again every 10 s (DimKind / DimXTitan run many times a tick)
    static at := 0, ok := false
    if !at || A_TickCount - at > 10000 {
        at := A_TickCount, ok := false
        try ok := InStr(FileRead(A_ScriptDir "\dimension\extreme_titan\log.txt"), ",cnt,") > 0
    }
    return ok
}
DimRecorded() => DimKind() != "giant" && !DimXTitan()   ; played from a recording (DimRecRun), not titan.ahk's route
XdimReady() {                                            ; DimKind is called many times a tick: checked again every 5 s
    static at := 0, ok := false
    if !at || A_TickCount - at > 5000
        at := A_TickCount, ok := !XdimNearReset() && (XdimMap() = "titan" || FileExist(DimDir("xdim", true) "log.txt"))
    return ok
}
DimDir(kind := "", today := false) {
    k := kind != "" ? kind : DimKind()
    if k = "xdim"                                         ; today's map (or the map of the run being played, for RETRY replays)
        return A_ScriptDir "\dimension\extreme_" (xdimMapNow != "" && !today ? xdimMapNow : XdimMap()) "\"
    return A_ScriptDir "\dimension\" k "\"
}
DimTitle(k := "") {
    k := k != "" ? k : DimKind()
    return k = "xdim" ? "Extreme Dimension (" XdimName(xdimMapNow != "" ? xdimMapNow : XdimMap()) ")"
        : k = "giant" ? cfg["titanDim"] " Dimension" : DIMS.Has(k) ? DIMS[k][1] : k
}
; the word the Create window's title shows (TitanCreate checks it) and the Create list card (PickTitan)
DimWord() => DimKind() = "giant" ? cfg["titanDim"] : StrSplit(DIMS[DimKind()][1], " ")[1]
DimRd() => DimKind() = "giant" ? ["", 0, cfg["titanDim"] " Dimension", "i)" cfg["titanDim"]] : ["", 0, DIMS[DimKind()][1], DIMS[DimKind()][2]]
; Giant always has a run (titan.ahk); the others only with the player's recording
DimPlayable() => DimKind() = "giant" || (DimKind() = "xdim" ? !XdimNearReset() && (XdimMap() = "titan" || DimRoute("xdim", true).Length > 0) : DimRoute().Length > 0)

; no recorded run for the chosen Dimension: it is not entered, and the player is told once (Extreme: once per map and day)
DimWarnNoRun(kind := "") {
    global dimWarned, problemNote
    kind := kind != "" ? kind : DimKind()
    k := kind = "xdim" ? "xdim_" XdimMap() "_" XdimGameDay() : kind
    if InStr(dimWarned, "|" k "|")
        return
    dimWarned .= "|" k "|"
    msg := kind = "xdim"
        ? "No recorded run for Extreme: " XdimName(XdimMap()) " (today's map, " DimDir("xdim", true) "log.txt). Extreme is skipped today"
            . (cfg["titan"] = "1" ? ", " DimTitle(DIMS.Has(cfg["dimName"]) ? cfg["dimName"] : "giant") " instead" : "") "."
        : "No recorded run for " DimTitle(kind) " (" DimDir(kind) "log.txt), so it is skipped. Record it with tools\Recorder2.ahk."
    Log("WARNING: " msg)
    problemNote := msg
    try TrayTip(msg, "AD Bot", "Icon!")
}

; ---------------- Extreme Dimension: one map a day ----------------
; Upstream 10.11 (player idea): the game plays one map a day in a fixed 13-day cycle (Sword really comes twice). The bot counts
; game days from an anchor (game day + place in the list; 10.11 = Curse, 6th). Every map keeps its own run in
; dimension\extreme_<map>\ (both Sword days share extreme_sword). raid.ini [raid]: xdimCycle (the list), xdimAnchorPos /
; xdimAnchorDay, xdimResetUtc (hour the map changes, UTC), xdimResetGuard (min).
XDIM_CYCLE := "alien,pirate,slime,sword,sword,curse,level,fate,devil,titan,ghoul,death,demon"
XdimCycle() {
    l := []
    for s in StrSplit(IniRead(INI, "raid", "xdimCycle", XDIM_CYCLE), ",")
        if (s := RegExReplace(StrLower(s), "[^a-z0-9]")) != ""
            l.Push(s)
    return l.Length >= 2 ? l : StrSplit(XDIM_CYCLE, ",")
}
XdimIni(key, def) => IsInteger(v := Trim(IniRead(INI, "raid", key, def))) ? Integer(v) : Integer(def)
XdimGameDay() => FormatTime(DateAdd(A_NowUTC, -Mod(XdimIni("xdimResetUtc", "0"), 24), "Hours"), "yyyyMMdd")
XdimPos(dayOff := 0) {                                   ; place of the day's map in the list, 1..N (dayOff 1 = tomorrow)
    n := XdimCycle().Length, ad := Trim(IniRead(INI, "raid", "xdimAnchorDay", "20261110"))
    d := RegExMatch(ad, "^\d{8}$") ? DateDiff(XdimGameDay(), ad, "Days") : 0
    return Mod(Mod(XdimIni("xdimAnchorPos", "6") - 1 + d + dayOff, n) + n, n) + 1   ; Mod can be negative in AHK
}
XdimMap(dayOff := 0) => XdimCycle()[XdimPos(dayOff)]
XdimName(id) => StrUpper(SubStr(id, 1, 1)) SubStr(id, 2)
; around the map change it is not sure which map the game has: Extreme is not entered then (reset hour unknown yet: +-60 min)
XdimNearReset() {
    m := Integer(FormatTime(A_NowUTC, "H")) * 60 + Integer(FormatTime(A_NowUTC, "m")), d := Abs(m - Mod(XdimIni("xdimResetUtc", "0"), 24) * 60)
    return Min(d, 1440 - d) <= XdimIni("xdimResetGuard", "60")
}

; first line of the region whose text matches rx: its y on the screen, else 0
OcrLineY(box, rx) {
    for ln in OcrRegion(box, true)
        if RegExMatch(ln[2], rx)
            return box[2] + ln[1]
    return 0
}

; Extreme from the modes menu (upstream): open its card, pick the difficulty (checked on the "Difficulty:" line, Start is never
; pressed on "None"), press Start. The run is played xdimWait s later (DimRecRun). Click spots were estimated upstream from a
; 1920x1080 picture of the menu and window; the lines are found by OCR first, the estimates are the fallback.
; Not yet tried on this PC (14.11).
EnterExtreme() {
    global xdimMapNow, titanArmed, titanFromStart
    static fails := 0, winDay := ""
    names := ["Easy", "Normal", "Nightmare", "Extreme"]
    pick := Min(4, Max(1, Num("xdimPick", 1))), nm := names[pick], nm4 := SubStr(nm, 1, 4)
    SetStatus("Extreme Dimension: " nm)
    if !OcrLineY([1100, 270, 450, 100], "i)Select|Diffic") {         ; the window is not open yet: open the card
        cy := OcrLineY([1250, 150, 600, 900], "i)EXTREME\s*DIM")
        ClickXY(1416, cy ? cy - 45 : 722)
        ParkMouse()
        Sleep 1500
    }
    win := false
    Loop 4 {
        if OcrLineY([1100, 270, 450, 100], "i)Select|Diffic") {
            win := true
            break
        }
        Sleep 700
    }
    if win && winDay != XdimGameDay() {                   ; once a day: what the window says (does it name the map?)
        winDay := XdimGameDay()
        Log("  Extreme window text: " RegExReplace(OcrRegion([1100, 150, 600, 800]), "\s+", " "))
        Screenshot("xdim_win")
    }
    if !win {
        Log("  Extreme Dimension: the difficulty window did not open")
        if ++fails = 1
            Screenshot("xdim_nowin")
        return
    }
    ok := false
    Loop 3 {
        y := OcrLineY([1166, 340, 320, 330], "i)" nm4)
        ClickXY(1323, y ? y : [395, 475, 556, 637][pick])
        ParkMouse()
        Sleep 600
        txt := OcrRegion([1100, 690, 450, 90])
        if RegExMatch(txt, "i)" nm4) && !RegExMatch(txt, "i)None") {
            ok := true
            break
        }
    }
    if !ok {
        Log("  Extreme Dimension: difficulty " nm " not set")
        if ++fails = 1
            Screenshot("xdim_diff")
        return
    }
    fails := 0
    xdimMapNow := XdimMap()                               ; fixed for this run and its RETRY replays (DimDir)
    Log("  Extreme: today = " XdimName(xdimMapNow) " (" XdimPos() "/" XdimCycle().Length ", game day " XdimGameDay() ", map change "
        . Mod(XdimIni("xdimResetUtc", "0"), 24) ":00 UTC)")
    sy := OcrLineY([1100, 780, 450, 100], "i)Star")
    ClickXY(1323, sy ? sy : 836)
    ParkMouse()
    Log("  Extreme Dimension: " nm " started, the run begins in " Num("xdimWait", 15) " s")
    SetEntered("titan")
    Stat("titanRuns")
    ; DimRecRun times a recording's start from here (no HUD start on most Extreme maps); the Titan map runs titan.ahk's route,
    ; which waits for the first enemies after a Start entry (titanFromStart)
    titanArmed := A_TickCount, titanFromStart := xdimMapNow = "titan"
}

; ---------------- the recorded run ----------------
; The run to play: <DimDir>\log.txt (Recorder 2.0 format, read again whenever the file changes). Steps: [ms from the start,
; kind, a, b]. Row "kp" (key press, col 5 = hold ms) becomes kd at t and ku at t + hold; sorted by time (stable).
; "; sens N" header: recorded with another Roblox sensitivity -> mouse moves scaled; "; ptr ..." header: the Windows pointer
; settings of the recording PC, used while the run plays.
DimRoute(kind := "", today := false) {
    static at := "", route := [], atSens := "", warnedFor := "", atShift := false, atCnt := false
    global dimShiftOn, dimHasCnt
    if kind = ""
        kind := DimKind()
    if kind = "giant"
        return []
    file := DimDir(kind, today) "log.txt"
    if !FileExist(file)
        return []
    t := file "|" FileGetTime(file)                       ; the path too: another Extreme map's run can have the same file time
    sens := IniRead(INI, "raid", "camSens", "36")
    if t = at && atSens = sens {
        dimShiftOn := atShift, dimHasCnt := atCnt
        return route
    }
    f := RunMoveFactor(file)
    r := []
    try txt := FileRead(file)
    catch
        txt := ""
    cx := 0, cy := 0                                      ; rounding left over, so the total turn stays right
    if Abs(f - 1) > 0.005
        Log("  run scaled x" Round(f, 2) " for your mouse sensitivity (" file ")")
    for line in StrSplit(txt, "`n", "`r") {
        p := StrSplit(line, ",")
        if p.Length < 3 || SubStr(line, 1, 1) = ";" || !(p[2] = "kd" || p[2] = "ku" || p[2] = "mm" || p[2] = "kp" || p[2] = "cnt"
                || InStr(" up dn ld lu rd ru md mu x1d x1u x2d x2u ", " " p[2] " "))
            continue
        if !IsNumber(Trim(p[1])) {                        ; one bad line is skipped, not the rest of the run
            Log("  WARNING: log.txt line skipped (bad time): " line)
            continue
        }
        ms := Round(Number(Trim(p[1])) * 1000)
        if p[2] = "kp" {
            hold := p.Length > 4 && IsNumber(Trim(p[5])) ? Max(0, Round(Number(Trim(p[5])))) : 0
            r.Push([ms, "kd", p[3], p.Length > 3 ? p[4] : ""], [ms + hold, "ku", p[3], p.Length > 3 ? p[4] : ""])
        } else if p[2] = "mm" && Abs(f - 1) > 0.005 && p.Length > 3 && IsInteger(Trim(p[3])) && IsInteger(Trim(p[4])) {
            fx := Integer(Trim(p[3])) * f + cx, fy := Integer(Trim(p[4])) * f + cy
            dx := Round(fx), dy := Round(fy)
            cx := fx - dx, cy := fy - dy
            r.Push([ms, "mm", dx, dy])
        } else
            r.Push([ms, p[2], p[3], p.Length > 3 ? p[4] : ""])
    }
    i := 2                                                ; stable insertion sort by ms
    while i <= r.Length {
        x := r[i], j := i - 1
        while j >= 1 && r[j][1] > x[1] {
            r[j + 1] := r[j]
            j--
        }
        r[j + 1] := x
        i++
    }
    atShift := dimShiftOn := DimShiftStart(r, txt), atCnt := dimHasCnt := InStr(txt, ",cnt,") > 0
    r := DimCheckpoints(r)
    if r.Length && RegExMatch(txt, "m)^; ptr (-?\d+ -?\d+ -?\d+ \d+)", &pm)
        r.InsertAt(1, [0, "ptr", pm[1], ""])
    at := t, atSens := sens, route := r
    return route
}

; Fight checkpoints (fork 14.11, user's idea list). The Recorder 2.0 of this fork writes "cnt" rows: the ENEMIES LEFT print each
; time it changed. A walk that starts after the character stood still for DIM_CHK_IDLE (it was fighting) gets a "chk" step just
; before it, holding the print that was on screen then. DimPlay waits there (skills on, the clock paused) until the count is
; that low - a fight that takes longer than in the recording no longer sends the rest of the run off. Recordings without
; "cnt" rows (made before this) play as before.
DIM_CHK_IDLE := 1500
DIM_CHK_MAX := 30000                                      ; the longest wait at one checkpoint
DIM_CHK_BOSS := 90000                                     ; ... when it waits for 0 or a boss bar is up (user 14.11: tanky bosses)
DimCheckpoints(r) {
    static moveNames := " w a s d "
    out := [], held := Map(), lastUp := 0, cnt := "", n := 0
    for st in r {
        if st[2] = "cnt" {
            cnt := st[3] = "none" ? "" : StrReplace(st[3], "_", ",")
            continue                                      ; the replay itself has nothing to do with these rows
        }
        mv := (st[2] = "kd" || st[2] = "ku") && InStr(moveNames, " " StrLower(st[4]) " ")
        if mv && st[2] = "kd" && !held.Count && st[1] - lastUp >= DIM_CHK_IDLE && cnt != "" && lastUp
            out.Push([st[1], "chk", cnt, StrLower(st[4])]), n++
        if mv && st[2] = "kd"
            held[StrLower(st[4])] := true
        else if mv && st[2] = "ku" {
            if held.Has(StrLower(st[4]))
                held.Delete(StrLower(st[4]))
            if !held.Count
                lastUp := st[1]
        }
        out.Push(st)
    }
    if n
        Log("  recording has " n " fight checkpoints (enemy counts)")
    return out
}
; Shift Lock at the recording's start (user 14.11 18:20: the Death replay turned and climbed the wall - the recording began with
; Shift Lock ON, the bot had switched it off, so every Shift press of the run came out the other way round). "; shiftlock 1|0"
; in the file decides; else the longest stretch between Shift presses is the run itself, played with Shift Lock on (a click in
; between needs it off): the presses before it give the start state. No Shift presses: on when the camera turns by plain mouse
; moves (no right button), else off
DimShiftStart(r, txt) {
    if RegExMatch(txt, "m)^; shiftlock ([01])", &m)
        return m[1] = "1"
    ts := [0]
    for st in r
        if st[2] = "kd" && (InStr(st[3], "sc02A") || InStr(st[3], "sc036") || st[4] = "LShift" || st[4] = "RShift")
            ts.Push(st[1])
    if ts.Length = 1 {
        mm := false, rd := false
        for st in r
            mm := mm || st[2] = "mm", rd := rd || st[2] = "rd"
        return mm && !rd
    }
    ts.Push(r.Length ? r[r.Length][1] : 0)
    best := 0, k := 0
    Loop ts.Length - 1
        if ts[A_Index + 1] - ts[A_Index] > best
            best := ts[A_Index + 1] - ts[A_Index], k := A_Index - 1   ; presses before the longest stretch
    return Mod(k, 2) = 0
}

; a recorded print -> its number ("" = not known yet: TitanCount learns prints by OCR during the run)
DimCountOf(sig) {
    v := TITAN_COUNTS.Has(sig) ? TITAN_COUNTS[sig] : titanLearned.Has(sig) ? titanLearned[sig] : ""
    return v = "12-13" ? 13 : IsInteger(v) ? Integer(v) : ""
}

; header "; sens N" = the Roblox mouse sensitivity (x100, like camSens) of the PC that recorded it. No header = played as it is
RunMoveFactor(file) {
    try txt := FileRead(file)
    catch
        return 1
    if !RegExMatch(txt, "m)^; sens (\d+)", &m)
        return 1
    v := Trim(IniRead(INI, "raid", "camSens", ""))
    if !IsInteger(v) || v < 1
        return 1
    return Integer(m[1]) / Integer(v)
}

; after a recorded run (and on exit in the middle of one): held keys and buttons up, your pointer settings back
RouteCleanup() {
    global routePtrWas, routeDown
    for k in routeDown
        SendInput "{" k " up}"
    routeDown := Map()
    for b in ["LButton", "RButton", "MButton", "XButton1", "XButton2"]
        if GetKeyState(b)
            SendInput "{" b " up}"
    if routePtrWas != "" && PtrNow() != routePtrWas
        SetPtr(routePtrWas)
    routePtrWas := ""
}

; ms with sub-ms precision (QueryPerformanceCounter)
NowMs() {
    static f := 0
    if !f
        DllCall("QueryPerformanceFrequency", "int64*", &f)
    DllCall("QueryPerformanceCounter", "int64*", &c := 0)
    return c * 1000 / f
}

RouteBtn() {
    static m := Map("l", "Left", "r", "Right", "m", "Middle", "x1", "X1", "x2", "X2")
    return m
}

; Windows pointer settings "t1 t2 accel speed". A run holds raw mouse counts, a replayed move goes through this scaling: the
; run is played with the recording PC's settings, so a turn is the same angle
PtrNow() {
    m := Buffer(12, 0), s := 10
    DllCall("SystemParametersInfo", "uint", 0x03, "uint", 0, "ptr", m, "uint", 0)         ; SPI_GETMOUSE
    DllCall("SystemParametersInfo", "uint", 0x70, "uint", 0, "int*", &s, "uint", 0)       ; SPI_GETMOUSESPEED
    return NumGet(m, 0, "int") " " NumGet(m, 4, "int") " " NumGet(m, 8, "int") " " s
}
; for this session only (fWinIni 0: not written to the profile)
SetPtr(v) {
    p := StrSplit(v, " ")
    if p.Length != 4
        return
    m := Buffer(12, 0)
    NumPut("int", Integer(p[1]), "int", Integer(p[2]), "int", Integer(p[3]), m)
    DllCall("SystemParametersInfo", "uint", 0x04, "uint", 0, "ptr", m, "uint", 0)         ; SPI_SETMOUSE
    DllCall("SystemParametersInfo", "uint", 0x71, "uint", 0, "ptr", Integer(p[4]), "uint", 0)   ; SPI_SETMOUSESPEED
}

; a button press of a run at x, y; Roblox needs a mouse move just before it. With the cursor held in the middle (Shift Lock /
; right button) a jump to the recorded x, y turned the camera - there a move of 2 px and back (upstream 13.11)
PressAt(x, y) {
    near := false
    try {
        WinGetClientPos &cx, &cy, &cw, &ch, GAME
        near := Abs(x - (cx + cw // 2)) <= 40 && Abs(y - (cy + ch // 2)) <= 40
    }
    try {
        MouseGetPos &mx, &my
        near := near && Abs(mx - (cx + cw // 2)) <= 40 && Abs(my - (cy + ch // 2)) <= 40
    }
    if near {
        DllCall("mouse_event", "uint", 1, "int", 2, "int", 0, "uint", 0, "ptr", 0)
        Sleep 8
        DllCall("mouse_event", "uint", 1, "int", -2, "int", 0, "uint", 0, "ptr", 0)
    } else {
        MouseMove x + 6, y + 6, 0
        Sleep 8
        MouseMove x, y, 0
    }
    Sleep 16
}

; the lobby for sure (a lost run): PLAY with neither the fight HUD nor the AUTO button
DimLobbyNow() => !TitanHud() && FindImg("play.png", &px, &py, 1500, 800, 1920, 1060) && !RunButtonSeen()

; When the recording starts. Extreme (the map differs every day, its HUD is not recognised): xdimWait s after Start / RETRY
; (upstream). The others: the first enemies + dimWait, after RETRY no earlier than dimRetryWait; enemies not seen ->
; dimReplayWait s after RETRY or 60 s after Start (upstream 8.11: the HUD start missed a replayed run). false = do not play
DimRecStart(kind, armedAt, fromStart, &over) {
    base := armedAt ? armedAt : A_TickCount
    if kind = "xdim" {
        wait := Num("xdimWait", 15) * 1000
        while running && A_TickCount - base < wait {
            SetStatus("Extreme Dimension: the run starts in " Ceil((wait - (A_TickCount - base)) / 1000) " s")
            if A_TickCount - base > 5000 && DimLobbyNow() {
                Log("  Extreme Dimension: lobby seen while waiting - run cancelled")
                over := "lobby"
                return false
            }
            Sleep 300
        }
        return running
    }
    limit := !armedAt ? 20000 : fromStart ? 60000 : Num("dimReplayWait", 15) * 1000
    h := ENEMIES_HOME, seen := false
    SetStatus(DimTitle(kind) ": waiting for the first enemies")
    while running && A_TickCount - base < limit {
        n := TitanCount()
        if IsInteger(n) && n > 0 || EnemiesHud(&ex, &ey, h) {
            seen := true
            break
        }
        if A_TickCount - base > 5000 && DimLobbyNow() {
            Log("  " DimTitle(kind) ": lobby seen while waiting for the enemies - run cancelled")
            over := "lobby"
            return false
        }
        Sleep 100
    }
    if !running
        return false
    wait := dimHasCnt ? 0 : Num("dimWait", 2000)          ; a recording with counts: F7 was pressed as they showed (14.11: 0.2 s)
    if armedAt && !fromStart
        wait := Max(wait, Num("dimRetryWait", 10000) - (A_TickCount - armedAt))
    Log("  " DimTitle(kind) ": " (seen ? "first enemies after " (A_TickCount - base) " ms" : "no enemies seen in " limit // 1000 " s")
        . " - recording in " Max(0, wait) " ms")
    if wait > 0 && !TitanWait(wait, &over)
        return false
    return running
}

; one checkpoint: waits until the count is down to the recorded one (or the same print when the number is not known), at most
; DIM_CHK_MAX, pressing every skill once a second. Keys the recording holds (down) stay as they are. Returns the ms waited
; user 14.11: the Death boss kills fast (keep using the moves) and the Titan miniboss pushes the character around: every skill
; once a second, and with a boss bar up whose HP has not changed for 8 s a short step - in turn the way the recording walks next,
; front (W) and back (S). Waiting for 0 or with a boss bar: up to DIM_CHK_BOSS
DimCheckpoint(sig, &over, down, walkKey := "") {
    global dimDied
    want := DimCountOf(sig), t := A_TickCount, lastKeys := 0, cur := ""
    hpLast := "", hpAt := A_TickCount, hpReadAt := 0, steps := 0, cntLast := "", cntAt := A_TickCount
    walkKey := InStr(" w a s d ", " " walkKey " ") ? walkKey : "w"
    lim := want = 0 || TitanBossBar() ? DIM_CHK_BOSS : DIM_CHK_MAX
    while running && A_TickCount - t < lim {
        cur := TitanCount()
        c := cur = "12-13" ? 13 : IsInteger(cur) ? Integer(cur) : ""
        if want != "" ? c != "" && c <= want : EnemiesSig() = sig
            break
        if RespawnScreen() && RegExMatch(OcrRegion([480, 40, 960, 140]), "i)respawn|revive|game\s*ends") {
            dimDied := true
            break
        }
        if TitanResultPanels() && RegExMatch(OcrRegion([600, 700, 900, 110]), "i)LEAVE|want\s*to\s*retry") {
            over := "results"
            break
        }
        ; 14.11 18:29 (live, Death): 3 enemies out of reach at two checkpoints, 30 s each of skills on the spot. The count not
        ; changing for 8 s (no boss bar): a short step, in turn the way the recording walks next, front (W), back (S)
        if cur != cntLast
            cntLast := cur, cntAt := A_TickCount
        if !TitanBossBar() && A_TickCount - cntAt > 8000 {
            k := [walkKey, "w", "s"][Mod(steps, 3) + 1]
            steps++
            if !down.Has(k)
                HoldKey(k, 700)
            cntAt := A_TickCount
        }
        if TitanBossBar() {
            lim := DIM_CHK_BOSS
            if A_TickCount - hpReadAt >= 1500 {
                hpReadAt := A_TickCount
                if (hp := TitanBossHpRead()) && hp[1] != hpLast
                    hpLast := hp[1], hpAt := A_TickCount
            }
            if A_TickCount - hpAt > 8000 {                ; pushed away from it
                k := [walkKey, "w", "s"][Mod(steps, 3) + 1]
                steps++
                if !down.Has(k)
                    HoldKey(k, 700)
                hpAt := A_TickCount
            }
        }
        if A_TickCount - lastKeys >= 1000 {
            lastKeys := A_TickCount
            for k in SKILL_KEYS
                if !down.Has(k) {
                    SendInput "{" k " down}"
                    Sleep 30
                    SendInput "{" k " up}"
                    Sleep 20
                }
        }
        Sleep 100
    }
    w := A_TickCount - t
    if w >= 1000
        Log("  " DimTitle() ": checkpoint - waited " Round(w / 1000, 1) " s for " (want != "" ? want : "print " sig) " left (now " cur ")"
            . (steps ? ", " steps " steps" : ""))
    return w
}

; plays the steps against the start time with a 1 ms timer (nothing adds up; SendInput, as recorded). Once a second it looks
; for the results panels (TitanResultPanels + OCR) and the lobby: the rest of a recording must not land on RETRY / LEAVE
DimPlay(route, &over) {
    global routePtrWas, routeDown
    shift := Num("dimShift", 0)
    SetStatus(DimTitle() ": playing the recorded run")
    Log("  " DimTitle() ": recorded run started (" RegExReplace(DimDir(), ".*\\dimension\\", "dimension\") "log.txt, " route.Length " steps)")
    DllCall("winmm\timeBeginPeriod", "uint", 1)
    t0 := NowMs(), down := routeDown := Map(), chk := A_TickCount, playN := 0, dchk := A_TickCount, docrAt := 0
    global dimDied := false
    try {
        for st in route {
            due := st[1] + shift
            while running && over = "" && !dimDied && NowMs() - t0 < due {
                ; 14.11 (user: Death is a max level Dimension, deaths expected): a death respawns the character elsewhere, so the
                ; rest of the recording would play out of step - and into the Revive screen (REVIVE costs 50 gems). The raid's
                ; "Respawn in N" pixel check every 0.25 s (cheap), confirmed by OCR at most every 2 s (a white sky could pass the
                ; pixels): the recording stops; DimRecRun goes on with skills / Hardcore resets, which never click
                if A_TickCount - dchk >= 250 {
                    dchk := A_TickCount
                    if RespawnScreen() && A_TickCount - docrAt >= 2000 {
                        docrAt := A_TickCount
                        if RegExMatch(OcrRegion([480, 40, 960, 140]), "i)respawn|revive|game\s*ends") {
                            dimDied := true
                            break
                        }
                    }
                }
                if A_TickCount - chk >= 1000 {
                    chk := A_TickCount
                    if TitanResultPanels() && RegExMatch(OcrRegion([600, 700, 900, 110]), "i)LEAVE|want\s*to\s*retry")
                        over := "results"
                    else if DimLobbyNow() {
                        if ++playN >= 3
                            over := "lobby"
                    } else
                        playN := 0
                    if over != ""
                        break
                }
                Sleep Min(10, Max(1, Floor(due - (NowMs() - t0)) - 1))
            }
            if !running || over != "" || dimDied
                break
            if st[2] = "chk" {                            ; fight checkpoint: wait (clock paused, skills on) until the count is as low
                waited := DimCheckpoint(st[3], &over, down, st[4])
                t0 += waited                              ; everything after it comes that much later
                if over != "" || dimDied || !running
                    break
                continue
            }
            if st[2] = "ptr" {                            ; the recording PC's pointer settings for the replay (back in RouteCleanup)
                routePtrWas := PtrNow()
                if st[3] != routePtrWas
                    SetPtr(st[3])
                continue
            }
            if st[2] = "mm" {
                DllCall("mouse_event", "uint", 1, "int", Integer(st[3]), "int", Integer(st[4]), "uint", 0, "ptr", 0)
                continue
            }
            if st[2] = "up" || st[2] = "dn" {             ; wheel: a tiny move there and back (net 0) first
                DllCall("mouse_event", "uint", 1, "int", 3, "int", 0, "uint", 0, "ptr", 0)
                Sleep 8
                DllCall("mouse_event", "uint", 1, "int", -3, "int", 0, "uint", 0, "ptr", 0)
                Sleep 16
                Send st[2] = "up" ? "{WheelUp}" : "{WheelDown}"
                continue
            }
            if RouteBtn().Has(b := SubStr(st[2], 1, -1)) {   ; ld lu rd ru md mu x1d x1u x2d x2u at x, y (3, 4)
                d := SubStr(st[2], -1) = "d"
                if d && IsInteger(st[3]) && IsInteger(st[4])  ; not before a release (it turned the held camera)
                    PressAt(Integer(st[3]), Integer(st[4]))
                Click RouteBtn()[b] (d ? " Down" : " Up")
                continue
            }
            SendInput "{" st[3] (st[2] = "kd" ? " down}" : " up}")
            if st[2] = "kd"
                down[st[3]] := true
            else if down.Has(st[3])
                down.Delete(st[3])
        }
    } finally {
        RouteCleanup()
        DllCall("winmm\timeEndPeriod", "uint", 1)
    }
    if dimDied {
        Log("  " DimTitle() ": the character died at " Round((NowMs() - t0) / 1000, 1) " s of the recording - recording stopped (out of step after a respawn)")
        Screenshot("dim_died")                            ; where the recording went wrong
    } else
        Log("  " DimTitle() ": recorded run " (over != "" ? "stopped (" over ") at " : running ? "done in " : "stopped at ")
            . Round((NowMs() - t0) / 1000, 1) " s")
    return running && over = ""
}

; After a recording, while enemies are left: every skill (SKILL_KEYS) with Shift Lock on, and walking toward the fight when it
; stalls - the boss HP not falling for 6 s (knocked away from a tanky boss) or the count not falling for 15 s. TitanSteer turns
; the camera toward a "N m" distance marker when one shows. No clicks and no Enter: nothing can land on REVIVE (50 gems).
; Ends with the results / the lobby (over) or at the time limit (from t1, lim ms).
DimFinish(&over, t1, lim) {
    TitanLock(true)
    TitanMouse()
    hpAt := A_TickCount, hpLast := "", hpReadAt := 0, cntAt := A_TickCount, cntLast := "", walks := 0
    Log("  " DimTitle() ": finisher - " TitanCount() " left" (TitanBossBar() ? ", boss bar up" : ""))
    while running && over = "" && A_TickCount - t1 < lim {
        if TitanRevive() {                                ; out of lives: wait for the game to end the run
            if !TitanWait(1500, &over)
                break
            continue
        }
        boss := TitanBossBar()
        if boss {
            if A_TickCount - hpReadAt >= 2000 {
                hpReadAt := A_TickCount
                hp := RegExMatch(OcrRegion([880, 182, 220, 32]), "([\d.,]+\s*[KMB]?)\s*/", &m) ? m[1] : ""
                if hp != "" && hp != hpLast
                    hpLast := hp, hpAt := A_TickCount
            }
            stalled := A_TickCount - hpAt > 6000
        } else {
            c := TitanCount()
            if c != cntLast
                cntLast := c, cntAt := A_TickCount
            if c = "0" && A_TickCount - cntAt > 3000 {    ; nothing left: the results (or the next part) are coming
                if !TitanWait(1000, &over)
                    break
                continue
            }
            stalled := A_TickCount - cntAt > 15000
        }
        if stalled {
            walks++
            SetStatus(DimTitle() ": finisher - walking to the " (boss ? "boss" : "enemies") " (" walks ")")
            TitanSteer()
            HoldKey("w", boss ? 1500 : 2500)
            hpAt := cntAt := A_TickCount
        } else
            SetStatus(DimTitle() ": finisher - " (boss ? "boss" : cntLast " left") ", all skills")
        for k in SKILL_KEYS {
            if !running
                break
            Send "{" k " down}"
            Sleep 50
            Send "{" k " up}"
            Sleep 40
        }
        over := TitanOver()
    }
    Log("  " DimTitle() ": finisher ended after " (A_TickCount - t1) // 1000 " s (" (over = "" ? "time limit" : over) ", walks " walks ")")
}

; One recorded run, start to end (TitanRun hands it over). fresh = the bot pressed Start / RETRY itself, so the character is at
; the spawn and the recording is played; otherwise (the bot started inside a run) only the end is waited for.
; After the recording: skills while enemies are left (dimFight), until the results; none 2 min after it (Extreme: 10 min after
; the start) -> Hardcore lives are spent (TitanEndRun, Halloween has no Hardcore) or Roblox is restarted.
DimRecRun(fresh) {
    global titanArmed, titanFromStart, lastFight, fightSince, infDrop
    global titanLeg := 0
    global titanHudReset := true
    armedAt := titanArmed, fromStart := titanFromStart
    titanArmed := 0, titanFromStart := false, infDrop := false, over := ""
    kind := DimKind(), route := fresh ? DimRoute() : []
    t0 := A_TickCount
    Log(DimTitle() ": run begins" (!fresh ? " (already in progress - no recording)" : route.Length ? "" : " - no recorded run (" DimDir() "log.txt)"))
    ReleaseKeys()
    ; the recording holds its own Shift Lock presses: the state it starts with first (DimShiftStart, set by DimRoute above)
    TitanLock(route.Length ? dimShiftOn : false)
    if route.Length
        Log("  " DimTitle() ": Shift Lock " (dimShiftOn ? "on" : "off") " at the start, as in the recording")
    MouseMove 960, 500, 0
    try {
        if route.Length && DimRecStart(kind, armedAt, fromStart, &over)
            DimPlay(route, &over)
        ; 14.11 live: the Death replay reached the boss (483M of 550M left) and the recording ended before it died; 2 min of
        ; skills 1-2 from where the character stood did not finish it. The finisher (dimFight) uses every skill and walks to the
        ; boss / the enemies left. 4 min after the recording (Extreme: up to 15 min from the start)
        lim := kind = "xdim" ? 900000 : 240000, t1 := A_TickCount
        if running && over = "" && cfg["dimFight"] = "1"     ; 14.11 18:20: it ran after F2 and turned Shift Lock on
            DimFinish(&over, kind = "xdim" ? t0 : t1, lim)
        while running && over = "" && A_TickCount - (kind = "xdim" ? t0 : t1) < lim {
            SetStatus(DimTitle() ": waiting for the results (" (A_TickCount - t1) // 1000 " s)")
            if !TitanWait(1000, &over)
                break
        }
        if running && over = "" && TitanLives()
            TitanEndRun(t0, "recorded run without results", &over)
    } finally {
        RouteCleanup()
        ReleaseKeys()
        Send "{w up}{a up}{s up}{d up}"
        TitanLock(false)                                  ; the finisher's Shift Lock: menus cannot be clicked with the cursor held
        lastFight := A_TickCount - FIGHT_STICKY
        fightSince := 0
    }
    if !running
        return
    if over = "raid" {
        global titanCut := true                           ; not a failed run: TitanResults leaves the fail count alone
        Log(DimTitle() ": the raid is due - ending this run (" (A_TickCount - t0) // 1000 " s)")
        over := ""
        TitanEndRun(t0, "run cut for the raid", &over)
        ReleaseKeys()
    }
    Log(DimTitle() ": run over after " (A_TickCount - t0) // 1000 " s (" (over = "" ? "time limit" : over) ")")
    if over = "" {
        Screenshot("dim_noresults")
        RestartRoblox(DimTitle() ": no results", , 60000)
        return
    }
    if over = "results"
        TitanResults()
}
