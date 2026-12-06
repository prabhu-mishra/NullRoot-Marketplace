import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services

// Counts the time the app in front is used, per day. Only while you're at the
// computer: not when idle (a playing video keeps it counting) or locked.
// Kept for 30 days in NullRoot's plugin settings; nothing leaves your computer.
Scope {
    id: root
    property var plugin

    // { "2026-12-07": { "firefox": 3600, "kitty": 1200 } }  (seconds)
    property var days: plugin?.get("days", ({})) ?? ({})
    property int idleMinutes: plugin?.get("idleMinutes", 3) ?? 3
    function setIdleMinutes(m) { idleMinutes = m; plugin.set("idleMinutes", m) }
    function clear() { days = ({}); plugin.set("days", days) }

    function key(d) { return Qt.formatDate(d, "yyyy-MM-dd") }
    property string today: key(new Date())

    // the app in front
    readonly property var top: Hyprland.activeToplevel
    readonly property string app: top?.wayland?.appId || top?.lastIpcObject?.class || ""
    readonly property bool away: idle.isIdle || LockState.locked || app === ""
    IdleMonitor { id: idle; timeout: Math.max(1, root.idleMinutes) * 60; respectInhibitors: true }

    property real last: Date.now()
    Timer {
        interval: 10000; running: !!root.plugin; repeat: true
        onTriggered: {
            const now = Date.now()
            // at most one tick's worth, so a suspend or a stall isn't counted
            const secs = Math.min(15, Math.round((now - root.last) / 1000))
            root.last = now
            root.today = root.key(new Date())
            if (root.away || secs <= 0) return
            const all = Object.assign({}, root.days)
            const day = Object.assign({}, all[root.today] ?? {})
            day[root.app] = (day[root.app] ?? 0) + secs
            all[root.today] = day
            root.days = all
            dirty = true
        }
        property bool dirty: false
        id: tick
    }
    // save once a minute, keeping 30 days
    Timer {
        interval: 60000; running: !!root.plugin; repeat: true
        onTriggered: if (tick.dirty) root.save()
    }
    function save() {
        tick.dirty = false
        const keep = {}
        const cut = key(new Date(Date.now() - 30 * 86400000))
        for (const k in days) if (k >= cut) keep[k] = days[k]
        plugin.set("days", keep)
    }
    Component.onDestruction: if (tick.dirty) save()

    // ── for the widget ──
    function total(day) { let t = 0; for (const a in (days[day] ?? {})) t += days[day][a]; return t }
    function apps(day) {
        const d = days[day] ?? {}
        return Object.keys(d).map(a => ({ app: a, secs: d[a] })).sort((x, y) => y.secs - x.secs)
    }
    // the last 7 days, oldest first: [{ key, label, secs }]
    function week() {
        const out = []
        for (let i = 6; i >= 0; i--) {
            const d = new Date(Date.now() - i * 86400000)
            out.push({ key: key(d), label: Qt.formatDate(d, "ddd").slice(0, 1), secs: total(key(d)) })
        }
        return out
    }
    function nice(secs) {
        const m = Math.round(secs / 60)
        return secs <= 0 ? "0 min" : m < 1 ? "< 1 min" : m < 60 ? m + " min" : Math.floor(m / 60) + " h " + (m % 60 ? m % 60 + " min" : "")
    }
    // the app's .desktop entry: its exact id first; a fuzzy match only if it really is that app
    // (the fuzzy lookup alone can name a browser after a different browser)
    function entry(app) {
        const e = DesktopEntries.byId(app) ?? DesktopEntries.byId(app.toLowerCase())
        if (e) return e
        const h = DesktopEntries.heuristicLookup(app)
        const a = app.toLowerCase(), id = (h?.id ?? "").toLowerCase().replace(/\.desktop$/, "")
        return h && (id === a || id.endsWith("." + a) || a.endsWith("." + id)) ? h : null
    }
    function nameOf(app) { return entry(app)?.name ?? app }
    function iconOf(app) { return entry(app)?.icon ?? app }
}
