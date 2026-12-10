import QtQuick
import qs.config
import qs.components
import qs.services

// Desktop: how far you are overall, a chip per paper, and the chosen paper's
// topics. Tap a topic: done ✓, again: revised ✓✓, again: not yet.
Rectangle {
    id: root
    property var plugin
    // the plugin's background part; follows it when plugins reload
    readonly property var d: (Plugins.instances, plugin?.daemon ?? null)
    readonly property var p: d?.current ?? null

    implicitWidth: 370
    implicitHeight: col.implicitHeight + 36
    radius: Theme.radiusXL
    color: Theme.withAlpha(Theme.surfaceContainer, Theme.panelOpacity)

    Column {
        id: col
        x: 18; y: 18
        width: parent.width - 36
        spacing: 12

        // overall
        Item {
            width: parent.width; height: 44
            Rectangle {
                id: ic
                width: 44; height: 44; radius: 22
                color: Theme.primaryContainer
                MaterialIcon { anchors.centerIn: parent; text: "checklist"; size: 22; color: Theme.colOnPrimaryContainer }
            }
            Column {
                anchors { left: ic.right; leftMargin: 12; right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 5
                Row {
                    width: parent.width
                    StyledText { width: parent.width - pct.width; text: "UPSC syllabus"; font.pixelSize: 15; font.weight: Font.DemiBold }
                    StyledText { id: pct; text: Math.round((root.d?.overall ?? 0) * 100) + "%"; font.pixelSize: 15; font.weight: Font.Bold; color: Theme.primary }
                }
                Rectangle {
                    width: parent.width; height: 6; radius: 3
                    color: Theme.surfaceContainerHighest
                    Rectangle { width: parent.width * (root.d?.overall ?? 0); height: parent.height; radius: 3; color: Theme.primary
                                Behavior on width { NumberAnimation { duration: Theme.dur(300) } } }
                }
            }
        }

        // a chip per paper, with its share done
        Flow {
            width: parent.width
            spacing: 5
            Repeater {
                model: root.d?.papers ?? []
                Rectangle {
                    id: chip
                    required property var modelData
                    readonly property bool on: root.p?.id === modelData.id
                    readonly property real pr: (root.d?.marks, root.d ? root.d.progress(modelData) : 0)
                    height: 28; width: chipText.implicitWidth + 18; radius: 14
                    color: on ? Theme.primary : Theme.surfaceContainerHigh
                    // how much is done, under the label
                    Rectangle {
                        visible: !chip.on && chip.pr > 0
                        anchors { left: parent.left; bottom: parent.bottom; leftMargin: 8; bottomMargin: 3 }
                        width: (parent.width - 16) * chip.pr; height: 2; radius: 1
                        color: Theme.primary
                    }
                    StyledText {
                        id: chipText
                        anchors.centerIn: parent
                        text: (modelData.stage === "Prelims" ? "Pre · " : "") + modelData.name.replace(" (GS Paper II)", "").replace("GS Paper ", "GS ")
                        font.pixelSize: 11; font.weight: Font.DemiBold
                        color: chip.on ? Theme.colOnPrimary : Theme.colOnSurface
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.d.show(chip.modelData.id) }
                }
            }
        }

        // the paper's topics
        Item {
            width: parent.width; height: 18
            visible: !!root.p
            readonly property var c: (root.d?.marks, root.p && root.d ? root.d.counts(root.p) : { done: 0, revised: 0, total: 0 })
            StyledText {
                text: root.p ? root.p.stage + " · " + root.p.name : ""
                font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.primary
            }
            StyledText {
                anchors.right: parent.right
                text: parent.c.done + " / " + parent.c.total + " done" + (parent.c.revised ? " · " + parent.c.revised + " revised" : "")
                font.pixelSize: 11; color: Theme.colOnSurfaceVariant
            }
        }
        Flickable {
            width: parent.width
            height: Math.min(330, topics.implicitHeight)
            contentHeight: topics.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: topics
                width: parent.width
                spacing: 3
                Repeater {
                    model: root.p?.topics ?? []
                    Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property string k: (root.p?.id ?? "") + ":" + index
                        readonly property string m: (root.d?.marks, root.d ? root.d.mark(k) : "")
                        width: topics.width
                        height: Math.max(36, label.implicitHeight + 14)
                        radius: Theme.r(12)
                        color: rowMouse.containsMouse ? Theme.surfaceContainerHigh : "transparent"
                        Rectangle {
                            id: tick
                            x: 6; anchors.verticalCenter: parent.verticalCenter
                            width: 22; height: 22; radius: 11
                            color: row.m === "revised" ? Theme.tertiary : row.m === "done" ? Theme.primary : "transparent"
                            border.width: row.m ? 0 : 2
                            border.color: Theme.outline
                            MaterialIcon {
                                anchors.centerIn: parent
                                visible: row.m !== ""
                                text: row.m === "revised" ? "done_all" : "check"
                                size: 15
                                color: row.m === "revised" ? Theme.colOnTertiary : Theme.colOnPrimary
                            }
                        }
                        StyledText {
                            id: label
                            anchors { left: tick.right; leftMargin: 10; right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                            text: row.modelData
                            wrapMode: Text.Wrap
                            font.pixelSize: 12
                            color: row.m ? Theme.colOnSurfaceVariant : Theme.colOnSurface
                        }
                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.d.cycle(row.k)
                        }
                    }
                }
            }
        }
        StyledText {
            width: parent.width
            text: "Tap a topic: done, tap again: revised"
            font.pixelSize: 10; color: Theme.colOnSurfaceVariant
            horizontalAlignment: Text.AlignHCenter
        }
    }
}
