import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import qs.config
import qs.components

// Bar: the most-used limit as a ring + %; click for the usage panel.
Island {
    id: root
    property var plugin
    readonly property var d: plugin?.daemon ?? null
    readonly property real worst: d?.worst ?? 0

    visible: !!d && d.loaded && d.providers.length > 0
    interactive: true
    padding: 8
    spacing: 6
    onClicked: m => { if (m.button === Qt.RightButton) plugin.openSettings(); else panel.visible = !panel.visible }

    // ring showing the highest limit
    Item {
        width: 20; height: 20
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Theme.surfaceContainerHighest; strokeWidth: 3; fillColor: "transparent"
                PathAngleArc { centerX: 10; centerY: 10; radiusX: 8; radiusY: 8; startAngle: 0; sweepAngle: 360 }
            }
            ShapePath {
                strokeColor: root.worst >= 90 ? Theme.errorColor : root.worst >= 70 ? Theme.tertiary : Theme.primary
                strokeWidth: 3; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: 10; centerY: 10; radiusX: 8; radiusY: 8; startAngle: -90; sweepAngle: 360 * Math.min(1, root.worst / 100) }
            }
        }
        MaterialIcon { anchors.centerIn: parent; text: "bolt"; size: 11; fill: 1; color: Theme.colOnSurfaceVariant }
    }
    StyledText {
        visible: !Theme.barVertical
        text: Math.round(root.worst) + "%"
        font.pixelSize: 12
    }

    // ── native panel under (or beside) the bar ──
    PopupWindow {
        id: panel
        visible: false
        color: "transparent"
        implicitWidth: 380
        implicitHeight: Math.min(620, body.implicitHeight + 24)
        anchor.item: root
        anchor.rect.x: Theme.barPosition === "left" ? root.width + 8 : Theme.barPosition === "right" ? -implicitWidth - 8 : root.width - implicitWidth
        anchor.rect.y: Theme.barPosition === "top" ? root.height + 10 : Theme.barPosition === "bottom" ? -implicitHeight - 10 : 0
        onVisibleChanged: if (visible) root.d?.refresh()

        HyprlandFocusGrab { windows: [panel]; active: panel.visible; onCleared: panel.visible = false }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusXL
            color: Theme.surfaceContainer
            border.width: 1
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.7)

            Flickable {
                anchors { fill: parent; margins: 12 }
                contentHeight: body.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: body
                    width: parent.width
                    spacing: 10

                    Item {
                        width: parent.width; height: 36
                        StyledText { anchors.verticalCenter: parent.verticalCenter; x: 4; text: "AI usage"; font.pixelSize: 17; font.weight: Font.DemiBold }
                        Row {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 4
                            IconButton { size: 34; icon: "refresh"; onClicked: root.d.refresh() }
                            IconButton { size: 34; icon: "settings"; onClicked: { panel.visible = false; root.plugin.openSettings() } }
                        }
                    }
                    Repeater {
                        model: root.d?.providers ?? []
                        ProviderCard { required property var modelData; p: modelData; width: body.width }
                    }
                }
            }
        }
    }

    // ── helpers ──
    function tokens(n) { return n >= 1e9 ? (n / 1e9).toFixed(1) + "B" : n >= 1e6 ? (n / 1e6).toFixed(1) + "M" : n >= 1e3 ? Math.round(n / 1e3) + "k" : String(n) }
    function span(s) {
        s = Math.max(0, s)
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60)
        return d ? d + "d " + h + "h" : h ? h + "h " + m + "m" : m + "m"
    }
    function ago(t) { return !t ? "" : root.d.now - t < 90 ? "just now" : span(root.d.now - t) + " ago" }
    function money(b) { return (b.currency === "USD" ? "$" : b.currency === "CNY" ? "¥" : "") + b.amount.toFixed(2) + (["USD", "CNY", ""].includes(b.currency) ? "" : " " + b.currency) }

    component ProviderCard: Rectangle {
        id: card
        property var p
        implicitHeight: col.implicitHeight + 24
        radius: Theme.r(20)
        color: Theme.surfaceContainerHigh

        Column {
            id: col
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
            spacing: 10

            // name, plan, freshness
            Item {
                width: parent.width; height: 28
                MaterialIcon { id: pic; anchors.verticalCenter: parent.verticalCenter; text: card.p.icon; color: Theme.primary; fill: 1 }
                StyledText { id: pname; anchors.left: pic.right; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter; text: card.p.name; font.pixelSize: 14; font.weight: Font.DemiBold }
                Rectangle {
                    visible: !!card.p.plan
                    anchors { left: pname.right; leftMargin: 8; verticalCenter: parent.verticalCenter }
                    width: planText.implicitWidth + 14; height: 20; radius: 10
                    color: Theme.secondaryContainer
                    StyledText { id: planText; anchors.centerIn: parent; text: card.p.plan ?? ""; font.pixelSize: 11; color: Theme.colOnSecondaryContainer }
                }
                StyledText {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: root.ago(card.p.updated)
                    font.pixelSize: 11; font.weight: Font.Normal; color: Theme.colOnSurfaceVariant
                }
            }
            StyledText {
                visible: !!card.p.note
                width: parent.width
                text: card.p.note ?? ""
                wrapMode: Text.Wrap
                font.pixelSize: 12; font.weight: Font.Normal
                color: Theme.colOnSurfaceVariant
            }

            // limit windows with pace
            Repeater {
                model: card.p.windows ?? []
                Column {
                    id: win
                    required property var modelData
                    readonly property var w: modelData
                    readonly property real e: root.d.elapsed(w)
                    readonly property real pace: root.d.pace(w)
                    readonly property real out: root.d.runsOutAt(w)
                    readonly property color tone: w.used >= 90 || out ? Theme.errorColor : pace > 1.15 ? Theme.tertiary : Theme.primary
                    width: col.width
                    spacing: 4
                    Item {
                        width: parent.width; height: 18
                        StyledText { text: win.w.label; font.pixelSize: 12 }
                        StyledText { anchors.right: parent.right; text: Math.round(win.w.used) + "%"; font.pixelSize: 12; font.weight: Font.DemiBold; color: win.tone }
                    }
                    Rectangle {
                        width: parent.width; height: 10; radius: 5
                        color: Theme.surfaceContainerHighest
                        Rectangle {
                            width: Math.max(height, parent.width * Math.min(1, win.w.used / 100)); height: parent.height; radius: 5
                            color: win.tone
                            Behavior on width { NumberAnimation { duration: Theme.dur(400); easing.type: Easing.OutCubic } }
                        }
                        // where you'd be if you used it evenly
                        Rectangle {
                            visible: win.e > 0
                            x: parent.width * win.e - 1; y: -3
                            width: 2; height: parent.height + 6; radius: 1
                            color: Theme.colOnSurface
                            opacity: 0.6
                        }
                    }
                    StyledText {
                        width: parent.width
                        wrapMode: Text.Wrap
                        font.pixelSize: 11; font.weight: Font.Normal
                        color: Theme.colOnSurfaceVariant
                        text: {
                            const w = win.w
                            if (!w.resets) return ""
                            const r = "Resets in " + root.span(w.resets - root.d.now)
                            if (win.out) return r + " · at this pace you run out " + (win.out - root.d.now < 86400 ? "at " + Qt.formatTime(new Date(win.out * 1000), "h:mm AP") : "on " + Qt.formatDate(new Date(win.out * 1000), "ddd"))
                            if (win.pace > 1.15) return r + " · ahead of pace (" + Math.round(win.pace * 100) + "%)"
                            if (win.pace < 0.85) return r + " · plenty left"
                            return r + " · on pace"
                        }
                    }
                }
            }

            // spend limits and prepaid balances
            Repeater {
                model: card.p.spend ?? []
                StyledText {
                    required property var modelData
                    text: modelData.label + ": $" + modelData.used.toFixed(2) + " of $" + modelData.limit.toFixed(2)
                    font.pixelSize: 12
                }
            }
            Row {
                visible: !!card.p.balance
                spacing: 8
                StyledText { text: card.p.balance ? root.money(card.p.balance) : ""; font.pixelSize: 22; font.weight: Font.Bold; color: Theme.primary }
                StyledText {
                    anchors.baseline: parent.children[0].baseline
                    text: card.p.balance?.total ? "left of $" + card.p.balance.total.toFixed(2) : "left"
                    font.pixelSize: 12; font.weight: Font.Normal; color: Theme.colOnSurfaceVariant
                }
            }

            // tokens: today / 5 h / 7 days, chart of the week, models
            Column {
                visible: !!card.p.tokens
                width: parent.width
                spacing: 6
                Row {
                    spacing: 18
                    Repeater {
                        model: card.p.tokens ? [["Today", card.p.tokens.today], ["5 hours", card.p.tokens.fiveHour], ["7 days", card.p.tokens.week]] : []
                        Column {
                            required property var modelData
                            StyledText { text: root.tokens(modelData[1].tokens); font.pixelSize: 16; font.weight: Font.DemiBold }
                            StyledText { text: modelData[0] + " · " + modelData[1].replies + " replies"; font.pixelSize: 11; font.weight: Font.Normal; color: Theme.colOnSurfaceVariant }
                        }
                    }
                }
                Row {
                    id: chart
                    readonly property var days: card.p.tokens?.days ?? []
                    readonly property real peak: Math.max(1, ...Array.from(days))
                    height: 34
                    spacing: 4
                    Repeater {
                        model: chart.days
                        Item {
                            required property var modelData
                            required property int index
                            width: (col.width - 24) / 7; height: chart.height
                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width; radius: 3
                                height: Math.max(3, parent.height * modelData / chart.peak)
                                color: index === 6 ? Theme.primary : Theme.withAlpha(Theme.primary, 0.4)
                            }
                        }
                    }
                }
                StyledText {
                    width: parent.width
                    elide: Text.ElideRight
                    font.pixelSize: 11; font.weight: Font.Normal; color: Theme.colOnSurfaceVariant
                    text: (card.p.tokens?.week.models ?? []).map(m => m[0] + " " + root.tokens(m[1])).join("  ·  ")
                         + "  ·  cache reads " + root.tokens(card.p.tokens?.week.cacheRead ?? 0)
                }
            }
        }
    }
}
