; auto_boss.ahk - bossAuto: in Raid and Speed Raid the game's own Auto fights the boss; the bot only keeps Auto switched on.
; Facts (4.11): Auto stays on after a death inside the run, and turns off after a teleport / new run.
; Templates: img\auto_off.png = white "AUTO" letters of the OFF button (dark red diamond), img\auto_on.png = white "AUTO ON" letters.

AUTO_OFF_PTS := [[-6, 6], [54, 6], [24, -16]]    ; diamond fill (red) at offsets from the letters' top-left: guards against white blobs
autoTries := 0, autoAt := 0, autoWinAt := 0, autoFailLogged := false, autoOnLogged := false
autoSeen := 0                                    ; last tick with a sign of the run (ENEMIES LEFT or the Auto button)
autoBtnAt := 0                                   ; last tick the Auto button was seen
realFightAt := 0                                 ; last tick the ENEMIES LEFT picture itself matched (RunButtonSeen: way out of a wrong colour hit)

AutoReset() {
    global autoTries, autoAt, autoWinAt, autoFailLogged, autoOnLogged, autoBtnAt
    autoTries := 0, autoAt := 0, autoWinAt := 0, autoFailLogged := false, autoOnLogged := false, autoBtnAt := 0
}

AutoBox() => [AUTO_BTN[1] - 60, AUTO_BTN[2] - 60, AUTO_BTN[1] + 60, AUTO_BTN[2] + 60]
; Where each set of letters may be: a few px around where they sit (OFF "AUTO" 48x12 at 714,840, ON "AUTO ON" 63x9 at
; 706,842 on the 1920x1017 layout), all inside the diamond. 7.11 02:27: in the old 120x120 box the white floor at the box's
; corner matched the white letters first (ImageSearch returns the first hit), the non-white check rejected it and the real
; button was never looked at - "lobby" and LEAVE mid-fight on bright floors.
LetterBox(name) => name = "auto_on.png" ? [AUTO_BTN[1] - 38, AUTO_BTN[2] - 16, AUTO_BTN[1] + 37, AUTO_BTN[2] + 5]
                                        : [AUTO_BTN[1] - 32, AUTO_BTN[2] - 18, AUTO_BTN[1] + 32, AUTO_BTN[2] + 6]

; OFF button visible near AUTO_BTN: letters match and the diamond around them is red
AutoOffVisible() {
    b := LetterBox("auto_off.png")
    if !FindImg("auto_off.png", &x, &y, b[1], b[2], b[3], b[4])
        return false
    ; "AUTO" also fits inside "AUTO ON" (6.11 22:52 both matched on the same frame): ON is never off - a click would turn it off
    if AutoOnVisible()
        return false
    ; the OFF letters start at 714 (AUTO_BTN - 24), the "AUTO" of "AUTO ON" at 706: a match left of 710 is the ON button
    ; whose "ON" a flash hid - clicking it would turn Auto off (matters with Infinity on Auto: clicks every run)
    if x < AUTO_BTN[1] - 28
        return false
    ; the OFF diamond is red - or almost black (0x1F120F): 6.11 22:12-22:28 a Speed Raid ran 16 min with Auto off on the dark
    ; diamond, the bot never pressed it (it waited for red) and the character only died; one click turned it ON. Anything
    ; but white counts (a white blob that fits the letters is what this guards against)
    ok := 0
    for p in AUTO_OFF_PTS {
        c := Integer(PixelGetColor(x + p[1], y + p[2]))
        ok += Min(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF) < 170
    }
    return ok >= 2
}

AutoOnVisible() {
    b := LetterBox("auto_on.png")
    return FindImg("auto_on.png", &x, &y, b[1], b[2], b[3], b[4])
}

