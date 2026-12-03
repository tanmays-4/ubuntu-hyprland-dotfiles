import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: cs

    property bool open: false
    property string q: search.text.toLowerCase()

    readonly property var groups: [
        { title: "Apps", items: [
            ["Super + Enter", "Terminal"], ["Super + E", "Files"], ["Super + A", "App grid"],
            ["Super + D", "Quick launcher (fuzzel)"], ["Super + T", "To Do"], ["Super + I", "Settings"] ] },
        { title: "Panels", items: [
            ["Super + W", "Dashboard"], ["Super + Space", "Dock"], ["Super + N", "Notifications"],
            ["Super + P", "Focus timer"], ["Super + C", "Clipboard"], ["Ctrl + Shift + Esc", "Task Manager"],
            ["Super + Esc", "Power menu"], ["Super + /", "This cheat sheet"] ] },
        { title: "Windows", items: [
            ["Super + Q", "Close window"], ["Alt + Tab", "Switch windows"], ["Super + Tab", "Task View"],
            ["Super + H", "Minimise"], ["Super + Shift + H", "Show minimised"],
            ["Super + Shift + F", "Maximise / restore"], ["Super + F", "Fullscreen"], ["Super + V", "Float / tile"],
            ["Super + ← ↑ → ↓", "Move focus"], ["Super + drag", "Move window"], ["Super + right-drag", "Resize window"] ] },
        { title: "Snap", items: [
            ["Super + Z", "Snap layouts"], ["Super + Ctrl + ← / →", "Left / right half"],
            ["Super + Ctrl + ↑", "Maximise"], ["Super + Ctrl + ↓", "Centred window"] ] },
        { title: "Workspaces", items: [
            ["Super + 1 – 6", "Go to workspace"], ["Super + Shift + 1 – 6", "Move window there"],
            ["3 fingers ← →", "Switch workspace"] ] },
        { title: "Capture", items: [
            ["Print", "Screenshot (full)"], ["Super + Shift + S", "Screenshot (area)"],
            ["Super + Alt + R", "Record screen + audio"], ["Super + Alt + Shift + R", "Record area"] ] },
        { title: "System", items: [
            ["Super + L", "Lock"], ["Super + Shift + N", "Night light"], ["Super + Shift + R", "Restart shell"],
            ["Volume / brightness keys", "OSD meter"], ["Super + M", "Log out of Hyprland"] ] },
        { title: "Gestures", items: [
            ["3 fingers ↑", "App grid"], ["3 fingers ↓", "Dashboard"], ["4 fingers ↑ / ↓", "Volume"] ] }
    ]

    visible: open
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "cheatsheet"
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
        target: "cheatsheet"
        function toggle(): void { cs.open = !cs.open }
    }
    onOpenChanged: if (open) {
        search.text = ""
        Qt.callLater(() => search.editor.forceActiveFocus())
    }

    function matches(it) { return q === "" || (it[0] + " " + it[1]).toLowerCase().indexOf(q) !== -1 }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: cs.open = false

        Rectangle {
            anchors.fill: parent
            color: "#b3000000"
            MouseArea {
                anchors.fill: parent
                onClicked: cs.open = false
            }
        }

        Rectangle {
            id: win
            anchors.centerIn: parent
            width: Math.min(1120, parent.width - 80)
            height: Math.min(720, parent.height - 80)
            radius: 20
            color: "#f20b0b0d"
            border.color: "#1affffff"
            border.width: 1
            MouseArea { anchors.fill: parent }

            Text {
                x: 28
                y: 22
                text: "Keyboard shortcuts"
                font.family: "Inter"
                font.pixelSize: 20
                font.weight: Font.DemiBold
                color: "#ffffff"
            }
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 24
                y: 18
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
                    hint: "Filter: snap, record…"
                }
            }

            Flickable {
                x: 28
                y: 70
                width: win.width - 56
                height: win.height - 90
                contentHeight: flow.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Flow {
                    id: flow
                    width: parent.width
                    spacing: 18

                    Repeater {
                        model: cs.groups
                        Column {
                            id: grp
                            required property var modelData
                            property var shown: modelData.items.filter(it => cs.matches(it))
                            visible: shown.length > 0
                            width: (flow.width - 36) / 3
                            spacing: 6

                            Text {
                                text: grp.modelData.title.toUpperCase()
                                font.family: "JetBrains Mono"
                                font.pixelSize: 10
                                font.letterSpacing: 1.6
                                color: "#8a8a8a"
                                bottomPadding: 2
                            }
                            Repeater {
                                model: grp.shown
                                Item {
                                    required property var modelData
                                    width: grp.width
                                    height: 26
                                    Rectangle {
                                        id: key
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: keyText.implicitWidth + 16
                                        height: 22
                                        radius: 6
                                        color: "#1affffff"
                                        border.color: "#26ffffff"
                                        border.width: 1
                                        Text {
                                            id: keyText
                                            anchors.centerIn: parent
                                            text: parent.parent.modelData[0]
                                            font.family: "JetBrains Mono"
                                            font.pixelSize: 10
                                            color: "#ececec"
                                        }
                                    }
                                    Text {
                                        anchors.left: key.right
                                        anchors.leftMargin: 10
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        elide: Text.ElideRight
                                        text: parent.modelData[1]
                                        font.family: "Inter"
                                        font.pixelSize: 12
                                        color: "#bdbdbd"
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
