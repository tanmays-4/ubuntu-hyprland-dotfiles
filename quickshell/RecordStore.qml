pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: rs

    property bool recording: false
    property real startedAt: 0
    property int elapsed: 0
    readonly property string script: Quickshell.env("HOME") + "/.config/quickshell/scripts/record.sh"

    function fmt(s) {
        const m = Math.floor(s / 60), r = s % 60
        return (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r
    }
    function start(mode, audio) {
        if (recording) return
        Quickshell.execDetached([script, mode, audio ? "audio" : ""])
        startedAt = Date.now()
        elapsed = 0
        recording = true
        verify.restart()
    }
    function stop() {
        Quickshell.execDetached(["pkill", "-INT", "-x", "wf-recorder"])
        recording = false
    }

    Timer {
        interval: 1000
        repeat: true
        running: rs.recording
        onTriggered: rs.elapsed = Math.round((Date.now() - rs.startedAt) / 1000)
    }
    // make sure it really started (e.g. area selection cancelled)
    Timer {
        id: verify
        interval: 6000
        onTriggered: check.running = true
    }
    Process {
        id: check
        command: ["pgrep", "-x", "wf-recorder"]
        onExited: code => { if (code !== 0) rs.recording = false }
    }

    IpcHandler {
        target: "record"
        function toggle(): void { if (rs.recording) rs.stop(); else rs.start("full", true) }
        function area(): void { if (rs.recording) rs.stop(); else rs.start("area", false) }
    }
}
