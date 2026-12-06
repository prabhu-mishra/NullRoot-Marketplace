import QtQuick
import Quickshell

// Your habits and the days you did them, shared by the widget and the settings,
// and the evening reminder.
Scope {
    id: root
    property var plugin

    // [{ id, name, done: ["2026-12-07", …] }]  (a year of days is kept)
    property var habits: plugin?.get("habits", []) ?? []
    property bool remind: plugin?.get("remind", false) ?? false
    property int remindHour: plugin?.get("remindHour", 21) ?? 21
    function setRemind(on) { remind = on; plugin.set("remind", on) }
    function setRemindHour(h) { remindHour = h; plugin.set("remindHour", h) }

    function save() { plugin.set("habits", habits) }
    function add(name) { habits = habits.concat([{ id: String(Date.now()), name: name, done: [] }]); save() }
    function remove(id) { habits = habits.filter(h => h.id !== id); save() }
    function move(id, dir) {
        const l = habits.slice(), i = l.findIndex(h => h.id === id), j = i + dir
        if (i < 0 || j < 0 || j >= l.length) return
        const t = l[i]; l[i] = l[j]; l[j] = t
        habits = l; save()
    }
    // tick or untick a day (today by default)
    function toggle(id, day) {
        day = day ?? today
        const cut = key(new Date(Date.now() - 366 * 86400000))
        habits = habits.map(h => {
            if (h.id !== id) return h
            const has = h.done.includes(day)
            return Object.assign({}, h, { done: (has ? h.done.filter(x => x !== day) : h.done.concat([day])).filter(x => x >= cut).sort() })
        })
        save()
    }

    function key(d) { return Qt.formatDate(d, "yyyy-MM-dd") }
    function dayKey(back) { return key(new Date(Date.now() - back * 86400000)) }
    property string today: key(new Date())
    function isDone(h, day) { return h.done.includes(day ?? today) }
    readonly property int doneToday: (today, habits.filter(h => h.done.includes(today)).length)
    // days in a row up to today; today not done yet doesn't break it
    function streak(h) {
        let n = 0, back = h.done.includes(today) ? 0 : 1
        while (h.done.includes(dayKey(back))) { n++; back++ }
        return n
    }
    // the last 7 days, oldest first: [{ key, label }]
    readonly property var week: (today, [6, 5, 4, 3, 2, 1, 0].map(b => ({ key: dayKey(b), label: Qt.formatDate(new Date(Date.now() - b * 86400000), "ddd").slice(0, 1) })))

    // a new day, and the evening reminder (once a day, if some are left)
    Timer {
        interval: 60000; running: !!root.plugin; repeat: true; triggeredOnStart: true
        onTriggered: {
            root.today = root.key(new Date())
            if (!root.remind || new Date().getHours() < root.remindHour) return
            if (root.plugin.get("remindedOn", "") === root.today) return
            const left = root.habits.filter(h => !h.done.includes(root.today))
            if (!left.length) return
            root.plugin.set("remindedOn", root.today)
            root.plugin.notify(left.length === 1 ? "One habit left today" : left.length + " habits left today", left.map(h => h.name).join(", "))
        }
    }
}
