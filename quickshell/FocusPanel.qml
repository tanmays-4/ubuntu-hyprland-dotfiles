import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

PanelWindow {
    id: fp

    property bool open: false
    property real closedAt: 0
    property int minutes: 50
    property string pickId: ""
    property var choices: TodoStore.myDayItems.filter(it => !it.done)
                              .sort((a, b) => (b.habit ? 1 : 0) - (a.habit ? 1 : 0)).slice(0, 6)

    visible: open
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "focus"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true }
    margins { top: 46 }
    implicitWidth: 380
    implicitHeight: card.height + 12
    color: "transparent"

    HyprlandFocusGrab {
        windows: [ fp ]
        active: fp.open
        onCleared: fp.open = false
    }

    IpcHandler {
        target: "focus"
        function toggle(): void {
            if (fp.open) {
                fp.open = false
                return
            }
            if (Date.now() - fp.closedAt < 300) return
            fp.open = true
        }
    }

    onOpenChanged: {
        if (open) keys.forceActiveFocus()
        else closedAt = Date.now()
    }

    function pick(it) {
        pickId = it ? it.id : ""
        if (it && it.habit) minutes = Math.min(90, FocusStore.targetFor(it) - FocusStore.minutesFor(it.id)) || 25
    }

    component Pill: Rectangle {
        id: pl
        property string label: ""
        property bool on: false
        signal clicked()
        width: plText.implicitWidth + 24
        height: 30
        radius: 15
        color: on ? "#ececec" : (plArea.containsMouse ? "#26ffffff" : "#14ffffff")
        Text {
            id: plText
            anchors.centerIn: parent
            text: pl.label
            font.family: "Inter"
            font.pixelSize: 12
            color: pl.on ? "#0a0a0b" : "#ececec"
        }
        MouseArea {
            id: plArea
            anchors.fill: parent
            hoverEnabled: true
            onClicked: pl.clicked()
        }
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: fp.open = false

        Rectangle {
            id: card
            y: 4
            width: 380
            height: col.implicitHeight + 36
            radius: 18
            color: "#e60a0a0b"
            border.color: "#1affffff"
            border.width: 1
            transformOrigin: Item.Top
            scale: fp.open ? 1 : 0.92
            opacity: fp.open ? 1 : 0
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 150 } }

            Column {
                id: col
                x: 18
                y: 18
                width: card.width - 36
                spacing: 14

                Text {
                    text: FocusStore.running ? (FocusStore.onBreak ? "BREAK" : "FOCUSING") : "FOCUS"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 10
                    font.letterSpacing: 2
                    color: "#8a8a8a"
                }

                // ----- running view -----
                Item {
                    visible: FocusStore.running
                    width: col.width
                    height: 170

                    Canvas {
                        id: ring
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 150
                        height: 150
                        property real p: FocusStore.progress
                        onPChanged: requestPaint()
                        onPaint: {
                            const g = getContext("2d")
                            g.reset()
                            g.lineWidth = 6
                            g.lineCap = "round"
                            g.strokeStyle = "#1fffffff"
                            g.beginPath(); g.arc(75, 75, 68, 0, Math.PI * 2); g.stroke()
                            g.strokeStyle = FocusStore.onBreak ? "#4ade80" : "#ececec"
                            g.beginPath(); g.arc(75, 75, 68, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * p); g.stroke()
                        }
                    }
                    Column {
                        anchors.centerIn: ring
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: FocusStore.fmt(FocusStore.remaining)
                            font.family: "Inter"
                            font.pixelSize: 32
                            font.weight: Font.DemiBold
                            color: "#ffffff"
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 120
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: FocusStore.label
                            font.family: "Inter"
                            font.pixelSize: 11
                            color: "#9a9a9a"
                        }
                    }
                }

                Text {
                    visible: FocusStore.running && !FocusStore.onBreak
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Do Not Disturb is on"
                    font.family: "Inter"
                    font.pixelSize: 10
                    color: "#6e6e6e"
                }

                Row {
                    visible: FocusStore.running
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8
                    Pill { label: "+5 min"; onClicked: FocusStore.addMinutes(5) }
                    Pill { label: "Stop"; onClicked: FocusStore.stop() }
                }

                // ----- setup view -----
                Flow {
                    visible: !FocusStore.running
                    width: col.width
                    spacing: 6
                    Repeater {
                        model: [25, 50, 60, 90]
                        Pill {
                            required property int modelData
                            label: modelData + " min"
                            on: fp.minutes === modelData
                            onClicked: fp.minutes = modelData
                        }
                    }
                }

                Text {
                    visible: !FocusStore.running
                    text: "WORKING ON"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 9
                    font.letterSpacing: 1.4
                    color: "#7c7c7c"
                }

                Column {
                    visible: !FocusStore.running
                    width: col.width
                    spacing: 2

                    Repeater {
                        model: [null].concat(fp.choices)
                        Rectangle {
                            id: ch
                            required property var modelData
                            property bool on: fp.pickId === (modelData ? modelData.id : "")
                            width: col.width
                            height: 32
                            radius: 8
                            color: on ? "#1fffffff" : (chArea.containsMouse ? "#0fffffff" : "transparent")
                            Rectangle {
                                id: dot
                                x: 10
                                anchors.verticalCenter: parent.verticalCenter
                                width: 12
                                height: 12
                                radius: 6
                                color: ch.on ? (ch.modelData && ch.modelData.habit ? "#fbbf24" : "#ececec") : "transparent"
                                border.color: ch.modelData && ch.modelData.habit ? "#c9a24a" : "#8a8a8a"
                                border.width: 1.2
                            }
                            Text {
                                anchors.left: dot.right
                                anchors.leftMargin: 10
                                anchors.right: prog.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                text: ch.modelData ? (ch.modelData.habit ? "♥ " : "") + ch.modelData.text : "Nothing specific"
                                font.family: "Inter"
                                font.pixelSize: 12
                                color: "#dcdcdc"
                            }
                            Text {
                                id: prog
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                visible: ch.modelData !== null && !!ch.modelData.habit
                                text: ch.modelData ? FocusStore.minutesFor(ch.modelData.id) + "/" + FocusStore.targetFor(ch.modelData) + " min" : ""
                                font.family: "JetBrains Mono"
                                font.pixelSize: 9
                                color: "#c9a24a"
                            }
                            MouseArea {
                                id: chArea
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: fp.pick(ch.modelData)
                            }
                        }
                    }
                }

                Row {
                    visible: !FocusStore.running
                    spacing: 8
                    Rectangle {
                        width: startText.implicitWidth + 32
                        height: 34
                        radius: 17
                        color: startArea.containsMouse ? "#ffffff" : "#ececec"
                        Text {
                            id: startText
                            anchors.centerIn: parent
                            text: "Start " + fp.minutes + " min focus"
                            font.family: "Inter"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: "#0a0a0b"
                        }
                        MouseArea {
                            id: startArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                const it = fp.choices.find(x => x.id === fp.pickId)
                                FocusStore.start(fp.minutes, it ? it.text : "Focus", fp.pickId)
                                fp.open = false
                            }
                        }
                    }
                    Pill {
                        visible: FocusStore.lastFinished === "focus"
                        label: "5 min break"
                        onClicked: {
                            FocusStore.startBreak(5)
                            fp.open = false
                        }
                    }
                }
            }
        }
    }
}
