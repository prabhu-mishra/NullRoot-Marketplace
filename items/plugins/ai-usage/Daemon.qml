import QtQuick
import Quickshell
import Quickshell.Io

// Runs usage.py every minute; the other parts read plugin.daemon.
Scope {
    id: root
    property var plugin
    property var providers: []
    property var keys: []
    property bool loaded: false
    property real now: Date.now() / 1000
    readonly property string py: plugin ? plugin.dir + "/usage.py" : ""

    // highest used % across every limit window (for the bar)
    readonly property real worst: Math.max(0, ...Array.from(providers).reduce((a, p) => a.concat(Array.from(p.windows ?? []).map(w => w.used)), []))

    // pace: used % against how much of the window has passed (1 = on pace)
    function elapsed(w) { return w.resets ? Math.max(0.01, Math.min(1, 1 - (w.resets - now) / w.length)) : 0 }
    function pace(w) { const e = elapsed(w); return e ? (w.used / 100) / e : 0 }
    // when you hit 100% at this rate (epoch s), or 0 if not before reset
    function runsOutAt(w) {
        const e = elapsed(w) * w.length
        if (!w.resets || w.used <= 0) return 0
        const t = now + (100 - w.used) / (w.used / e)
        return t < w.resets ? t : 0
    }

    function refresh() { if (py && !proc.running) proc.running = true }
    function run(args, env) { Quickshell.execDetached({ command: ["python3", py].concat(args), environment: env ?? {} }); later.restart() }

    Process {
        id: proc
        command: ["python3", root.py, "state"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text)
                    root.providers = d.providers; root.keys = d.keys; root.loaded = true
                } catch (e) { console.warn("ai-usage:", e) }
            }
        }
    }
    Timer { interval: 60000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }
    Timer { interval: 30000; running: true; repeat: true; onTriggered: root.now = Date.now() / 1000 }
    Timer { id: later; interval: 1500; onTriggered: root.refresh() }
}
