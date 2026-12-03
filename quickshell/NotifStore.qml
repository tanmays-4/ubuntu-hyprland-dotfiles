pragma Singleton

import Quickshell
import QtQuick

Singleton {
    property bool dnd: false
    property var history: []       // newest first
    property int unread: 0

    function add(n) {
        history = [n].concat(history).slice(0, 60)
        unread++
    }
    function remove(id) { history = history.filter(x => x.id !== id) }
    function clear() {
        history = []
        unread = 0
    }
    function markRead() { unread = 0 }
}
