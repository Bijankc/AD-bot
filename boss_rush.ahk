; ------------------------ Boss Rush (02.12.2026, 0.4.3) ------------------------
; Built from the user's recording 2026-12-02 21-36-51.mkv (1920x1080, Roblox at y 23):
;  PLAY -> modes menu -> right column card "BOSS RUSH" -> window "Boss Rush" (Start 1325,843, X 1455,236) -> teleport ->
;  arena: ENEMIES LEFT 0 for ~4 s, then 3 bosses one after another in the centre. The boss HP bar is the purple band
;  y 187..209, x ~775..1190 (lost HP turns dark red 55,20,16). ENEMIES LEFT shows 0 between bosses.
;  After the 3rd boss: REWARDS with RETRY (757,795) / LEAVE (1350,795), "Teleporting in 15" - the game leaves by itself.
; Measured on the 4 fps frames: band rows 194..206 (purple or dark red, every 4th px of x 800..1160) >= 0.48 with a boss,
; 0.00 without; rows 176..180 / 216..220 purple <= 0.19 with a boss, 1.00 in the lobby (purple scenery: not a bar).
; ENEMIES LEFT digit (ENEMIES_NUM, red px): "0" = 181..189, "1" = 92..139 - only a second sign, never alone.
; Fight (user): a few steps forward, then 5 4 X Z E R in turn - each only when off cooldown, a pause after each;
; 1 2 3 all the time, no checks. Boss dead = bar gone (1 s) or ENEMIES LEFT 0 -> wait for the next boss, again. 3 bosses.

BR_TITLE_BOX := [400, 205, 420, 60]      ; "Boss Rush" title of the entry window
BR_START := [1325, 843]
BR_CLOSE := [1455, 236]
BR_MENU_COL := [1190, 250, 350, 720]     ; right column of the modes menu (cards change order with events - found by OCR)
BR_MENU_CLOSE := [1497, 201]
BR_RES_BOX := [450, 730, 1150, 120]      ; RETRY / LEAVE (the same results panel as Dimension)

brNoMenu := 0              ; 04.12: menu branch with no menu words in a row (a fight flash) - after 3 the normal 10 min pause
brDue := 0                 ; A_TickCount before which Boss Rush is not entered (no tickets / window failed)
brOff := false             ; Replay off: one run done - no Boss Rush until the next Start
brBoss := false, brDown := 0, brGoneAt := 0, brSeenAt := 0, brWalked := false
brIdx := 1, brNextAt := 0, brTry := 0, brSkip := Map()
brRetries := 0, brCounted := false, brRunAt := 0

BrLoadout() => IsInteger(cfg["brLoadout"]) ? Min(3, Max(1, Integer(cfg["brLoadout"]))) : 2
BossRushReady() => cfg["bossRush"] = "1" && !brOff && A_TickCount >= brDue && !SafeBanned("bossrush")

; the bot window may sit on top for a moment: no key goes anywhere but the game
BrSend(k) {
    if !WinActive(GAME)
        return false
    Send "{" k "}"
    return true
}

; W held in short steps: released the moment the game loses the front
BrWalk(ms) {
    t0 := A_TickCount
    while A_TickCount - t0 < ms && running {
        if !WinActive(GAME)
            break
        Send "{w down}"
        Sleep 50
    }
    Send "{w up}"
}

; the boss HP bar: a band of purple / dark red at y 194..206, nothing purple just above and below it (the lobby is purple everywhere)
BossBarSeen() {
    px := GrabPixels(800, 176, 360, 45)                    ; rows 176..220
    Frac(y, darkToo) {
        n := 0, all := 0, x := 0
        while x < 360 {
            c := NumGet(px, ((y - 176) * 360 + x) * 4, "uint")
            r := c >> 16 & 0xFF, g := c >> 8 & 0xFF, b := c & 0xFF
            if b >= 180 && r >= 120 && r <= 240 && g >= 40 && g <= 170 && b - g > 70
                n++
            else if darkToo && r >= 35 && r <= 90 && g <= 35 && b <= 50 && r > g + 15
                n++
            all++, x += 4
        }
        return n / all
    }
    for y in [194, 198, 202, 206]
        if Frac(y, true) < 0.35
            return false
    for y in [176, 180, 216, 220]
        if Frac(y, false) >= 0.3
            return false
    return true
}

