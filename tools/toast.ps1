# Windows notification for tools\raid_notify.ahk (8 Dec): a real toast (kept in the notification centre), scenario "reminder" so it
# stays on screen until it is dismissed. The tray balloons of AHK's TrayTip vanished after ~5 s and Windows drops them while a
# fullscreen app runs - the user missed two raids with them. Clicking it or "Open Roblox" opens $Launch (a roblox:// link).
param([string]$Title, [string]$Text, [string]$Launch = "roblox://", [string]$Tag = "adraid")
$ErrorActionPreference = "Stop"
[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] > $null
[Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] > $null
$e = { param($s) [System.Security.SecurityElement]::Escape($s) }
$lines = ($Text -split "\|") | ForEach-Object { "<text>" + (& $e $_) + "</text>" }
$xml = @"
<toast scenario="reminder" activationType="protocol" launch="$(& $e $Launch)">
  <visual><binding template="ToastGeneric"><text>$(& $e $Title)</text>$($lines -join '')</binding></visual>
  <actions>
    <action content="Open Roblox" activationType="protocol" arguments="$(& $e $Launch)"/>
    <action content="Dismiss" activationType="system" arguments="dismiss"/>
  </actions>
  <audio src="ms-winsoundevent:Notification.Default"/>
</toast>
"@
$doc = New-Object Windows.Data.Xml.Dom.XmlDocument
$doc.LoadXml($xml)
$toast = [Windows.UI.Notifications.ToastNotification]::new($doc)
$toast.Tag = $Tag; $toast.Group = "adbot"                # the "open" one replaces the "soon" one
# 20 Dec (user: the notification must stay above): High priority puts it on screen over the game, not only in the centre
try { $toast.Priority = [Windows.UI.Notifications.ToastNotificationPriority]::High } catch { }
# Sent as AutoHotkey (Start menu "AutoHotkey Dash"): it is the entry the user can find under Settings > Notifications >
# priority notifications, which lets the reminder through Do not disturb while a game runs (8 Dec: shown in the
# notification centre only, not over the game). Falls back to PowerShell's ID where AutoHotkey's is not registered.
$app = 'AutoHotkey.AutoHotkey'
if (-not (Get-StartApps | Where-Object AppID -eq $app)) { $app = '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe' }
"app=" + $app
$n = [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($app)
"setting=" + $n.Setting                                  # Enabled / DisabledForApplication / DisabledForUser / DisabledByGroupPolicy
$n.Show($toast)
"shown"
