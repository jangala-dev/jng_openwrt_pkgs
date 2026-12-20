#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Shared, strict parsing of bootloader/kernel state. Never source env output.
read_cmdline() {
    actual= trial= fip=
    local word
    set -f
    for word in $1; do
        case "$word" in
            jng.slot=*) [ -z "$actual" ] || return 1; actual=${word#*=};;
            jng.trial=*) [ -z "$trial" ] || return 1; trial=${word#*=};;
            jng.fip_settled=*) [ -z "$fip" ] || return 1; fip=${word#*=};;
        esac
    done
    case "$actual:$trial:$fip" in [ab]:[01]:[01]) return 0;; *) return 1;; esac
}
parse_env() {
    confirmed= pending= attempts= report= action= origin=
    local line key value
    while IFS= read -r line; do
        key=${line%%=*}; value=${line#*=}
        case "$key" in
            boot_slot) [ -z "$confirmed" ] || return 1; confirmed=$value;;
            upgrade_available) [ -z "$pending" ] || return 1; pending=$value;;
            bootcount) [ -z "$attempts" ] || return 1; attempts=$value;;
            swu_state) [ -z "$report" ] || return 1; report=$value;;
            update_origin) [ -z "$origin" ] || return 1; origin=$value;;
            action_id) [ -z "$action" ] || return 1; action=$value;;
            *) return 1;;
        esac
        [ -n "$value" ] && [ "$line" != "$key" ] || return 1
    done <<STATE
