import QtQuick
import qs.config
import qs.components
import qs.modules.settings.parts
// NullRoot Settings → Plugins → AI Usage.
Column {
    id: root
    property var plugin
    readonly property var d: plugin?.daemon ?? null
    readonly property var claude: (d?.providers ?? []).find(p => p.id === "claude") ?? null
    width: parent?.width ?? 600
    spacing: 12

    SettingGroup {
        title: "Agents"
        SettingRow {
            icon: "asterisk"
            title: "Claude Code"
            sub: !root.claude ? "Claude Code isn't installed."
               : root.claude.connected ? "Connected. Claude Code hands its 5-hour and weekly limits to a small status line hook, which saves them here. It updates while Claude Code is open. Your own status line, if you had one, still shows."
               : "Connect to see your plan limits. This adds a status line hook to ~/.claude/settings.json (undo any time). Token counts work without it."
            wide: true
            visible: !!root.claude
            Chip {
                icon: root.claude?.connected ? "link_off" : "link"
                text: root.claude?.connected ? "Disconnect" : "Connect"
                filled: !(root.claude?.connected ?? false)
                onClicked: root.d.run([root.claude.connected ? "disconnect-claude" : "connect-claude"])
            }
        }
        SettingRow {
            icon: "terminal"
            title: "Codex"
            sub: (root.d?.providers ?? []).some(p => p.id === "codex")
                 ? "Found. Limits are read from Codex's own session logs; nothing to set up."
                 : "Not installed. When you use Codex, its limits show up here by themselves."
        }
    }

    SettingGroup {
        title: "Prepaid balances"
        SettingRow {
            icon: "key"
            title: "API keys"
            sub: "Saved in keys.json inside the plugin folder, readable only by you, and sent only to that provider. OpenAI and Anthropic API accounts have no public balance API, so they can't be shown."
            wide: true
        }
        Repeater {
            model: [{ id: "openrouter", name: "OpenRouter", icon: "hub", hint: "sk-or-…" },
                    { id: "deepseek", name: "DeepSeek", icon: "water", hint: "sk-…" },
                    { id: "moonshot", name: "Moonshot · Kimi", icon: "dark_mode", hint: "sk-…" }]
            SettingRow {
                id: keyRow
                required property var modelData
                readonly property bool has: (root.d?.keys ?? []).includes(modelData.id)
                icon: modelData.icon
                title: modelData.name
                sub: has ? "Key saved." : "No key."
                wide: true
                Row {
                    width: parent.width
                    spacing: 8
                    TextBox {
                        id: field
                        width: parent.width - saveChip.width - forget.width - 16
                        echoMode: TextInput.Password
                        placeholderText: keyRow.has ? "Replace key" : "Paste API key (" + keyRow.modelData.hint + ")"
                        onAccepted: saveChip.clicked()
                    }
                    Chip {
                        id: saveChip
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "save"; text: "Save"; filled: true
                        enabled: field.text.trim() !== ""
                        onClicked: { root.d.run(["setkey", keyRow.modelData.id], { NR_KEY: field.text.trim() }); field.text = "" }
                    }
                    Chip {
                        id: forget
                        anchors.verticalCenter: parent.verticalCenter
                        visible: keyRow.has
                        width: visible ? implicitWidth : 0
                        icon: "delete"; text: "Forget"
                        onClicked: root.d.run(["delkey", keyRow.modelData.id])
                    }
                }
            }
        }
    }
}
