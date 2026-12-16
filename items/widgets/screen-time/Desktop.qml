import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// Desktop: today's total, your top apps, and the last 7 days.
Rectangle {
    id: root
    property var plugin
    // the plugin's background part; follows it when plugins reload
    readonly property var d: (Plugins.instances, plugin?.daemon ?? null)

    readonly property string day: d?.today ?? ""
    readonly property var apps: d ? (d.days, d.apps(day)) : []
    // your top apps, then the sites you set a limit for
    readonly property var rows: d ? (d.limits, d.sites, [
        ...apps.slice(0, 5).map(a => ({ key: a.app, secs: a.secs, limit: d.limitOf(a.app) * 60, glyph: "" })),
        ...d.known.filter(s => d.limitOf("site:" + s.name) > 0).map(s => ({ key: "site:" + s.name, secs: d.used("site:" + s.name), limit: d.limitOf("site:" + s.name) * 60, glyph: s.icon }))
    ]) : []
    readonly property real totalSecs: d ? (d.days, d.total(day)) : 0
    readonly property var week: d ? (d.days, d.today, d.week()) : []
    readonly property real peak: Math.max(1, ...week.map(w => w.secs))
    readonly property real yesterday: week.length === 7 ? week[5].secs : 0

    implicitWidth: 320
    implicitHeight: col.implicitHeight + 36
    radius: Theme.radiusXL
    color: Theme.withAlpha(Theme.surfaceContainer, Theme.panelOpacity)

    Column {
        id: col
        x: 18; y: 18
        width: parent.width - 36
        spacing: 14

        // today
        Row {
            spacing: 12
            Rectangle {
                width: 44; height: 44; radius: 22
                color: Theme.primaryContainer
                MaterialIcon { anchors.centerIn: parent; text: "hourglass_top"; size: 22; fill: 1; color: Theme.colOnPrimaryContainer }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                StyledText { text: root.d ? root.d.nice(root.totalSecs) : "…"; font.pixelSize: 24; font.weight: Font.Bold }
                StyledText {
                    text: root.yesterday <= 0 ? "Screen time today"
                        : "Today · " + (root.totalSecs >= root.yesterday ? "↑ " : "↓ ") + root.d.nice(Math.abs(root.totalSecs - root.yesterday)) + " vs yesterday"
                    font.pixelSize: 11; color: Theme.colOnSurfaceVariant
                }
            }
        }

        // top apps
        Column {
            width: parent.width
            spacing: 8
            StyledText { visible: root.rows.length === 0; text: "Nothing yet today."; font.pixelSize: 12; color: Theme.colOnSurfaceVariant }
            Repeater {
                model: root.rows
                Item {
                    id: appRow
                    required property var modelData
                    width: col.width; height: 32
                    readonly property string iconPath: modelData.glyph ? "" : Quickshell.iconPath(root.d.iconOf(modelData.key), true)
                    readonly property bool over: modelData.limit > 0 && modelData.secs >= modelData.limit
                    IconImage {
                        id: ic
                        visible: appRow.iconPath !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        implicitSize: 24
                        source: appRow.iconPath
                    }
                    Rectangle {
                        visible: appRow.iconPath === ""
                        anchors.verticalCenter: parent.verticalCenter
                        width: 24; height: 24; radius: 8
                        color: Theme.tertiaryContainer
                        MaterialIcon { visible: appRow.modelData.glyph !== ""; anchors.centerIn: parent; text: appRow.modelData.glyph; size: 16; fill: 1; color: Theme.colOnTertiaryContainer }
                        StyledText { visible: appRow.modelData.glyph === ""; anchors.centerIn: parent; text: root.d.label(appRow.modelData.key).charAt(0).toUpperCase(); font.pixelSize: 12; font.weight: Font.Bold; color: Theme.colOnTertiaryContainer }
                    }
                    Column {
                        anchors { left: parent.left; leftMargin: 34; right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 4
                        Item {
                            width: parent.width; height: 15
                            StyledText { width: parent.width - time.width - 8; text: root.d.label(appRow.modelData.key); elide: Text.ElideRight; font.pixelSize: 12 }
                            StyledText { id: time; anchors.right: parent.right; text: root.d.nice(appRow.modelData.secs) + (appRow.modelData.limit ? " / " + root.d.nice(appRow.modelData.limit).trim() : ""); font.pixelSize: 11; color: appRow.over ? Theme.errorColor : Theme.colOnSurfaceVariant }
                        }
                        Rectangle {
                            width: parent.width; height: 5; radius: 3
                            color: Theme.surfaceContainerHighest
                            Rectangle {
                                width: Math.max(5, parent.width * Math.min(1, appRow.modelData.secs / Math.max(1, appRow.modelData.limit || (root.apps[0]?.secs ?? 1))))
                                height: parent.height; radius: 3
                                color: appRow.over ? Theme.errorColor : Theme.primary
                            }
                        }
                    }
                }
            }
        }

        // last 7 days
        Row {
            id: chart
            width: parent.width
            height: 64
            spacing: 6
            Repeater {
                model: root.week
                Column {
                    required property var modelData
                    required property int index
                    width: (chart.width - 36) / 7
                    spacing: 4
                    anchors.bottom: parent.bottom
                    Item {
                        width: parent.width; height: 46
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width; radius: 4
                            height: Math.max(4, parent.height * modelData.secs / root.peak)
                            color: index === 6 ? Theme.primary : Theme.withAlpha(Theme.primary, 0.35)
                        }
                    }
                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.label; font.pixelSize: 10; color: index === 6 ? Theme.primary : Theme.colOnSurfaceVariant }
                }
            }
        }
    }
}
