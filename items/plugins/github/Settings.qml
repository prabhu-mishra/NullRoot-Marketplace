import QtQuick
import qs.config
import qs.components
import qs.services
import qs.modules.settings.parts
// NullRoot Settings → Plugins → GitHub.
Column {
    id: root
    property var plugin
    // the plugin's background part; follows it when plugins reload
    readonly property var d: (Plugins.instances, plugin?.daemon ?? null)
    width: parent?.width ?? 600
    spacing: 12

    SettingGroup {
        title: "Account"
        SettingRow {
            icon: "account_circle"
            title: root.d?.data?.ok ? "Logged in as @" + root.d.data.login
                 : root.d?.data?.error === "nogh" ? "The GitHub CLI isn't installed" : "Not logged in"
            sub: root.d?.data?.error === "nogh" ? "Install it with: sudo pacman -S github-cli"
               : "Uses the GitHub CLI (gh). Your login stays with gh; this plugin only asks GitHub, through gh, and stores nothing."
            Chip {
                visible: root.d?.data?.error === "login"
                icon: "login"; text: "Log in"; filled: true
                onClicked: root.d.login()
            }
        }
    }

    SettingGroup {
        title: "Updates"
        SettingRow {
            icon: "schedule"
            title: "Check every"
            sub: "How often it asks GitHub. Opening the list always checks right away."
            Row {
                spacing: 6
                Repeater {
                    model: [2, 5, 15, 30]
                    Chip {
                        required property int modelData
                        text: modelData + " min"
                        selected: (root.d?.minutes ?? 5) === modelData
                        onClicked: root.d.setMinutes(modelData)
                    }
                }
            }
        }
        SettingRow {
            icon: "notifications"
            title: "Tell me"
            sub: "A notification when someone asks for your review, or your pull request's checks fail, gets a merge conflict or changes requested."
            M3Switch { checked: root.d?.notifyOn ?? true; onToggled: on => root.d.setNotify(on) }
        }
        SettingRow {
            icon: "visibility_off"
            title: "Hide from the bar when nothing needs you"
            sub: "It comes back as soon as a review is waiting or a check fails."
            M3Switch { checked: root.d?.hideIdle ?? false; onToggled: on => root.d.setHideIdle(on) }
        }
    }
}
