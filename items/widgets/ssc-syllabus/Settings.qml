import QtQuick
import qs.config
import qs.components
import qs.services
import qs.modules.settings.parts
// NullRoot Settings → Plugins → SSC syllabus: which subjects, your own topics,
// progress per subject.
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
        title: "Subjects on the widget"
        Repeater {
            model: root.d ? root.d.allPapers : []
            SettingRow {
                required property var modelData
                icon: "menu_book"
                title: modelData.name
                sub: modelData.id === "comp" ? "CGL and CHSL Tier 2; MTS and GD don't have it" : ""
                M3Switch { checked: !(root.d?.hidden ?? []).includes(modelData.id); onToggled: on => root.d.setHidden(modelData.id, !on) }
            }
        }
    }

    SettingGroup {
        title: "Your own topics"
        SettingRow {
            icon: "badge"
            title: "Name"
            wide: true
            TextBox {
                width: parent.width
                text: root.d?.optional.name ?? ""
                placeholderText: "Statistics (JSO), Typing, Descriptive…"
                onEditingFinished: if (root.d && text.trim() !== root.d.optional.name) root.d.setOptionalName(text.trim())
            }
        }
        SettingRow {
            icon: "add_circle"
            title: "Add topics"
            sub: "One topic, or paste several, one per line. They become one more subject on the widget."
            wide: true
            Row {
                width: parent.width
                spacing: 8
                TextBox { id: topicBox; width: parent.width - 100 - 8; placeholderText: "Sampling theory"; onAccepted: root.add() }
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
                title: modelData.name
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
