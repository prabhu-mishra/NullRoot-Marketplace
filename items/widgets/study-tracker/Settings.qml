import QtQuick
import qs.config
import qs.components
import qs.services
import qs.modules.settings.parts
// NullRoot Settings → Plugins → Study tracker: your subjects, the daily goal.
Column {
    id: root
    property var plugin
    // the plugin's background part; follows it when plugins reload
    readonly property var d: (Plugins.instances, plugin?.daemon ?? null)
    width: parent?.width ?? 600
    spacing: 12

    function add() {
        const n = nameBox.text.trim()
        if (!n || !root.d) return
        root.d.addSubject(n)
        nameBox.text = ""
    }
    // this week's minutes for a subject
    function weekOf(id) {
        if (!root.d) return 0
        let m = 0
        for (const w of root.d.week) m += root.d.minutes(id, w.key)
        return m
    }

    SettingGroup {
        title: "Daily goal"
        SettingRow {
            icon: "flag"
            title: "Study each day"
            sub: "The ring on the widget fills up to it, and goal days in a row make your streak."
            wide: true
            Flow {
                width: parent.width
                spacing: 6
                Repeater {
                    model: [120, 240, 360, 480, 600]
                    Chip {
                        required property int modelData
                        text: (modelData / 60) + " hours"
                        selected: (root.d?.goal ?? 360) === modelData
                        onClicked: root.d.setGoal(modelData)
                    }
                }
            }
        }
        SettingRow {
            icon: "notifications"
            title: "Tell me when I reach it"
            sub: "One notification a day."
            M3Switch { checked: root.d?.notifyGoal ?? true; onToggled: on => root.d.setNotifyGoal(on) }
        }
    }

    SettingGroup {
        title: "Subjects"
        SettingRow {
            icon: "auto_stories"
            title: "Start from a list"
            sub: "Replaces your subjects below. Time you already studied stays, and comes back if you pick the same list again."
            wide: true
            Flow {
                width: parent.width
                spacing: 6
                Repeater {
                    model: [{ t: "UPSC", v: "upsc" }, { t: "SSC", v: "ssc" }, { t: "Banking", v: "banking" }, { t: "My own", v: "custom" }]
                    Chip { required property var modelData; text: modelData.t; onClicked: root.d.usePreset(modelData.v) }
                }
            }
        }
        SettingRow {
            icon: "add_circle"
            title: "Add a subject"
            wide: true
            Row {
                width: parent.width
                spacing: 8
                TextBox { id: nameBox; width: parent.width - 100 - 8; placeholderText: "Anthropology (optional)"; onAccepted: root.add() }
                Chip { anchors.verticalCenter: parent.verticalCenter; icon: "add"; text: "Add"; filled: nameBox.text.trim() !== ""; onClicked: root.add() }
            }
        }
        Repeater {
            model: root.d?.subjects ?? []
            SettingRow {
                required property var modelData
                required property int index
                readonly property real wk: (root.d.now, root.d.days, root.weekOf(modelData.id))
                icon: root.d.running?.id === modelData.id ? "timer" : "menu_book"
                title: modelData.name
                sub: (wk >= 1 ? root.d.fmt(wk) : "Nothing") + " this week"
                Row {
                    spacing: 2
                    IconButton { icon: "arrow_upward"; size: 34; enabled_: index > 0; onClicked: root.d.moveSubject(modelData.id, -1) }
                    IconButton { icon: "arrow_downward"; size: 34; enabled_: index < root.d.subjects.length - 1; onClicked: root.d.moveSubject(modelData.id, 1) }
                    IconButton { icon: "delete"; size: 34; onClicked: root.d.removeSubject(modelData.id) }
                }
            }
        }
    }
}
