import QtQuick
import qs.config
import qs.components
import qs.services

// Desktop: the next date big, the ones after it below.
Rectangle {
    id: root
    property var plugin
    // the plugin's background part; follows it when plugins reload
    readonly property var d: (Plugins.instances, plugin?.daemon ?? null)

    readonly property var list: d?.upcoming ?? []
    readonly property var next: list.length ? list[0] : null
    readonly property int nextDays: next ? d.daysLeft(next.date) : 0

    implicitWidth: 300
    implicitHeight: col.implicitHeight + 36
    radius: Theme.radiusXL
    color: Theme.withAlpha(Theme.surfaceContainer, Theme.panelOpacity)

    Column {
        id: col
        x: 18; y: 18
        width: parent.width - 36
        spacing: 12

        // nothing yet
        Column {
            visible: !root.next
            width: parent.width
            spacing: 8
            Row {
                spacing: 8
                MaterialIcon { text: "event_upcoming"; size: 22; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                StyledText { text: "Countdown"; font.pixelSize: 15; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
            }
            StyledText { width: parent.width; wrapMode: Text.Wrap; text: "Add a deadline, an exam or a launch, and see the days go down."; font.pixelSize: 12; color: Theme.colOnSurfaceVariant }
            Chip { icon: "add"; text: "Add a date"; onClicked: root.plugin.openSettings() }
        }

        // the next one
        Row {
            visible: !!root.next
            spacing: 14
            Rectangle {
                width: 76; height: 76; radius: Theme.r(24)
                color: root.nextDays <= 1 ? Theme.errorContainer : Theme.primaryContainer
                Column {
                    anchors.centerIn: parent
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.nextDays === 0 ? "!" : root.nextDays
                        font.pixelSize: root.nextDays > 99 ? 24 : 32; font.weight: Font.Bold
                        color: root.nextDays <= 1 ? Theme.colOnErrorContainer : Theme.colOnPrimaryContainer
                    }
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.nextDays === 0 ? "today" : root.nextDays === 1 ? "day" : "days"
                        font.pixelSize: 11
                        color: root.nextDays <= 1 ? Theme.colOnErrorContainer : Theme.colOnPrimaryContainer
                    }
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: col.width - 90
                spacing: 2
                StyledText { width: parent.width; text: root.next?.name ?? ""; elide: Text.ElideRight; font.pixelSize: 16; font.weight: Font.Bold }
                StyledText { text: root.next ? root.d.pretty(root.next.date) : ""; font.pixelSize: 12; color: Theme.colOnSurfaceVariant }
            }
        }

        // the rest
        Column {
            visible: root.list.length > 1
            width: parent.width
            spacing: 6
            Repeater {
                model: root.list.slice(1, 5)
                Rectangle {
                    required property var modelData
                    readonly property int n: root.d.daysLeft(modelData.date)
                    width: col.width; height: 38
                    radius: Theme.r(14)
                    color: Theme.surfaceContainerHigh
                    StyledText { x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 110; text: modelData.name; elide: Text.ElideRight; font.pixelSize: 13 }
                    StyledText {
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        text: root.d.words(n)
                        font.pixelSize: 12; font.weight: Font.DemiBold
                        color: n <= 1 ? Theme.errorColor : Theme.primary
                    }
                }
            }
            StyledText { visible: root.list.length > 5; x: 4; text: "+" + (root.list.length - 5) + " more"; font.pixelSize: 11; color: Theme.colOnSurfaceVariant }
        }
    }
}
