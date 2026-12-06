import QtQuick
import Quickshell

// Your dates, shared by the widget and the settings, and the reminders:
// a notification the day before and on the day (from 9 in the morning).
Scope {
    id: root
    property var plugin

    // [{ id, name, date: "2026-12-31" }]
    property var events: plugin?.get("events", []) ?? []
    property bool remind: plugin?.get("remind", true) ?? true
    function save() { plugin.set("events", events) }
    function add(name, date) {
        events = events.concat([{ id: String(Date.now()), name: name, date: date }])
        save()
    }
    function remove(id) { events = events.filter(e => e.id !== id); save() }
    function setRemind(on) { remind = on; plugin.set("remind", on) }

    function key(d) { return Qt.formatDate(d, "yyyy-MM-dd") }
    property string today: key(new Date())
    // whole days from today (0 = today, negative = past)
    function daysLeft(date) {
        const [y, m, d] = date.split("-").map(Number)
        const [ty, tm, td] = today.split("-").map(Number)
        return Math.round((Date.UTC(y, m - 1, d) - Date.UTC(ty, tm - 1, td)) / 86400000)
    }
    // today and later, soonest first
    readonly property var upcoming: (today, events.filter(e => daysLeft(e.date) >= 0).sort((a, b) => a.date < b.date ? -1 : 1))
    readonly property var past: (today, events.filter(e => daysLeft(e.date) < 0))
    function words(n) { return n === 0 ? "Today" : n === 1 ? "Tomorrow" : n + " days" }
    // "2026-12-31" -> "Thu, 31 Dec"
    function pretty(date) { const [y, m, d] = date.split("-").map(Number); return Qt.formatDate(new Date(y, m - 1, d), "ddd, d MMM" + (y !== new Date().getFullYear() ? " yyyy" : "")) }

    // reminders: checked every 10 minutes, each one once (remembered by id + day)
    Timer {
        interval: 600000; running: !!root.plugin; repeat: true; triggeredOnStart: true
        onTriggered: {
            root.today = root.key(new Date())
            if (!root.remind || new Date().getHours() < 9) return
            const told = root.plugin.get("told", [])
            let changed = false
            for (const e of root.upcoming) {
                const n = root.daysLeft(e.date)
                if (n > 1) continue
                const tag = e.id + ":" + n
                if (told.includes(tag)) continue
                root.plugin.notify(n === 0 ? e.name + " is today" : e.name + " is tomorrow", root.pretty(e.date))
                told.push(tag); changed = true
            }
            if (changed) root.plugin.set("told", told.slice(-100))
        }
    }
}
