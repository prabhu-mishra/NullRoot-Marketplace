import QtQuick
import qs.config
import qs.components
import qs.services
import qs.modules.settings.parts
// NullRoot Settings → Plugins → Habits: add, order and remove habits; the reminder.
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
        root.d.add(n)
        nameBox.text = ""
    }

    SettingGroup {
        title: "Your habits"
        SettingRow {
            icon: "add_circle"
            title: "Add a habit"
            sub: "Something you want to do every day: read 20 pages, drink water, walk, code."
            wide: true
            Row {
                width: parent.width
                spacing: 8
                TextBox { id: nameBox; width: parent.width - 100 - 8; placeholderText: "Read 20 pages"; onAccepted: root.add() }
                Chip { anchors.verticalCenter: parent.verticalCenter; icon: "add"; text: "Add"; filled: nameBox.text.trim() !== ""; onClicked: root.add() }
            }
        }
        SettingRow {
            visible: (root.d?.habits.length ?? 0) === 0
            icon: "checklist"
            title: "None yet"
            sub: "Add one above, then put the Habits widget on your desktop (right-click the desktop → Add widgets)."
        }
        Repeater {
            model: root.d?.habits ?? []
            SettingRow {
                required property var modelData
                required property int index
                readonly property int streak: (root.d.today, root.d.streak(modelData))
                icon: "task_alt"
                title: modelData.name
                sub: (streak > 0 ? streak + (streak === 1 ? " day" : " days") + " in a row · " : "")
                     + modelData.done.length + " days done in total"
                Row {
                    spacing: 2
                    IconButton { icon: "arrow_upward"; size: 34; enabled_: index > 0; onClicked: root.d.move(modelData.id, -1) }
                    IconButton { icon: "arrow_downward"; size: 34; enabled_: index < root.d.habits.length - 1; onClicked: root.d.move(modelData.id, 1) }
                    IconButton { icon: "delete"; size: 34; onClicked: root.d.remove(modelData.id) }
                }
            }
        }
    }

    SettingGroup {
        title: "Reminder"
        SettingRow {
            icon: "notifications"
            title: "Remind me in the evening"
            sub: "Once a day, only if some habits aren't ticked off yet."
            M3Switch { checked: root.d?.remind ?? false; onToggled: on => root.d.setRemind(on) }
        }
        SettingRow {
            visible: root.d?.remind ?? false
            icon: "schedule"
            title: "At"
            Row {
                spacing: 6
                Repeater {
                    model: [19, 20, 21, 22]
                    Chip {
                        required property int modelData
                        text: Qt.formatTime(new Date(2000, 0, 1, modelData), "h AP")
                        selected: (root.d?.remindHour ?? 21) === modelData
                        onClicked: root.d.setRemindHour(modelData)
                    }
                }
            }
        }
    }
}
