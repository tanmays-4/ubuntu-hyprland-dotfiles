pragma Singleton

import Quickshell
import QtQuick

Singleton {
    id: fs

    property bool running: false
    property bool onBreak: false
    property int totalSecs: 1500
    property real endsAt: 0
    property int remaining: 0
    property string label: ""
    property string habitId: ""
    property string lastFinished: ""       // "focus" | "break" | ""
    property bool prevDnd: false
    property var minutesToday: ({})        // habit id -> minutes focused today
    property string day: TodoStore.today
    onDayChanged: minutesToday = ({})
    readonly property real progress: totalSecs > 0 ? 1 - remaining / totalSecs : 0

    Timer {
        interval: 1000
        repeat: true
        running: fs.running
        onTriggered: fs.tick()
    }

    function fmt(s) {
        const m = Math.floor(s / 60), r = s % 60
        return (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r
    }

    // "UPSC study 1 hour" -> 60, "Read 20 min" -> 20, otherwise 25
    function targetFor(it) {
        const t = ((it && it.text) || "").toLowerCase()
        let m = /(\d+(?:\.\d+)?)\s*(?:h|hr|hrs|hour|hours)\b/.exec(t)
        if (m) return Math.round(Number(m[1]) * 60)
        m = /(\d+)\s*(?:m|min|mins|minute|minutes)\b/.exec(t)
        if (m) return Number(m[1])
        if (/\b(an|one) hour\b/.test(t)) return 60
        return 25
    }
    function minutesFor(id) { return minutesToday[id] || 0 }

    function begin(mins, lbl, hid, brk) {
        if (!running) prevDnd = NotifStore.dnd
        onBreak = brk
        label = lbl
        habitId = hid || ""
        totalSecs = mins * 60
        endsAt = Date.now() + totalSecs * 1000
        remaining = totalSecs
        NotifStore.dnd = brk ? prevDnd : true
        lastFinished = ""
        running = true
    }
    function start(mins, lbl, hid) { begin(mins, lbl || "Focus", hid, false) }
    function startBreak(mins) { begin(mins || 5, "Break", "", true) }
    function addMinutes(n) {
        endsAt += n * 60000
        totalSecs += n * 60
        tick()
    }

    function tick() {
        remaining = Math.max(0, Math.round((endsAt - Date.now()) / 1000))
        if (running && remaining === 0) finish()
    }

    function stop() {
        if (!running) return
        if (!onBreak) credit(Math.floor((totalSecs - remaining) / 60))
        running = false
        NotifStore.dnd = prevDnd
        lastFinished = ""
    }

    function finish() {
        running = false
        NotifStore.dnd = prevDnd
        if (onBreak) {
            lastFinished = "break"
            notify("Break over", "Ready for the next session?")
        } else {
            lastFinished = "focus"
            credit(Math.round(totalSecs / 60))
            notify("Focus session done ✓", label + " · " + Math.round(totalSecs / 60) + " min. Take a 5 min break.")
        }
    }

    function notify(title, body) {
        Quickshell.execDetached(["notify-send", "-a", "Focus", title, body])
        Quickshell.execDetached(["sh", "-c", "pw-play /usr/share/sounds/freedesktop/stereo/complete.oga 2>/dev/null || true"])
    }

    // add focus minutes to a habit; tick it when the target is reached
    function credit(mins) {
        if (!habitId || mins <= 0) return
        const m = Object.assign({}, minutesToday)
        m[habitId] = (m[habitId] || 0) + mins
        minutesToday = m
        const it = TodoStore.find(habitId)
        if (!it) return
        const doneToday = Array.isArray(it.doneDates) ? it.doneDates.indexOf(TodoStore.today) !== -1 : it.done
        if (m[habitId] >= targetFor(it) && !doneToday) TodoStore.toggle(habitId)
    }
}
