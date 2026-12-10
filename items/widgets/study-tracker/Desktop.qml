import QtQuick
import qs.config
import qs.components
import qs.services

// Desktop: today against your goal, the subject you're studying now, a tile per
// subject (tap to start or stop its timer) and your week.
Rectangle {
    id: root
    property var plugin
    // the plugin's background part; follows it when plugins reload
    readonly property var d: (Plugins.instances, plugin?.daemon ?? null)

    readonly property var subjects: d?.subjects ?? []
    readonly property var run: d?.running ?? null

    implicitWidth: 350
    implicitHeight: col.implicitHeight + 36
    radius: Theme.radiusXL
    color: Theme.withAlpha(Theme.surfaceContainer, Theme.panelOpacity)

    function clock(ms) {
        const s = Math.max(0, Math.floor(ms / 1000)), h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, x = s % 60
        return h + ":" + (m < 10 ? "0" : "") + m + ":" + (x < 10 ? "0" : "") + x
    }

    Column {
        id: col
        x: 18; y: 18
        width: parent.width - 36
        spacing: 14

        // today: a ring for the goal, the total, the streak
        Item {
            width: parent.width; height: 56
            WavyCircle {
                id: ring
                width: 56; height: 56
                value: root.d?.progress ?? 0
                thickness: 5; amplitude: (root.d?.progress ?? 0) >= 1 ? 1.6 : 0.8
                StyledText {
                    anchors.centerIn: parent
                    text: Math.round((root.d?.progress ?? 0) * 100) + "%"
                    font.pixelSize: 12; font.weight: Font.Bold
                }
            }
            Column {
                anchors { left: ring.right; leftMargin: 14; right: streakBox.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                spacing: 2
                StyledText { text: "Study today"; font.pixelSize: 15; font.weight: Font.DemiBold }
                StyledText {
                    width: parent.width; elide: Text.ElideRight
                    text: root.d ? root.d.fmt(root.d.todayTotal) + (root.d.goal > 0 ? " of " + root.d.fmt(root.d.goal) : "") : ""
                    font.pixelSize: 12; color: Theme.colOnSurfaceVariant
                }
            }
            Rectangle {
                id: streakBox
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                height: 30; width: streakRow.implicitWidth + 18; radius: 15
                color: (root.d?.streak ?? 0) > 0 ? Theme.tertiaryContainer : Theme.surfaceContainerHigh
                Row {
                    id: streakRow
                    anchors.centerIn: parent
                    spacing: 3
                    MaterialIcon { text: "local_fire_department"; size: 16; fill: 1; anchors.verticalCenter: parent.verticalCenter
                                   color: (root.d?.streak ?? 0) > 0 ? Theme.colOnTertiaryContainer : Theme.outlineVariant }
                    StyledText { text: (root.d?.streak ?? 0) + (root.d?.streak === 1 ? " day" : " days"); font.pixelSize: 11; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter
                                 color: (root.d?.streak ?? 0) > 0 ? Theme.colOnTertiaryContainer : Theme.colOnSurfaceVariant }
                }
            }
        }

        // studying now
        Rectangle {
            visible: !!root.run
            width: parent.width; height: 54
            radius: Theme.r(18)
            color: Theme.primaryContainer
            MaterialIcon { id: nowIc; x: 14; anchors.verticalCenter: parent.verticalCenter; text: "timer"; size: 22; fill: 1; color: Theme.colOnPrimaryContainer }
            Column {
                anchors { left: nowIc.right; leftMargin: 10; right: stopBtn.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                StyledText { width: parent.width; elide: Text.ElideRight; text: root.d?.nameOf(root.run?.id ?? "") ?? ""; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.colOnPrimaryContainer }
                StyledText { text: root.run ? root.clock((root.d?.now ?? 0) - root.run.since) : ""; font.pixelSize: 12; font.family: "monospace"; color: Theme.colOnPrimaryContainer }
            }
            Chip { id: stopBtn; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                   icon: "stop"; text: "Stop"; filled: true; onClicked: root.d.stop() }
        }

        // a tile per subject: tap to start or stop
        Chip { visible: !root.subjects.length; icon: "add"; text: "Add your subjects"; onClicked: root.plugin.openSettings() }
        Flow {
            width: parent.width
            spacing: 6
            Repeater {
                model: root.subjects
                Rectangle {
                    id: tile
                    required property var modelData
                    readonly property bool on: root.run?.id === modelData.id
                    readonly property real mins: (root.d?.now, root.d?.days, root.d ? root.d.minutes(modelData.id) : 0)
                    width: (col.width - 12) / 3; height: 52
                    radius: Theme.r(14)
                    color: on ? Theme.primary : tileMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                    Behavior on color { ColorAnimation { duration: Theme.dur(120) } }
                    Column {
                        anchors { left: parent.left; right: parent.right; margins: 9; verticalCenter: parent.verticalCenter }
                        spacing: 1
                        StyledText { width: parent.width; elide: Text.ElideRight; text: tile.modelData.name; font.pixelSize: 11; font.weight: Font.DemiBold
                                     color: tile.on ? Theme.colOnPrimary : Theme.colOnSurface }
                        StyledText { text: tile.mins >= 1 ? root.d.fmt(tile.mins) : (tile.on ? "started" : "–"); font.pixelSize: 10
                                     color: tile.on ? Theme.colOnPrimary : Theme.colOnSurfaceVariant }
                    }
                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.d.toggle(tile.modelData.id)
                    }
                }
            }
        }

        // the week
        Item {
            width: parent.width; height: 92
            readonly property real peak: Math.max(root.d?.goal ?? 60, ...(root.d?.week ?? []).map(x => x.minutes), 60)
            id: chart
            StyledText { text: "This week  ·  " + (root.d ? root.d.fmt(root.d.weekTotal) : ""); font.pixelSize: 11; color: Theme.colOnSurfaceVariant }
            // the goal line
            Rectangle {
                visible: (root.d?.goal ?? 0) > 0
                x: 0; width: parent.width; height: 1
                y: 18 + (1 - (root.d?.goal ?? 0) / chart.peak) * 52
                color: Theme.withAlpha(Theme.tertiary, 0.6)
            }
            Row {
                y: 18
                width: parent.width
                spacing: 6
                Repeater {
                    model: root.d?.week ?? []
                    Item {
                        required property var modelData
                        required property int index
                        width: (chart.width - 36) / 7; height: 74
                        Rectangle {
                            anchors { bottom: parent.bottom; bottomMargin: 20; horizontalCenter: parent.horizontalCenter }
                            width: parent.width - 6; radius: 5
                            height: Math.max(3, Math.min(1, parent.modelData.minutes / chart.peak) * 52)
                            color: parent.modelData.minutes >= (root.d?.goal ?? 1e9) ? Theme.primary
                                 : parent.index === 6 ? Theme.primaryContainer : Theme.surfaceContainerHighest
                        }
                        StyledText {
                            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                            text: parent.modelData.label; font.pixelSize: 10
                            color: parent.index === 6 ? Theme.primary : Theme.colOnSurfaceVariant
                        }
                    }
                }
            }
        }
    }
}