; ENEMIES LEFT shows 0 (the round digit has ~185 red px, the "1" ~135): a second sign only
BrEnemiesZero() {
    b := ENEMIES_NUM, px := GrabPixels(b[1], b[2], b[3], b[4]), n := 0
    Loop b[3] * b[4] {
        c := NumGet(px, (A_Index - 1) * 4, "uint")
        if (c >> 16 & 0xFF) > 180 && (c >> 8 & 0xFF) < 130
            n++
    }
    return n >= 170
}

; a new run (after Start or RETRY): the fight state from zero
BrNewRun() {
    global brBoss, brDown, brGoneAt, brSeenAt, brWalked, brIdx, brNextAt, brTry, brRetries, brCounted, brRunAt
    brBoss := false, brDown := 0, brGoneAt := 0, brSeenAt := 0, brWalked := false
    brIdx := 1, brNextAt := 0, brTry := 0, brSkip.Clear()
    brRetries := 0, brCounted := false, brRunAt := A_TickCount
}

; modes menu is open: the BOSS RUSH card (right column, OCR) -> window -> Start. Returns true when it acted.
BossRushEnter() {
    global brDue, brNoMenu
    SetStatus("Boss Rush: looking for the card")
    Sleep 700                                             ; the menu is still sliding in (Speed Raid: clicks were ignored)
    if BossBarSeen()                                      ; 04.12: a white skill flash in the fight looked like the menu
        return false
    b := BR_MENU_COL, cy := 0, menuText := false
    for ln in OcrRegion(b, true) {
        if RegExMatch(ln[2], "i)BOSS\s*RU") {
            cy := b[2] + ln[1]
            break
        }
        if RegExMatch(ln[2], "i)RAID|DIMENS|INFINI|SPEED|TOWER|MODE")
            menuText := true
    }
    if !cy && !menuText && ++brNoMenu <= 3 {              ; no menu words at all: not the modes menu - no click, no 10 min pause (3 times max)
        Log("  Boss Rush: the menu was not really open - no card search")
        Sleep 1500
        return true
    }
    brNoMenu := 0
    if !cy {
        Log("  modes menu: BOSS RUSH card not found - trying again in 10 min")
        Screenshot("br_menu")
        brDue := A_TickCount + 600000
        ClickXY(BR_MENU_CLOSE[1], BR_MENU_CLOSE[2])
        ParkMouse()
        Sleep 800
        return true
    }
    opened := false
    Loop 2 {
        ClickXY(1360, cy - 45)                            ; the card art above its title
        ParkMouse()
        t0 := A_TickCount
        while !(opened := InStr(OcrRegion(BR_TITLE_BOX), "Boss")) && A_TickCount - t0 < 3000
            Sleep 300
        if opened
            break
        Log("  Boss Rush: window did not open - pressing the card again")
    }
    if !opened {
        Log("  Boss Rush: window did not open - trying again in 10 min")
        Screenshot("br_nowin")
        brDue := A_TickCount + 600000
        ClickXY(BR_MENU_CLOSE[1], BR_MENU_CLOSE[2])
        ParkMouse()
        return true
    }
    info := RegExReplace(OcrRegion([1160, 690, 330, 90]), "\s+", " ")   ; "1 Free Entry Left" + tickets
    Log("Boss Rush: Start (" Trim(info) ")")
    ClickXY(BR_START[1], BR_START[2])
    ParkMouse()
    Sleep 6000
    if running && InStr(OcrRegion(BR_TITLE_BOX), "Boss") {   ; no teleport: no tickets / no free entry (the game says why)
        Log("  Boss Rush: Start did not teleport (no tickets?) - closing, next try in 60 min")
        Screenshot("br_nostart")
        brDue := A_TickCount + 3600000
        ClickXY(BR_CLOSE[1], BR_CLOSE[2])
        ParkMouse()
        Sleep 800
        return true
    }
    SetEntered("bossrush")
    BrNewRun()
    FlushRun()
    AutoReset()
    t0 := A_TickCount                                     ; teleport: the lobby PLAY stays a few seconds - not the lobby any more
    while A_TickCount - t0 < 40000 && running && FindImg("play.png", &px, &py, 1500, 800, 1920, 1060)
        Sleep 500
    Sleep 2000
    return true
}

