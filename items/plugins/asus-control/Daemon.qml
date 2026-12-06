import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Reads the laptop's state through asus.sh and runs changes one at a time.
// The other parts use it as plugin.daemon.
Scope {
    id: root
    property var plugin
    readonly property string sh: plugin ? plugin.dir + "/asus.sh" : ""

    property string profile: ""
    property var profiles: []
    property int kbd: 0
    property int kbdMax: 3
    property int mux: -1                 // 0 Ultimate (NVIDIA only), 1 Hybrid
    property int muxAtBoot: -1
    readonly property bool rebootNeeded: muxAtBoot !== -1 && mux !== muxAtBoot
    property bool od: false
    property int cpuFan: 0
    property int gpuFan: 0
    property int cpuTemp: 0
    property int gpuTemp: 0
    property bool writable: false
    property bool loaded: false
    readonly property string fanMode: plugin?.get("fan", "auto") ?? "auto"

    readonly property var profileInfo: ({
        quiet: { name: "Silent", icon: "eco" },
        balanced: { name: "Balanced", icon: "balance" },
        performance: { name: "Turbo", icon: "rocket_launch" }
    })
    function profileName(p) { return profileInfo[p]?.name ?? p }
    function profileIcon(p) { return profileInfo[p]?.icon ?? "speed" }

    // ── actions ──
    function setProfile(p) { profile = p; queue(["profile", p]); if (fanMode !== "auto") queue(["fan", fanMode]) }
    function cycleProfile() {
        if (!profiles.length) return
        setProfile(profiles[(profiles.indexOf(profile) + 1) % profiles.length])
        plugin.notify("Performance: " + profileName(profile), "")
    }
    function setKbd(n) { kbd = Math.max(0, Math.min(kbdMax, n)); queue(["kbd", String(kbd)]) }
    function setMux(m) {
        if (m === mux) return
        mux = m
        queue(["mux", String(m)])
        plugin.notify("GPU mode: " + (m === 0 ? "Ultimate" : "Hybrid"), "Restart the laptop to switch.")
    }
    function setOd(on) { od = on; queue(["od", on ? "1" : "0"]) }
    function setFan(mode) { plugin.set("fan", mode); queue(["fan", mode]) }
    function reboot() { Quickshell.execDetached(["systemctl", "reboot"]) }
    function setup() {
        Quickshell.execDetached(["kitty", "--title", "ASUS Control setup", "sh", "-c",
            "'" + sh + "' setup; echo; read -p 'Press Enter to close' _"])
        setupCheck.restart()
    }

    property var _todo: []
    function queue(args) { _todo = _todo.concat([args]); _next() }
    function _next() {
        if (act.running || !_todo.length || !sh) return
        act.command = [sh].concat(_todo[0])
        _todo = _todo.slice(1)
        act.running = true
    }
    Process {
        id: act
        stderr: StdioCollector { onStreamFinished: if (text.trim()) console.warn("ASUS Control:", text.trim()) }
        onExited: { root._next(); root.refresh() }
    }

    // ── state ──
    function refresh() { if (sh && !st.running) st.running = true }
    Process {
        id: st
        command: [root.sh, "state"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = {}
                for (const l of text.split("\n")) { const i = l.indexOf("="); if (i > 0) v[l.slice(0, i)] = l.slice(i + 1) }
                const oldProfile = root.profile
                root.profile = v.profile ?? ""
                root.profiles = (v.profiles ?? "").split(" ").filter(s => s)
                root.kbd = parseInt(v.kbd) || 0
                root.kbdMax = parseInt(v.kbdmax) || 3
                root.mux = v.mux === "" ? -1 : parseInt(v.mux)
                if (root.muxAtBoot === -1) root.muxAtBoot = root.mux
                root.od = v.od === "1"
                root.cpuFan = parseInt(v.cpufan) || 0
                root.gpuFan = parseInt(v.gpufan) || 0
                root.cpuTemp = parseInt(v.cputemp) || 0
                root.gpuTemp = Math.round(parseFloat(v.gputemp)) || 0
                root.writable = v.writable === "1"
                // Fn+F5 changed the profile: the firmware drops custom fan curves, put ours back
                if (root.loaded && oldProfile && oldProfile !== root.profile && root.fanMode !== "auto" && root.writable)
                    root.queue(["fan", root.fanMode])
                if (!root.loaded) {
                    root.loaded = true
                    if (root.fanMode !== "auto" && root.writable) root.queue(["fan", root.fanMode])
                }
            }
        }
    }
    Timer {
        running: !!root.sh
        repeat: true
        triggeredOnStart: true
        // quick while you're looking at it, slow otherwise
        interval: Ui.panel === "cc" || Ui.settingsOpen ? 2000 : 10000
        onTriggered: root.refresh()
    }
    Timer { id: setupCheck; interval: 3000; repeat: true; onTriggered: { root.refresh(); if (root.writable) stop() } }
}
