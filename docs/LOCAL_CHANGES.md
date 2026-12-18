# Local changes

This fork tracks stable upstream v3.2.0 at `496f1a22`. The pre-update recovery
point is `49c8b439`, based on v3.1.1 and its seven subsequent fixes (`28365436`).
The earlier v3.0.1 recovery point is `8f7890ec`; the pre-v3 point remains `140c4719`.
The [v2.33.0 inventory](https://github.com/zendext/iNiR/blob/140c4719/docs/LOCAL_CHANGES.md)
records the earlier runtime checks and original implementation paths.

| Area | Behavior in this fork |
| --- | --- |
| Weather | [Configured NMC stations](SERVICES.md#nmc-weather-priority) supply wind direction, current conditions, hourly pressure when needed, three-hour slots and seven-day forecasts. Panels mark forecast descriptions, omit visibility and UV, and recognize smoky haze (`149`). Complete reports skip wttr.in. City search and air quality follow upstream. |
| Battery | The shared battery service applies start and stop thresholds on supported hardware. Material carries Android and Classic quick toggles. iRiS uses its upstream charge-limit settings, and the start threshold comes from `battery.chargeLimit.startThreshold`. |
| Chinese calendar | Material's calendar and week strip and the iRiS Today card and classic calendar widget use the shared lunar calendar and yearly holiday cache. See [Calendar](CALENDAR.md#chinese-calendar-local-customization). |
| Compact screens | The standard Material bar hides media, weather, clock, utilities, and battery on outputs at most 1800 logical pixels wide. The tray keeps its existing policy. |
| iRiS Pods | [Per-output group visibility](PANEL_FAMILIES.md#iris-pods-on-multiple-screens-local) in Island → Bar → Zones per screen, stored in `iris.bar.podOverrides`. The shared arrangement stays editable and the remaining groups keep their own input areas. |
| Tray artwork | Bundled monochrome Blueman, Remmina, Orca, ChatGPT, Telegram, WeChat and Feishu icons work without per-user files or a particular icon theme. ChatGPT also matches the tooltip title because other apps share its tray id. Bluetooth keeps distinct on, connected and disabled artwork. WeChat, Feishu and Telegram notifications select a red-dot SVG until the app is focused; matching preserves localized names, and badges persist across shell restarts. Per-user overrides remain available. See [Tray icon overrides](SERVICES.md#tray-icon-overrides). |
| Volume keys | The default sink changes in one-percent steps. |
| Wallpaper settings | Material and Waffle settings prefer the focused output, then the configured primary output. The Material quick picker displays directory names. |
| File manager | New defaults, the installer preference, and file shortcuts prefer Dolphin. The configuration migration preserves existing pinned apps. |
| Screen routing | Material's right sidebar button reflects its own output. The shared context menu and Material media/tray backdrops follow the source window. The Material settings overlay and screen keyboard take the configured primary screen when their windows are created. |
| Playback modes | The shared media popup, Material's left media widget, and the iRiS control center and classic medium/large music widgets expose repeat and shuffle when the displayed player supports them. The popup retains upstream's shared timeline and symmetric time labels. See [Audio and media](AUDIO_MEDIA.md#media-players). |
| Region capture | The selector decodes the frozen frame in the background and enables selection when the preview is ready or fails. Low-compression capture retains upstream's focused-screen/window capture and coordinate scaling. The iRiS Island's desktop banner also loads asynchronously, including when its preloaded image uses a different size. |
| Hub plugins | Setup and updates preserve every installed plugin, including inactive components and designs. Removal requires an explicit `inir hub remove`; activation is not treated as permission to remove a plugin. |
| Repo-linked family updates | [Pull-time sync](#sync-local-families-after-a-pull) rebuilds changed family inputs and updates installed families from the local catalogue. Each machine keeps its own profile. |
| Service installation | `make install-systemd` atomically replaces the exact destination path, so an existing unit symlink cannot truncate its source in the checkout. Repo-linked setup separately owns its unit link and launcher override. |

Upstream provides the maximum CPU/GPU temperature in the bar, per-output Orbit
corners and sidebar clicks, and repeat/shuffle on the iRiS media card and Island
page. The fork uses those implementations.

## Build and install the downstream families

iNiR 3.x loads Material, iRiS, Waffle, and NiHiL from the Hub. The
[patches](../local-families) apply to the release-compatible Hub revision in
[`upstream-revision`](../local-families/upstream-revision): `b71ca4d5`, published
before v3.2.0. The catalogue uses versions 2.36.1031 (Material), 2.33.1166 (iRiS),
2.34.1046 (Waffle), and 4.9.1005 (NiHiL), based on upstream 2.36.30, 2.33.162,
2.34.45, and 4.9.4. All four families use the shared weather description.
Later Hub snapshots require base types absent in v3.2.0, so
update the base and family pins together rather than following Hub `main`.

In a repo-linked checkout, with the upstream `inir` CLI and its Hub commands available:

```bash
./scripts/build-local-families.sh
INIR_RUNTIME_DIR="$PWD" INIR_HUB_FROM_SHELL=1 ./scripts/inir hub install ii iris waffle nihil
```

Pass the absolute path of the CLI binary as the build script's first argument
when it lives outside the normal iNiR data directory. The builder fetches the
pinned Hub commit, applies the patches, and uses `inir hub build`. The launcher
and setup load the resulting catalogue first and the official catalogue second.
Bump both manifests for a family when its package changes. Stop the running shell
before switching the source checkout or its linked families. The launcher
resolves a linked user configuration before handing session startup to the
binary or starting QML, so atomic writes update the profile and preserve its link.

## Sync local families after a pull

In each trusted repo-linked checkout, run this once with Git supporting
config-based hooks (tested with Git 2.56.1), the Hub CLI and a systemd user session.

```bash
./scripts/sync-local-families.sh --enable
```

This syncs immediately and registers `post-merge` and `post-rewrite` in local Git
config. Fast-forward pulls, merges and rebases run the checked-out script.
Amends, squash merges and worktrees outside the configured Quickshell runtime
are skipped. The hooks leave uncommitted family inputs alone.

The first sync builds the catalogue. Later syncs rebuild when a patch, Hub pin
or builder changes. **Bump both family manifests with each package change.**
Only installed families whose versions differ from the catalogue are selected.
The script refreshes the local Hub index and fetches packages before stopping
an active `inir.service`. A stopped service stays stopped. Installation, version
check or service start failures trigger restoration of the selected plugins and
their Hub records. The Git checkout stays at the pulled revision.

Run `./scripts/sync-local-families.sh` to retry after a failure or to apply
local edits. Use `./scripts/sync-local-families.sh --disable` to remove the
repository's sync hooks. Each clone needs its own opt-in.

## Tracking the Pods patch

On a narrow portrait output, a long tray can crowd the center Island. Keep
the shared arrangement and select groups per connector in the machine profile.
[iNiR #154](https://github.com/snowarch/iNiR/issues/154) covers whole surfaces,
[Hub #8](https://github.com/snowarch/inir-hub/issues/8) covers hidden bubble
geometry and [Hub #9](https://github.com/snowarch/inir-hub/issues/9) covers
desktop widgets. None tracks Pods group visibility.

When updating the Hub pin, review `families/iris/IrisConfigSchema.qml`,
`bar/island/IslandBarZones.qml` (normalized groups and fallback Island),
`bar/IrisIsland.qml` (heart and painted shapes) and `bar/IrisBar.qml`
(input regions and Customize). In `settings/IrisOptions.qml`, keep the
`IrisPodScreens.qml` list after Zones. Check its registration in `settings/qmldir`
and its English and Chinese strings. Compare Hub `main` and `prerelease` with
the pin. The builder runs the Pods check on the patched family before publishing
the local catalogue when the bundled qs-rs runtime is installed. Set `QS_BIN`
to an alternate runtime's absolute path if needed. The check reads a fixture
through the real JSON adapter and exercises edits and grouping offscreen.
It does not render Settings or exercise the compositor's input regions.

Check the row in both Prism and Classic. Toggle individual zones, undo,
reset and check the saved configuration. Switch away from horizontal Pods
and back. Check two outputs with the same layout, a long tray and extra pieces.
Only the selected output should lose its end group, background and hit area.
Check the remaining controls and Customize, then reconnect the display,
switch primary and test each screen alone. The rule follows the output name.
When a compatible upstream release supports the same behavior, migrate the
profile rules, remove only the Pods hunks from `local-families/iris.patch`,
and rerun those checks against the upstream implementation.

## Regression checks

Run these against a checkout with the downstream families installed:

```bash
node scripts/test-bar-sidebar-routing.mjs
node scripts/test-iris-calendar.mjs
node scripts/test-iris-playback-modes.mjs
python3 scripts/test-iris-pods.py
bash scripts/test-local-family-sync.sh
node scripts/test-media-playback-modes.mjs
node scripts/test-charge-limit.mjs
node scripts/test-weather.mjs
python3 scripts/test-weather-providers.py
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_nmc_weather.qml
python3 scripts/test-service-install.py
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_bar_breakpoints.qml
```

Use the Qt 6 test runner; its path above is the Arch Linux location. The charge
check writes ordinary temporary files, never battery hardware. The media check
includes upstream's live-stream state and the ordinary track's remembered duration.
The v3.2.0 baseline passed five local Node checks and 21 Qt breakpoint checks,
with the retained and patched QML parsed separately. Its pinned helpers are
qs-rs 0.1.15, inir-cli 0.2.22, inir-accel 0.1.6, and inir-files 0.2.2.
An isolated Niri session loads all four families, renders the Material week
strip and iRiS Today lunar dates, opens the Waffle Start menu and NiHiL Apps,
and fetches Open-Meteo weather. The session launcher preserves an isolated
profile symlink through actual Qt FileView writes and family switches.
The selector accepts Escape with the Island desktop open and a 26 MiB PNG
wallpaper. The sandbox has a private session bus and no hardware control.

For region capture, cold-open the iRiS Island's desktop page with a large PNG
wallpaper while the screenshot selector is open. The selector should respond to
dragging and Escape while the banner loads. A copied region should match the
frozen frame at the output's pixel scale, and the saved PNG should match the
image on the clipboard.

Keep the [multi-monitor safety rules](../AGENTS.md) when changing native window
routing. Source-level routing checks cover two outputs and swapped sidebar roles.
The nested Niri smoke test covers startup and representative panel IPC for the
four families on one output. Primary-monitor changes, physical hotplug,
suspend/resume, physical charge-threshold writes, and region-drag/pixel/clipboard
matching need separate verification.
