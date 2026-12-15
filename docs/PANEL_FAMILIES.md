# Panel families

iNiR has four families, which are four looks for the same shell. They share your apps, services and settings, so switching changes how the desktop looks and behaves, not what it can do.

## The families

<!-- preview shot=families -->

- **Material (ii)**: the default. A bar along the top or any side, two sidebars, a dock and the overview. Its look comes from ten global styles, from plain Material to Liquid and ZZZ, chosen in Settings › Themes › Global Style. See [Material](MATERIAL.md).
- **Windows 11 (Waffle)**: a taskbar on the bottom edge, with a Start Menu, an Action Center and a Notification Center, laid out like Windows 11. See [Waffle](WAFFLE.md).
- **iRiS**: one Island on a screen edge that grows into whatever you open. Pieces such as weather, sound and notifications sit on it or float free, and the Dock can go on any edge. See [iRiS](IRIS.md).
- **NiHiL**: a floating glass bar on any edge, left by default, and one dashboard beside it with every page: Apps, Control, Today, Media, Focus, Clipboard and Wallpapers. Smoked glass with a bright edge and one accent for what is on. See [NiHiL](NIHIL.md).

Each family is a plugin from the [Hub](HUB.md). A fresh install brings all four, and `inir update` keeps them current.
The welcome wizard lets you choose a family and configure its layout.

## Switch family

- Press **Super+Shift+W** to move to the next family. The order starts as Material, Waffle, iRiS.
- Pick the family itself, and which families the shortcut visits, here:
  - Material: Settings › Modules › Panel Style
  - Waffle: Waffle Settings › Windows & layout › Modules › Panel Style
  - iRiS: iRiS Settings › General › Shell
  - NiHiL: NiHiL Settings › System › Desktop › Family
- The switch animates by default. To turn that off, use Settings › Modules › Panel Style › Animated switch (Material), Waffle Settings › Personalization › Waffle Style › Family Transition (Waffle), iRiS Settings › General › Shell › Animated switch, or NiHiL Settings › System › Desktop › Animate the switch.

Material is the default for a reason, but nobody is keeping score.

Each family opens Settings a little differently. See [Settings](CONFIG_SYSTEM.md).

## iRiS Pods on multiple screens (local)

For a repo-linked install, enable [local family sync](LOCAL_CHANGES.md#sync-local-families-after-a-pull)
on each machine to pick up the patched iRiS plugin after pulling. Screen rules
stay in the machine's profile.

With **Pods** on the top or bottom edge, open **Settings → Island → Bar**.
Under **Zones**, **Zones per screen** lists the connected screens and their
connectors. Select **Left**, **Centre** and **Right** independently. Changes
apply immediately. To keep just the left group and the Island on a portrait
screen with the default arrangement, turn off **Right** on that screen.

Prism and Classic share these settings. Undo reverses edits. The row's reset
control restores all zones on all screens, including disconnected ones.
Changing layout or unplugging a display keeps its rules. If a screen's
controls are dimmed, check **Displays → Island on**.

The same setting is stored under `iris.bar` as `podOverrides`. For example,
the following rule hides the right group on `HDMI-A-1`.

```json
{
    "podOverrides": [
        { "output": "HDMI-A-1", "hidden": ["end"] }
    ]
}
```

Use one entry per output. `start`, `center` and `end` mean left, middle and
right. The rule follows the connector, regardless of focus or which screen
is primary. Removing the entry restores the shared layout on that output.
The default is an empty list. Other layouts and unlisted outputs keep all
their configured groups.

Customize shows the shared arrangement on the screen being edited. Leaving
Customize reapplies the filter. A hidden group also hides any pieces the
Island gathered into it, including the clock if you moved it to that group.
The remaining groups still reserve the bar edge for tiled windows. To choose
where the entire Island appears, use `iris.bar.screenList`.
