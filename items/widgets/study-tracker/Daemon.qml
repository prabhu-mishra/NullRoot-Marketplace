import QtQuick
import Quickshell

// Study time per subject, shared by the widget and the settings: the running
// timer, a year of days, the daily goal and its notification.
Scope {
    id: root
    property var plugin

    // ready-made subject lists; "custom" starts empty
    readonly property var presets: ({
        upsc:    ["History", "Geography", "Polity", "Economy", "Environment", "Science & Tech", "Current affairs", "Ethics", "CSAT", "Optional", "Answer writing"],
        ssc:     ["Quant", "Reasoning", "English", "General awareness", "Current affairs", "Mock tests"],
        banking: ["Quant", "Reasoning", "English", "Banking awareness", "Computer", "Current affairs", "Mock tests"],
        custom:  []
    })

    // [{ id, name }]
    property var subjects: plugin?.get("subjects", null) ?? presets.upsc.map((n, i) => ({ id: "upsc" + i, name: n }))
    // { "2026-12-10": { s0: 75, s3: 40 } }  minutes, a year kept
    property var days: plugin?.get("days", {}) ?? {}
    // { id, since }: the subject being studied now, and when it started (ms)
    property var running: plugin?.get("running", null) ?? null
    property int goal: plugin?.get("goal", 360) ?? 360        // minutes a day
    property bool notifyGoal: plugin?.get("notifyGoal", true) ?? true

    property real now: Date.now()
    property string today: key(new Date())
    function key(d) { return Qt.formatDate(d, "yyyy-MM-dd") }
    function dayKey(back) { return key(new Date(Date.now() - back * 86400000)) }

    // ── subjects ──
    function saveSubjects() { plugin.set("subjects", subjects) }
    function addSubject(name) { subjects = subjects.concat([{ id: "s" + Date.now(), name: name }]); saveSubjects() }
    function removeSubject(id) { if (running?.id === id) stop(); subjects = subjects.filter(s => s.id !== id); saveSubjects() }
    function moveSubject(id, dir) {
        const l = subjects.slice(), i = l.findIndex(s => s.id === id), j = i + dir
        if (i < 0 || j < 0 || j >= l.length) return
        const t = l[i]; l[i] = l[j]; l[j] = t
        subjects = l; saveSubjects()
    }
    // a ready-made list; the time already studied stays with the old ids
    function usePreset(name) {
        if (running) stop()
        subjects = (presets[name] ?? []).map((n, i) => ({ id: name + i, name: n }))
        saveSubjects()
    }
    function setGoal(m) { goal = m; plugin.set("goal", m) }
    function setNotifyGoal(on) { notifyGoal = on; plugin.set("notifyGoal", on) }

    // ── the timer ──
    // add minutes to a subject on a day (split at midnight by the caller)
    function addMinutes(day, id, m) {
        if (m <= 0) return
        const d = Object.assign({}, days)
        const row = Object.assign({}, d[day] ?? {})
        row[id] = (row[id] ?? 0) + m
        d[day] = row
        // keep a year
        const cut = key(new Date(Date.now() - 366 * 86400000))
        for (const k in d) if (k < cut) delete d[k]
        days = d
        plugin.set("days", d)
    }
    // the running session's time goes into its days (split at midnight)
    function bank(until) {
        if (!running) return
        let from = running.since
        while (from < until) {
            const midnight = new Date(from); midnight.setHours(24, 0, 0, 0)
            const end = Math.min(until, midnight.getTime())
            addMinutes(key(new Date(from)), running.id, (end - from) / 60000)
            from = end
        }
    }
    function start(id) {
        const t = Date.now()
        if (running) { bank(t); if (running.id === id) { running = null; plugin.set("running", null); return } }
        running = { id: id, since: t }
        plugin.set("running", running)
    }
    function stop() {
        if (!running) return
        bank(Date.now())
        running = null
        plugin.set("running", null)
    }
    function toggle(id) { start(id) }

    // ── what the widget shows ──
    // minutes today for a subject, the running session included
    function minutes(id, day) {
        day = day ?? today
        let m = (days[day] ?? {})[id] ?? 0
        if (running && running.id === id && day === today) {
            const midnight = new Date(); midnight.setHours(0, 0, 0, 0)
            m += (now - Math.max(running.since, midnight.getTime())) / 60000
        }
        return m
    }
    function total(day) {
        day = day ?? today
        let m = 0
        const row = days[day] ?? {}
        for (const k in row) m += row[k]
        if (running && day === today) m += minutes(running.id) - (row[running.id] ?? 0)
        return m
    }
    readonly property real todayTotal: (now, days, running, total())
    readonly property real progress: goal > 0 ? Math.min(1, todayTotal / goal) : 0
    // goal days in a row up to today; today not reached yet doesn't break it
    readonly property int streak: {
        now; days
        let n = 0, back = total(today) >= goal ? 0 : 1
        while (goal > 0 && total(dayKey(back)) >= goal) { n++; back++ }
        return n
    }
    // the last 7 days, oldest first: [{ key, label, minutes }]
    readonly property var week: {
        now; days; running
        return [6, 5, 4, 3, 2, 1, 0].map(b => ({ key: dayKey(b), label: Qt.formatDate(new Date(Date.now() - b * 86400000), "ddd").slice(0, 2), minutes: total(dayKey(b)) }))
    }
    readonly property real weekTotal: week.reduce((a, d) => a + d.minutes, 0)
    function fmt(m) {
        m = Math.floor(m)
        const h = Math.floor(m / 60), r = m % 60
        return h ? h + "h " + (r < 10 ? "0" : "") + r + "m" : r + "m"
    }
    function nameOf(id) { return subjects.find(s => s.id === id)?.name ?? "" }

    // every 30 s: the clock, a new day, the goal notification
    Timer {
        interval: 30000; running: !!root.plugin; repeat: true; triggeredOnStart: true
        onTriggered: {
            root.now = Date.now()
            root.today = root.key(new Date())
            if (!root.notifyGoal || root.goal <= 0 || root.todayTotal < root.goal) return
            if (root.plugin.get("goalOn", "") === root.today) return
            root.plugin.set("goalOn", root.today)
            root.plugin.notify("Today's study goal reached", root.fmt(root.todayTotal) + " today" + (root.streak > 1 ? " · " + root.streak + " days in a row" : ""))
        }
    }
    // a second hand while a subject runs
    Timer { interval: 1000; running: !!root.plugin && !!root.running; repeat: true; onTriggered: root.now = Date.now() }
}
