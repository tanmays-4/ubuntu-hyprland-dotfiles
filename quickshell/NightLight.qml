pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: nl

    property bool on: false
    property bool auto: true
    property int startMin: 19 * 60 + 30      // 7:30 PM
    property int endMin: 6 * 60 + 30         // 6:30 AM
    readonly property string script: Quickshell.env("HOME") + "/.config/quickshell/scripts/nightlight.sh"

    SystemClock {
        id: clk
        precision: SystemClock.Minutes
    }
    property int nowMin: clk.date.getHours() * 60 + clk.date.getMinutes()
    property bool scheduled: nowMin >= startMin || nowMin < endMin
    onScheduledChanged: if (auto) set(scheduled)
    Component.onCompleted: if (auto) set(scheduled)

    function set(v) {
        on = v
        Quickshell.execDetached([script, v ? "on" : "off"])
    }
    function toggle() { set(!on) }

    IpcHandler {
        target: "nightlight"
        function toggle(): void { nl.toggle() }
    }
}
