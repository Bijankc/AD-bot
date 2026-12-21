# AD Bot: working notes

AutoHotkey v2 farming bot for the Roblox game **Anime Dimensions Simulator**. It only reads the screen and sends mouse and
keyboard input. Forked from Samogub/AD-bot; `origin` = Bijankc/AD-bot, `upstream` = Samogub. Work on branch
`device-2560x1440-150`. Facts below were observed on this PC in Nov 2026 unless marked otherwise. The game updates, so
check anything that stops matching.

## This PC

- 2560x1440, Windows scale 150% (DPI 144), Windows 11, AutoHotkey v2 at `C:\Program Files\AutoHotkey\v2\AutoHotkey.exe`.
  **From 13 Nov ~18:27 the scale is 100%** (AHK `A_ScreenDPI` 96, Roblox window DPI 96, client 1920x1017 at 0,23, the author's
  layout). The bot follows either. Fixed-size button text is smaller at 100%, so new-font templates exist per scale:
  `auto_on_2.png` = AUTO ON at 100% (63x9 at 706,848), `auto_on_3.png` = at 150%.
- The user sometimes plays on an external monitor. The bot reads the DPI of Roblox's window each tick (`GameGeometry()`).
- The private server link is in `raid.ini` as `serverLink`. `raid.ini` is gitignored; never commit the link. The fork is public.
- `raid.ini` is UTF-16 (IniWrite), so plain `grep` finds nothing in it. Read it with PowerShell `Get-Content`.
- **Fan noise (20 Dec, user hears it at night):** Roblox, not the bot, is the load (131% of a core and ~21% GPU vs the bot's
  14%). Roblox had no frame cap (`FramerateCap -1`) and graphics 10. `raid.ini` `robloxFps=60` (the in-game menu has no 30, user 21 Dec), `robloxQuality=1`:
  `RobloxSettingsApply` writes them into `%LOCALAPPDATA%\Roblox\GlobalBasicSettings_*.xml` before every launch in
  `RestartRoblox` (only while Roblox is closed: it rewrites the file on exit, and on every in-game settings change).
  Log line "Roblox settings set: ...". Low graphics may change what templates see: watch the first raid.
  **21 Dec:** its first version threw ("time > empty string") between closing Roblox and the launch, so Roblox stayed closed
  22:40-08:47 (61 failed restarts, no raids). The call is now in `try`: nothing optional in `RestartRoblox` may stop the
  launch. Test new code by running the real function, not a copy of part of it (`//validate` does not catch runtime errors).

## Game modes

| Mode | When | Length | Notes |
|---|---|---|---|
| Raid (Divine Guardian) | hourly | about 7:50 | Opens at **:45:00 on this user's private server**. The time differs per server. Only one per hour. Observed 100-250 tokens, 24-56 gems. A "2X raid token" banner was showing in the raid world on 7 Nov. |
| Speed Raid | every 30 min, one character each | 1:10-2:30 | Each character can be used once per week; used ones are dimmed. Weekly reset. A run can drag on if the boss is too strong (20+ min once), so `SPEED_MAX` (12 min) restarts Roblox. Observed 10-26 gems, 31-78 tokens. |
| Infinity | between the others | until the team falls or the bot leaves | On the game's Auto a run lasted 31:16 before the team fell. Never ends by itself otherwise. |

Game behaviour worth knowing:

- **Raid picker** (10 Nov, ported from upstream 0.3.5): `raidName` in `raid.ini` picks one of the 9 raids in `RAIDS` (list as of 28 Nov). Every raid
  except Divine is found in the Create list by name (OCR, `PickRaidByName`). As of 10 Nov only Divine has been tested on this server.
  If a raid is missing from the list 3 times, the bot creates Divine Guardian Raid from then on until F1 or another raid
  is picked (`RaidKeyNow`, `raidFallbackFor`; the 3 misses take ~5 min of the raid window; 19 Nov: Infinity Shiro left the game and the old skip farmed nothing all night).
  Only Divine itself missing 3 times still skips the hour's raid.
  21 Nov (user: fall back to Infinity when something fails): a skip before the opening now marks the *coming* raid
  done (`NextRaidKey`; it used to mark the last one, so the bot went back for the raid), PickTarget then picks Infinity,
  and in the raid world with another goal and no fight for 90 s the bot restarts Roblox (`raidWorldAt`).
