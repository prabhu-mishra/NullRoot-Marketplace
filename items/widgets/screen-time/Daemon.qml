import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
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
    function clear() { days = ({}); sites = ({}); told = ({}); plugin.set("days", days); plugin.set("sites", sites); plugin.set("told", told) }

    // The same for a few websites, told by the browser's window title. Only the site's
    // name is kept, never the title. They also count as part of the browser's time.
    property var sites: plugin?.get("sites", ({})) ?? ({})
    readonly property var known: [
        { name: "YouTube",   icon: "smart_display", re: /(^|[-–—|•] )YouTube( [-–—] |$)/ },
        { name: "Instagram", icon: "photo_camera",  re: /(^|• |\) )Instagram( |$)/ },
        { name: "Netflix",   icon: "movie",         re: /(^|[-–—|] )Netflix( [-–—] |$)/ },
        { name: "Twitch",    icon: "live_tv",       re: /(^|[-–—] )Twitch( [-–—] |$)/ },
        { name: "Reddit",    icon: "forum",         re: /( : r\/\w+|^Reddit|[-–—] Reddit)( |$)/ },
        { name: "Facebook",  icon: "group",         re: /(^|\| |\) )Facebook( [-–—] |$)/ },
        { name: "X",         icon: "tag",           re: / \/ X( [-–—] |$)/ }
    ]
    function siteOf(app, title) {
        if (!/firefox|zen|brave|chrom|vivaldi|edge|opera|librewolf|floorp|waterfox|helium/i.test(app)) return ""
        return known.find(s => s.re.test(title))?.name ?? ""
    }

    // ── daily limits: { "firefox": 120, "site:YouTube": 60 } (minutes) ──
    property var limits: plugin?.get("limits", ({})) ?? ({})
    function limitOf(k) { return limits[k] ?? 0 }
    function setLimit(k, minutes) {
        const l = Object.assign({}, limits)
        if (minutes > 0) l[k] = minutes; else delete l[k]
        limits = l; plugin.set("limits", l)
        // a new limit speaks up again today
        const t = Object.assign({}, told); delete t[k]
        told = t; plugin.set("told", t)
    }
    function used(k) { return (k.startsWith("site:") ? sites[today]?.[k.slice(5)] : days[today]?.[k]) ?? 0 }
    function label(k) { return k.startsWith("site:") ? k.slice(5) : nameOf(k) }

    // What was said already today, so a reload doesn't repeat it: { day, "<key>": stage }
    property var told: plugin?.get("told", ({})) ?? ({})
    // stage 0: 5 minutes left · 1: limit reached · then one more for every 15 minutes over
    function check(k) {
        const limit = limitOf(k) * 60
        if (!limit) return
        const left = limit - used(k)
        const stage = left <= 0 ? 1 + Math.floor(-left / 900) : left <= 300 && limit > 600 ? 0 : -1
        const t = told.day === today ? told : { day: today }
        if (stage <= (t[k] ?? -1)) return
        told = Object.assign({}, t, { [k]: stage })
        plugin.set("told", told)
        const max = nice(limit) + " a day"
        if (stage === 0) say("hourglass_bottom", label(k) + ": " + nice(left) + " left", "Your limit is " + max, false)
        else if (stage === 1) say("timer_off", label(k) + ": time's up", "Your limit is " + max, true)
        else say("timer_off", label(k) + ": " + nice(-left) + " over", "Your limit is " + max, true)
    }

    // ── breaks: after this many minutes without one (0 = off) ──
    property int breakEvery: plugin?.get("breakEvery", 0) ?? 0
    function setBreakEvery(m) { breakEvery = m; breakSaid = 0; plugin.set("breakEvery", m) }
    readonly property int restMinutes: 5      // this long away is a break
    property real streak: 0                   // seconds since the last break
    property real breakSaid: 0                // streak when it last spoke
    property real awaySince: 0
    function rested() { streak = 0; breakSaid = 0 }
    function countStreak(now, gap, secs) {
        if (gap >= restMinutes * 60000) rested()          // the computer slept
        if (idle.isIdle || LockState.locked) {
            // idle only shows after idleMinutes, and those were part of the rest
            if (!awaySince) awaySince = now - (idle.isIdle ? idle.timeout * 1000 : 0)
            if (now - awaySince >= restMinutes * 60000) rested()
            return
        }
        awaySince = 0
        streak += secs
        if (breakEvery <= 0 || streak < breakEvery * 60 || (breakSaid > 0 && streak - breakSaid < 600)) return
        breakSaid = streak
        say("self_improvement", "Time for a break", nice(streak) + " without one", false)
    }

    function say(icon, title, sub, warn) {
        if (plugin.notch) plugin.notch(icon, title, sub, warn)     // NullRoot 1.32 and newer
        else plugin.notify(title, sub)
    }

    // qs -c nullroot ipc call screentime limit site:YouTube 60
    IpcHandler {
        target: "screentime"
        function limit(key: string, minutes: int): void { root.setLimit(key, minutes) }
        function breaks(minutes: int): void { root.setBreakEvery(minutes) }
        function status(): string {
            return JSON.stringify({ today: root.days[root.today] ?? {}, sites: root.sites[root.today] ?? {},
                                    limits: root.limits, breakEvery: root.breakEvery, sinceBreak: Math.round(root.streak) })
        }
    }

    function key(d) { return Qt.formatDate(d, "yyyy-MM-dd") }
    property string today: key(new Date())

    // the app in front
    readonly property var top: Hyprland.activeToplevel
    readonly property string app: top?.wayland?.appId || top?.lastIpcObject?.class || ""
    readonly property string site: siteOf(app, top?.title ?? top?.wayland?.title ?? "")
    readonly property bool away: idle.isIdle || LockState.locked || app === ""
    IdleMonitor { id: idle; timeout: Math.max(1, root.idleMinutes) * 60; respectInhibitors: true }

    property real last: Date.now()
    Timer {
        interval: 10000; running: !!root.plugin; repeat: true
        onTriggered: {
            const now = Date.now()
            // at most one tick's worth, so a suspend or a stall isn't counted
            const gap = now - root.last
            const secs = Math.min(15, Math.round(gap / 1000))
            root.last = now
            root.today = root.key(new Date())
            root.countStreak(now, gap, Math.max(0, secs))
            if (root.away || secs <= 0) return
            const all = Object.assign({}, root.days)
            const day = Object.assign({}, all[root.today] ?? {})
            day[root.app] = (day[root.app] ?? 0) + secs
            all[root.today] = day
            root.days = all
            if (root.site) {
                const s = Object.assign({}, root.sites)
                s[root.today] = Object.assign({}, s[root.today] ?? {})
                s[root.today][root.site] = (s[root.today][root.site] ?? 0) + secs
                root.sites = s
            }
            dirty = true
            root.check(root.app)
            if (root.site) root.check("site:" + root.site)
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
        const cut = key(new Date(Date.now() - 30 * 86400000))
        const recent = all => { const keep = {}; for (const k in all) if (k >= cut) keep[k] = all[k]; return keep }
        plugin.set("days", recent(days))
        plugin.set("sites", recent(sites))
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
