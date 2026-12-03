import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Notifications
import QtQuick

PanelWindow {
    id: pop

    property var popups: []

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "notifications"
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        right: true
    }
    margins {
        top: 52
        right: 12
    }
    implicitWidth: 360
    implicitHeight: Math.max(1, col.implicitHeight)
    color: "transparent"
    visible: popups.length > 0
    mask: Region { item: col }

    function removePopup(n) { popups = popups.filter(x => x !== n) }

    NotificationServer {
        id: server
        keepOnReload: false
        actionsSupported: true
        bodySupported: true
        imageSupported: true

        onNotification: n => {
            n.tracked = true
            NotifStore.add({
                id: Date.now() + Math.random(),
                app: n.appName || "",
                icon: n.appIcon || "",
                image: n.image || "",
                summary: n.summary || "",
                body: n.body || "",
                time: Date.now()
            })
            n.closed.connect(() => pop.removePopup(n))
            const critical = n.urgency === NotificationUrgency.Critical
            if (NotifStore.dnd && !critical) return
            pop.popups = [n].concat(pop.popups).slice(0, 4)
        }
    }

    Column {
        id: col
        width: parent.width
        spacing: 8

        Repeater {
            model: pop.popups

            Rectangle {
                id: card
                required property var modelData
                property var n: modelData
                property bool critical: n.urgency === NotificationUrgency.Critical

                width: col.width
                height: content.implicitHeight + 24
                radius: 14
                color: "#e60a0a0b"
                border.color: critical ? "#80f87171" : "#1affffff"
                border.width: 1

                Timer {
                    interval: 6000
                    running: !card.critical
                    onTriggered: {
                        pop.removePopup(card.n)
                        card.n.expire()
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        const def = card.n.actions.find(a => a.identifier === "default")
                        if (def) def.invoke()
                        else card.n.dismiss()
                        pop.removePopup(card.n)
                    }
                }

                Row {
                    id: content
                    x: 12
                    y: 12
                    width: card.width - 24
                    spacing: 12

                    IconImage {
                        implicitSize: 32
                        source: card.n.image !== "" ? card.n.image
                              : Quickshell.iconPath(card.n.appIcon || "dialog-information", "dialog-information")
                    }

                    Column {
                        width: parent.width - 44
                        spacing: 3

                        Text {
                            width: parent.width - 20
                            elide: Text.ElideRight
                            text: card.n.appName
                            font.family: "JetBrains Mono"
                            font.pixelSize: 9
                            color: "#7c7c7c"
                        }
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: card.n.summary
                            font.family: "Inter"
                            font.pixelSize: 13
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
                            text: card.n.body
                            font.family: "Inter"
                            font.pixelSize: 11
                            color: "#bdbdbd"
                        }
                        Flow {
                            visible: card.n.actions.length > 0
                            width: parent.width
                            spacing: 6
                            topPadding: 4
                            Repeater {
                                model: card.n.actions.filter(a => a.identifier !== "default")
                                Rectangle {
                                    required property var modelData
                                    width: aText.implicitWidth + 20
                                    height: 24
                                    radius: 12
                                    color: aArea.containsMouse ? "#2affffff" : "#14ffffff"
                                    Text {
                                        id: aText
                                        anchors.centerIn: parent
                                        text: parent.modelData.text
                                        font.family: "Inter"
                                        font.pixelSize: 11
                                        color: "#ececec"
                                    }
                                    MouseArea {
                                        id: aArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onClicked: {
                                            parent.modelData.invoke()
                                            pop.removePopup(card.n)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    y: 8
                    text: "×"
                    font.pixelSize: 15
                    color: "#8a8a8a"
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        onClicked: {
                            card.n.dismiss()
                            pop.removePopup(card.n)
                        }
                    }
                }
            }
        }
    }
}
