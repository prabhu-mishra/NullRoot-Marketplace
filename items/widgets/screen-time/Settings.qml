import QtQuick
import qs.config
import qs.components
import qs.services
import qs.modules.settings.parts

// NullRoot Settings → Plugins → Screen Time.
Column {
    id: root
    property var plugin
    // the plugin's background part; follows it when plugins reload
    readonly property var d: (Plugins.instances, plugin?.daemon ?? null)
    width: parent?.width ?? 600
    spacing: 12

    // Apps from the last 7 days, sites, and anything with a limit. Worked out once when this
    // opens: the times inside stay live, but rows don't jump around under the mouse.
    property var keys: []
    onDChanged: fill()
    Component.onCompleted: fill()
    function fill() {
        if (!d || keys.length) return
        const sum = {}
        for (const w of d.week()) for (const a of d.apps(w.key)) sum[a.app] = (sum[a.app] ?? 0) + a.secs
        const apps = Object.keys(sum).sort((x, y) => sum[y] - sum[x]).slice(0, 6)
        const sites = d.known.map(s => "site:" + s.name)
        keys = [...apps, ...Object.keys(d.limits).filter(k => !apps.includes(k) && !sites.includes(k)), ...sites]
    }
    readonly property var steps: [0, 5, 15, 30, 45, 60, 90, 120, 150, 180, 240, 300, 360, 480]
    function step(k, dir) {
        const now = d.limitOf(k)
        const next = dir > 0 ? steps.find(s => s > now) : steps.slice().reverse().find(s => s < now)
        if (next !== undefined) d.setLimit(k, next)
    }

    SettingGroup {
        title: "Breaks"
        SettingRow {
            icon: "self_improvement"
            title: "Remind me to take a break after"
            sub: "The notch tells you, and again every 10 minutes until you do. Five minutes away counts as a break."
            Row {
                spacing: 6
                Repeater {
                    model: [0, 30, 45, 60, 90]
                    Chip {
                        required property int modelData
                        text: modelData ? modelData + " min" : "Off"
                        selected: (root.d?.breakEvery ?? 0) === modelData
                        onClicked: root.d.setBreakEvery(modelData)
                    }
                }
            }
        }
    }

    SettingGroup {
        title: "Daily limits"
        hint: "The notch tells you 5 minutes before and when time is up. It never closes anything. Websites are told by the browser's window title."
        Repeater {
            model: root.keys
            SettingRow {
                id: limitRow
                required property string modelData
                readonly property int limit: root.d ? (root.d.limits, root.d.limitOf(modelData)) : 0
                readonly property real used: root.d ? (root.d.days, root.d.sites, root.d.used(modelData)) : 0
                icon: modelData.startsWith("site:") ? (root.d?.known.find(s => "site:" + s.name === modelData)?.icon ?? "public") : "apps"
                title: root.d?.label(modelData) ?? ""
                sub: (root.d?.nice(used) ?? "") + " today" + (limit && used >= limit * 60 ? " · over the limit" : "")
                Row {
                    spacing: 4
                    IconButton { size: 32; icon: "remove"; enabled_: limitRow.limit > 0; onClicked: root.step(limitRow.modelData, -1) }
                    StyledText {
                        width: 92; anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: limitRow.limit ? root.d.nice(limitRow.limit * 60) : "No limit"
                        font.pixelSize: 13; font.weight: limitRow.limit ? Font.DemiBold : Font.Normal
                        color: limitRow.limit ? Theme.primary : Theme.colOnSurfaceVariant
                    }
                    IconButton { size: 32; icon: "add"; enabled_: limitRow.limit < 480; onClicked: root.step(limitRow.modelData, 1) }
                }
            }
        }
    }

    SettingGroup {
        title: "Counting"
        SettingRow {
            icon: "front_hand"
            title: "Stop counting when I'm away for"
            sub: "No mouse or keyboard for this long means you're away. A playing video keeps it counting; the lock screen never counts."
            Row {
                spacing: 6
                Repeater {
                    model: [1, 3, 5, 10]
                    Chip {
                        required property int modelData
                        text: modelData + " min"
                        selected: (root.d?.idleMinutes ?? 3) === modelData
                        onClicked: root.d.setIdleMinutes(modelData)
                    }
                }
            }
        }
        SettingRow {
            icon: "delete_sweep"
            title: "Clear history"
            sub: "Keeps 30 days, only on this computer. This forgets all of it."
            Chip { icon: "delete"; text: "Clear"; onClicked: root.d.clear() }
        }
    }
}
