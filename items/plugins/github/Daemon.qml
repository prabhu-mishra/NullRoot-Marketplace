import QtQuick
import Quickshell
import Quickshell.Io

// Asks GitHub every few minutes (github.py, through gh) and keeps the answer for
// the bar and settings (plugin.daemon). Tells you about new review requests and
// failing checks on your pull requests.
Scope {
    id: root
    property var plugin
    property var data: ({ ok: false, error: "" })
    property bool loaded: false
    readonly property bool busy: proc.running
    property real checked: 0                       // when it last asked (ms)

    readonly property var reviews: data.reviews ?? []
    readonly property var mine: data.mine ?? []
    readonly property var issues: data.issues ?? []
    readonly property int unread: Math.max(0, data.unread ?? 0)
    function failing(p) { return p.ci === "failure" || p.ci === "error" || p.conflict || p.review === "changes_requested" }
    // what the bar counts: reviews you owe, and your PRs that need fixing
    readonly property int needsYou: reviews.length + mine.filter(p => failing(p)).length

    // settings (Settings.qml changes them through these, so every part sees it)
    property int minutes: plugin?.get("minutes", 5) ?? 5
    property bool notifyOn: plugin?.get("notify", true) ?? true
    property bool hideIdle: plugin?.get("hideIdle", false) ?? false
    function setMinutes(m) { minutes = m; plugin.set("minutes", m) }
    function setNotify(on) { notifyOn = on; plugin.set("notify", on) }
    function setHideIdle(on) { hideIdle = on; plugin.set("hideIdle", on) }

    function refresh() { if (plugin && !proc.running) proc.running = true }
    function open(url) { Quickshell.execDetached(["xdg-open", url]) }
    function login() {
        Quickshell.execDetached([Quickshell.shellDir + "/scripts/nr-open", "terminal", "-e", "sh", "-c",
            "gh auth login; echo; read -p 'Press Enter to close' _"])
        later.restart()
    }

    // what we told you about already (null until the first answer, so starting up is quiet)
    property var seen: null
    function tell(d) {
        const now = {}
        for (const p of d.reviews ?? []) now["r" + p.id] = true
        for (const p of d.mine ?? []) if (failing(p)) now["f" + p.id + p.ci + p.review + p.conflict] = true
        if (seen && notifyOn) {
            for (const p of d.reviews ?? [])
                if (!seen["r" + p.id]) plugin.notify("Review requested: " + p.repo + " #" + p.number, p.title + (p.author ? "\nfrom " + p.author : ""))
            for (const p of d.mine ?? [])
                if (failing(p) && !seen["f" + p.id + p.ci + p.review + p.conflict])
                    plugin.notify(p.conflict ? "Merge conflict: " + p.repo + " #" + p.number
                                  : p.review === "changes_requested" ? "Changes requested: " + p.repo + " #" + p.number
                                  : "Checks failed: " + p.repo + " #" + p.number, p.title)
        }
        seen = now
    }

    Process {
        id: proc
        command: root.plugin ? ["python3", "-I", root.plugin.dir + "/github.py", "state"] : []
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text)
                    root.data = d; root.loaded = true; root.checked = Date.now()
                    if (d.ok) root.tell(d)
                } catch (e) { console.warn("github:", e) }
            }
        }
    }
    Timer { interval: Math.max(1, root.minutes) * 60000; running: !!root.plugin; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }
    Timer { id: later; interval: 20000; onTriggered: root.refresh() }   // after "Log in"
}
