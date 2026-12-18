# Services Catalogue

About 100 QML singletons hold the state and system work that UI should not own. `services/qmldir` registers the eager ones and `services/deferred/qmldir` the ones loaded after the first frame (see [Runtime and Boot](RUNTIME.md)). Modules use them by name.

Before you change a service, find its consumers and prefer additive changes:

```bash
grep -r "ServiceName\." modules/ services/
```

## IPC targets

Only a service with an `IpcHandler` answers `inir <target> <function>`. Some handlers live outside `services/`: `customWidgets` is in `shell.qml`. To list every target:

```bash
grep -rl IpcHandler --include=*.qml . | xargs grep -oP 'target:\s*"\K[^"]+'
```

A new target carries a `///` comment right above its `IpcHandler` (what it is for; a ```kdl block in it becomes its example) and one above each function. The [IPC](IPC.md) page, `inir help` and tab completion are built from those comments:

```qml
/// Volume and mute control.
IpcHandler {
    target: "audio"

    /// Toggle speaker mute
    function mute(): void { root.toggleMute() }
}
```

## Compositor and windows

| Service | Purpose | IPC |
|---|---|---|
| `NiriService` | Shared output, workspace, window and layout model for Niri, Umbriel, Rin and Hyprland | `keyboard` |
| `NiriKeybinds` | Reads Niri, Umbriel and Rin keybinds; lists Hyprland’s live keybinds from `j/binds` without editing Lua | |
| `CompositorService` | Selects the compositor backend from the socket environment | |
| `CompositorConfig` | What Settings reads and changes in the compositor: screens, layout, windows, input; Hyprland's through `CompositorHyprland` (`config.d/95-settings.lua`, `hyprctl reload`) | |
| `ShellLayoutController` | Where the active family keeps its bar, dock and sidebars, and the room they take; each family answers through its `layout` part | |
| `ShellEditSession` | Edit mode for moving shell pieces to the edges | `shellLayout` |
| `MinimizedWindows` | Minimised windows, moved to a separate workspace | `minimize` |
| `TaskbarApps`, `WindowPreviewService` | Dock and taskbar apps; window previews | |

## Desktop and widgets

| Service | Purpose | IPC |
|---|---|---|
| `DesktopItems`, `DesktopArrange`, `DesktopEditStage`, `DesktopEditHistory`, `DesktopPresets`, `DesktopWidgetLayout` | Desktop edit mode | |
| `DesktopWidgetStacks` | Widgets stacked in one spot, rotating or paging | `widgetStacks` |
| `CustomWidgets` | User widgets: scan, create, remove | `customWidgets` (in `shell.qml`) |
| `WidgetPowerManager` | Pauses widget rendering in game mode, fullscreen, present, edit | `widgetpower` |
| `LivePins` | A window, or a part of it, kept on screen live. Niri and Umbriel, through qs-rs | `livePins` |

## Audio, media and network

| Service | Purpose | IPC |
|---|---|---|
| `Audio` | PipeWire devices, volume, mute, per-app mixer | `audio` |
| `MprisController` | MPRIS players, grace period between tracks | `mpris` |
| `YtMusic` | YouTube Music through mpv and yt-dlp | `ytmusic` |
| `InnerTube`, `MpvIpc`, `CavaService` (deferred) | Browsing via `inir-accel innertube`; mpv JSON socket; shared cava | |
| `Network` | NetworkManager through `nmcli` | `network` |
| `Vpn` | OpenVPN, WireGuard, IPsec and Tailscale | `vpn` |
| `BluetoothStatus` | Adapter and devices through `Quickshell.Bluetooth` | `bluetooth` |
| `DeviceEvents` | Devices plugged in, connected or lost, one event at a time | `connections` |
| `Privacy` | Microphone and screen sharing, from PipeWire links | `privacy` |

## Power and hardware

| Service | Purpose | IPC |
|---|---|---|
| `Idle` | swayidle timeouts. `idle.onBattery.enable` adds shorter ones | |
| `Battery` | UPower: charge, state, charge limit | `battery` |
| `Brightness` | `brightnessctl` for laptops, `ddcutil` for external monitors | `brightness` |
| `PowerProfilePersistence` | Restores the power profile at startup, when a power profiles daemon is running | |
| `GameMode` | Fullscreen detection, automatic or manual | `gamemode` |
| `GamePerformanceService` | Focused game detection, optional MangoHud CSV | |
| `ResourceUsage` | CPU, RAM, GPU, temperature, disk. Stops after `resources.autoStopDelay` | |
| `ScreenTime` | Focused-app usage, only with `screenTime.enable` | |
| `MemoryPressureService` | Watches the JS heap (Qt V4 memfd leak), offers a restart | `memory` |

## Theming and appearance

| Service | Purpose | IPC |
|---|---|---|
| `ThemeService` | Applies presets, regenerates from the wallpaper | `globalStyle`, `colorMode` |
| `MaterialThemeLoader` | Loads `colors.json` into Material 3 tokens, syncs SDDM | `loginScreen` |
| `Lume` | Keeps content readable over whatever is behind it | |
| `WallpaperLuma` | Brightness and unevenness of the wallpaper under a rect | |
| `Wallpapers`, `WallpaperListener` | Selection, per-monitor and backdrop resolution | |
| `AwwwBackend` | awww animated wallpaper daemon | |
| `IconThemeService`, `FontSyncService` | Icon and font sync to GTK, KDE and Qt | |
| `NiriAnimationPresets` | Presets matched to `config.d/60-animations.kdl` | `niriAnimations` |
| `GowallService` (deferred) | Palette extraction with gowall | |

`ThemePresets` is not a service. It lives in `modules/common/ThemePresets.qml`: 49 presets and Auto.

## Data and storage

| Service | Purpose | IPC |
|---|---|---|
| `Notifications` | Storage, popups, grouping, do not disturb | `notifications` |
| `LiveActivities` | Notifications with progress, shown as activities | |
| `Cliphist` (deferred) | Clipboard history | `cliphistService` |
| `Shelf` (deferred) | Recent clips, screenshots and dropped files | |
| `Events`, `CalendarSync` | Local events in JSON; ICS feeds through `curl` | |
| `Weather` | [NMC weather priority](#nmc-weather-priority) for configured stations, with wttr.in and Open-Meteo filling gaps | |
| `WorldClock` | Timezones for the world clock widgets | |
| `Todo`, `Notepad` | Todo list with JSON and markdown sync; plain notes | |
| `KeyringStorage` (deferred) | API keys in GNOME Keyring, through `secret-tool` | |
| `DateTime`, `SystemInfo` | Date and uptime; distro and desktop detection | |

### NMC weather priority

The China National Meteorological Center (NMC) website endpoint is disabled
by default. Check [its terms](https://www.nmc.cn/publish/cms/view/722665831f0a4e98800c41e691444963.html)
before use. To opt in for a manual city, add its case-sensitive station code
under `weather.nmcStations` in your config. For example, with `weather.city`
set to `Chengdu`, set `weather.nmcStations` to `{"Chengdu": "yGYHR"}`. Remove
the entry to disable it. The key must match the configured city after trimming.
Automatic location, manual coordinates and unmapped cities use upstream weather directly.

Each refresh requests the configured station first. Temperature, feels-like
temperature, humidity, wind, rainfall, pressure, sun times and weather condition
take precedence independently. Missing pressure uses the latest valid hourly
observation in `passedchart` up to one hour before the station report. The local
condition table prefers reported text, then the icon number. Chinese descriptions
retain distinctions such as 大暴雨 and 特大暴雨. When both are missing, the icon
and description use the NMC forecast ending within the next three hours, then
the current day's daytime or nighttime forecast. The description identifies
these estimates as forecasts. Wind follows the station's named direction first,
then its angle. Calm, variable and missing directions leave the arrow hidden.

Daily highs, lows and conditions are matched by date for up to seven days.
The matching NMC city page supplies three-hour forecasts. Island keeps the
current observation first, then shows upcoming times as published, including
after midnight. Gaps use upstream slots only at the same date and time. If the
page is unavailable or unusable, the upstream series remains available. The
same forecast issue is reused in memory for up to one hour.

Visibility and UV are omitted from the service and the panels. A complete NMC
report skips wttr.in. Other missing measurements or incomplete forecast series
can still use wttr.in with Open-Meteo as fallback. A station request failure
uses that chain for the whole report. Nominatim city lookup and Open-Meteo
air quality remain separate.

Station times use China Standard Time (UTC+8). Readings expire after an hour.
The final display snapshot is cached by station, city and unit system.
Run `python3 scripts/test-weather-providers.py`
with qs-rs installed to check the request sequence offline.

## Session and system

| Service | Purpose | IPC |
|---|---|---|
| `Autostart` | The managed section of `config.d/50-startup` (Niri, Umbriel, Hyprland), or `~/.config/autostart` on Rin | `autostart` |
| `TrayService` | System tray, with workarounds for Vesktop and Steam | |
| `ConflictKiller` | Stops conflicting tray and notification daemons at startup | |
| `Hyprsunset` | Night light through wlsunset (Niri) or hyprsunset | |
| `EasyEffects` (deferred) | Audio effects toggle, native or Flatpak | |
| `PolkitService` | PolicyKit agent | |
| `SessionWarnings` (deferred) | Warns about running package managers before logout | |
| `FirstRunExperience` | First-run check; applies a bundled wallpaper, runs `inir welcome` | |
| `MascotMood` | Mood for the mascot | `mascotMood` |

### Tray icon overrides

`TrayService` bundles monochrome SVGs from `assets/tray-icons/` for these clients:

| App | StatusNotifierItem `Id` | Artwork |
|---|---|---|
| Blueman (Bluetooth) | `blueman` | Monochrome on, connected and disabled icons |
| Remmina | `remmina-icon` | Monochrome icon |
| Orca | `Orca_status_icon_1` | Monochrome icon |
| ChatGPT | `chrome_status_icon_1` | Monochrome icon when the tooltip title is `ChatGPT` |
| Telegram Desktop | `TelegramDesktop` | Monochrome icon and red-dot notification variant |
| WeChat | `wechat` | Monochrome icon and red-dot notification variant |
| Feishu / Lark | `lark_status_icon_1` | Monochrome icon and red-dot notification variant |

The Bluetooth artwork follows `BluetoothStatus`: connected devices add two dots,
and a disabled adapter uses a dimmed, crossed-out glyph. All three variants stay
monochrome and adapt to light iRiS surfaces like the other symbolic icons.

These defaults resolve paths from the running shell's directory. They work on
another device without copying per-user SVGs or installing a particular icon
theme. For a repo-linked installation running this checkout, update and restart:

```bash
git pull --ff-only
./scripts/inir restart
```

A copied installation must also update its installed shell payload. Some clients
do not re-register their tray entry when the shell restarts; reopen the affected
client if its icon is missing.

For WeChat, Feishu / Lark, and Telegram, notifications received while another app
is focused select the red-dot artwork.
Focusing a matching app restores the normal artwork. The pending ids are stored
in `Persistent.states.trayUnreadApps`, so popup expiry and shell restarts do not
clear the badge. A native `NeedsAttention` status also selects the red-dot artwork.
This indicates a notification received since the app was last focused; it does
not query the client's internal unread conversation count. Desktop notifications
must be enabled, including notifications for the tested conversation. Lark CLI
and bot authorization are only needed for sending test messages, not for badges.

Telegram matches notifications named `Telegram` or `Telegram Desktop`, the
`org.telegram.desktop` desktop entry, and the corresponding desktop file name.
Focusing a window identified as `org.telegram.desktop`, `TelegramDesktop`, or
`telegram-desktop` clears its pending badge.

For different client ids or personal artwork, `~/.config/inir/tray-icons.json`
(also reachable through the legacy config symlink) overrides individual defaults:

```json
{
  "wechat": {
    "icon": "/absolute/path/wechat-symbolic.svg",
    "unreadIcon": "/absolute/path/wechat-unread.svg",
    "apps": ["wechat", "wechat-universal", "微信"]
  },
  "lark_status_icon_1": false
}
```

Keys are the client's StatusNotifierItem `Id`. An object replaces the bundled
entry for that id. Use `false` to restore the native icon. For shared ids, set
`tooltipTitle` to require an exact match. For example, keep `"tooltipTitle": "ChatGPT"`
in a custom `chrome_status_icon_1` entry so other clients retain their own icons.

`icon` selects the normal artwork and `unreadIcon` optionally supplies the badge
variant. `apps` matches notification identities and window app ids, defaulting
to the tray id. Notifications use their desktop entry when
present, otherwise their original app name, including localized names such as
`飞书`; include both notification names and window app ids in `apps`.

The JSON file is watched for edits. Removing an entry or the file restores the
bundled defaults. Other tray icons keep the ordinary implementation. Colored
badge SVGs should avoid `symbolic`, `mono`, or similar template markers in their
filenames so iRiS does not turn the badge black in light mode. Named tray icons
can also be replaced in the current icon theme's user directory when the client
uses a separate tray icon name.

Run `QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_tray_icons.qml` to
check message arrival, focus clearing, localized aliases, relocated asset paths,
Bluetooth states, and per-app opt-out behavior.

## Applications and content

| Service | Purpose | IPC |
|---|---|---|
| `AppLauncher`, `AppSearch` | Default apps; desktop entry search | |
| `AppCatalog` | Curated catalogue with multi-distro installs | `appCatalog` |
| `Hub` | Community hub, installs through `inir hub` (inir-cli) | `hub` |
| `LauncherSearch` (deferred) | Overview search with prefix routing | |
| `GlobalActions` | Registry of keyboard-driven actions | `globalActions` |
| `PackageSearch` (deferred) | Package search: pacman with AUR, or XBPS | `packageSearch` |
| `Ai` | Gemini, OpenAI, Mistral, OpenRouter, Ollama; tools and streaming | `ai` |
| `VoiceSearch` | Recording and Gemini transcription | `voiceSearch` |
| `AnimeService`, `NewsService` (deferred) | AniList; Google News RSS | |
| `Booru`, `Wallhaven` | Image board and wallpaper search | |
| `Emojis`, `LatexRenderer`, `Ydotool` (deferred) | Emoji data; LaTeX through MicroTeX; virtual input | |

## Utilities

| Service | Purpose | IPC |
|---|---|---|
| `TimerService` | Countdown, Pomodoro and stopwatch | `timer` |
| `Undo` | The way back for the last removal, offered on a notice | `undo` |
| `Updates` | Package updates: `checkupdates` on Arch, `xbps-install -nu` on Void, `moss pkg list --sync` on AerynOS | |
| `ShellUpdates` | iNiR updates from git: commits behind the remote | `shellUpdate` |
| `Translation` | Strings from the 18 catalogues in `translations/`, plus each installed plugin's own | |
| `DevNavigation` | Development navigation: loads lazy surfaces and Settings pages by name; closes every open surface before the rest screen and a family switch | `dev` |

## Contributor rules

- Add-only changes to public APIs. A rename breaks every consumer.
- New services go in `services/qmldir`, or in `services/deferred/qmldir` if they can wait.
- Eager services run at startup, so keep their timers, polling and file I/O cheap.
