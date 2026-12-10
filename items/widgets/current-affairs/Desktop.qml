import QtQuick
import qs.config
import qs.components
import qs.services

// Desktop: the latest PIB press releases. A dot marks the ones you haven't
// opened, "Today" the ones that came today; tap one to read it.
Rectangle {
    id: root
    property var plugin
    // the plugin's background part; follows it when plugins reload
    readonly property var d: (Plugins.instances, plugin?.daemon ?? null)
    readonly property var list: (d?.items ?? []).slice(0, d?.count ?? 8)

    implicitWidth: 380
    implicitHeight: col.implicitHeight + 36
    radius: Theme.radiusXL
    color: Theme.withAlpha(Theme.surfaceContainer, Theme.panelOpacity)

    Column {
        id: col
        x: 18; y: 18
        width: parent.width - 36
        spacing: 10

        Item {
            width: parent.width; height: 44
            Rectangle {
                id: ic
                width: 44; height: 44; radius: 22
                color: Theme.secondaryContainer
                MaterialIcon { anchors.centerIn: parent; text: "newspaper"; size: 22; color: Theme.colOnSecondaryContainer }
            }
            Column {
                anchors { left: ic.right; leftMargin: 12; right: btns.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                StyledText { text: root.d?.lang === "hi" ? "करेंट अफेयर्स" : "Current affairs"; font.pixelSize: 15; font.weight: Font.DemiBold }
                StyledText {
                    width: parent.width; elide: Text.ElideRight
                    text: root.d?.error ? root.d.error
                        : "PIB · " + ((root.d?.newToday ?? 0) ? root.d.newToday + " new today" : "nothing new today yet")
                    font.pixelSize: 11
                    color: root.d?.error ? Theme.errorColor : Theme.colOnSurfaceVariant
                }
            }
            Row {
                id: btns
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 2
                IconButton { visible: (root.d?.unread ?? 0) > 0; icon: "done_all"; size: 32; onClicked: root.d.markAllRead() }
                IconButton { icon: root.d?.busy ? "hourglass_top" : "refresh"; size: 32; onClicked: root.d.refresh() }
            }
        }

        StyledText {
            visible: !root.list.length
            width: parent.width; wrapMode: Text.Wrap
            text: root.d?.busy ? "Getting today's press releases…" : "No press releases yet. Check your internet and press ↻."
            font.pixelSize: 12; color: Theme.colOnSurfaceVariant
        }

        Repeater {
            model: root.list
            Rectangle {
                id: row
                required property var modelData
                readonly property bool unread: (root.d?.read ?? []).indexOf(modelData.id) === -1
                readonly property bool isToday: modelData.day === root.d?.today
                width: col.width
                height: title.implicitHeight + 16
                radius: Theme.r(12)
                color: rowMouse.containsMouse ? Theme.surfaceContainerHigh : "transparent"
                Rectangle {
                    id: dot
                    x: 8; y: 13
                    width: 7; height: 7; radius: 3.5
                    color: row.unread ? Theme.primary : "transparent"
                }
                StyledText {
                    id: title
                    anchors { left: dot.right; leftMargin: 9; right: tag.left; rightMargin: 6; top: parent.top; topMargin: 8 }
                    text: row.modelData.title
                    wrapMode: Text.Wrap
                    maximumLineCount: 3; elide: Text.ElideRight
                    font.pixelSize: 12; font.weight: row.unread ? Font.DemiBold : Font.Normal
                    color: row.unread ? Theme.colOnSurface : Theme.colOnSurfaceVariant
                }
                Rectangle {
                    id: tag
                    anchors { right: parent.right; rightMargin: 4; top: parent.top; topMargin: 8 }
                    visible: row.isToday
                    width: row.isToday ? tagText.implicitWidth + 12 : 0; height: 18; radius: 9
                    color: Theme.tertiaryContainer
                    StyledText { id: tagText; anchors.centerIn: parent; text: root.d?.lang === "hi" ? "आज" : "Today"; font.pixelSize: 9; font.weight: Font.Bold; color: Theme.colOnTertiaryContainer }
                }
                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.d.open(row.modelData)
                }
            }
        }
    }
}
