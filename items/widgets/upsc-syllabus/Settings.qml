import QtQuick
import qs.config
import qs.components
import qs.services
import qs.modules.settings.parts
// NullRoot Settings → Plugins → UPSC syllabus: which stage, your optional
// subject's topics, progress per paper.
Column {
    id: root
    property var plugin
    // the plugin's background part; follows it when plugins reload
    readonly property var d: (Plugins.instances, plugin?.daemon ?? null)
    width: parent?.width ?? 600
    spacing: 12

    function add() {
        if (!root.d || !topicBox.text.trim()) return
        root.d.addOptional(topicBox.text)
        topicBox.text = ""
    }

    SettingGroup {
        title: "Show"
        ChoiceRow {
            icon: "layers"
            title: "Papers on the widget"
            sub: "Just Prelims while it's close, Mains after, or everything."
            current: root.d?.stage ?? "all"
            options: [{ label: "Prelims + Mains", value: "all" }, { label: "Prelims", value: "Prelims" }, { label: "Mains", value: "Mains" }]
            onChosen: v => root.d.setStage(v)
        }
    }

    SettingGroup {
        title: "Your optional subject"
        SettingRow {
            icon: "badge"
            title: "Subject"
            wide: true
            TextBox {
                width: parent.width
                text: root.d?.optional.name ?? ""
                placeholderText: "Sociology, Anthropology, PSIR, Geography…"
                onEditingFinished: if (root.d && text.trim() !== root.d.optional.name) root.d.setOptionalName(text.trim())
            }
        }
        SettingRow {
            icon: "add_circle"
            title: "Add topics"
            sub: "One topic, or paste several, one per line. They become an Optional paper on the widget."
            wide: true
            Row {
                width: parent.width
                spacing: 8
                TextBox { id: topicBox; width: parent.width - 100 - 8; placeholderText: "Paper I: Sociology as a science"; onAccepted: root.add() }
                Chip { anchors.verticalCenter: parent.verticalCenter; icon: "add"; text: "Add"; filled: topicBox.text.trim() !== ""; onClicked: root.add() }
            }
        }
        Repeater {
            model: root.d?.optional.topics ?? []
            SettingRow {
                required property var modelData
                required property int index
                icon: (root.d.marks, root.d.mark("opt:" + index)) ? "task_alt" : "radio_button_unchecked"
                title: modelData
                IconButton { icon: "delete"; size: 34; onClicked: root.d.removeOptional(index) }
            }
        }
    }

    SettingGroup {
        title: "Progress"
        Repeater {
            model: root.d?.papers ?? []
            SettingRow {
                id: prow
                required property var modelData
                readonly property var c: (root.d.marks, root.d.counts(modelData))
                icon: c.done === c.total && c.total ? "verified" : "menu_book"
                title: modelData.stage + " · " + modelData.name
                sub: c.done + " of " + c.total + " topics done" + (c.revised ? ", " + c.revised + " revised" : "")
                // two taps, so a slip doesn't wipe a paper's ticks
                property bool sure: false
                Timer { running: prow.sure; interval: 4000; onTriggered: prow.sure = false }
                Chip {
                    visible: c.done > 0
                    icon: prow.sure ? "warning" : "restart_alt"
                    text: prow.sure ? "Sure? Tap again" : "Start over"
                    filled: prow.sure
                    onClicked: { if (prow.sure) { root.d.clearPaper(prow.modelData.id); prow.sure = false } else prow.sure = true }
                }
            }
        }
    }
}