; results panel: count once, RETRY (Replay on and Boss Rush is still the goal) or LEAVE. Read once a second, only without a boss bar.
BossRushResults() {
    global brRetries, brCounted, brOff, brDue, lastFight, brBoss, brDown, brGoneAt, brWalked, brIdx, brNextAt
    static at := 0, pressAt := 0, up := false
    ; 02.12 live: the 3 bosses died in ~20 s, the fight was not seen without the bar, brBoss stayed true and the results were never read.
    ; Now only a bar on screen right now stops the read.
    if A_TickCount - at < 1000                            ; OCR once a second; between reads the last answer stands (no keys on the results)
        return up
    at := A_TickCount
    if BossBarSeen()
        return up := false
    if EnemiesHud(&ex, &ey, ENEMIES_HOME) && !FindImg("leave.png", &ex, &ey, 1000, 680, 1450, 840, "*110 *TransFF00FF")   ; 04.12 (player: "a lot of delay"): the fight HUD is up - no results, no OCR pause in the fight
        return up := false
    txt := OcrRegion(BR_RES_BOX)
    if !(up := RegExMatch(txt, "i)retry|leave") > 0)
        return false
    ReleaseKeys()
    lastFight := A_TickCount - FIGHT_STICKY               ; not a fight any more
    if !brCounted {
        brCounted := true
        Stat("bossRuns")
        s := (A_TickCount - brRunAt) // 1000
        if brBoss
            brBoss := false, brDown++                     ; the last boss: the results came before its bar was seen gone
        Log("Boss Rush: results (bosses down " brDown ", ~" s // 60 ":" Format("{:02}", Mod(s, 60)) " from Start)")
    }
    if A_TickCount - pressAt < 3000
        return true
    pressAt := A_TickCount
    replay := cfg["brReplay"] = "1" && Target() = "bossrush"
    if replay && brRetries >= 2 {                         ; RETRY pressed twice, results still up: no tickets left
        Log("  Boss Rush: RETRY did nothing twice (no tickets?) - LEAVE, next try in 60 min")
        brDue := A_TickCount + 3600000
        replay := false
    }
    if replay && RegExMatch(txt, "i)retry") {
        brRetries++
        SetStatus("Boss Rush results: pressing RETRY")
        ClickXY(757, 795)
        ; user 02.12: after RETRY the next run loads longer - the old run's "waiting for boss 3" must not go on (no keys before a bar)
        brBoss := false, brDown := 0, brGoneAt := 0, brWalked := false, brIdx := 1, brNextAt := 0, brSkip.Clear()
    } else {
        if cfg["brReplay"] != "1" && !brOff {
            brOff := true
            Log("  Boss Rush: Replay is off - one run done, no Boss Rush until the next Start")
        }
        SetStatus("Boss Rush results: pressing LEAVE")
        ClickXY(1350, 795)
    }
    ParkMouse()
    return true
}

; one tick of the fight: every tick while the run is on or was seen < FIGHT_STICKY ago (02.12 live: without the bar
; ENEMIES LEFT was not matched - the boss deaths must be tracked then too)
BossRushFight(inFight := true) {
    global brBoss, brDown, brGoneAt, brSeenAt, brWalked, brIdx, brNextAt, brTry, brRetries
    if !WinActive(GAME) {
        ReleaseKeys()
        return
    }
    bar := BossBarSeen()
    if brRetries && bar                                   ; RETRY worked: the first boss of a new run
        BrNewRun()
    zero := BrEnemiesZero()
    alive := bar && !(zero && brBoss && A_TickCount - brSeenAt > 3000)   ; 0 under a bar counts only once the boss was up 3 s
    if alive && !brBoss {
        brBoss := true, brSeenAt := A_TickCount, brGoneAt := 0
        Log("Boss Rush: boss " (brDown + 1) " up")
        brIdx := 1, brNextAt := 0, brTry := 0
        if !brWalked && (ms := Min(Num("brWalk", 1000), 5000)) > 0 {   ; only after a real bar: a W hold in the lobby could walk into a portal
            brWalked := true
            SetStatus("Boss Rush: " ms " ms forward")
            BrWalk(ms)
            BrBigSkill()                                  ; user 02.12: W released -> 5 (or 4) at once, not a tick later
            return
        }
    }
    if !alive && brBoss {
        if !brGoneAt
            brGoneAt := A_TickCount
        if zero || A_TickCount - brGoneAt >= 1000 {       ; bar gone 1 s (or ENEMIES LEFT 0): dead
            brBoss := false, brGoneAt := 0, brDown++
            Log("Boss Rush: boss " brDown " down" (zero ? " (ENEMIES LEFT 0)" : " (HP bar gone)"))
        }
    }
    if RespawnScreen() {                                  ; dead: the next character comes, nothing to press
        SetStatus("Boss Rush: death, waiting for respawn")
        return
    }
    if !brBoss {                                          ; user 02.12: no bar - only 1 2 (no big skills until the next boss is up)
        for k in ["1", "2"]
            BrSend(k)
        SetStatus(brDown >= 3 ? "Boss Rush: 3 bosses down, waiting for the results" : "Boss Rush: waiting for boss " (brDown + 1))
        return
    }
    if A_TickCount >= brNextAt && BrBigSkill()            ; a big skill went: its pause starts, no 1 2 3 on top of it this tick
        return
    for k in ["1", "2", "3"]                              ; 1 2 3 all the time while the boss is up
        BrSend(k)
    SetStatus(!brBoss ? (brDown >= 3 ? "Boss Rush: 3 bosses down, waiting for the results" : "Boss Rush: waiting for boss " (brDown + 1))
        : "Boss Rush: boss " (brDown + 1) " - 1 2 3")
}

; the next of 5 4 X Z E R that is off cooldown: pressed until its icon greys (a press during another skill's animation is
; eaten - SpeedOpener), up to 2.5 s, then the pause. Never greyed: skipped 30 s (5: empty slot) or 5 s (the others).
BrBigSkill() {
    global brIdx, brNextAt
    keys := StrSplit(Trim(RegExReplace(cfg["brOrder"], "\s+", " ")), " ")
    Loop keys.Length {
        if brIdx > keys.Length
            brIdx := 1
        k := keys[brIdx]
        brIdx++
        if k = "" || !SKILL_POS.Has(k) || brSkip.Get(k, 0) > A_TickCount || !SkillReady(k)
            continue
        SetStatus("Boss Rush: boss " (brDown + 1) " - " k)
        t0 := A_TickCount, fired := false
        Loop {
            if !BrSend(k)                                 ; the game lost the front: stop here
                return true
            Sleep 250
            if !SkillReady(k) {
                fired := true
                break
            }
        } until A_TickCount - t0 > 1200 || !running       ; 04.12 (player: "a lot of delay"): 2.5 s -> 1.2 s on a skill that does not fire
        if fired {
            FightLog("br " k, "  Boss Rush: " k)
            brNextAt := A_TickCount + Min(Num("brGap", 700), 5000)
        } else {
            skip := k = "5" ? 30000 : 5000
            brSkip[k] := A_TickCount + skip
            Log("  Boss Rush: " k " did not fire in 1.2 s - skipping it " skip // 1000 " s")
        }
        return true
    }
    return false
}