; The AUTO button (OFF or ON) over the skill bar is shown only in a fight - Infinity, raid, Speed Raid - never in the lobby,
; the menus or the raid world. It is part of the HUD, so it is drawn over every effect. 6.11 (2560x1440 PC): a big white /
; yellow AOE washed the screen, play.png matched the white -> "lobby" mid-fight hundreds of times in 3 h (the bot stopped
; fighting, pressed "PLAY" in the arena, 7 Infinity runs instead of steady farming); and on a bright floor ENEMIES LEFT did
; not match for 90 s -> Esc, window crosses and Roblox restarts mid-fight. Checked on 98 screenshots of that night: the letters
; are always there in a fight. Around the letters the diamond is dark red, black in the flash or purple (ON) - never white,
; so a white blob that also fits the letters is rejected (2 of the points must not be white).
; The lobby for sure: PLAY with no AUTO button, on 3 ticks in a row (each within 3 s of the last). 6.11 22:04 one frame of a
; flash still read as "lobby" with FightHud in place; the real lobby stays for seconds, a flash does not. Several calls in the
; same tick (Step and AutoRunOn) count once.
LobbyPlay() {
    static streak := 0, at := 0, lastTick := -1, lastRes := false
    if tickNo = lastTick
        return lastRes
    lastTick := tickNo
    if hudSeen || !PlayImg(&px, &py) {
        streak := 0
        return lastRes := false
    }
    if A_TickCount - at > 3000
        streak := 0
    at := A_TickCount, streak++
    return lastRes := streak >= 3
}

; what FightHud sees right now, for the log when a fight is about to be called off
FightHudWhy() {
    s := ""
    for it in [["auto_off.png", AUTO_OFF_PTS], ["auto_on.png", AUTO_ON_PTS]] {
        b := LetterBox(it[1])
        f := FindImg(it[1], &x, &y, b[1], b[2], b[3], b[4])
        s .= (s = "" ? "" : "; ") it[1] " " (f ? "at " x "," y : "no")
        if f
            for p in it[2]
                s .= " " Format("{:06X}", PixelGetColor(x + p[1], y + p[2]))
    }
    return s
}

AUTO_ON_PTS := [[-6, 3], [70, 3], [32, -18], [32, 24]]     ; around the "AUTO ON" letters (63x9), same idea as AUTO_OFF_PTS
FightHud() {
    for it in [["auto_off.png", AUTO_OFF_PTS], ["auto_on.png", AUTO_ON_PTS]] {
        b := LetterBox(it[1])
        if !FindImg(it[1], &x, &y, b[1], b[2], b[3], b[4])
            continue
        n := 0
        for p in it[2] {
            c := Integer(PixelGetColor(x + p[1], y + p[2]))
            n += Min(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF) < 170       ; not white
        }
        if n >= 2
            return true
    }
    return false
}

