#!/usr/bin/env python3
"""Exercise the installed or newly built iRiS bindings with qs-rs's JSON adapter."""

import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile


repo = Path(__file__).resolve().parent.parent
iris = Path(sys.argv[1]) if len(sys.argv) > 1 else repo / "modules/iris"
data = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share"))
qs = os.environ.get("QS_BIN", data / "inir/runtime/current/bin/qs")
island = (iris / "bar/IrisIsland.qml").read_text()
zones = (iris / "bar/island/IslandBarZones.qml").read_text()
settings = (iris / "settings/IrisPodScreens.qml").read_text()
options = (iris / "settings/IrisOptions.qml").read_text()


def section(source, first, after):
    start = source.index(first)
    return source[start:source.index(after, start)]


# All fixture pieces are available. Keep the plugin's actual order, de-duplication,
# fallback Island, output selection and heart visibility bindings.
with tempfile.TemporaryDirectory(prefix="iris-pods-") as work:
    path = Path(work)
    (path / "IrisConfigSchema.qml").write_bytes((iris / "IrisConfigSchema.qml").read_bytes())
    (path / "Pieces.js").write_text("function barKind(id) { return id }\n")
    (path / "options.json").write_text(json.dumps({"iris": {"bar": {
        "layout": "pods",
        "fullStart": ["workspaces", "window"],
        "fullEnd": ["tray", "traffic"],
        "podOverrides": [
            {"output": "portrait", "hidden": ["end"]},
            {"output": "other", "hidden": ["start", "center"]},
        ],
    }}}))
    (path / "shell.qml").write_text(f"""
import QtQuick
import Quickshell
import Quickshell.Io
import "Pieces.js" as IrisPieces

ShellRoot {{
    id: root
    FileView {{
        path: Qt.resolvedUrl("options.json")
        adapter: JsonAdapter {{
            id: config
            property IrisConfigSchema iris: IrisConfigSchema {{}}
        }}
        onLoaded: Qt.callLater(() => {{
            try {{ root.check() }} finally {{ Qt.quit() }}
        }})
    }}
    property var options: config.iris.bar
    property var targetScreen: ({{ name: "portrait" }})
    property string layout: options.layout
    property bool vertical: false
    property bool zoned: true
    property string compactMode: "idle"
    property var barZones: zones
    {section(options, 'function plain(', 'function same(')}
    readonly property var rules: root.plain(root.options.podOverrides)
    {section(settings, 'function toggledRules(', '    Repeater {')}
    {section(island, 'readonly property bool pods:', 'readonly property bool fullWidth:')}
    {section(island, 'readonly property bool heartShown:', 'readonly property real heartTarget:')}
    QtObject {{
        id: zones
        property var island: root
        property var start: root.options.fullStart
        property var center: root.options.fullCenter
        property var end: Array.from(root.options.fullEnd).concat(["battery"])
        function usable(kind) {{ return true }}
        {section(zones, 'readonly property var entries:', 'property Item heartItem:')}
    }}
    function expect(groups, heart = true) {{
        if (JSON.stringify(zones.entries) !== JSON.stringify(groups) || root.heartShown !== heart)
            throw Error(root.targetScreen.name + " expected " + JSON.stringify(groups)
                + " got " + JSON.stringify(zones.entries) + " heart=" + root.heartShown)
    }}
    function check() {{
        const left = ["workspaces", "window"], middle = ["island"], right = ["tray", "traffic", "battery"]
        expect([left, middle, []])
        const initial = root.rules
        root.options.podOverrides = root.toggledRules("portrait", "start")
        expect([[], middle, []])
        root.options.podOverrides = root.toggledRules("portrait", "end")
        expect([[], middle, right])
        root.options.podOverrides = root.toggledRules("portrait", "start")
        expect([left, middle, right])
        if (root.rules.length !== 1 || root.rules[0].output !== "other" || initial[0].hidden.join() !== "end")
            throw Error("Restoring the last zone must remove only its output and preserve the undo snapshot")
        root.options.podOverrides = root.toggledRules("portrait", "end")
        expect([left, middle, []])
        root.vertical = true
        expect([left, middle, right])
        root.vertical = false
        root.options.podOverrides = []
        expect([left, middle, right])
        root.options.podOverrides = initial
        expect([left, middle, []])
        root.targetScreen = {{ name: "main" }}
        expect([left, middle, right])
        root.targetScreen = {{ name: "other" }}
        expect([[], [], right], false)
        root.targetScreen = {{ name: "portrait" }}
        root.customizingHere = true
        expect([left, middle, right])
        root.customizingHere = false
        expect([left, middle, []])
        root.layout = "full"
        expect([left, middle, right])
        root.layout = "pods"
        zones.center = []
        expect([left, middle, []])
        zones.end = ["island", "tray"]
        expect([left, [], []], false)
        root.targetScreen = {{ name: "main" }}
        expect([left, [], ["island", "tray"]])
        console.log("Pods checks passed")
    }}
}}
""")
    env = dict(os.environ, QT_QPA_PLATFORM="offscreen", XDG_RUNTIME_DIR=work,
               XDG_CACHE_HOME=work, DBUS_SESSION_BUS_ADDRESS=f"unix:path={work}/no-bus")
    result = subprocess.run([qs, "-n", "-p", work], env=env, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True, timeout=10)
    if result.returncode or "Pods checks passed" not in result.stdout or "Binding loop" in result.stdout:
        sys.exit(result.stdout)
    print("iRiS Pods output checks passed")
