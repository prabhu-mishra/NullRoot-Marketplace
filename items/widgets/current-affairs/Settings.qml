import QtQuick
import qs.config
import qs.components
import qs.services
import qs.modules.settings.parts
// NullRoot Settings → Plugins → Current affairs: language, how many.
Column {
    id: root
    property var plugin
    // the plugin's background part; follows it when plugins reload
    readonly property var d: (Plugins.instances, plugin?.daemon ?? null)
    width: parent?.width ?? 600
    spacing: 12

    SettingGroup {
        title: "Press releases"
        ChoiceRow {
            icon: "translate"
            title: "Language"
            sub: "PIB publishes in both."
            current: root.d?.lang ?? "en"
            options: [{ label: "English", value: "en" }, { label: "हिन्दी", value: "hi" }]
            onChosen: v => root.d.setLang(v)
        }
        ChoiceRow {
            icon: "format_list_numbered"
            title: "On the widget"
            current: root.d?.count ?? 8
            options: [{ label: "5", value: 5 }, { label: "8", value: 8 }, { label: "12", value: 12 }]
            onChosen: v => root.d.setCount(v)
        }
        SettingRow {
            icon: "info"
            title: "Where it comes from"
            sub: "The Press Information Bureau's RSS feed on pib.gov.in, checked every 2 hours. Tap a release on the widget to read it there."
            Chip { icon: "open_in_new"; text: "pib.gov.in"; onClicked: Qt.openUrlExternally("https://www.pib.gov.in/allRel.aspx") }
        }
    }
}