; The ENEMIES LEFT picture flickers on bright maps (4.11: one raid became 5 "fights"), so the run stays "in fight"
; while ENEMIES LEFT or the Auto button is seen, and after that until the lobby (PLAY) shows or 3 min pass without any sign.
; Returns the fight state to use instead of the raw ENEMIES LEFT result.
AutoRunOn(rawFight) {
    global autoSeen, autoBtnAt, fightSince
    if cfg["bossAuto"] != "1" || !BossFight()
        return rawFight
    pic := AutoOffVisible() || AutoOnVisible()
    if pic
        autoBtnAt := A_TickCount                            ; only the pictures: AutoEnsure uses the colours (AutoBlind) while this is 0
    btn := pic || RunButtonSeen()                        ; upstream 14.11: the colours too - outdated pictures must not end a running raid
    ; lobby: the run is over (or never began); ENEMIES LEFT seen here is a false hit. Not while the AUTO button shows: then
    ; "PLAY" is a white flash in the fight (hudSeen - this tick's FightHud, see Step). And only after 5 s with no sign of
    ; the button (upstream 14.11: it is hidden for a moment at a death - a false PLAY then cut the raid)
    static btnAt := 0
    if btn
        btnAt := A_TickCount
    if !btn && A_TickCount - btnAt > 5000 && LobbyPlay() {
        if fightSince
            AutoRunEnd()
        return false
    }
    if rawFight || btn {
        autoSeen := A_TickCount
        return true
    }
    if !fightSince                                          ; the run has not started yet
        return false
    if A_TickCount - autoSeen < 180000
        return true
    AutoRunEnd()
    return false
}

; run over: the fight ended at the last sign (not at the lobby), and the sticky time counts as run out
AutoRunEnd() {
    global lastFight, fightSince
    lastFight := autoSeen
    d := FIGHT_STICKY - (A_TickCount - lastFight)
    if d > 0
        lastFight -= d, fightSince -= d
}

; ms since the fight ended (the game's Speed Raid timer starts at the victory)
SinceFight() => cfg["bossAuto"] = "1" && autoSeen ? A_TickCount - autoSeen : A_TickCount - lastFight

; 12-13.11: 7 raids "fought" 8 min each with the Auto button never seen (lobby check: hudSeen 0, auto_off/auto_on no) - the
; character stood still, Rewards counter 4, no gems or tokens, and the log said nothing. The game's update notes then read
; "Auto is now available in Raids and Speed Raids!", so the button may look different or sit elsewhere. A run with no Auto
; button for 25 s gets a WARNING and up to 3 screenshots (60 s apart) to cut new templates from.
AutoMissingCheck() {
    static runKey := 0, shots := 0, lastShot := 0
    if !fightSince || autoBtnAt
        return
    if runKey != fightSince
        runKey := fightSince, shots := 0, lastShot := 0
    if A_TickCount - fightSince < 25000 || shots >= 3 || lastShot && A_TickCount - lastShot < 60000
        return
    shots++, lastShot := A_TickCount
    Log("WARNING: " (lastEntered = "speed" ? "Speed Raid" : "raid") ": no Auto button seen for "
        . (A_TickCount - fightSince) // 1000 " s - Auto is probably off (" FightHudWhy() ")")
    Screenshot("auto_missing")
}

; Colour fallback (ported from upstream 64e5465 on 13.11): when neither picture matched for the first 8 s of a run (a game
; redraw, as on 12-13.11), the diamond is read by its colours at 8 points away from the letters: bright pink/violet = ON,
; dark = OFF. Checked on this PC's shots of 13.11 14:45-14:46: OFF 67, ON 137 (upstream limits: <= 105 off, >= 125 on).
; Pressed only when it looks off for 1 s (was 2.5 s; upstream 0.4.1 shortened the waits) and the white letters are there
; (a results panel over the spot has none).
autoBlindSince := 0, autoBlindTries := 0, autoBlindRun := 0
AutoDiamondLevel() {
    s := 0
    for p in [[0, -26], [0, 26], [31, 0], [-31, 0], [14, -20], [-14, -20], [14, 20], [-14, 20]] {
        c := Integer(PixelGetColor(AUTO_BTN[1] + p[1], AUTO_BTN[2] + p[2]))
        s += (c >> 16 & 0xFF) + (c >> 8 & 0xFF) + (c & 0xFF)
    }
    return s / 24
}
; The AUTO button without the pictures (upstream 0.4.1, 14.11): white letters in the middle of the diamond + its colours.
; "on" = bright pink / violet, "off" = dark red or near black, "" = no button. Upstream counted the white letter pixels in a
; 64x14 box (~215 OFF / ~231 ON at 100%); at 150% the letters are larger and sit higher (ON 67x10 at 704,841, OFF 48x12 at
; 714,840 - template pixels 280 / 217 against 204 at 100%), so the box here covers both layouts and the limit is higher.
; The diamond is read by the 8 points' mean (AutoDiamondLevel, measured on this PC at 150%: OFF 67, ON 137); the all-dark
; rule (near-black OFF diamond) is upstream's.
; strict (the run guards, RunButtonSeen): also upstream's per-point colours (measured on 22 shots of 14.11 at 100%: ON point 1
; ~(250,120,180) and point 4 ~(180,150,230), OFF point 1 ~(141,72,75)). Offline on this PC's 96 shots of 14.11 (lobby, raid
; world, Titan legs, raid ends - none with the button) the level rule alone gave 2 hits on Titan skill effects, strict none.
; The diamond is scaled UI (only the letters are fixed-size), so its points sit at the same place at 100% and 150%.
; AutoBlind (it presses the button) keeps the level rule, the one checked here on 13.11.
AutoBtnByColour(strict := false) {
    try {
        bx := AUTO_BTN[1] - 36, by := AUTO_BTN[2] - 14, bw := 76, bh := 24
        px := GrabPixels(bx, by, bw, bh)
        white := 0
        Loop bw * bh {
            c := NumGet(px, (A_Index - 1) * 4, "uint")
            white += (c >> 16 & 0xFF) > 215 && (c >> 8 & 0xFF) > 215 && (c & 0xFF) > 215
        }
        if white < 140 || white > 420                     ; a white flash / floor has far more, no button far fewer
            return ""
        d := []                                           ; 8 points x r, g, b
        for p in [[0, -26], [0, 26], [31, 0], [-31, 0], [14, -20], [-14, -20], [14, 20], [-14, 20]] {
            c := Integer(PixelGetColor(AUTO_BTN[1] + p[1], AUTO_BTN[2] + p[2]))
            d.Push(c >> 16 & 0xFF, c >> 8 & 0xFF, c & 0xFF)
        }
        m := 0
        for v in d
            m += v
        m := m / d.Length
        dark := true                                      ; the near-black OFF diamond: all 8 points dark
        Loop 8
            dark := dark && Max(d[A_Index * 3 - 2], d[A_Index * 3 - 1], d[A_Index * 3]) < 70
        if m >= 125 && (!strict || d[1] > 200 && d[3] > 120 && d[2] < 170 && d[12] > 180)      ; point 1 pink, point 4 violet
            return "on"
        if dark
            return "off"
        if m <= 105 && (!strict || d[1] >= 90 && d[1] <= 200 && d[1] - d[2] >= 40 && d[1] - d[3] >= 40)   ; point 1 dark red
            return "off"
    }
    return ""
}

; any sign of the AUTO button (pictures or colours): it exists only inside a run - never the lobby (upstream 0.4.1).
; Way out: the colours alone, seen for 10 min with no fight recognised, are not trusted any more (logged once) until they go
; away - a wrong colour hit outside a run must not stop the bot for ever.
RunButtonSeen() {
    static colSince := 0, distrust := false, lastCall := 0, lastRes := false, bothSince := 0, playStuck := false
    if A_TickCount - lastCall < 200                       ; called 2-3 times per tick: one look per 0.2 s is enough
        return lastRes
    gap := A_TickCount - lastCall, lastCall := A_TickCount
    pic := FightHud()                                     ; the pictures with the non-white check (white flashes)
    ; upstream 05-06.12 (players stuck for hours after a raid): the lobby (PLAY) kept a blurred AUTO picture, or the pink
    ; raid-world floor read as the AUTO colours, and the bot waited for the "run". PLAY with no ENEMIES LEFT for 15 s, together
    ; with the button: right after results (runEndAt) or colours only = 15 s, the picture itself = 2 min -> the lobby. A false
    ; PLAY inside a real run lasts seconds.
    if PlayImg(&ppx, &ppy) && A_TickCount - realFightAt > 15000 {
        if !bothSince
            bothSince := A_TickCount
        limit := pic && A_TickCount - runEndAt > 300000 ? 120000 : 15000
        if A_TickCount - bothSince > limit {
            if !playStuck {
                playStuck := true
                Log("WARNING: PLAY and the AUTO button (" (pic ? "picture" : "colours") ") seen together for " limit // 1000 " s - this is the lobby, not a run")
                Screenshot("auto_play_stuck")
            }
            return lastRes := false
        }
    } else
        bothSince := 0, playStuck := false
    if pic
        return lastRes := true
    ; 14.11 15:17 (live): the Death Dimension Create window has the white "Friends Only" text over a dark panel right at the
    ; button's spot - letters + "all dark" passed as an OFF button, and the bot waited 10 min ("in a run") until the distrust
    ; below. The colours guard a run that is going on (upstream: a false lobby mid-raid), so alone they count only then:
    ; a fight began (fightSince) or ENEMIES LEFT was seen in the last 3 min
    if !fightSince && A_TickCount - realFightAt > 180000
        return lastRes := false
    if AutoBtnByColour(true) = "" {
        colSince := 0, distrust := false
        return lastRes := false
    }
    ; 20.12 (12 raids lost 13-19 Dec, every one the same): at :44 the bot opens the raid's Create window about a minute after
    ; leaving Infinity, so ENEMIES LEFT was seen < 3 min ago and the colours above count; the window's white "Friends Only"
    ; on its dark panel passed as the OFF button -> "raid: Auto, waiting for the end", Auto clicked for 13 min, restart at :57,
    ; no raid. Upstream fd90dad (08.12) found it in the Infinite Mode window. The Create button on screen = a window, not a run.
    ; (box from x 600: Create sits ~200 px right of the AUTO spot, upstream's 800 was measured at 100% only)
    if FindImg("create_final.png", &cfx, &cfy, 600, 500, 1700, 1080)
        return lastRes := false
    if A_TickCount - realFightAt < 60000 || !colSince || gap > 5000
        colSince := A_TickCount                           ; a fight is seen (or the first sighting / after a long pause): the colours are a real run
    if !distrust && A_TickCount - colSince > 600000 {
        distrust := true
        Log("WARNING: the AUTO button colours were seen for 10 min without a fight - not trusting them now")
        Screenshot("auto_colour_stuck")
    }
    return lastRes := !distrust
}

AutoBlind(kind) {
    global autoBlindSince, autoBlindTries, autoBlindRun, autoAt, autoOnLogged
    if autoBlindRun != fightSince {
        autoBlindRun := fightSince, autoBlindSince := 0, autoBlindTries := 0
        Log(kind ": Auto: the button pictures do not match - using its colours (level " Round(AutoDiamondLevel()) ")")
        Screenshot("auto_blind")
    }
    m := AutoDiamondLevel()
    st := AutoBtnByColour()
    if st = "on" {
        autoBlindSince := 0
        if !autoOnLogged || autoBlindTries {
            Log("Auto: on (colours" (autoBlindTries ? ", after try " autoBlindTries : "") ")")
            autoOnLogged := true, autoBlindTries := 0
        }
        return
    }
    if st != "off" {
        autoBlindSince := 0
        return
    }
    if !autoBlindSince
        autoBlindSince := A_TickCount
    if A_TickCount - autoBlindSince < 1000 || A_TickCount - autoAt < 3000
        return
    if autoBlindTries >= 3 && A_TickCount - autoAt < 15000
        return
    autoBlindTries := autoBlindTries >= 3 ? 1 : autoBlindTries + 1, autoAt := A_TickCount, autoBlindSince := 0
    Log(kind ": Auto looks off (level " Round(m) ") - pressed by colours (try " autoBlindTries ")")
    ClickXY(AUTO_BTN[1], AUTO_BTN[2])
    ParkMouse()
}

; upstream 14.11 (players: Auto pressed ~10 s after the raid timer starts): a bot step takes ~1 s. A quick timer (Start, 150 ms)
; looks only at the OFF picture while a raid / Speed Raid fight is on, and presses it. Here only after the fight was seen
; (fightSince), so it never clicks in the lobby or a menu. One AutoEnsure at a time (a Sleep lets the timer in).
autoBusy := false
AutoWatch() {
    if !running || cfg["bossAuto"] != "1" || !BossFight() || !fightSince || autoBusy
        return
    if AutoOffVisible()
        AutoEnsure()
}

; press AUTO only when the OFF look is really seen (never blindly: while dead Auto stays on)
AutoEnsure() {
    global autoBusy
    if autoBusy
        return
    autoBusy := true
    try AutoEnsure0()
    finally autoBusy := false
}

AutoEnsure0() {
    global autoTries, autoAt, autoWinAt, autoFailLogged, autoOnLogged
    if A_TickCount - autoAt < 1500                         ; give the click time to show
        return
    kind := lastEntered = "speed" ? "Speed Raid" : lastEntered = "infinity" ? "Infinity" : "raid"
    ; upstream 0.4.1 (players: "~15 s until Auto is pressed"): the colours after 3 s without a picture (was 8 s).
    ; The pictures, when they match, take over (autoBtnAt)
    if !autoBtnAt && fightSince && A_TickCount - fightSince >= 3000 {   ; no picture matched in this run: the colours
        AutoBlind(kind)
        return
    }
    if AutoOffVisible() {
        if autoTries && A_TickCount - autoWinAt > 30000
            autoTries := 0                                  ; max 3 tries per 30 s
        if autoTries >= 3 {
            if !autoFailLogged {
                autoFailLogged := true
                Log("Auto: still off after 3 clicks - zooming the camera out (first person locks the cursor)")
                Screenshot("auto_fail")
            }
            static zoomAt := 0
            if A_TickCount - zoomAt > 30000 {             ; 10.11 Halloween: list wheel zoomed into first person
                zoomAt := A_TickCount
                MouseMove 960, 500, 0
                Loop 30 {
                    Send "{WheelDown}"
                    Sleep 20
                }
                ParkMouse()
            }
            return
        }
        if !autoTries
            autoWinAt := A_TickCount
        autoTries++
        autoAt := A_TickCount
        ClickXY(AUTO_BTN[1], AUTO_BTN[2])
        ParkMouse()
        Log(kind ": Auto pressed (try " autoTries ")")
    } else if !autoOnLogged && AutoOnVisible() {
        autoOnLogged := true
        Log("Auto: on")
    }
}
