import QtQuick
import qs.config
import qs.components
import qs.modules.settings.parts
// Full panel in NullRoot Settings → Plugins → ASUS Control.
Column {
    id: root
    property var plugin
    readonly property var d: plugin?.daemon ?? null
    width: parent?.width ?? 600
    spacing: 12

    SettingGroup {
        visible: !!root.d && !root.d.writable
        SettingRow {
            icon: "admin_panel_settings"
            title: "One-time setup"
            sub: "Profiles, GPU mode and fans are protected by Linux. Setup installs a small rule so you can change them without a password (asks for it once). The keyboard light works already."
            wide: true
            Chip { icon: "build"; text: "Set up"; filled: true; onClicked: root.d.setup() }
        }
    }

    SettingGroup {
        title: "Performance"
        SettingRow {
            icon: root.d ? root.d.profileIcon(root.d.profile) : "speed"
            title: "Profile"
            sub: "Silent: cool and quiet, slower. Balanced: everyday. Turbo: full power, louder fans. Fn+F5 switches it too."
            wide: true
            Flow {
                width: parent.width
                spacing: 8
                Repeater {
                    model: root.d?.profiles ?? []
                    Chip {
                        required property string modelData
                        icon: root.d.profileIcon(modelData)
                        text: root.d.profileName(modelData)
                        selected: root.d.profile === modelData
                        opacity: root.d.writable ? 1 : 0.5
                        onClicked: if (root.d.writable) root.d.setProfile(modelData)
                    }
                }
            }
        }
        SettingRow {
            icon: "mode_fan"
            title: "Fans"
            sub: (root.d ? "CPU " + root.d.cpuTemp + "° · " + root.d.cpuFan + " rpm   GPU " + (root.d.gpuTemp || "–") + "° · " + root.d.gpuFan + " rpm\n" : "")
                 + "Auto: the laptop decides. Quiet: slow until it gets warm. Cool: spins up early. Max: always full speed."
            wide: true
            Flow {
                width: parent.width
                spacing: 8
                Repeater {
                    model: [["auto", "Auto", "hdr_auto"], ["quiet", "Quiet", "volume_down"], ["cool", "Cool", "ac_unit"], ["max", "Max", "air"]]
                    Chip {
                        required property var modelData
                        icon: modelData[2]
                        text: modelData[1]
                        selected: root.d?.fanMode === modelData[0]
                        opacity: root.d?.writable ? 1 : 0.5
                        onClicked: if (root.d.writable) root.d.setFan(modelData[0])
                    }
                }
            }
        }
    }

    SettingGroup {
        title: "Keyboard"
        SettingRow {
            icon: "keyboard"
            title: "Backlight"
            sub: "Scroll on the bar icon to change it quickly."
            wide: true
            Flow {
                width: parent.width
                spacing: 8
                Repeater {
                    model: (root.d?.kbdMax ?? 3) + 1
                    Chip {
                        required property int index
                        icon: index === 0 ? "light_off" : "light_mode"
                        text: index === 0 ? "Off" : ["", "Low", "Medium", "High"][index] ?? String(index)
                        selected: root.d?.kbd === index
                        onClicked: root.d.setKbd(index)
                    }
                }
            }
        }
    }

    SettingGroup {
        title: "Graphics"
        SettingRow {
            icon: "memory"
            title: "GPU mode"
            sub: "Ultimate: the screen runs on the NVIDIA GPU only. Fastest for games, more battery use, and brightness may not work.\n"
               + "Hybrid: the Intel GPU drives the screen and NVIDIA helps when needed. Better battery, brightness works.\n"
               + "Changes need a restart."
            wide: true
            Column {
                width: parent.width
                spacing: 8
                Flow {
                    width: parent.width
                    spacing: 8
                    Chip { icon: "bolt"; text: "Ultimate"; selected: root.d?.mux === 0; opacity: root.d?.writable ? 1 : 0.5; onClicked: if (root.d.writable) root.d.setMux(0) }
                    Chip { icon: "battery_saver"; text: "Hybrid"; selected: root.d?.mux === 1; opacity: root.d?.writable ? 1 : 0.5; onClicked: if (root.d.writable) root.d.setMux(1) }
                }
                Rectangle {
                    visible: root.d?.rebootNeeded ?? false
                    width: parent.width
                    height: 48
                    radius: Theme.r(14)
                    color: Theme.tertiaryContainer
                    StyledText {
                        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                        text: "Restart to switch GPU mode"
                        color: Theme.colOnTertiaryContainer
                    }
                    Chip { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } size: 32; icon: "restart_alt"; text: "Restart now"; filled: true; onClicked: root.d.reboot() }
                }
            }
        }
        SwitchRow {
            icon: "speed"
            title: "Panel overdrive"
            sub: "Faster pixel response, less motion blur in games. Can cause slight ghosting on some panels."
            checked: root.d?.od ?? false
            opacity: root.d?.writable ? 1 : 0.5
            onToggled: on => { if (root.d.writable) root.d.setOd(on) }
        }
    }

    SettingGroup {
        title: "Bar"
        SwitchRow {
            icon: "toolbar"
            title: "Show fan speed in the bar"
            sub: "Next to the profile icon. Click the icon to switch profile, scroll for the keyboard light."
            checked: root.plugin?.get("barFans", false) ?? false
            onToggled: on => root.plugin.set("barFans", on)
        }
    }
}