- **Group Finder entry** (`raidEntry=gf`, user's choice on 10 Nov because grouping with other players deals more damage): `EnterRaidGF` queues
  through the Group Finder tab, as upstream 0.3.5 does. If the bot is not teleported `GF_FALLBACK` (120 s) after the raid opens, or the
  name is missing from the list 3 times, it cancels the queue and creates the raid itself for that hour, **open to others** (Friends Only
  off, short PARTY wait `startDelay`). `GF_TAB_DX` and `GF_BANNER` were measured upstream at 100% and are not yet checked at 150%.
  Fight handling is unchanged (game's Auto, kept on).
- **The raid can only be created in about the first 10 minutes after it opens** (from a code comment).
- **The raid world has no menu route back to the lobby** in the bot's logic, so it restarts Roblox to get out.
  PLAY in the raid world opens the raid list, not the modes menu.
- The private server link can land in the lobby; PLAY there goes to the modes menu (Dimension / Speed Raid / RAID card).
- The RAID card in the modes menu shows "Raid Opens in: MM:SS". The raid-world banner shows "Raid opens in N Minutes N Second".
- **Auto** button (the game's auto-battle) is at 738,852 on the bot's layout. It stays on after a death inside a run and turns
  off after a teleport or new run. So the bot presses it once at the start of each run.
- Infinity's results screen has RETRY / LEAVE and **AUTO RETRY IN 5**: if LEAVE is not pressed in time a new run starts.
- Leaving Infinity early: Esc, R, Enter resets the character until the run ends, then LEAVE on the results screen.
- Loadouts in the Bag: 1 = raid, 2 = Infinity, 3 = Speed Raid (setting `loadouts=1`).

## How the bot decides (`PickTarget`)

Priority is raid > Speed Raid > Infinity. Times below are "raid hour" (`SecOfHour()` = real time minus `raidOfs`, 0 = the raid opens):

- `infStop` 57:30 = leave Infinity (real time :42:30 here). `createFrom` 59:30 = start pressing Create (real :44:30).
- Titan (13-14 Nov): a run goes on until `TITAN_CUT_LEAD` (90 s) before `infStop` (real :41:00); a new run only while it can
  end by then: `TITAN_RETRY_EST` 210 s for RETRY (`titanRetryCheck` set in `TitanResults`), `TITAN_RUN_EST` 290 s from the
  lobby (`RaidSoonSec()`). Before this, "raid soon" cut runs at :36:30, once after 467 s.
  The Group Finder queue takes from about 5 min before opening; LEAVE to queued is about 1 min.
- `RAID_SOON` 360 s: in the lobby this close to `infStop`, go and wait for the raid instead of starting Infinity.
- No Speed Raid is started after `SPEED_LAST_MIN` of the raid hour.
- `raidOfs` is learned by OCR. A changed value is accepted only when two readings agree within 30 s (OCR once read 41:28 as 4:28).

**The game's Auto plays every mode, at the user's explicit request** ("they are better than our macro"): `bossAuto=1` (Raid and
Speed Raid) and `infFullAuto=1` (Infinity). The bot only keeps Auto on. Do not bring back the bot's own skill pressing as a default.
One exception, approved by the user on 28 Nov: `AutoOpener` (upstream 0.4.2) presses 5 (if ready), E R X Z once, 2 s after Auto
turns on in a Raid / Speed Raid fight.

## Files

- `RaidBot.ahk`: main loop (`Tick` → `Step`), goals, menus, restarts, `FindImg`. LF line endings with BOM; many comments are Ukrainian.
- `auto_boss.ahk`: Auto handling, `FightHud`, `LobbyPlay`, `LetterBox`.
- `titan.ahk`: Dimension (Giant / Curse) runs. `watch.ahk` + `tools\watchdog.ahk`: freeze and hang recovery.
  `dimension\giant*\log.txt`: upstream author's recorded runs (replay option).
- `ui.ahk` + `ui_compact.ahk`: HUD 2.0 window, compact skin and hotbar (upstream 0.4.1, ported 14 Nov; `fonts/`, `sfx/`).
  `summary.ahk`: session card after Stop. `RaidBot.ahk shots` draws every page to `shots\ui\*.png` from a hidden window and
  quits: run it on a copy of the repo (`#SingleInstance Force` would replace a running bot).
- `dim_rec.ahk`: recorded Dimensions (`dimName`, `dimension\<name>\log.txt`) and Extreme (`xdim`, today's map in
  `dimension\extreme_<map>\`). They use the Titan goal; `TitanRun` hands them to `DimRecRun`. Giant stays on titan.ahk.
  `tools\Recorder2.ahk` records runs.
- `rewards.ahk`: reward reading. `ocr.ps1`: Windows OCR server.
- `tools\raid_notify.ahk` (8 Dec, user: join raids by hand while working, not AFK farming): clock-only reminder, no screen
  reading or input. **Windows notifications only** (user: no popup, no alarm sound), sent by `tools\toast.ps1` as real toasts with the "reminder" scenario (stay until dismissed, kept in the notification centre, "Open Roblox" button = the `roblox://` server link), sent under AutoHotkey's app ID `AutoHotkey.AutoHotkey` ("AutoHotkey Dash": the entry the user can make a priority notification so it shows during games; PowerShell was not in that list). AHK `TrayTip` balloons were missed twice (gone in ~5 s, dropped while fullscreen). Log: `tools\raid_notify.log` with SHQueryUserNotificationState. Sent `[notify] lead` s (default 180) before
  the opening and at the opening (create window 10 min); clicking one opens the server link. 14:45 on 8 Dec it fired but went unseen as a popup on the other monitor. Uses `raidOfs`, silent
  while heartbeat.txt says the bot is farming. Started by RaidBot.ahk on load (`NotifierStart`); notifies only while the bot is open
  and not farming. **20 Dec:** its 10:48 toast (sent 6 s before F1) held the focus after a Roblox restart ("New notification",
  ShellExperienceHost) and the bot waited 6 h, one raid that day. Now: no send in the notifier's first 30 s, the heartbeat is
  checked again 3 s before sending, the toast has High priority (user: must stay above the game), and `Tick` takes the focus
  back from any notification after `NOTIF_FOCUS_WAIT` (60 s; `NotifFocusTake`: AttachThreadInput + Alt tap +
  SetForegroundWindow, then Esc on the popup). Closes itself 30 s after no RaidBot.ahk window is left. Tray: Test, Pause 2 h, Exit. `raid_notify.ahk test` sends a test notification.
- `device_check.ahk`: checks the window and image match, writes `device_check.txt` and `shots\device_check.png`.
- `img/`: templates. `shots/`: screenshots named by time and reason, the first thing to look at when debugging.
- `raid.log`: live log, lines start `dd.MM HH:mm:ss.mmm`. Older days go to `logs/`. Daily totals are in `raid.ini` `[stats]`.

## Screen and DPI rules (the source of most bugs)

- Everything is matched against the top-left 1920x1080 (`SCR_W`, `SCR_H`), never `A_ScreenWidth`.
- Roblox is per-monitor DPI aware. Its top bar grows with the scale (58 px → 87 px) and the game sizes its UI from client height
  minus the top bar. So the client is 1920x(1017+extra) at y = 23-extra: **1920x1046 at (0,-6) at 150%**. The title bar above the
  screen is deliberate.
- Fixed-size button text is enlarged at 150%, so some templates need a screen-specific version. `FindImg` tries `name.png`, then
  `name_2.png`, then `name_3.png`, then `name_4.png` (upstream's pictures whose names ours already use). Cut new ones from a `shots/` screenshot at the position the author's template sat, so click
  offsets still work. `*40` tolerance, FF00FF = transparent. ImageSearch returns the first hit in scan order.
- `Gui -DPIScale`, and `WinGetPos` rather than `Gui.GetPos`, which returns DPI-divided sizes.

## Hard-won fixes: do not undo

- **White flashes and bright floors** matched PLAY and the AUTO letters, giving false "lobby" and LEAVE mid-fight. Hence `FightHud`
  (AUTO letters plus non-white pixels around them), `LobbyPlay` (PLAY without HUD on 3 ticks in a row) and tight `LetterBox` search boxes.
- **13 Nov: AUTO redrawn in a bolder font** (update note "Auto is now available in Raids and Speed Raids!"). Neither template
  matched, so 7 raids overnight (12-13 Nov) ran with Auto off: the character stood still, no gems or tokens, no log line. New
  `auto_off_3.png` (48x12 at 714,840) and `auto_on_3.png` (67x10 at **704,841**, wider than before) hold only the white letter
  pixels. `AutoMissingCheck` now logs a WARNING and screenshots `auto_missing` when no Auto button is seen 25 s into a run.
- **Titan watchdog (13 Nov):** overnight every Titan run timed out (F rank, "Damage: 1296"): the 8 enemies on the bridge never
  came down, and Roblox restarts did not help. The next day it worked again with the same code. Results without "Best Time/PITY"
  count as failed; 3 in a row bench Titan for 60 min and Infinity runs instead (`TitanBenched`).
  Cause found the same day: some runs end leg 2 (D) against the wall short of the stairs up to the bridge (leg 1's fight
  pushes the character), and the 8 on the bridge never come. Cleared runs show 13 at leg 3. Now: still 8 after leg 2 = a step
  W 1200 + D 2500 (rescued the first run it was tried on, 16:10); still 8 at legs 1-4, or 8+ after leg 4 with no kill at leg 4 (14 Nov: 11, 11,
  then 8 for 10 min; cleared runs end leg 4 on 7 or fewer) = a dead run, ended at once (counted apart: `TITAN_DEAD_MAX` 6 in a row benches, not 3) with
  Hardcore resets (`TitanEndRun`) and RETRY. A run is also ended when the raid becomes the goal (13 Nov 15:36: RETRY 22 s
  before "raid soon", a 10 min failed run, the Group Finder queue was missed). The watchdog variables live in
  RaidBot.ahk before the `#Include` lines, because ui.ahk calls `Target()` while it loads.
- **AUTO letters:** OFF at 714,840, ON at 706,842 (before 13 Nov; see above). OFF diamond can be dark as well as red. Never treat ON as off, or a click turns Auto off.
- **Focus:** if another window is in front, Windows blocks focus stealing and the bot would read and click that window (missed the
  11:45 raid on 7 Nov). Roblox is always-on-top while running, cleared in `Stop`; while it is not active the bot waits.
- **Not Responding** (10 Nov): Windows covers a hung Roblox with a ghost window owned by dwm.exe, so the focus check above
  would wait forever. `Tick` checks `IsHungAppWindow` first and restarts Roblox after `HUNG_MAX` (60 s), or `HUNG_RAID` (20 s) in a
  raid fight. The raid is lost anyway, and the user's rule is to leave at once and start a new one.
  `raidDoneKey` is set when a raid fight *starts*, so `RestartRoblox` clears it for a raid cut off within `RAID_WINDOW`
  (10 min); the bot then creates a new raid (in Group Finder mode it falls back to Create, since the raid is already open).
  **The game allows one raid an hour, and a raid can finish before minute 10**: no retry once `raidEndSeen` (end screen or
  rewards) is set, and at most one retry per raid hour (`raidRetryHour`).
- **Restarts never open the browser** (28 Nov, user): `serverLink` is launched as `ProtoLink()` (`roblox://navigation/share_links`),
  which the Roblox app opens itself. The https link had opened a Brave tab on every restart. Only the Sign In fallback still
  uses roblox.com, and `CloseRobloxTab()` closes that tab (Ctrl+W on a browser window titled "...Roblox...") once the game opens.
- **Preventive restart:** Roblox froze after 3.5 h mid-raid. In the lobby, 7-50 min into the raid hour (was 10; the RETRY loop only visits the lobby at about minute 8), a Roblox running
  `ROBLOX_MAX_AGE` (120 min) or longer is restarted (`RobloxAgeMin` reads the process start time through WMI).
- **Group Finder queue:** pressing Easy closes the Join/Create window, and an open window dims the queue banner so OCR reads
  nothing. While queued the bot must not press PLAY (`GfWaiting`). Reopening the window and clicking Easy again restarted the queue (10 Nov).
  When the raid opens, the banner changes to "Group found! / 8/8 Starting..." with no CANCEL or Time, and the teleport follows
  about 20 s later. `GfBannerShown` accepts both forms. A click 5:48 before opening gave no queue, while 4:02 before worked.
  A Halloween group teleport worked on 10 Nov (16:45).
- **Halloween Raid, 10 Nov 16:45:** the AUTO click never turned Auto on (3 clicks every 30 s for 7 min). The character stood
  still, the in-fight counter reached 4, and there were 5 deaths. The same click worked first time in a Divine Group Finder raid
  at 17:46. Cause (found 10 Nov 19:55): the group teleport came while the bot was searching the Group Finder list, and
  `ListWheel("Up", 80)` zoomed the arena camera into first person, which locks the cursor at the centre, so AUTO clicks missed.
  Auto works by hand there (user). Fix: `ListWheel` and `PickRaidByName` stop when `FightHud()` shows, and `AutoEnsure` scrolls
  the camera out after 3 failed clicks. **Never send the mouse wheel in a fight.**
  Divine through Group Finder: Rewards 62 in 6:37 (solo 60 in 7:53). Gems and tokens were not read from the group raid's results.
- The `menuOk` guard: mode cards count only while PLAY is dimmed, otherwise the lobby false-matches them.
- **Raid Create window taken for a run (13-19 Dec, 12 raids lost, ~2 a day):** at :44 the raid's Create window opens about
  a minute after leaving Infinity, so `realFightAt` < 3 min and `RunButtonSeen` trusted the AUTO colours; the white "Friends
  Only" on the dark panel read as OFF -> "raid: Auto, waiting for the end", Auto clicks until :57, restart "raid time is over
  and the bot is in the Create window". Fix 20 Dec: `create_final.png` on screen (box 600,500-1700,1080) = not a run.
  Grep that restart line to confirm it is gone.
- **Battery Saver screen (game update 20 Dec):** about 90 s into a run on Auto the game covers it with a black screen ("Battery
  Saver", RAID TIME LEFT, AUTO RUNNING, "Tap anywhere to return to battle"); the run goes on behind it. The bot took it for
  the end: 17 Infinity runs and 2 raids cut at ~1:30, then Safe mode restarts. 21 Dec: `SaverTap` (first check in `Step`,
  from upstream 0.4.6j `BatterySaver`) taps it away, keeps `autoSeen` / `autoBtnAt` / `lastFight` fresh, restarts Roblox after
  15 taps without effect. Checked on 100 saved shots (17 of 17, no false hit). Idea, not built: leave it up for a quiet fan.
- **12 Nov: text drawn slightly differently** (game or Roblox update). Letter edges shifted by sub-pixels: `create_tab`,
  `create_final` and `start` stopped matching (stuck on "screen not recognised" at the Dimension Join window), and the Titan
  `EnemiesSig` prints changed ("11" was 30,15,30,23,12, now 38,16,31,24,13), so every count read "?" and Hardcore lives went
  on resets. Fixes: `*_3.png` templates keep only pixels both renders agree on (edges FF00FF), and `TitanCount` OCRs an unknown
  print (`ocr.ps1 -Red`) and remembers it for the session; the log line "count N read by OCR - signature ..." gives pairs
  for `TITAN_COUNTS`. The Dimension window now opens on the **Join** tab (public dimension lobbies listed).
- **Raid rewards not read (12-13 Nov):** the "RAID RESULTS" title stopped matching after the 12 Nov text change and the
  game's damage leaderboard (People / Damage / Level, top right) covers the token card's right edge. `raid_results_3.png`
  (white letter pixels only) and `raid_token_icon_3.png` (right 16 columns transparent) fix it at 150%; the reward icons are
  also looked for directly once AUTO has been gone 2 s (any scale). Card order changes (a ticket card can come first).
  A Group Finder raid teleports back to the lobby by itself after its results (no Roblox restart). Its results are a
  different screen (RAID RESULTS panel left with a damage ranking, small reward cards at about 1266,327, about 8 s on screen):
  `RewardCards` (*40) misses them, the direct `raid_gem_icon` read (*110) finds them. `infLootDone` is reset when a raid fight
  starts (14 Nov): it was only reset by pressing Start, which a Group Finder raid never does, so after a bot restart no
  raid rewards were read.
- **Titan gems** are read from the results' gem card (`card_gem.png` at *110), stats `titanGems` / `titanCleared`.
- **Titan stop wait** (13 Nov evening, experiment): legs 1-10 wait `titanSteady` (raid.ini, default 8000 ms) of unchanged
  count instead of 12 s, from 52 cleared runs (counts settle in a median 0.5-4.9 s). Revert with `titanSteady=12000`.
- **Night failures follow Roblox's age** (14 Nov): from about 02:55, 3.5 h after Roblox started, leg 2 ended on 8 (against
  the wall short of the stairs) in most runs, as on 13 Nov 04:00-08:00. After the 04:10 restart every run cleared again. The
  preventive 2 h restart had never fired (window now from minute 7), and 2 failed or dead runs in a row restart a Roblox that
  has run 60+ min (`TitanResults`).
- **Night leg-2 deaths: unsolved** (13 Nov 04:00-08:00, 14 Nov from 03:00). Leg 2's D ends against a wall with the bridge group
  (8) out of reach, while the same route clears all day. Tried on 14 Nov, none fixed it: Roblox restart (helped ~4 runs once,
  not the second time), a new Dimension instead of RETRY, `titanLeg1Extra` +250..+1000 (the same value passes some runs and
  fails others; +1000 overshoots into the tunnel), timing leg 1 from the first movement (`TITAN_LEG1_MOVE`, always 360-390 ms,
  so no freeze), a count-driven stairs search (`TITAN_STAIRS_SEARCH`: reached the group off the route, then 10:00 timeouts).
  Also tried later on 14 Nov, still dead: leg 1 -500 ms, legs 1-2 with skill 2 only (`titanLeg12Skills`), daylight (09:57-10:33
  every run). A 10:33 shot had the character against the right wall still near the start (lamp post in view), so leg 1 barely
  moved; other shots had it short, long or right with the same timing. Suspects: a game update to the map, or the giants'
  knockback at the leg-1 stop. Likely fix: record legs 1-2 (or the whole route) again with the user's character.
  User (watching): leg 1 goes too far ahead and leg 2 bumps the wall.
  **Lead (14 Nov 11:30):** it cleared again at once (13 of 13, leg 2 now ends on 4) after the user moved the game to the
  external monitor (100%, 1920x1017) at 10:36. At night the user closes the laptop lid (game on the laptop's 150% layout,
  no monitor, the light keeps them awake). **Correction (user):** the lid was closed all night, and runs cleared with it
  closed from 23:30 to 02:55, so "display off" alone does not explain it. Still open: the 150% layout vs 100%, or something
  that changes over the night (the failures began about 3.5 h after Roblox started, but restarts did not help). Test that
  separates them: a daytime run on the laptop screen at 150%. `watch.ahk` logs "display on/dimmed/off"
  (GUID_CONSOLE_DISPLAY_STATE) to line up with the runs. What helps now: dead runs end at once (leg 2 on 8,
  8/9 twice, any count but 12/13/0/1 three stops running, 8+ with no kill at leg 4), cost about 1:20 each.
- **Titan fast stops** (13 Nov night): `TITAN_LEG_TARGET` holds the count each Giant stop ends with in 62 cleared runs
  (leg 1 ≤8, 2 ≤2, 3 ≥12 = next wave, 4 ≤7, 6 ≥12 (no leg 5: its count reads 0 before the boss shows), 7 ≤11, 8 ≥12, 9 ≤10, 10 ≤5). Reached and held 1.2 s with no boss bar = move on
  (log "..., target <=8"). Legs 11-12 (`"boss"`): 1 left and the boss HP unchanged `TITAN_BOSS_IDLE` (4 s) or no bar = move on; a falling HP keeps
  the stop. Other targets count only after the stop changed the count (not on arrival). Runs went from 4:15 to 2:53-3:01. Off with `titanFastStops=0`.
- **Author's run replay does not fit this character** (13 Nov 23:25): upstream's `giant3` recording (`titanMethod=replay`)
  ended at 43 s in the canal tunnel with 8 left; the author's skills move the character differently. Kept as an option, default
  `titanMethod=route`. A replay only works when recorded with the same character.
- **Titan results screen lasts a few seconds** (14 Nov): "Teleporting in N" runs from the moment it shows, and **RETRY
  teleports at once** (nothing can be read after it). The results are found by OCR when the red count is dimmed *or* the light
  RETRY/LEAVE panels show (`TitanResultPanels`), and the OCR box is [600,700,900,110] with LEAVE *or* "want to retry": the old
  box began inside the R of RETRY and read LEAVE as "7L..." on 4 of 7 saved screens (results missed, lobby, ~50 s lost).
  `TitanResults` waits 1.2 s, saves the text and gem number to files, presses RETRY/LEAVE, then OCRs the files (`OcrFile`).
- **Freeze watch and watchdog** (`watch.ahk`, `tools\watchdog.ahk`, ported from upstream 0.4.0): the game picture unchanged
  3 min restarts Roblox (not while queued in Group Finder); one Tick step over 20 min restarts the bot; the watchdog process
  restarts a dead or blocked bot (heartbeat.txt older than 2 min), at most 3 times an hour. F2 / exit write "stopped" so it ends.
- **Raid clock dropped digit:** OCR read "22:02" as "2:02" twice in 1.5 s and moved the raid to :24:57. A one-digit-minute
  reading never moves the clock now. In the raid world the Create list holds raids only: titan goal there with no Dimension
  found for 75 s restarts Roblox.

## Upstream 0.4.5a-0.4.6i check (20 Dec, not yet run live)

No new raids or modes upstream since 8 Dec (game note: the 8 Dec dash change can throw off recorded Dimension runs).
Ported: Speed Raid "no free characters" retries in 3 h on the first miss (0.4.6f, `noFree`), and the PLAY miss cache
(0.4.6, `PlayImg`: a miss kept 0.6 s; every lobby-box PLAY search goes through it). Already covered here: wrong Dimension
card (`TitanCreate`), Infinity Create window as a fight (`RunButtonSeen` colours only in a run), stale Group Finder queue
(`GF_FALLBACK`); our snowflake template reads (kept, not upstream's). **Not ported on purpose:** the "gate terminal"
(`tools\gate_term.ahk`, hidden SIGNAL button after 50 h counted by the author's server; downloads and installs the author's
"Arifureta" program with a licence key from `arifureta-license.adbot-stats.workers.dev`, then closes the bot), the stats
upload and bot counter, subscribe check, Help reports, perf log line. This fork makes no network calls.

## Christmas Update and upstream 0.4.3-0.4.5 hotfixes (8 Dec, not yet run live)

- Game update 7 Dec 22:00: **Christmas 2026 Raid** (`xmas26`, user's `raidName` from 8 Dec) and **Christmas 2021 Raid** (`xmas21`),
  LIMITED, LVL 15+, by name in Create and Group Finder. Xmas 26 gives **tokens + snowflakes, no gem card**. Upstream's
  video-code lock (`GATE_HASH`) is not ported. Divine kept working through the update (night 7-8 Dec: 10 raids read).
- Rewards: `ReadLoot` looks for the LOOT icons in `LOOT_BOX` [800,300,1700,560] (was 1200-1620) with `*110 *TransFF00FF`
  (without Trans the FF00FF pixels of `raid_snow_icon` / `raid_token_icon_3` could never match), stops once the missing
  cards have not shown for 2 looks, and `LootTaken` keeps one card from being read as two rewards. Stat `snow`.
  `raid_results_l` (left half of the title; an "Auto sold" toast covers the right) plus our `_2`/`_3` crops. The direct icon
  read after AUTO is gone also takes the token / snowflake icon. `RaidEndArm` saves 3 more `raid_end_more` shots when nothing
  was read: cut 150% templates from them if the Christmas cards are missed.
  Checked on the 8 Dec 07:53 Group Finder shot: gem / token found at the old spots, snowflake no false match.
- Stability (upstream 5-6 Dec): Reconnect window OCR every 30 s in `Tick` (bot windows hidden for it, `OwnHideOver`),
  `DeathWait` (same death 3 min = restart), `RunButtonSeen` PLAY + AUTO = lobby after 15 s (after results / colours only)
  or 2 min (`runEndAt`), `NoProgress` (25 min with no fight and no finished run = restart, `progressAt`), freeze watch skips
  the bot's own windows, Boss Rush loading after RETRY. Not ported: `GameOverBrowser` (restarts no longer open a browser),
  the `dimRunAt` fix (no such code here), Subscribe card, video, music, stats upload, Silver theme, Recorder 0.4.4.

## Ported from upstream 0.4.3 hotfixes (5 Dec, not yet run live)

- **ENEMIES LEFT by colour** (`EnemiesHud` / `EnemiesByColour`): after the game update of 3 Dec the picture still matched here but
  `BorderOk` rejected it ("matched a blob of letter colour": 0 a day before, 81 / 180 / 290 on 3-5 Dec). The colour check
  (red px inside the diamond) read fights 363-416 red, lobby 113, menus 0 on our 150% and 100% shots. Our Recorder has no
  ENEMIES LEFT start, so upstream's Recorder part does not apply.
- Raid list: Shinobi Beast Raid added; Halloween Raid, Tengu Raid and Halloween Dimension hidden (`RAIDS_READY`, `DIMS_OFF`).
- **Boss Rush** (`boss_rush.ahk`, Modes > Boss Rush tab, `bossRush=0` by default): after Speed Raid, before Titan / Infinity.
  Upstream plays it with the bot's own skill presses (5 4 X Z E R + 1 2 3), not the game's Auto. Coordinates are upstream's
  (100%, the same game area as ours); untested here.
- **Speed Raid chat window** (5 Dec, ours): Roblox's chat window (Here / Global / Friends) at the bottom left covered the only free
  card from 03:00; the click fell on the card's top border and 4 Starts failed (then 6 h off). `ChatPanelClose` closes it with
  the top-bar chat button (138,57 at 100%, 207,45 at 150%); if it stays, `SpeedScan` keeps out of it and clicks cut-off
  cards in their visible part. Fail lines now log the click point.

## Ported from upstream 0.4.2 / 0.4.3 (28 Nov, not yet run live)

Raid list: Tengu, Esper, Combat Giant added; Infinity Shiro, One Hero 100, Saiya UI, Cursed Sage removed (left the game; an
old `raidName` falls back to Divine). Stability: `AutoWatch` (150 ms timer, presses Auto on the OFF picture once a raid / Speed
Raid fight is seen; `autoBusy` keeps one `AutoEnsure` at a time), failed teleport to the raid world (modes window still open
6 s after the click = Esc and retry), anti-AFK 1 px mouse nudge every 8 min in Infinity on Auto (idle kick, error 278),
lost connection checked when Infinity ends, `dimWinAt` (raid time with the Dimension window open = close it, not queue in it).
`AutoOpener` ported too (user, 28 Nov). Upstream has no new recordings: its `dimension/giant/log.txt` is our `giant3`
(the user keeps our Giant as it is). Not ported on purpose: Dimension Group Finder, What's new card,
quests, ZIP check, webhook cards, recorded-route fixes (our Dimensions are titan.ahk / dim_rec.ahk). Already covered here:
RAID_SOON (no Infinity just before the raid), the white-letter check in `AutoBtnByColour`, the lobby wings guard.

## Ported from upstream 0.4.1 (14 Nov, one commit each, not yet run live)

Loudout spelling; only-LEAVE Dimension results (`TitanOnlyLeave`); AUTO colour check and run guards (`RunButtonSeen`: no lobby,
menu, Esc or unknown-screen restart while the AUTO button shows; strict colours, since the level rule alone hit Titan skill
effects twice on 96 shots); Safe mode (`SafeRun`: the 3rd problem of a mode in 2 h pauses it, Titan through `titanBenchUntil`);
Recorder 2.0; recorded Dimensions / Extreme; HUD 2.0. Not ported on purpose: the anonymous counter, UPDATE, webhook, music,
`raid_every.ahk` (our raid clock is `raidOfs`; the UI uses shims `RaidHour`/`RaidKey`/`RaidHourOk`), `infRunMin`. Upstream
later found LEAVE never clears the only-LEAVE screen (0 of 32) and restarts at once; we still press LEAVE first (user's spec).

**First live test (14 Nov 14:41-15:40):** raid through Group Finder fine (Auto on in 2 s, 220 tokens / 65 gems read).
Extreme entry fine (window text "Run 2 today • 100% rewards"). Plain replays drifted: Extreme Titan 3 of 3 failed (stuck at a
pillar, boss untouched), Death 2 of 2 (reached the boss once, 483M/550M left; a death at 151 s was caught). Death's Create window
("Friends Only" text on a dark panel) passed the AUTO colour check: colours alone now count only during a run. Since then:
Extreme on the Titan map plays the titan.ahk Giant route (`DimXTitan`, lives, 15 min, boss idle 10 s: the boss is tankier and
knocks the character back, user), a finisher after recordings (`DimFinish`), and fight checkpoints (Recorder `cnt` rows,
`DimCheckpoints`/`DimCheckpoint`). Death has only Nightmare. Recordings made before 14 Nov 16:00 have no checkpoints.
Evening 14 Nov (parked by the user for weekend token farming; settings back to Giant + raids): re-recorded Death and Extreme
Titan with counts (32 / 20 checkpoints). Death replay reached 191 s of 371 with checkpoints holding it in step, then 3 enemies
out of reach (steps added since, untested). The wall climb was Shift Lock: recordings can start with it on - `DimShiftStart`
infers it (longest stretch between Shift presses = the run, Shift Lock on), `; shiftlock 1|0` overrides. Extreme Titan route:
boss reached and killed at leg 6 once (wait at the 2nd boss check, A/W/S steps), then 2 enemies were left from leg 9 (a search
there was planned, not built). Boss HP reads as `687.50M` (`TitanBossHpRead`). A recording with `cnt` rows replaces the route.
Test scripts: always `//ErrorStdOut`, `#Warn All, Off` and `#NoTrayIcon`, written with the Write tool (shell quoting broke
backslashes once), so no dialog ever pops up on the user's screen.

## Operating it

- Start: open Roblox, wait in the lobby, run `RaidBot.ahk`. **F1** start, **F2** stop, **F3** reload. The user must press F2 before using the PC.
- Restart from a shell (replaces the running copy, leaves Roblox alone):
  `Start-Process "C:\Program Files\AutoHotkey\v2\AutoHotkey.exe" -ArgumentList '"RaidBot.ahk"','start' -WorkingDirectory <repo>`
- Syntax check: `"/c/Program Files/AutoHotkey/v2/AutoHotkey.exe" //ErrorStdOut //validate RaidBot.ahk` from Git Bash.
- Keep live template tests to a small region: a full-screen ImageSearch with several templates takes over a minute.
- Do not close or disturb Roblox while the user is playing manually.
- Useful log grep: `restarting Roblox|ERROR|WARNING|ended by itself|pressing LEAVE|not recognised for|tokens|gems|raid clock`.
  "waiting (screen not recognised)" for a moment during loading is normal.
- Some harmless oddities: "matched a blob of letter colour", and "scroll bar not found - scrolling with the mouse wheel" in Speed Raid.

## Titan farming (`titan.ahk`, added 8 Nov)

- "Titan" = **Giant Dimension** in the Dimension list. Settings in `raid.ini` `[raid]`: `titan=1`, `titanDiff=Easy|Hard|Nightmare`, `titanHard=1` (Hardcore: 3 lives, Esc-R-Enter costs one, **never click REVIVE: 50 gems**). Takes Infinity's slot in `PickTarget`. Uses loadout 2.
- **The route must run to the end.** `TITAN_LEGS` is walked with Shift Lock on (skills otherwise turn the character and bend the route), stopping after each leg until the enemy count is steady for 12 s (the game spawns late). The boss bar appears at leg 5 of 17, the boss dies around leg 6, the next stage appears on the same spot and the later legs lead on through it. Cutting the route short at the bar caused the earlier stuck runs and wasted lives.
- **Dimensions have no AUTO button**, so the bot plays them: opening legs from `Guts4.txt`, then reset (Esc-R-Enter) and walk-and-attack steps. The game moves the respawn point forward as the run progresses.
- Stages: waves down to one big titan near the canal, then 9-13 more, 5 at the top of the stairs, boss with a purple HP bar (Plated Giant; Monstrous Giant on Easy), then more stages.
- Observed: Easy A rank 6:58, 10 gems, 2 auto-sold cards. Nightmare Hardcore with the full route: S rank 4:45, 11 gems, 3 cards (+1,920 gold); best 4:38; a final boss can stretch a run to 7:30. Titan rewards show no raid tokens directly: its **accessories sell for raid tokens** (user, 8 Nov).
- `TITAN_COUNTS` maps `EnemiesSig` to the number on screen (12 and 13 share a print). 0 held for `TITAN_ZERO_WAIT` ends a stop early; the next wave came about 4 s after a 0 once. A reset is only spent after `TitanClear` finds enemies left and not coming.
- No basic attacks on the route, and `TitanRevive` blocks clicks and Enter while the Revive screen shows.
- The basic attack clicks at the mouse position. Parked on the title bar it double-clicks and maximizes Roblox, so `TitanMouse` keeps it over the game.
- `TitanHud` tests for the neutral grey Time diamond; dimmed menus are darker or tinted. The distance pill overlaps the boss name and cannot be read, so full boss HP means "not in reach yet".
- RETRY works (8 Nov), and LEAVE is pressed when the raid is next. Results are found by OCR while the red count is dimmed; `leave.png` is Infinity's picture and does not match here. The results screen can still be missed, then the game teleports to the lobby and the bot re-enters from there.