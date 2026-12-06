import QtQuick
import qs.config
import qs.components

// Control centre: an ASUS card with profile, keyboard light and fans.
Rectangle {
    id: root
    property var plugin
    readonly property var d: plugin?.daemon ?? null

    implicitWidth: 400
    implicitHeight: col.implicitHeight + 28
    radius: Theme.r(24)
    color: Theme.surfaceContainerHigh
    visible: !!d && d.loaded

    Column {
        id: col
        x: 14; y: 14
        width: parent.width - 28
        spacing: 10

        Item {
            width: parent.width
            height: 36
            MaterialIcon { id: ic; anchors.verticalCenter: parent.verticalCenter; text: "laptop_chromebook"; color: Theme.primary }
            Column {
                anchors { left: ic.right; leftMargin: 10; verticalCenter: parent.verticalCenter }
                StyledText { text: "ASUS"; font.pixelSize: 14; font.weight: Font.DemiBold }
                StyledText {
                    font.pixelSize: 11; font.weight: Font.Normal
                    color: Theme.colOnSurfaceVariant
                    text: root.d ? "CPU " + root.d.cpuTemp + "° · " + root.d.cpuFan + " rpm   GPU " + (root.d.gpuTemp || "–") + "° · " + root.d.gpuFan + " rpm" : ""
                }
            }
            IconButton { anchors { right: parent.right; verticalCenter: parent.verticalCenter } size: 34; icon: "tune"; onClicked: root.plugin.openSettings() }
        }

        // needs the one-time setup before profiles / fans can change
        Rectangle {
            visible: root.d && !root.d.writable
            width: parent.width
            height: 44
            radius: Theme.r(14)
            color: Theme.tertiaryContainer
            StyledText {
                anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                text: "One-time setup needed"
                font.pixelSize: 13
                color: Theme.colOnTertiaryContainer
            }
            Chip { anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter } size: 32; text: "Set up"; filled: true; onClicked: root.d.setup() }
        }

        // profile
        Row {
            spacing: 6
            Repeater {
                model: root.d?.profiles ?? []
                Chip {
                    required property string modelData
                    size: 34
                    icon: root.d.profileIcon(modelData)
                    text: root.d.profileName(modelData)
                    selected: root.d.profile === modelData
                    opacity: root.d.writable ? 1 : 0.5
                    onClicked: if (root.d.writable) root.d.setProfile(modelData)
                }
            }
        }

        // keyboard light + fans
        Row {
            spacing: 6
            MaterialIcon { anchors.verticalCenter: parent.verticalCenter; text: "keyboard"; color: Theme.colOnSurfaceVariant }
            Repeater {
                model: (root.d?.kbdMax ?? 3) + 1
                Rectangle {
                    required property int index
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28; height: 28
                    radius: 14
                    color: index <= (root.d?.kbd ?? 0) && index > 0 ? Theme.primary : Theme.surfaceContainerHighest
                    StyledText {
                        anchors.centerIn: parent
                        text: index === 0 ? "off" : index
                        font.pixelSize: index === 0 ? 10 : 12
                        color: index <= (root.d?.kbd ?? 0) && index > 0 ? Theme.colOnPrimary : Theme.colOnSurfaceVariant
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.d.setKbd(index) }
                }
            }
            Item { width: 10; height: 1 }
            MaterialIcon { anchors.verticalCenter: parent.verticalCenter; text: "mode_fan"; color: Theme.colOnSurfaceVariant }
            Repeater {
                model: [["auto", "Auto"], ["quiet", "Quiet"], ["cool", "Cool"], ["max", "Max"]]
                Rectangle {
                    required property var modelData
                    readonly property bool on: root.d?.fanMode === modelData[0]
                    anchors.verticalCenter: parent.verticalCenter
                    width: ft.implicitWidth + 16; height: 28
                    radius: 14
                    color: on ? Theme.secondaryContainer : Theme.surfaceContainerHighest
                    opacity: root.d?.writable ? 1 : 0.5
                    StyledText { id: ft; anchors.centerIn: parent; text: modelData[1]; font.pixelSize: 12; color: on ? Theme.colOnSecondaryContainer : Theme.colOnSurfaceVariant }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (root.d.writable) root.d.setFan(modelData[0]) }
                }
            }
        }
    }
}
