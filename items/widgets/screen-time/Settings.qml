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
