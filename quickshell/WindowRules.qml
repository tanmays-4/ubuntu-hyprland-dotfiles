import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick

Scope {
    id: rules
    property string snap: Quickshell.env("HOME") + "/.config/quickshell/scripts/snap.py"
    property var parked: ({})          // full-screen windows we sent behind: address -> true
    property real quietUntil: 0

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

        // 1. back to a video we sent behind -> full screen again
        if (parked[w.address]) {
            const p = Object.assign({}, parked)
            delete p[w.address]
            parked = p
            if (w.fullscreen === 0) {
                Hyprland.dispatch("fullscreenstate 2 2")
                return
            }
        }

        // 2. another window on this workspace is full screen -> send it behind
        const fs = list.filter(c => c.address !== w.address && c.workspace
                                    && c.workspace.id === w.workspace.id && c.fullscreen !== 0)
        if (fs.length > 0) {
            const cmds = []
            const p = Object.assign({}, parked)
            for (const c of fs) {
                cmds.push("dispatch focuswindow address:" + c.address)
                // keep telling the app it's full screen, so the video stays full-screen style
                cmds.push("dispatch fullscreenstate 0 " + (c.fullscreen === 2 ? 2 : 0))
                if (c.fullscreen === 2) p[c.address] = true
            }
            cmds.push("dispatch focuswindow " + a)
            cmds.push("dispatch alterzorder top," + a)
            parked = p
            quietUntil = Date.now() + 400
            Quickshell.execDetached(["hyprctl", "--batch", cmds.join(" ; ")])
        }

        // dialogs (Save, Open, file pickers, password prompts): small, centred, on top
        const isDialog = /portal|dialog|polkit|zenity|kdialog|pinentry/i.test(w.class || "")
                      || /^(save|open|choose|select|export|import|print|confirm|rename|delete|properties|preferences)\b/i.test(w.title || "")
        if (isDialog) {
            if (!w.floating) Hyprland.dispatch("setfloating " + a)
            Hyprland.dispatch("centerwindow")
            Hyprland.dispatch("alterzorder top," + a)
            return
        }

        // 3. new app -> maximised floating window; switching -> bring to front
        if (!w.floating && w.fullscreen === 0)
            Quickshell.execDetached(["python3", rules.snap, "fill", w.address])
        else if (w.floating && w.fullscreen === 0 && fs.length === 0)
            Hyprland.dispatch("alterzorder top," + a)
    }

    Timer {
        id: delay
        interval: 120
        onTriggered: clients.running = true
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "openwindow" && event.name !== "activewindowv2") return
            if (event.name === "activewindowv2" && event.data && event.data !== ",") {
                const ad = event.data.startsWith("0x") ? event.data : "0x" + event.data
                Hyprland.dispatch("alterzorder top,address:" + ad)
            }
            if (Date.now() < rules.quietUntil) return
            delay.restart()
        }
    }
}
