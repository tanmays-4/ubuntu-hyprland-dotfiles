import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: cb

    property bool open: false
    property var items: []
    property int sel: 0
    property var shown: items.filter(it => search.text === "" || it.text.toLowerCase().indexOf(search.text.toLowerCase()) !== -1)

    visible: open
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "clipboard"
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
        target: "clipboard"
        function toggle(): void { cb.open = !cb.open }
    }

    onOpenChanged: {
        if (open) {
            search.text = ""
            sel = 0
            loader.running = true
            Qt.callLater(() => search.editor.forceActiveFocus())
        }
    }
    onShownChanged: sel = 0

    Process {
        id: loader
        command: ["python3", Quickshell.env("HOME") + "/.config/quickshell/scripts/clip.py"]
        stdout: StdioCollector {
            id: lout
            onStreamFinished: {
                try { cb.items = JSON.parse(lout.text) } catch (e) { cb.items = [] }
            }
        }
    }

    function copy(it) {
        if (!it) return
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | cliphist decode | wl-copy", "_", it.line])
        open = false
    }
    function remove(it) {
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | cliphist delete", "_", it.line])
        items = items.filter(x => x.id !== it.id)
    }
    function wipe() {
        Quickshell.execDetached(["cliphist", "wipe"])
        items = []
    }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: cb.open = false
        Keys.onUpPressed: cb.sel = Math.max(0, cb.sel - 1)
        Keys.onDownPressed: cb.sel = Math.min(cb.shown.length - 1, cb.sel + 1)
        Keys.onReturnPressed: cb.copy(cb.shown[cb.sel])

        Rectangle {
            anchors.fill: parent
            color: "#80000000"
            MouseArea {
                anchors.fill: parent
                onClicked: cb.open = false
            }
        }

        Rectangle {
            id: win
            anchors.centerIn: parent
            width: 560
            height: Math.min(600, parent.height - 120)
            radius: 18
            color: "#f00b0b0d"
            border.color: "#1affffff"
            border.width: 1

            MouseArea { anchors.fill: parent }

            Text {
                x: 20
                y: 18
                text: "Clipboard"
                font.family: "Inter"
                font.pixelSize: 17
                font.weight: Font.DemiBold
                color: "#ffffff"
            }
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 16
                y: 16
                visible: cb.items.length > 0
                width: wipeText.implicitWidth + 20
                height: 26
                radius: 13
                color: wipeArea.containsMouse ? "#26ffffff" : "#14ffffff"
                Text {
                    id: wipeText
                    anchors.centerIn: parent
                    text: "Clear all"
                    font.family: "Inter"
                    font.pixelSize: 11
                    color: "#dcdcdc"
                }
                MouseArea {
                    id: wipeArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: cb.wipe()
                }
            }

            Rectangle {
                x: 16
                y: 56
                width: parent.width - 32
                height: 38
                radius: 19
                color: "#14ffffff"
                Field {
                    id: search
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    hint: "Search clipboard"
                    onSubmitted: cb.copy(cb.shown[cb.sel])
                }
            }

            ListView {
                id: list
                x: 16
                y: 106
                width: parent.width - 32
                height: parent.height - 106 - 16
                clip: true
                spacing: 6
                boundsBehavior: Flickable.StopAtBounds
                model: cb.shown
                currentIndex: cb.sel
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    width: list.width
                    height: modelData.image !== "" ? 110 : Math.min(64, txt.implicitHeight + 22)
                    radius: 10
                    color: cb.sel === index ? "#29ffffff" : (rh.hovered ? "#1affffff" : "#0fffffff")
                    HoverHandler { id: rh }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: cb.copy(row.modelData)
                    }

                    Image {
                        visible: row.modelData.image !== ""
                        x: 12
                        y: 10
                        width: 150
                        height: 90
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        source: row.modelData.image !== "" ? "file://" + row.modelData.image : ""
                    }
                    Text {
                        id: txt
                        x: row.modelData.image !== "" ? 176 : 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: row.width - x - 40
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: row.modelData.text
                        font.family: row.modelData.image !== "" ? "JetBrains Mono" : "Inter"
                        font.pixelSize: 12
                        color: "#e6e6e6"
                    }
                    Text {
                        visible: rh.hovered
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        y: 8
                        text: "×"
                        font.pixelSize: 15
                        color: "#9a9a9a"
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            onClicked: cb.remove(row.modelData)
                        }
                    }
                }
            }

            Text {
                visible: cb.shown.length === 0
                anchors.centerIn: list
                text: cb.items.length === 0 ? "Nothing copied yet" : "No matches"
                font.family: "Inter"
                font.pixelSize: 12
                color: "#5c5c5c"
            }
        }
    }
}