$1
STATE
    case "$confirmed:$pending:$attempts:$report" in
        [ab]:0:0:[023]|[ab]:1:[0123]:1) ;;
        *) return 1;;
    esac
    case "$action" in *[!0-9]*|0) return 1;; esac
    case "$origin" in
        '') [ "$report" = 0 ] || [ -n "$action" ];;
        local) [ -z "$action" ] && [ "$report" != 2 ];;
        *) return 1;;
    esac
}
# Output the next durable transaction or nothing. Re-read before writing.
confirmation() {
    [ "$fip" = 1 ] || return 1
    if [ "$trial" = 1 ]; then
        # The command line records how this boot *started*. Once it is
        # durably confirmed, restarting the service must not reconfirm or
        # reboot that healthy OS. A pending final report remains native.
        if [ "$actual:$pending:$attempts" = "$confirmed:0:0" ] &&
            [ -z "$origin" ]; then
            case "$report" in 0|2) return 0;; *) return 1;; esac
        fi
        [ "$pending" = 1 ] && [ "$actual" != "$confirmed" ] && [ "$attempts" -gt 0 ] || return 1
        if [ "$origin" = local ]; then
            printf 'boot_slot=%s\nupgrade_available=0\nbootcount=0\nswu_state=0\nupdate_origin=\n' "$actual"
        else
            printf 'boot_slot=%s\nupgrade_available=0\nbootcount=0\nswu_state=2\n' "$actual"
        fi
    else
        [ "$actual" = "$confirmed" ] && [ "$pending" = 0 ] || return 1
        # A local failure/rollback needs no HawkBit report. Clear only after
        # health on the confirmed OS, never on a pending trial.
        if [ "$origin" = local ]; then
            printf 'swu_state=0\nupdate_origin=\n'
        fi
    fi
}
# The selected update target is fixed at SWUpdate startup. No competing
# installs while a candidate or final report is outstanding.
can_install() {
    [ "$fip" = 1 ] && [ "$actual" = "$confirmed" ] &&
        [ "$pending" = 0 ] && [ "$report" = 0 ] && [ "$attempts" = 0 ] &&
        [ -n "$action" ] && [ -z "$origin" ]
}
can_local_install() {
    [ "$fip" = 1 ] && [ "$trial" = 0 ] && [ "$actual" = "$confirmed" ] &&
        [ "$pending" = 0 ] && [ "$report" = 0 ] && [ "$attempts" = 0 ] &&
        [ -z "$action" ] && [ -z "$origin" ]
}
local_target() {
    case "$actual" in a) printf 'b\n';; b) printf 'a\n';; *) return 1;; esac
}
write_env() {
    fw_setenv -c /etc/fw_env.config -m boot -f /etc/gbv2/no-default-environment -s "$1"
}
read_env() {
    local err out
    err=$(mktemp) || return 1
    if ! out=$(fw_printenv -c /etc/fw_env.config -m boot -f /etc/gbv2/no-default-environment 2>"$err") || [ -s "$err" ]; then
        rm -f "$err"; return 1
    fi
    rm -f "$err"
    parse_env "$out"
}
board_ready() {
    [ "$(cat /tmp/sysinfo/board_name 2>/dev/null)" = jangala,getbox-v2-beta ] || return 1
    [ "$(cat /sys/class/ubi/ubi0_5/name 2>/dev/null)" = ubootenv ] || return 1
    [ "$(cat /sys/class/ubi/ubi0_6/name 2>/dev/null)" = ubootenv2 ] || return 1
    [ "$(cat /sys/class/ubi/ubi0_9/name 2>/dev/null)" = fw-a ] || return 1
    [ "$(cat /sys/class/ubi/ubi0_10/name 2>/dev/null)" = fw-b ] || return 1
    [ "$(cat /sys/class/ubi/ubi0_11/name 2>/dev/null)" = data ] || return 1
    local mtd
    mtd=$(cat /sys/class/ubi/ubi0/mtd_num 2>/dev/null) || return 1
    case "$mtd" in ''|*[!0-9]*) return 1;; esac
    [ "$(cat /sys/class/mtd/mtd$mtd/name 2>/dev/null)" = ubi ]
}
fip_ready() {
    local status gen n
    read -r status gen < /sys/kernel/gbv2_trial/state || return 1
    case "$status" in ????????) ;; *) return 1;; esac
    case "$status" in *[!0-9a-fA-F]*) return 1;; esac
    n=$((0x$status))
    [ $((n & 0xfffff000)) -eq $((0x4742b000)) ] &&
        [ $((n & 0x2c0)) -eq $((0x2c0)) ] && [ $((n & 4)) -eq 0 ] &&
        [ $((n & 1)) -eq $(((n >> 1) & 1)) ]
}
# Shared filesystem and service checks. Callers must check board and the
# appropriate retained FIP/OS transaction state separately.
common_health_ready() {
    [ "$(cat /sys/block/dm-0/dm/name 2>/dev/null)" = rootfs ] || return 1
    grep -Eq '^(/dev/dm-0|/dev/root) /rom squashfs ro[, ]' /proc/mounts || return 1
    grep -Eq '^([^ ]+) / overlay rw,.*upperdir=/tmp/root/' /proc/mounts || return 1
    grep -Eq '^[^ ]+ /tmp/root tmpfs ' /proc/mounts || return 1
    grep -Eq '^(ubi0:data|/dev/ubi0_11) /data ubifs rw[, ]' /proc/mounts || return 1
    ubus call system board >/dev/null 2>&1 || return 1
    # Use a single temporary probe on the existing data volume; no formatting.
    local probe
    probe=$(mktemp /data/.gbv2-health.XXXXXX) || return 1
    rm -f "$probe"
}

health_ready() {
    board_ready && fip_ready && common_health_ready
}

# The platform journal outlives a reboot and is shared by both bridge slots.
# Missing /data cannot establish transaction absence; fail closed.
platform_idle() {
    grep -Eq '^(ubi0:data|/dev/ubi0_11) /data ubifs rw[, ]' /proc/mounts &&
        [ ! -e /data/gbv2-platform-transaction ] && [ ! -L /data/gbv2-platform-transaction ] &&
        [ ! -e /data/gbv2-platform-retirement ] && [ ! -L /data/gbv2-platform-retirement ]
}

