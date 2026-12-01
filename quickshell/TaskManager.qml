import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick

PanelWindow {
    id: tm

    property bool open: false
    property string tab: "apps"            // apps | procs | perf
    property var info: ({ cpu: 0, memUsed: 0, memTotal: 1, cores: 0, uptime: 0, procs: [], apps: [] })
    property var cpuHist: []
    property var memHist: []
    property string sortKey: "cpu"
    property bool sortDesc: true
    property int selPid: -1
    property bool confirmForce: false
    property string message: ""
    property string filter: search.text.toLowerCase()

    readonly property var protectedNames: ["Hyprland", "qs", "quickshell", "systemd", "Xwayland",
        "pipewire", "pipewire-pulse", "wireplumber", "dbus-daemon", "dbus-broker", "hyprlock",
        "hypridle", "hyprpolkitagent", "gnome-keyring-d", "gdm-session-wor", "gdm-wayland-ses"]

    readonly property var selProc: info.procs.find(p => p.pid === selPid) || null
    readonly property bool canEndSel: selProc !== null && selProc.mine && protectedNames.indexOf(selProc.name) === -1

    property var procRows: {
        const f = filter
        const k = sortKey
        const dir = sortDesc ? -1 : 1
        return info.procs
            .filter(p => f === "" || p.name.toLowerCase().indexOf(f) !== -1 || String(p.pid).indexOf(f) === 0)
            .sort((a, b) => {
                const va = (k === "name" || k === "user") ? a[k].toLowerCase() : a[k]
                const vb = (k === "name" || k === "user") ? b[k].toLowerCase() : b[k]
                return (va < vb ? -1 : va > vb ? 1 : 0) * dir
            })
    }
    property var appRows: info.apps
        .filter(a => filter === "" || appName(a.cls).toLowerCase().indexOf(filter) !== -1
                     || (a.title || "").toLowerCase().indexOf(filter) !== -1)
        .sort((a, b) => ((a.windows === 0) - (b.windows === 0)) || appName(a.cls).localeCompare(appName(b.cls)))

    visible: open
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "taskmgr"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"

    IpcHandler {
        target: "taskmgr"
        function toggle(): void { tm.open = !tm.open }
    }

    onOpenChanged: {
        selPid = -1
        confirmForce = false
        if (open) {
            cpuHist = []
            memHist = []
            if (!poll.running) poll.running = true
            Qt.callLater(() => search.editor.forceActiveFocus())
        }
    }
    onSelPidChanged: confirmForce = false

    // ---------- data ----------
    Process {
        id: poll
        command: ["python3", Quickshell.env("HOME") + "/.config/quickshell/scripts/procs.py"]
        stdout: StdioCollector {
            id: pout
            onStreamFinished: {
                try {
                    const d = JSON.parse(pout.text)
                    tm.info = d
                    tm.cpuHist = tm.cpuHist.concat([d.cpu]).slice(-60)
                    tm.memHist = tm.memHist.concat([100 * d.memUsed / d.memTotal]).slice(-60)
                } catch (e) {}
            }
        }
    }
    Timer {
        interval: 2000
        repeat: true
        running: tm.open
        onTriggered: if (!poll.running) poll.running = true
    }
    Timer {
        id: msgTimer
        interval: 3000
        onTriggered: tm.message = ""
    }

    // ---------- helpers ----------
    function fmtMem(b) {
        return b >= 1073741824 ? (b / 1073741824).toFixed(1) + " GB" : Math.round(b / 1048576) + " MB"
    }
    function fmtUptime(s) {
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60)
        return (d > 0 ? d + "d " : "") + h + "h " + m + "m"
    }
    function appName(cls) {
        try {
            const e = DesktopEntries.heuristicLookup(cls)
            if (e && e.name) return e.name
        } catch (err) {}
        return cls || "App"
    }
    function appIcon(cls) {
        try {
            const e = DesktopEntries.heuristicLookup(cls)
            if (e && e.icon) return Quickshell.iconPath(e.icon, "application-x-executable")
        } catch (err) {}
        return Quickshell.iconPath((cls || "").toLowerCase(), "application-x-executable")
    }
    function endTask(force) {
        if (!canEndSel) return
        if (force && !confirmForce) {
            confirmForce = true
            return
        }
        const p = selProc
        Quickshell.execDetached(["kill", force ? "-KILL" : "-TERM", String(p.pid)])
        message = (force ? "Force-ended " : "Asked to close: ") + p.name
        msgTimer.restart()
        selPid = -1
        if (!poll.running) poll.running = true
    }
    function setSort(k) {
        if (sortKey === k) sortDesc = !sortDesc
        else {
            sortKey = k
            sortDesc = (k === "cpu" || k === "mem")
        }
    }

    // ---------- reusable pieces ----------
    component Btn: Rectangle {
        id: b
        property string label: ""
        property bool active: true
        property bool danger: false
        property bool on: false
        signal clicked()
        width: bText.implicitWidth + 26
        height: 30
        radius: 15
        opacity: active ? 1 : 0.35
        color: on ? "#ececec" : (bArea.containsMouse && active ? "#26ffffff" : "#14ffffff")
        border.color: danger ? "#66f87171" : "transparent"
        border.width: 1
        Text {
            id: bText
            anchors.centerIn: parent
            text: b.label
            font.family: "Inter"
            font.pixelSize: 12
            color: b.on ? "#0a0a0b" : (b.danger ? "#f87171" : "#ececec")
        }
        MouseArea {
            id: bArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: b.active
            onClicked: b.clicked()
        }
    }

    component HeaderCell: Item {
        id: hc
        property string label: ""
        property bool active: false
        property bool desc: true
        property bool alignRight: false
        signal picked()
        height: 28
        Text {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: hc.alignRight ? parent.right : undefined
            anchors.left: hc.alignRight ? undefined : parent.left
            text: hc.label + (hc.active ? (hc.desc ? "  ↓" : "  ↑") : "")
            font.family: "JetBrains Mono"
            font.pixelSize: 9
            font.letterSpacing: 1
            color: hc.active ? "#ececec" : "#7c7c7c"
        }
        MouseArea {
            anchors.fill: parent
            onClicked: hc.picked()
        }
    }

    component Graph: Canvas {
        id: g
        property var values: []
        onValuesChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const w = width, h = height, n = 60
            ctx.strokeStyle = "#14ffffff"
            ctx.lineWidth = 1
            for (let i = 1; i < 4; i++) {
                const y = Math.round(h * i / 4) + 0.5
                ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(w, y); ctx.stroke()
            }
            if (values.length < 2) return
            const step = w / (n - 1)
            const x0 = w - (values.length - 1) * step
            ctx.beginPath()
            for (let i = 0; i < values.length; i++) {
                const x = x0 + i * step
                const y = h - Math.min(values[i], 100) / 100 * h
                if (i === 0) ctx.moveTo(x, y)
                else ctx.lineTo(x, y)
            }
            ctx.strokeStyle = "#ececec"
            ctx.lineWidth = 1.6
            ctx.stroke()
            ctx.lineTo(w, h)
            ctx.lineTo(x0, h)
            ctx.closePath()
            ctx.fillStyle = "#1fffffff"
            ctx.fill()
        }
    }

    // ---------- window ----------
    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: tm.open = false
        Keys.onDeletePressed: tm.endTask(false)

        Rectangle {
            anchors.fill: parent
            color: "#99000000"
            opacity: tm.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
            MouseArea {
                anchors.fill: parent
                onClicked: tm.open = false
            }
        }

        Rectangle {
            id: win
            anchors.centerIn: parent
            width: Math.min(1000, parent.width - 80)
            height: Math.min(660, parent.height - 80)
            radius: 20
            color: "#f20b0b0d"
            border.color: "#1affffff"
            border.width: 1
            clip: true
            scale: tm.open ? 1 : 0.96
            opacity: tm.open ? 1 : 0
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 160 } }

            MouseArea { anchors.fill: parent }

            // header
            Text {
                id: title
                x: 26
                y: 20
                text: "Task Manager"
                font.family: "Inter"
                font.pixelSize: 22
                font.weight: Font.DemiBold
                color: "#ffffff"
            }
            Text {
                x: 26
                anchors.top: title.bottom
                anchors.topMargin: 2
                text: "CPU " + Math.round(tm.info.cpu) + "%   ·   Memory " + tm.fmtMem(tm.info.memUsed)
                      + " / " + tm.fmtMem(tm.info.memTotal)
                font.family: "JetBrains Mono"
                font.pixelSize: 10
                color: "#8a8a8a"
            }

            Row {
                id: tabs
                x: 26
                y: 82
                spacing: 6
                Btn { label: "Apps  " + tm.info.apps.length;       on: tm.tab === "apps";  onClicked: tm.tab = "apps" }
                Btn { label: "Processes  " + tm.info.procs.length; on: tm.tab === "procs"; onClicked: tm.tab = "procs" }
                Btn { label: "Performance";                         on: tm.tab === "perf";  onClicked: tm.tab = "perf" }
            }

            Rectangle {
                visible: tm.tab !== "perf"
                anchors.right: parent.right
                anchors.rightMargin: 26
                y: 80
                width: 260
                height: 34
                radius: 17
                color: "#14ffffff"
                Field {
                    id: search
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    hint: "Search name or PID"
                }
            }

            // ===== APPS =====
            ListView {
                id: appList
                visible: tm.tab === "apps"
                x: 18
                y: 130
                width: win.width - 36
                height: win.height - 130 - 64
                clip: true
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds
                model: tm.appRows

                header: Item {
                    width: appList.width
                    height: 30
                    Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: "NAME"; font.family: "JetBrains Mono"; font.pixelSize: 9; font.letterSpacing: 1; color: "#7c7c7c" }
                    Text { x: appList.width - 230; anchors.verticalCenter: parent.verticalCenter; text: "CPU"; font.family: "JetBrains Mono"; font.pixelSize: 9; font.letterSpacing: 1; color: "#7c7c7c" }
                    Text { x: appList.width - 130; anchors.verticalCenter: parent.verticalCenter; text: "MEMORY"; font.family: "JetBrains Mono"; font.pixelSize: 9; font.letterSpacing: 1; color: "#7c7c7c" }
                }

                delegate: Rectangle {
                    id: arow
                    required property var modelData
                    width: appList.width
                    height: 50
                    radius: 10
                    color: tm.selPid === modelData.pid ? "#29ffffff" : (aHover.hovered ? "#14ffffff" : "transparent")
                    HoverHandler { id: aHover }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: tm.selPid = arow.modelData.pid
                        onDoubleClicked: {
                            if (!arow.modelData.address) return
                            tm.open = false
                            Hyprland.dispatch("focuswindow address:" + arow.modelData.address)
                        }
                    }
                    IconImage {
                        id: aIcon
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        implicitSize: 26
                        source: tm.appIcon(arow.modelData.cls)
                    }
                    Column {
                        anchors.left: aIcon.right
                        anchors.leftMargin: 14
                        anchors.right: parent.right
                        anchors.rightMargin: 250
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: tm.appName(arow.modelData.cls) + (arow.modelData.windows > 1 ? "  (" + arow.modelData.windows + ")" : "")
                            font.family: "Inter"
                            font.pixelSize: 13
                            color: "#f0f0f0"
                        }
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: arow.modelData.title
                            font.family: "Inter"
                            font.pixelSize: 10
                            color: "#7c7c7c"
                        }
                    }
                    Text {
                        x: appList.width - 230
                        anchors.verticalCenter: parent.verticalCenter
                        text: arow.modelData.cpu.toFixed(1) + "%"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 11
                        color: arow.modelData.cpu > 50 ? "#f87171" : "#dcdcdc"
                    }
                    Text {
                        x: appList.width - 130
                        anchors.verticalCenter: parent.verticalCenter
                        text: tm.fmtMem(arow.modelData.mem)
                        font.family: "JetBrains Mono"
                        font.pixelSize: 11
                        color: "#dcdcdc"
                    }
                }
            }

            // ===== PROCESSES =====
            Item {
                id: procPane
                visible: tm.tab === "procs"
                x: 18
                y: 130
                width: win.width - 36
                height: win.height - 130 - 64
                property real cPid: width - 330
                property real cUser: width - 250
                property real cCpu: width - 150
                property real cMem: width - 80

                HeaderCell { x: 12;                  width: 200; label: "NAME";   active: tm.sortKey === "name"; desc: tm.sortDesc; onPicked: tm.setSort("name") }
                HeaderCell { x: procPane.cPid;  width: 70;  label: "PID";    active: tm.sortKey === "pid";  desc: tm.sortDesc; onPicked: tm.setSort("pid") }
                HeaderCell { x: procPane.cUser; width: 90;  label: "USER";   active: tm.sortKey === "user"; desc: tm.sortDesc; onPicked: tm.setSort("user") }
                HeaderCell { x: procPane.cCpu;  width: 60;  label: "CPU";    active: tm.sortKey === "cpu";  desc: tm.sortDesc; onPicked: tm.setSort("cpu") }
                HeaderCell { x: procPane.cMem;  width: 70;  label: "MEMORY"; active: tm.sortKey === "mem";  desc: tm.sortDesc; onPicked: tm.setSort("mem") }

                ListView {
                    id: procList
                    y: 30
                    width: parent.width
                    height: parent.height - 30
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: tm.procRows

                    delegate: Rectangle {
                        id: prow
                        required property var modelData
                        width: procList.width
                        height: 30
                        radius: 7
                        color: tm.selPid === modelData.pid ? "#29ffffff" : (pHover.hovered ? "#14ffffff" : "transparent")
                        HoverHandler { id: pHover }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: tm.selPid = prow.modelData.pid
                        }
                        Text {
                            x: 12
                            width: procPane.cPid - 24
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: prow.modelData.name
                            font.family: "Inter"
                            font.pixelSize: 12
                            color: prow.modelData.mine ? "#f0f0f0" : "#8a8a8a"
                        }
                        Text { x: procPane.cPid;  anchors.verticalCenter: parent.verticalCenter; text: prow.modelData.pid; font.family: "JetBrains Mono"; font.pixelSize: 11; color: "#9a9a9a" }
                        Text { x: procPane.cUser; width: 90; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: prow.modelData.user; font.family: "JetBrains Mono"; font.pixelSize: 11; color: "#9a9a9a" }
                        Text { x: procPane.cCpu;  anchors.verticalCenter: parent.verticalCenter; text: prow.modelData.cpu.toFixed(1) + "%"; font.family: "JetBrains Mono"; font.pixelSize: 11; color: prow.modelData.cpu > 50 ? "#f87171" : "#dcdcdc" }
                        Text { x: procPane.cMem;  anchors.verticalCenter: parent.verticalCenter; text: tm.fmtMem(prow.modelData.mem); font.family: "JetBrains Mono"; font.pixelSize: 11; color: "#dcdcdc" }
                    }
                }
            }

            // ===== PERFORMANCE =====
            Column {
                visible: tm.tab === "perf"
                x: 26
                y: 134
                width: win.width - 52
                spacing: 18

                Repeater {
                    model: [
                        { label: "CPU",    key: "cpu" },
                        { label: "Memory", key: "mem" }
                    ]
                    Rectangle {
                        id: panel
                        required property var modelData
                        width: parent.width
                        height: 190
                        radius: 14
                        color: "#0dffffff"
                        border.color: "#14ffffff"
                        border.width: 1

                        Text {
                            x: 18
                            y: 14
                            text: panel.modelData.label
                            font.family: "Inter"
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            color: "#ffffff"
                        }
                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 18
                            y: 10
                            text: panel.modelData.key === "cpu"
                                  ? Math.round(tm.info.cpu) + "%"
                                  : tm.fmtMem(tm.info.memUsed) + " / " + tm.fmtMem(tm.info.memTotal)
                            font.family: "Inter"
                            font.pixelSize: 20
                            font.weight: Font.DemiBold
                            color: "#ececec"
                        }
                        Graph {
                            x: 18
                            y: 48
                            width: parent.width - 36
                            height: parent.height - 66
                            values: panel.modelData.key === "cpu" ? tm.cpuHist : tm.memHist
                        }
                    }
                }

                Text {
                    text: tm.info.cores + " cores   ·   " + tm.info.procs.length + " processes   ·   up "
                          + tm.fmtUptime(tm.info.uptime) + "   ·   last 2 minutes"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 10
                    color: "#8a8a8a"
                }
            }

            // footer
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 60
                color: "#08ffffff"
                Rectangle { width: parent.width; height: 1; color: "#14ffffff" }

                Text {
                    x: 26
                    anchors.verticalCenter: parent.verticalCenter
                    text: tm.message !== "" ? tm.message
                        : (tm.selProc === null ? "Select an app or process  ·  Delete = End task  ·  Esc to close"
                           : (tm.canEndSel ? tm.selProc.name + "  (PID " + tm.selProc.pid + ")"
                              : tm.selProc.name + " is a system process and can't be ended here"))
                    font.family: "Inter"
                    font.pixelSize: 11
                    color: "#8a8a8a"
                }

                Row {
                    visible: tm.tab !== "perf"
                    anchors.right: parent.right
                    anchors.rightMargin: 26
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Btn {
                        label: "End task"
                        active: tm.canEndSel
                        onClicked: tm.endTask(false)
                    }
                    Btn {
                        label: tm.confirmForce ? "Sure? Force end" : "Force end"
                        danger: true
                        active: tm.canEndSel
                        onClicked: tm.endTask(true)
                    }
                }
            }
        }
    }
}
