import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// Bar: what needs you on GitHub. Click for the list, right-click for settings.
Island {
    id: root
    property var plugin
    // the plugin's background part; follows it when plugins reload
    readonly property var d: (Plugins.instances, plugin?.daemon ?? null)

    readonly property bool ok: d?.data?.ok ?? false
    readonly property int count: d?.needsYou ?? 0
    visible: (d?.loaded ?? false) && !((d?.hideIdle ?? false) && ok && count === 0)
    interactive: true
    padding: 8
    spacing: 4
    onClicked: m => { if (m.button === Qt.RightButton) plugin.openSettings(); else panel.open = !panel.open }

    MaterialIcon {
        text: root.ok ? "merge" : "sync_problem"
        size: 17
        fill: root.count > 0 ? 1 : 0
        color: !root.ok ? Theme.errorColor : root.count > 0 ? Theme.primary : Theme.colOnSurfaceVariant
    }
    StyledText { visible: root.count > 0; text: root.count; font.pixelSize: 12; font.weight: Font.Bold }

    // ── the list ──
    BarPopup {
        id: panel
        anchorItem: root
        cardWidth: 420
        cardHeight: Math.min(640, body.implicitHeight + 28)
        onOpenChanged: if (open) root.d?.refresh()

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusXL
            color: Theme.surfaceContainer
            border.width: 1
            border.color: Theme.withAlpha(Theme.outlineVariant, 0.7)

            Flickable {
                anchors { fill: parent; margins: 14 }
                contentHeight: body.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: body
                    width: parent.width
                    spacing: 12

                    // header
                    Item {
                        width: parent.width; height: 38
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            x: 4
                            StyledText { text: "GitHub"; font.pixelSize: 17; font.weight: Font.DemiBold }
                            StyledText {
                                text: !root.ok ? "Not connected" : "@" + root.d.data.login + (root.d.unread > 0 ? " · " + root.d.unread + " unread notifications" : "")
                                font.pixelSize: 11; color: Theme.colOnSurfaceVariant
                            }
                        }
                        Row {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 4
                            IconButton { size: 34; icon: "notifications"; visible: root.ok; onClicked: { panel.open = false; root.d.open("https://github.com/notifications") } }
                            IconButton { size: 34; icon: root.d?.busy ? "hourglass_top" : "refresh"; onClicked: root.d.refresh() }
                            IconButton { size: 34; icon: "settings"; onClicked: { panel.open = false; root.plugin.openSettings() } }
                        }
                    }

                    // not set up
                    Rectangle {
                        visible: !root.ok
                        width: parent.width; height: fixCol.implicitHeight + 24
                        radius: Theme.r(18)
                        color: Theme.surfaceContainerHigh
                        Column {
                            id: fixCol
                            x: 14; y: 12; width: parent.width - 28
                            spacing: 10
                            StyledText {
                                width: parent.width; wrapMode: Text.Wrap; font.pixelSize: 13
                                text: root.d?.data?.error === "nogh" ? "Install the GitHub CLI first: sudo pacman -S github-cli"
                                    : root.d?.data?.error === "login" ? "Log in to GitHub once with the GitHub CLI. Your login stays with gh."
                                    : "Couldn't reach GitHub: " + (root.d?.data?.error ?? "")
                            }
                            Chip { visible: root.d?.data?.error === "login"; icon: "login"; text: "Log in"; filled: true; onClicked: root.d.login() }
                        }
                    }

                    Section { visible: root.ok; title: "Waiting for your review"; icon: "rate_review"; items: root.d?.reviews ?? []; empty: "No reviews waiting" }
                    Section { visible: root.ok; title: "Your pull requests"; icon: "merge"; items: root.d?.mine ?? []; empty: "No open pull requests" }
                    Section { visible: root.ok && (root.d?.issues.length ?? 0) > 0; title: "Assigned to you"; icon: "adjust"; items: root.d?.issues ?? []; empty: "" }

                    StyledText {
                        visible: root.ok
                        x: 4
                        text: "Checked " + root.ago(new Date(root.d?.checked ?? 0).toISOString())
                        font.pixelSize: 11; color: Theme.colOnSurfaceVariant
                    }
                }
            }
        }
    }

    // "5 min ago"
    function ago(iso) {
        const s = Math.max(0, (Date.now() - Date.parse(iso)) / 1000)
        return s < 60 ? "just now" : s < 3600 ? Math.floor(s / 60) + " min ago" : s < 86400 ? Math.floor(s / 3600) + " h ago" : Math.floor(s / 86400) + " d ago"
    }
    // what a PR's state looks like: icon, colour, words
    function look(p) {
        if (p.ci === undefined) return null                          // a review request or an issue
        if (p.conflict) return { icon: "call_split", color: Theme.errorColor, text: "merge conflict" }
        if (p.review === "changes_requested") return { icon: "edit_note", color: Theme.errorColor, text: "changes requested" }
        if (p.ci === "failure" || p.ci === "error") return { icon: "cancel", color: Theme.errorColor, text: "checks failed" }
        if (p.ci === "pending" || p.ci === "expected") return { icon: "pending", color: Theme.tertiary, text: "checks running" }
        if (p.review === "approved") return { icon: "check_circle", color: Theme.primary, text: "approved" }
        if (p.ci === "success") return { icon: "check_circle", color: Theme.primary, text: "checks passed" }
        return { icon: "radio_button_unchecked", color: Theme.colOnSurfaceVariant, text: p.draft ? "draft" : "open" }
    }

    component Section: Column {
        id: sec
        property string title
        property string icon
        property string empty
        property var items: []
        width: body.width
        spacing: 6
        Row {
            spacing: 6; x: 4
            MaterialIcon { text: sec.icon; size: 16; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
            StyledText { text: sec.title + (sec.items.length ? " · " + sec.items.length : ""); font.pixelSize: 12; font.weight: Font.Bold; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
        }
        StyledText { visible: sec.items.length === 0; x: 4; text: sec.empty; font.pixelSize: 12; color: Theme.colOnSurfaceVariant }
        Repeater {
            model: sec.items
            Rectangle {
                id: row
                required property var modelData
                readonly property var st: root.look(modelData)
                width: sec.width
                height: 54
                radius: Theme.r(16)
                color: rowMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                MaterialIcon {
                    id: stIcon
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    text: row.st?.icon ?? (row.modelData.author !== undefined ? "rate_review" : "adjust")
                    size: 20; fill: 1
                    color: row.st?.color ?? Theme.colOnSurfaceVariant
                }
                Column {
                    anchors { left: stIcon.right; leftMargin: 10; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    spacing: 2
                    StyledText { width: parent.width; text: row.modelData.title; elide: Text.ElideRight; font.pixelSize: 13; font.weight: Font.DemiBold }
                    StyledText {
                        width: parent.width; elide: Text.ElideRight
                        text: row.modelData.repo + " #" + row.modelData.number
                              + (row.st ? " · " + row.st.text : row.modelData.author ? " · " + row.modelData.author : "")
                              + " · " + root.ago(row.modelData.updated)
                        font.pixelSize: 11; color: Theme.colOnSurfaceVariant
                    }
                }
                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { panel.open = false; root.d.open(row.modelData.url) }
                }
            }
        }
    }
}
