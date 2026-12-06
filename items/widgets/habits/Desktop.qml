import QtQuick
import qs.config
import qs.components
import qs.services

// Desktop: tap a habit to tick it off for today. Dots are the last 7 days.
Rectangle {
    id: root
    property var plugin
    // the plugin's background part; follows it when plugins reload
    readonly property var d: (Plugins.instances, plugin?.daemon ?? null)

    readonly property var list: d?.habits ?? []
    readonly property int done: d?.doneToday ?? 0

    implicitWidth: 330
    implicitHeight: col.implicitHeight + 36
    radius: Theme.radiusXL
    color: Theme.withAlpha(Theme.surfaceContainer, Theme.panelOpacity)

    Column {
        id: col
        x: 18; y: 18
        width: parent.width - 36
        spacing: 12

        // header: today's progress
        Item {
            width: parent.width; height: 40
            Row {
                spacing: 10
                anchors.verticalCenter: parent.verticalCenter
                Rectangle {
                    width: 40; height: 40; radius: 20
                    color: root.list.length && root.done === root.list.length ? Theme.primary : Theme.primaryContainer
                    MaterialIcon {
                        anchors.centerIn: parent
                        text: root.list.length && root.done === root.list.length ? "celebration" : "task_alt"
                        size: 20; fill: 1
                        color: root.list.length && root.done === root.list.length ? Theme.colOnPrimary : Theme.colOnPrimaryContainer
                    }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    StyledText { text: "Habits"; font.pixelSize: 15; font.weight: Font.DemiBold }
                    StyledText {
                        text: !root.list.length ? "Nothing to track yet"
                            : root.done === root.list.length ? "All done today"
                            : root.done + " of " + root.list.length + " today"
                        font.pixelSize: 11; color: Theme.colOnSurfaceVariant
                    }
                }
            }
            // the week's letters, over the dots
            Row {
                visible: root.list.length > 0
                anchors { right: parent.right; rightMargin: 44; bottom: parent.bottom }
                spacing: 4
                Repeater {
                    model: root.d?.week ?? []
                    StyledText {
                        required property var modelData
                        required property int index
                        width: 10; horizontalAlignment: Text.AlignHCenter
                        text: modelData.label; font.pixelSize: 9
                        color: index === 6 ? Theme.primary : Theme.colOnSurfaceVariant
                    }
                }
            }
        }

        Chip { visible: !root.list.length; icon: "add"; text: "Add a habit"; onClicked: root.plugin.openSettings() }

        Repeater {
            model: root.list
            Rectangle {
                id: row
                required property var modelData
                readonly property bool on: root.d.isDone(modelData)
                readonly property int streak: (root.d.today, root.d.streak(modelData))
                width: col.width; height: 46
                radius: Theme.r(16)
                color: rowMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                Behavior on color { ColorAnimation { duration: Theme.dur(120) } }

                // tick
                Rectangle {
                    id: tick
                    x: 10; anchors.verticalCenter: parent.verticalCenter
                    width: 26; height: 26; radius: 13
                    color: row.on ? Theme.primary : "transparent"
                    border.width: row.on ? 0 : 2
                    border.color: Theme.outline
                    MaterialIcon { anchors.centerIn: parent; visible: row.on; text: "check"; size: 18; color: Theme.colOnPrimary }
                }
                StyledText {
                    anchors { left: tick.right; leftMargin: 10; right: dots.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    text: row.modelData.name
                    elide: Text.ElideRight
                    font.pixelSize: 13; font.weight: row.on ? Font.Normal : Font.DemiBold
                    color: row.on ? Theme.colOnSurfaceVariant : Theme.colOnSurface
                }
                // the last 7 days
                Row {
                    id: dots
                    anchors { right: streakBox.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                    spacing: 4
                    Repeater {
                        model: root.d?.week ?? []
                        Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool hit: row.modelData.done.includes(modelData.key)
                            width: 10; height: 10; radius: 5
                            color: hit ? Theme.primary : Theme.surfaceContainerHighest
                            border.width: index === 6 ? 1 : 0
                            border.color: Theme.primary
                        }
                    }
                }
                // streak
                Row {
                    id: streakBox
                    width: 34
                    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    spacing: 1
                    MaterialIcon { text: "local_fire_department"; size: 15; fill: 1; color: row.streak > 0 ? Theme.tertiary : Theme.outlineVariant; anchors.verticalCenter: parent.verticalCenter }
                    StyledText { text: row.streak; font.pixelSize: 11; font.weight: Font.Bold; color: row.streak > 0 ? Theme.colOnSurface : Theme.colOnSurfaceVariant; anchors.verticalCenter: parent.verticalCenter }
                }
                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.d.toggle(row.modelData.id)
                }
            }
        }
    }
}
