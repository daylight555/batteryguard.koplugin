#!/bin/sh
# Optional background charge limiter daemon for BatteryGuard KOReader plugin.
# Only launched when the user explicitly enables background mode inside KOReader.

CONF="/tmp/batteryguard.conf"
PID_FILE="/tmp/batteryguard.pid"
PAUSED_FILE="/tmp/batteryguard.paused"
STATE_FILE="/tmp/batteryguard.state"
BAT="/sys/class/power_supply/bd71827_bat"
AC="/sys/class/power_supply/bd71827_ac"
WPC="/sys/class/power_supply/Wireless"
LIPC_PID=""

if [ -f "$PID_FILE" ]; then
    old_pid="$(tr -d ' \r\n' < "$PID_FILE" 2>/dev/null)"
    if [ -n "$old_pid" ] && kill -0 "$old_pid" 2>/dev/null && [ "$old_pid" != "$$" ]; then
        exit 0
    fi
fi
echo "$$" > "$PID_FILE"

read_str() {
    if [ -r "$1" ]; then
        tr -d '\r\n' < "$1" 2>/dev/null
    else
        echo "$2"
    fi
}

read_num() {
    v="$(read_str "$1" "$2" | tr -d ' \t')"
    case "$v" in
        ''|*[!0-9-]*) echo "$2" ;;
        *) echo "$v" ;;
    esac
}

is_uint() {
    case "$1" in
        ''|*[!0-9]*) return 1 ;;
        *) return 0 ;;
    esac
}

write_node() {
    if [ -w "$1" ]; then
        cur="$(read_str "$1" "")"
        if [ "$cur" != "$2" ]; then
            echo "$2" > "$1" 2>/dev/null
        fi
    fi
}

ENABLED=1
LIMIT_HIGH=80
LIMIT_LOW=75
TOPUP_ONCE=0
SAFE_CHARGING=0
FAILSAFE_LOW=20

load_conf() {
    if [ -f "$CONF" ]; then
        while IFS='=' read -r k v; do
            k="$(echo "$k" | tr -d ' \t\r')"
            v="$(echo "$v" | tr -d ' \t\r')"
            case "$k" in
                ENABLED) is_uint "$v" && ENABLED="$v" ;;
                LIMIT_HIGH) is_uint "$v" && LIMIT_HIGH="$v" ;;
                LIMIT_LOW) is_uint "$v" && LIMIT_LOW="$v" ;;
                TOPUP_ONCE) is_uint "$v" && TOPUP_ONCE="$v" ;;
                SAFE_CHARGING) is_uint "$v" && SAFE_CHARGING="$v" ;;
                FAILSAFE_LOW) is_uint "$v" && FAILSAFE_LOW="$v" ;;
            esac
        done < "$CONF"
    fi
    [ "$LIMIT_HIGH" -lt 50 ] 2>/dev/null && LIMIT_HIGH=50
    [ "$LIMIT_HIGH" -gt 95 ] 2>/dev/null && LIMIT_HIGH=95
    [ "$FAILSAFE_LOW" -lt 15 ] 2>/dev/null && FAILSAFE_LOW=15
    [ "$LIMIT_LOW" -lt 40 ] 2>/dev/null && LIMIT_LOW=40
    max_low=$((LIMIT_HIGH - 5))
    [ "$LIMIT_LOW" -gt "$max_low" ] 2>/dev/null && LIMIT_LOW="$max_low"
}

save_conf() {
    tmp="$CONF.tmp.$$"
    {
        echo "ENABLED=$ENABLED"
        echo "LIMIT_HIGH=$LIMIT_HIGH"
        echo "LIMIT_LOW=$LIMIT_LOW"
        echo "TOPUP_ONCE=$TOPUP_ONCE"
        echo "SAFE_CHARGING=$SAFE_CHARGING"
        echo "FAILSAFE_LOW=$FAILSAFE_LOW"
    } > "$tmp" && mv "$tmp" "$CONF"
}

apply_rules() {
    [ -d "$BAT" ] || return 1
    load_conf
    write_node "$BAT/battery_safe_charging" "$SAFE_CHARGING"

    cap="$(read_num "$BAT/capacity" "50")"
    ac_on="$(read_num "$AC/online" "0")"
    wpc_on="$(read_num "$WPC/online" "0")"
    paused="$(read_num "$PAUSED_FILE" "0")"

    target=1
    state="UNPLUGGED"

    if [ "$ENABLED" != "1" ]; then
        target=1
        paused=0
        state="DISABLED"
    elif [ "$ac_on" != "1" ] && [ "$wpc_on" != "1" ]; then
        if [ "$TOPUP_ONCE" = "1" ]; then
            TOPUP_ONCE=0
            save_conf
        fi
        target=1
        paused=0
        state="UNPLUGGED"
    elif [ "$cap" -lt "$FAILSAFE_LOW" ]; then
        target=1
        paused=0
        state="FAILSAFE_CHARGE"
    elif [ "$TOPUP_ONCE" = "1" ]; then
        target=1
        paused=0
        state="TOPUP_100"
    elif [ "$cap" -ge "$LIMIT_HIGH" ]; then
        target=0
        paused=1
        state="LIMIT_PAUSED"
    elif [ "$cap" -le "$LIMIT_LOW" ]; then
        target=1
        paused=0
        state="CHARGING"
    else
        if [ "$paused" = "1" ]; then
            target=0
            state="LIMIT_PAUSED"
        else
            target=1
            state="CHARGING"
        fi
    fi

    write_node "$BAT/charging" "$target"
    echo "$paused" > "$PAUSED_FILE"
    echo "$state" > "$STATE_FILE"
}

cleanup() {
    if [ -n "$LIPC_PID" ]; then
        kill "$LIPC_PID" 2>/dev/null
    fi
    write_node "$BAT/charging" "1"
    echo "0" > "$PAUSED_FILE"
    echo "RESTORED" > "$STATE_FILE"
    cur="$(read_str "$PID_FILE" "")"
    [ "$cur" = "$$" ] && rm -f "$PID_FILE"
    logger -t batteryguard "bg_daemon stopped (pid=$$), charging=1 restored"
    exit 0
}

trap cleanup INT TERM HUP
trap apply_rules USR1

logger -t batteryguard "bg_daemon started (pid=$$)"
apply_rules

if command -v lipc-wait-event >/dev/null 2>&1; then
    (
        lipc-wait-event -m com.lab126.powerd battLevelChanged,chargingStateChanged,outOfScreenSaver,goingToScreenSaver,resuming 2>/dev/null | while read -r _ev; do
            apply_rules >/dev/null 2>&1
        done
    ) &
    LIPC_PID=$!
fi

while true; do
    apply_rules >/dev/null 2>&1
    ac_on="$(read_num "$AC/online" "0")"
    wpc_on="$(read_num "$WPC/online" "0")"
    if [ "$ac_on" = "1" ] || [ "$wpc_on" = "1" ]; then
        sleep 60
    else
        sleep 300
    fi
done
