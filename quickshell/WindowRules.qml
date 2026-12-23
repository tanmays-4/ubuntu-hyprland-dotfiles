import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick

Scope {
    id: rules

    property string snap: Quickshell.env("HOME") + "/.config/quickshell/scripts/snap.py"
    property var parked: ({})          // full-screen windows sent behind: address -> true
    property real quietUntil: 0
    property var history: []           // recently focused windows, newest first
    property string lastRaised: ""
    property real lastRaiseAt: 0
    property var raiseLog: []

    readonly property var dialogClass: /portal|dialog|polkit|zenity|kdialog|pinentry/i
    readonly property var dialogTitle: /^(save|open|choose|select|export|import|print|confirm|rename|delete|properties|preferences|upload|attach)\b/i

    function addr(a) { return a && !a.startsWith("0x") ? "0x" + a : a }
    function isDialog(cls, title) { return dialogClass.test(cls || "") || dialogTitle.test(title || "") }
    function batch(cmds) { Quickshell.execDetached(["hyprctl", "--batch", cmds.join(" ; ")]) }

    // bring a window to the front, with a guard against focus ping-pong
    function raise(a) {
        const now = Date.now()
        if (a === lastRaised && now - lastRaiseAt < 400) return
        raiseLog = raiseLog.filter(t => now - t < 1000).concat([now])
        if (raiseLog.length > 6) return          // something is looping: stop for a moment
        lastRaised = a
        lastRaiseAt = now
        Hyprland.dispatch("alterzorder top,address:" + a)
    }

    // ---------- checks on the focused window ----------
    Process {
        id: clients
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            id: cout
            onStreamFinished: rules.apply(cout.text)
        }
    }

    function apply(text) {
        let list = []
        try { list = JSON.parse(text) } catch (e) { return }
        const w = list.find(c => c.focusHistoryID === 0)
        if (!w || !w.address || !w.workspace || w.workspace.id < 0) return
        const a = "address:" + w.address

        // back to a video we sent behind -> full screen again
        if (parked[w.address]) {
            const p = Object.assign({}, parked)
            delete p[w.address]
            parked = p
            if (w.fullscreen === 0) {
                Hyprland.dispatch("fullscreenstate 2 2")
                return
            }
        }

        // dialogs: floating, centred once, on top
        if (isDialog(w.class, w.title)) {
            const cmds = []
            if (!w.floating) cmds.push("dispatch setfloating " + a, "dispatch centerwindow")
            cmds.push("dispatch alterzorder top," + a)
            batch(cmds)
            return
        }

        // another window on this workspace is full screen -> send it behind
        const fs = list.filter(c => c.address !== w.address && c.workspace
                                    && c.workspace.id === w.workspace.id && c.fullscreen !== 0)
        if (fs.length > 0) {
            const cmds = []
            const p = Object.assign({}, parked)
            for (const c of fs) {
                cmds.push("dispatch focuswindow address:" + c.address)
                cmds.push("dispatch fullscreenstate 0 " + (c.fullscreen === 2 ? 2 : 0))
                if (c.fullscreen === 2) p[c.address] = true
            }
            cmds.push("dispatch focuswindow " + a, "dispatch alterzorder top," + a)
            parked = p
            quietUntil = Date.now() + 400
            batch(cmds)
        }

        // new app -> maximised floating window
        if (!w.floating && w.fullscreen === 0)
            Quickshell.execDetached(["python3", rules.snap, "fill", w.address])
    }

    Timer {
        id: delay
        interval: 120
        onTriggered: clients.running = true
    }

    // ---------- closing a window -> go back to the previous one ----------
    Process {
        id: clientsR
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            id: rout
            onStreamFinished: rules.refocusPrevious(rout.text)
        }
    }
    Timer {
        id: refocus
        interval: 60
        onTriggered: clientsR.running = true
    }
    function refocusPrevious(text) {
        let list = []
        try { list = JSON.parse(text) } catch (e) { return }
        const ws = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -999
        for (const a of history) {
            const c = list.find(x => x.address === a)
            if (c && c.workspace && c.workspace.id === ws) {
                batch(["dispatch focuswindow address:" + a, "dispatch alterzorder top,address:" + a])
                return
            }
        }
    }

    // ---------- Hyprland events ----------
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const name = event.name

            if (name === "closewindow") {
                const c = rules.addr(event.data)
                const wasFront = rules.history.length > 0 && rules.history[0] === c
                rules.history = rules.history.filter(x => x !== c)
                if (wasFront) refocus.restart()
                return
            }

            if (name === "openwindow") {
                const p = (event.data || "").split(",")
                if (p.length >= 3 && rules.isDialog(p[2], p.slice(3).join(","))) {
                    const a = rules.addr(p[0])
                    rules.batch(["dispatch focuswindow address:" + a,
                                 "dispatch setfloating address:" + a,
                                 "dispatch centerwindow",
                                 "dispatch alterzorder top,address:" + a])
                    return
                }
            }

            if (name === "activewindowv2" && event.data && event.data !== ",") {
                const a = rules.addr(event.data)
                rules.history = [a].concat(rules.history.filter(x => x !== a)).slice(0, 30)
                rules.raise(a)
            }

            if (name !== "openwindow" && name !== "activewindowv2") return
            if (Date.now() < rules.quietUntil) return
            delay.restart()
        }
    }
}
