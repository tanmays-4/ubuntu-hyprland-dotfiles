import Quickshell
import Quickshell.Hyprland
import QtQuick

Row {
    spacing: 8

    // recording indicator
    Rectangle {
        visible: RecordStore.recording
        anchors.verticalCenter: parent.verticalCenter
        height: 24
        radius: 12
        width: recRow.implicitWidth + 16
        color: "#33ef4444"
        Row {
            id: recRow
            anchors.centerIn: parent
            spacing: 6
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 8
                height: 8
                radius: 4
                color: "#ef4444"
                SequentialAnimation on opacity {
                    running: RecordStore.recording
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.3; duration: 700 }
                    NumberAnimation { to: 1; duration: 700 }
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "REC " + RecordStore.fmt(RecordStore.elapsed)
                font.family: "JetBrains Mono"
                font.pixelSize: 11
                color: "#fca5a5"
            }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: RecordStore.stop()
        }
    }

    // focus timer pill (only while a session runs)
    Rectangle {
        visible: FocusStore.running
        anchors.verticalCenter: parent.verticalCenter
        height: 24
        radius: 12
        width: fRow.implicitWidth + 16
        color: FocusStore.onBreak ? "#264ade80" : "#26ffffff"

        Row {
            id: fRow
            anchors.centerIn: parent
            spacing: 6
            Canvas {
                width: 14
                height: 14
                anchors.verticalCenter: parent.verticalCenter
                property real p: FocusStore.progress
                onPChanged: requestPaint()
                onPaint: {
                    const g = getContext("2d")
                    g.reset()
                    g.lineWidth = 2
                    g.strokeStyle = "#40ffffff"
                    g.beginPath(); g.arc(7, 7, 5.5, 0, Math.PI * 2); g.stroke()
                    g.strokeStyle = FocusStore.onBreak ? "#4ade80" : "#ececec"
                    g.beginPath(); g.arc(7, 7, 5.5, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * p); g.stroke()
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: FocusStore.fmt(FocusStore.remaining)
                font.family: "JetBrains Mono"
                font.pixelSize: 11
                font.weight: Font.Medium
                color: "#ececec"
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 90)
                elide: Text.ElideRight
                text: FocusStore.label
                font.family: "Inter"
                font.pixelSize: 11
                color: "#9a9a9a"
            }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: Hyprland.dispatch("exec qs ipc call focus toggle")
        }
    }

    // bell: click = notification centre, right-click = Do Not Disturb
    Item {
        width: 22
        height: 22
        anchors.verticalCenter: parent.verticalCenter

        Canvas {
            anchors.fill: parent
            property bool dnd: NotifStore.dnd
            onDndChanged: requestPaint()
            onPaint: {
                const g = getContext("2d")
                g.reset()
                g.strokeStyle = "#dcdcdc"
                g.fillStyle = "#dcdcdc"
                g.lineWidth = 1.4
                g.beginPath()
                g.moveTo(5, 15)
                g.lineTo(17, 15)
                g.lineTo(15.5, 13)
                g.lineTo(15.5, 9)
                g.arc(11, 9, 4.5, 0, Math.PI, true)
                g.lineTo(6.5, 13)
                g.closePath()
                g.stroke()
                g.beginPath(); g.arc(11, 17.5, 1.6, 0, Math.PI * 2); g.fill()
                if (dnd) {
                    g.beginPath(); g.moveTo(4, 4); g.lineTo(18, 18); g.stroke()
                }
            }
        }
        Rectangle {
            visible: NotifStore.unread > 0 && !NotifStore.dnd
            x: 14
            y: 2
            width: 6
            height: 6
            radius: 3
            color: "#ffffff"
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) NotifStore.dnd = !NotifStore.dnd
                else Hyprland.dispatch("exec qs ipc call notifs toggle")
            }
        }
    }
}
