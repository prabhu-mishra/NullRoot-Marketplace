import QtQuick
import Quickshell
import Quickshell.Io

// PIB press releases (pib.gov.in's RSS feed), kept with the day each one first
// showed up, so the widget can mark today's and the ones you haven't opened.
Scope {
    id: root
    property var plugin

    readonly property var feeds: ({
        en: "https://www.pib.gov.in/RssMain.aspx?ModId=6&Lang=1&Regid=3&reg=3",
        hi: "https://www.pib.gov.in/RssMain.aspx?ModId=6&Lang=2&Regid=3&reg=48"
    })
    property string lang: plugin?.get("lang", "en") ?? "en"
    property int count: plugin?.get("count", 8) ?? 8
    // [{ id, title, link, day }]  newest first, up to 200, per language
    property var items: plugin?.get("items-" + lang, []) ?? []
    property var read: plugin?.get("read", []) ?? []          // ids you opened (last 400)
    property real checked: 0
    property string error: ""
    readonly property bool busy: fetcher.running

    property string today: Qt.formatDate(new Date(), "yyyy-MM-dd")
    readonly property int newToday: items.filter(i => i.day === today).length
    readonly property int unread: items.slice(0, count).filter(i => !read.includes(i.id)).length

    function setLang(l) { lang = l; plugin.set("lang", l); items = plugin.get("items-" + l, []); refresh() }
    function setCount(n) { count = n; plugin.set("count", n) }
    function open(it) {
        Qt.openUrlExternally(it.link)
        if (!read.includes(it.id)) { read = read.concat([it.id]).slice(-400); plugin.set("read", read) }
    }
    function markAllRead() {
        read = Array.from(new Set(read.concat(items.slice(0, count).map(i => i.id)))).slice(-400)
        plugin.set("read", read)
    }
    function refresh() {
        if (fetcher.running || !plugin) return
        fetcher.command = ["curl", "-sL", "--max-time", "40", "-A", "Mozilla/5.0 (X11; Linux x86_64) NullRoot", feeds[lang] ?? feeds.en]
        fetcher.running = true
    }

    function clean(s) {
        return s.replace(/<!\[CDATA\[|\]\]>/g, "").replace(/&#(\d+);/g, (m, n) => String.fromCharCode(Number(n)))
                .replace(/&quot;/g, "\"").replace(/&apos;|&#39;/g, "'").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
                .replace(/&amp;/g, "&").replace(/\s+/g, " ").trim()
    }
    function take(xml) {
        const got = []
        const re = /<item>[\s\S]*?<title>([\s\S]*?)<\/title>[\s\S]*?<link>([\s\S]*?)<\/link>[\s\S]*?<\/item>/g
        let m
        while ((m = re.exec(xml)) !== null) {
            const link = clean(m[2]).replace("PressReleaseIframePage.aspx", "PressReleasePage.aspx")
            const id = (link.match(/PRID=(\d+)/) ?? [])[1] ?? link
            const title = clean(m[1])
            if (title && link.startsWith("https://")) got.push({ id: id, title: title, link: link })
        }
        if (!got.length) { error = xml.trim() ? "PIB sent something unexpected" : "Couldn't reach pib.gov.in"; return }
        error = ""
        // new ones get today's date; ones we had keep theirs
        const had = {}
        for (const it of items) had[it.id] = it
        const fresh = got.map(it => had[it.id] ? Object.assign({}, had[it.id], { title: it.title, link: it.link }) : Object.assign(it, { day: today }))
        const ids = new Set(fresh.map(i => i.id))
        const l = fresh.concat(items.filter(i => !ids.has(i.id))).slice(0, 200)
        items = l
        plugin.set("items-" + lang, l)
        checked = Date.now()
    }

    Process {
        id: fetcher
        stdout: StdioCollector { onStreamFinished: root.take(text) }
        onExited: code => { if (code !== 0) root.error = "Couldn't reach pib.gov.in" }
    }
    // every 2 hours, and a new day
    Timer { interval: 2 * 3600000; running: !!root.plugin; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }
    Timer { interval: 60000; running: !!root.plugin; repeat: true; onTriggered: root.today = Qt.formatDate(new Date(), "yyyy-MM-dd") }
}
