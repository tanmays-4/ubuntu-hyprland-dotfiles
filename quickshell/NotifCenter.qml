import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick

PanelWindow {
    id: nc

    property bool open: false
    property real closedAt: 0

    visible: open
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "notifcenter"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        bottom: true
        right: true
    }
    margins {
        top: 46
        bottom: 12
        right: 12
    }
    implicitWidth: 380
    color: "transparent"

    HyprlandFocusGrab {
        windows: [ nc ]
        active: nc.open
        onCleared: nc.open = false
    }

    IpcHandler {
        target: "notifs"
        function toggle(): void {
            if (nc.open) {
                nc.open = false
                return
            }
            if (Date.now() - nc.closedAt < 300) return
            nc.open = true
        }
        function dnd(): void { NotifStore.dnd = !NotifStore.dnd }
    }

    onOpenChanged: {
        if (open) {
            NotifStore.markRead()
            keys.forceActiveFocus()
        } else closedAt = Date.now()
    }

    SystemClock {
        id: clk
        precision: SystemClock.Minutes
    }
    function ago(t) {
        const m = Math.floor((clk.date.getTime() - t) / 60000)
        if (m < 1) return "now"
        if (m < 60) return m + "m ago"
        if (m < 1440) return Math.floor(m / 60) + "h ago"
        return Math.floor(m / 1440) + "d ago"
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: nc.open = false

        Rectangle {
            anchors.fill: parent
            radius: 18
            color: "#e60a0a0b"
            border.color: "#1affffff"
            border.width: 1
            opacity: nc.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }

            Text {
                x: 20
                y: 18
                text: "Notifications"
                font.family: "Inter"
                font.pixelSize: 17
                font.weight: Font.DemiBold
                color: "#ffffff"
            }

            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 16
                y: 16
                visible: NotifStore.history.length > 0
                width: clearText.implicitWidth + 20
                height: 26
                radius: 13
                color: clearArea.containsMouse ? "#26ffffff" : "#14ffffff"
                Text {
                    id: clearText
                    anchors.centerIn: parent
                    text: "Clear all"
                    font.family: "Inter"
                    font.pixelSize: 11
                    color: "#dcdcdc"
                }
                MouseArea {
                    id: clearArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: NotifStore.clear()
                }
            }

            // DND switch
            Rectangle {
                x: 16
                y: 56
                width: parent.width - 32
                height: 44
                radius: 12
                color: "#12ffffff"
                Text {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Do not disturb"
                    font.family: "Inter"
                    font.pixelSize: 13
                    color: "#ececec"
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 40
                    height: 22
                    radius: 11
                    color: NotifStore.dnd ? "#ececec" : "#26ffffff"
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Rectangle {
                        y: 3
                        x: NotifStore.dnd ? parent.width - width - 3 : 3
                        width: 16
                        height: 16
                        radius: 8
                        color: NotifStore.dnd ? "#0a0a0b" : "#ececec"
                        Behavior on x { NumberAnimation { duration: 150 } }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: NotifStore.dnd = !NotifStore.dnd
                }
            }

            // Night light switch
            Rectangle {
                x: 16
                y: 106
                width: parent.width - 32
                height: 44
                radius: 12
                color: "#12ffffff"
                Text {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Night light" + (NightLight.auto ? "   ·   auto 7:30 PM – 6:30 AM" : "")
                    font.family: "Inter"
                    font.pixelSize: 13
                    color: "#ececec"
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 40
                    height: 22
                    radius: 11
                    color: NightLight.on ? "#fbbf24" : "#26ffffff"
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Rectangle {
                        y: 3
                        x: NightLight.on ? parent.width - width - 3 : 3
                        width: 16
                        height: 16
                        radius: 8
                        color: NightLight.on ? "#0a0a0b" : "#ececec"
                        Behavior on x { NumberAnimation { duration: 150 } }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: NightLight.toggle()
                }
            }

            ListView {
                id: list
                x: 16
                y: 162
                width: parent.width - 32
                height: parent.height - 162 - 16
                clip: true
                spacing: 8
                boundsBehavior: Flickable.StopAtBounds
                model: NotifStore.history

                delegate: Rectangle {
                    id: item
                    required property var modelData
                    width: list.width
                    height: body.implicitHeight + 24
                    radius: 12
                    color: hov.hovered ? "#1affffff" : "#12ffffff"
                    HoverHandler { id: hov }

                    Row {
                        id: body
                        x: 12
                        y: 12
                        width: item.width - 24
                        spacing: 10

                        IconImage {
                            implicitSize: 26
                            source: item.modelData.image !== "" ? item.modelData.image
                                  : Quickshell.iconPath(item.modelData.icon || "dialog-information", "dialog-information")
                        }
                        Column {
                            width: parent.width - 36
                            spacing: 2
                            Text {
                                width: parent.width - 24
                                elide: Text.ElideRight
                                text: item.modelData.app + "  ·  " + nc.ago(item.modelData.time)
                                font.family: "JetBrains Mono"
                                font.pixelSize: 9
                                color: "#7c7c7c"
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: item.modelData.summary
                                font.family: "Inter"
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: "#f0f0f0"
                            }
                            Text {
                                visible: text !== ""
                                width: parent.width
                                wrapMode: Text.Wrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                                text: item.modelData.body
                                font.family: "Inter"
                                font.pixelSize: 11
                                color: "#a8a8a8"
                            }
                        }
                    }

                    Text {
                        visible: hov.hovered
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        y: 8
                        text: "×"
                        font.pixelSize: 14
                        color: "#9a9a9a"
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            onClicked: NotifStore.remove(item.modelData.id)
                        }
                    }
                }
            }

            Text {
                visible: NotifStore.history.length === 0
                anchors.centerIn: list
                text: "No notifications"
                font.family: "Inter"
                font.pixelSize: 12
                color: "#5c5c5c"
            }
        }
    }
}
