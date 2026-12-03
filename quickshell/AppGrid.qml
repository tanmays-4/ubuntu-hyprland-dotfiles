import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick

PanelWindow {
    id: grid

    property bool open: false
    property string q: search.text.trim()
    property int sel: 0

    visible: open
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "launcher"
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
        target: "launcher"
        function toggle(): void { grid.open = !grid.open }
    }
    onOpenChanged: if (open) {
        search.text = ""
        sel = 0
        Qt.callLater(() => search.editor.forceActiveFocus())
    }
    onQChanged: sel = 0

    // ---------- calculator ----------
    property string calc: {
        let e = q.replace(/^=/, "").toLowerCase()
        if (!/\d/.test(e) || !(/[+\-*/^%()]/.test(e) || /sqrt|pi|sin|cos|tan|log|ln/.test(e))) return ""
        e = e.replace(/×/g, "*").replace(/÷/g, "/").replace(/\^/g, "**")
             .replace(/\bpi\b/g, "Math.PI")
             .replace(/\bln\(/g, "Math.log(")
             .replace(/\blog\(/g, "Math.log10(")
             .replace(/\b(sqrt|sin|cos|tan|abs|round|floor|ceil)\(/g, "Math.$1(")
        const rest = e.replace(/Math\.(PI|[a-z0-9]+)/g, "")
        if (/[^0-9+\-*/%().\s,]/.test(rest)) return ""
        try {
            const v = Function('"use strict"; return (' + e + ')')()
            if (typeof v !== "number" || !isFinite(v)) return ""
            return String(Math.round(v * 1e10) / 1e10)
        } catch (err) {
            return ""
        }
    }

    // ---------- web search ----------
    readonly property var engines: [
        { p: "g ",    name: "Google",      url: "https://www.google.com/search?q=" },
        { p: "yt ",   name: "YouTube",     url: "https://www.youtube.com/results?search_query=" },
        { p: "gh ",   name: "GitHub",      url: "https://github.com/search?q=" },
        { p: "w ",    name: "Wikipedia",   url: "https://en.wikipedia.org/w/index.php?search=" },
        { p: "maps ", name: "Google Maps", url: "https://www.google.com/maps/search/" }
    ]
    property var web: {
        const lq = q.toLowerCase()
        for (const e of engines)
            if (lq.startsWith(e.p) && q.length > e.p.length) {
                const term = q.slice(e.p.length)
                return { name: e.name, term: term, url: e.url + encodeURIComponent(term) }
            }
        return null
    }

    // ---------- apps ----------
    property var all: DesktopEntries.applications.values
        .filter(a => !a.noDisplay)
        .slice()
        .sort((a, b) => a.name.localeCompare(b.name))

    function score(a, lq) {
        const n = a.name.toLowerCase()
        if (n.startsWith(lq)) return 0
        if (n.indexOf(lq) !== -1) return 1
        const extra = ((a.genericName || "") + " " + (a.keywords || []).join(" ") + " " + (a.comment || "")).toLowerCase()
        return extra.indexOf(lq) !== -1 ? 2 : 9
    }
    property var apps: {
        if (web) return []
        if (q === "") return all
        const lq = q.toLowerCase()
        return all.map(a => ({ a: a, s: score(a, lq) }))
                  .filter(x => x.s < 9)
                  .sort((x, y) => x.s - y.s || x.a.name.localeCompare(y.a.name))
                  .map(x => x.a)
    }
    property bool fallback: q !== "" && !web && calc === ""
    property int cols: Math.max(1, Math.floor(gv.width / 140))

    // ---------- actions ----------
    function launch(a) {
        if (!a) return
        a.execute()
        open = false
    }
    function openUrl(u) {
        Quickshell.execDetached(["xdg-open", u])
        open = false
    }
    function enter() {
        if (calc !== "") {
            Quickshell.execDetached(["wl-copy", calc])
            Quickshell.execDetached(["notify-send", "-a", "Calculator", "Copied " + calc])
            open = false
        } else if (web) openUrl(web.url)
        else if (apps.length > 0) launch(apps[sel])
        else if (q !== "") openUrl("https://www.google.com/search?q=" + encodeURIComponent(q))
    }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: grid.open = false
        Keys.onDownPressed: grid.sel = Math.min(grid.apps.length - 1, grid.sel + grid.cols)
        Keys.onUpPressed: grid.sel = Math.max(0, grid.sel - grid.cols)
        Keys.onTabPressed: grid.sel = Math.min(grid.apps.length - 1, grid.sel + 1)
        Keys.onBacktabPressed: grid.sel = Math.max(0, grid.sel - 1)

        Rectangle {
            anchors.fill: parent
            color: "#f2000000"
            opacity: grid.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
            MouseArea {
                anchors.fill: parent
                onClicked: grid.open = false
            }
        }

        Column {
            id: content
            anchors.horizontalCenter: parent.horizontalCenter
            y: grid.open ? 70 : 100
            width: Math.min(parent.width - 160, 7 * 140)
            spacing: 18
            opacity: grid.open ? 1 : 0
            Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 180 } }

            // search pill
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 560
                height: 52
                radius: 26
                color: "#1affffff"
                border.color: "#26ffffff"
                border.width: 1

                Canvas {
                    id: glass
                    x: 20
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: 18
                    onPaint: {
                        const g = getContext("2d")
                        g.reset()
                        g.strokeStyle = "#9a9a9a"
                        g.lineWidth = 1.8
                        g.beginPath(); g.arc(7.5, 7.5, 5.5, 0, Math.PI * 2); g.stroke()
                        g.beginPath(); g.moveTo(11.5, 11.5); g.lineTo(16.5, 16.5); g.stroke()
                    }
                }
                Field {
                    id: search
                    anchors.left: glass.right
                    anchors.leftMargin: 14
                    anchors.right: count.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    hint: "Search apps · 25*48 · g, yt, gh, w, maps"
                    onSubmitted: grid.enter()
                }
                Text {
                    id: count
                    anchors.right: parent.right
                    anchors.rightMargin: 20
                    anchors.verticalCenter: parent.verticalCenter
                    text: grid.web ? grid.web.name : grid.apps.length + " apps"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 10
                    color: "#7c7c7c"
                }
            }

            // calculator result
            Rectangle {
                visible: grid.calc !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                width: 560
                height: 64
                radius: 16
                color: "#14ffffff"
                Text {
                    x: 22
                    anchors.verticalCenter: parent.verticalCenter
                    text: "= " + grid.calc
                    font.family: "Inter"
                    font.pixelSize: 26
                    font.weight: Font.DemiBold
                    color: "#ffffff"
                }
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 20
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Enter to copy"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 10
                    color: "#7c7c7c"
                }
            }

            // web search / fallback
            Rectangle {
                visible: grid.web !== null || grid.fallback
                anchors.horizontalCenter: parent.horizontalCenter
                width: 560
                height: 46
                radius: 14
                color: webArea.containsMouse ? "#24ffffff" : "#14ffffff"
                Text {
                    x: 20
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 40
                    elide: Text.ElideRight
                    text: grid.web ? "Search " + grid.web.name + " for “" + grid.web.term + "”"
                                   : "Search Google for “" + grid.q + "”"
                    font.family: "Inter"
                    font.pixelSize: 13
                    color: "#ececec"
                }
                MouseArea {
                    id: webArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: grid.web ? grid.openUrl(grid.web.url)
                                        : grid.openUrl("https://www.google.com/search?q=" + encodeURIComponent(grid.q))
                }
            }

            // app tiles
            GridView {
                id: gv
                width: parent.width
                height: grid.height - content.y - 140 - (grid.calc !== "" ? 82 : 0) - ((grid.web || grid.fallback) ? 64 : 0)
                cellWidth: 140
                cellHeight: 140
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: grid.apps
                currentIndex: grid.sel
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)

                delegate: Item {
                    id: cell
                    required property var modelData
                    required property int index
                    width: 140
                    height: 140

                    Rectangle {
                        anchors.centerIn: parent
                        width: 118
                        height: 118
                        radius: 24
                        color: grid.sel === cell.index ? "#29ffffff" : (tileArea.containsMouse ? "#1affffff" : "#0dffffff")
                        Behavior on color { ColorAnimation { duration: 100 } }

                        IconImage {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 18
                            implicitSize: 52
                            source: Quickshell.iconPath(cell.modelData.icon, "application-x-executable")
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 78
                            width: 104
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            text: cell.modelData.name
                            font.family: "Inter"
                            font.pixelSize: 11
                            color: "#e6e6e6"
                        }
                        MouseArea {
                            id: tileArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: grid.launch(cell.modelData)
                        }
                    }
                }
            }
        }
    }
}
