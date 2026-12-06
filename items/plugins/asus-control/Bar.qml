import QtQuick
import qs.config
import qs.components

// Bar: current profile (click to switch, scroll for keyboard light).
Island {
    id: root
    property var plugin
    readonly property var d: plugin?.daemon ?? null
    readonly property bool showFans: plugin?.get("barFans", false) ?? false

    visible: !!d && d.loaded
    interactive: true
    spacing: 6
    onClicked: if (d?.writable) d.cycleProfile(); else plugin.openSettings()
    onWheel: w => d?.setKbd(d.kbd + (w.angleDelta.y > 0 ? 1 : -1))

    MaterialIcon {
        text: root.d ? root.d.profileIcon(root.d.profile) : "speed"
        fill: 1
        color: root.d?.profile === "performance" ? Theme.tertiary : Theme.primary
    }
    StyledText {
        visible: root.showFans && !Theme.barVertical
        text: root.d ? Math.round(Math.max(root.d.cpuFan, root.d.gpuFan) / 100) / 10 + "k rpm" : ""
        font.pixelSize: 12
    }
}
