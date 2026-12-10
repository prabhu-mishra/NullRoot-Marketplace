import QtQuick
import qs.config
import qs.components
import qs.services
import qs.modules.settings.parts
// NullRoot Settings → Plugins → Countdown: add and remove dates.
Column {
    id: root
    property var plugin
    // the plugin's background part; follows it when plugins reload
    readonly property var d: (Plugins.instances, plugin?.daemon ?? null)
    width: parent?.width ?? 600
    spacing: 12

    // "2026-12-31", "31-12-2026", "31/12/2026" or "31.12.26" -> "2026-12-31", or "" if it isn't a real date
    function parse(t) {
        t = t.trim()
        let y, m, d
        let r = t.match(/^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})$/)
        if (r) { y = +r[1]; m = +r[2]; d = +r[3] }
        else if ((r = t.match(/^(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})$/))) { d = +r[1]; m = +r[2]; y = +r[3]; if (y < 100) y += 2000 }
        else return ""
        const x = new Date(y, m - 1, d)
        if (x.getFullYear() !== y || x.getMonth() !== m - 1 || x.getDate() !== d) return ""
        return Qt.formatDate(x, "yyyy-MM-dd")
    }
    readonly property string parsed: parse(dateBox.text)
    readonly property bool canAdd: !!root.d && nameBox.text.trim() !== "" && parsed !== "" && root.d.daysLeft(parsed) >= 0
    function add() {
        if (!canAdd) return
        root.d.add(nameBox.text.trim(), parsed)
        nameBox.text = ""; dateBox.text = ""
    }

    SettingGroup {
        title: "Add a date"
        SettingRow {
            icon: "add_circle"
            title: "What and when"
            sub: !root.d ? "" : dateBox.text && !root.parsed ? "That date isn't right. Write it like 31-12-2026."
               : root.parsed && root.d.daysLeft(root.parsed) < 0 ? "That day has passed."
               : root.parsed ? root.d.pretty(root.parsed) + " · " + root.d.words(root.d.daysLeft(root.parsed)).toLowerCase() + (root.d.daysLeft(root.parsed) > 1 ? " from now" : "")
               : "A name, and the day as day-month-year (31-12-2026)."
            wide: true
            Row {
                width: parent.width
                spacing: 8
                TextBox { id: nameBox; width: parent.width - 150 - 100 - 16; placeholderText: "Exam, launch, birthday…"; onAccepted: dateBox.forceActiveFocus() }
                TextBox { id: dateBox; width: 150; placeholderText: "31-12-2026"; onAccepted: root.add() }
                Chip { anchors.verticalCenter: parent.verticalCenter; icon: "add"; text: "Add"; filled: root.canAdd; onClicked: root.add() }
            }
        }
    }

    SettingGroup {
        title: "Your dates"
        SettingRow {
            visible: (root.d?.events.length ?? 0) === 0
            icon: "event_busy"
            title: "None yet"
            sub: "Add one above, then put the Countdown widget on your desktop (right-click the desktop → Add widgets)."
        }
        Repeater {
            model: (root.d?.upcoming ?? []).concat(root.d?.past ?? [])
            SettingRow {
                required property var modelData
                readonly property int n: root.d.daysLeft(modelData.date)
                icon: n < 0 ? "event_available" : "event"
                title: modelData.name
                sub: root.d.pretty(modelData.date) + " · " + (n < 0 ? "passed" : root.d.words(n).toLowerCase() + (n > 1 ? " left" : ""))
                IconButton { icon: "delete"; size: 36; onClicked: root.d.remove(modelData.id) }
            }
        }
        SettingRow {
            icon: "notifications"
            title: "Remind me"
            sub: "A notification the day before and on the day, from 9 in the morning."
            M3Switch { checked: root.d?.remind ?? true; onToggled: on => root.d.setRemind(on) }
        }
    }
}
