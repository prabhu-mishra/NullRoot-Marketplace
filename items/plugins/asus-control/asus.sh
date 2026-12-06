#!/usr/bin/env bash
# ASUS Control helper for NullRoot-Shell. Uses the kernel's own ASUS drivers
# (asus-nb-wmi, asus-armoury); no asusctl needed.
#   asus.sh state                 key=value lines
#   asus.sh profile quiet|balanced|performance
#   asus.sh kbd 0-3               keyboard backlight
#   asus.sh mux 0|1               GPU: 0 = Ultimate (NVIDIA only), 1 = Hybrid. Needs a reboot.
#   asus.sh od 0|1                panel overdrive
#   asus.sh fan auto|quiet|cool|max
#   asus.sh setup                 one-time: let the wheel group change these (sudo)
PROFILE=/sys/firmware/acpi/platform_profile
KBD="asus::kbd_backlight"
ARM=/sys/class/firmware-attributes/asus-armoury/attributes
curve_dir() { for h in /sys/class/hwmon/hwmon*; do [ "$(cat "$h/name" 2>/dev/null)" = "$1" ] && echo "$h" && return; done; }
FANC=$(curve_dir asus_custom_fan_curve)
FANS=$(curve_dir asus)
rd() { cat "$1" 2>/dev/null; }

# fan curves: 8 points, temp °C : pwm 0-255 (same curve for CPU and GPU fan)
curve() {
    case "$1" in
        quiet) T="50 60 65 70 75 80 85 90"; F="0 20 35 55 80 110 150 200" ;;
        cool)  T="40 50 55 60 65 70 75 80"; F="40 70 100 130 160 200 230 255" ;;
        max)   T="30 40 50 60 70 80 90 100"; F="255 255 255 255 255 255 255 255" ;;
        *) return 1 ;;
    esac
}

case "$1" in
state)
    echo "profile=$(rd $PROFILE)"
    echo "profiles=$(rd ${PROFILE}_choices)"
    echo "kbd=$(rd /sys/class/leds/$KBD/brightness)"
    echo "kbdmax=$(rd /sys/class/leds/$KBD/max_brightness)"
    echo "mux=$(rd $ARM/gpu_mux_mode/current_value)"
    echo "dgpuoff=$(rd $ARM/dgpu_disable/current_value)"
    echo "od=$(rd $ARM/panel_overdrive/current_value)"
    echo "reboot=$(rd $ARM/pending_reboot/current_value)"
    echo "cpufan=$(rd $FANS/fan1_input)"
    echo "gpufan=$(rd $FANS/fan2_input)"
    echo "fanenable=$(rd $FANC/pwm1_enable)"
    echo "cputemp=$(( $(cat /sys/class/thermal/thermal_zone*/temp 2>/dev/null | sort -n | tail -1) / 1000 ))"
    echo "gputemp=$(nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader,nounits 2>/dev/null | head -1)"
    w=1; for f in $PROFILE $ARM/gpu_mux_mode/current_value $FANC/pwm1_enable; do [ -w "$f" ] || w=0; done
    echo "writable=$w"
    ;;
profile) echo "$2" > $PROFILE ;;
kbd) brightnessctl -q -d "$KBD" set "$2" ;;
mux) echo "$2" > $ARM/gpu_mux_mode/current_value ;;
od) echo "$2" > $ARM/panel_overdrive/current_value ;;
fan)
    [ -n "$FANC" ] || { echo "no fan curve support" >&2; exit 1; }
    if [ "$2" = auto ]; then
        echo 2 > $FANC/pwm1_enable; echo 2 > $FANC/pwm2_enable; exit
    fi
    curve "$2" || { echo "unknown curve $2" >&2; exit 1; }
    for n in 1 2; do
        i=1; for t in $T; do echo $t > $FANC/pwm${n}_auto_point${i}_temp; i=$((i+1)); done
        i=1; for f in $F; do echo $f > $FANC/pwm${n}_auto_point${i}_pwm; i=$((i+1)); done
        echo 1 > $FANC/pwm${n}_enable
    done
    ;;
setup)
    [ "$(id -u)" -eq 0 ] || exec sudo "$0" "$@"
    install -m 644 "$(dirname "$(readlink -f "$0")")/99-nullroot-asus.rules" /etc/udev/rules.d/99-nullroot-asus.rules
    udevadm control --reload-rules
    udevadm trigger --action=change --subsystem-match=platform-profile --subsystem-match=firmware-attributes --subsystem-match=hwmon
    echo "Done: ASUS Control can now change profiles, GPU mode and fans."
    ;;
*) sed -n '2,12p' "$0"; exit 1 ;;
esac
