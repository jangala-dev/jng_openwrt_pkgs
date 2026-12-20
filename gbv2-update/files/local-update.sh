#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Local root-console workflow. Same signed SWU, no network daemon or action ID.
set -eu
. /usr/libexec/gbv2/boot-state.sh
stop() { echo "gbv2-local-update: STOP: $*" >&2; exit 1; }
check_state() {
    read_cmdline "$(cat /proc/cmdline)" && board_ready && fip_ready && read_env && platform_idle && can_local_install || stop 'requires confirmed idle OS and settled FIP; no outstanding action or local transaction'
    [ "$(cat /sys/block/dm-0/dm/name 2>/dev/null)" = rootfs ] || stop 'verified root missing'
    [ "$(local_target)" = "$2" ] || stop 'inactive slot changed'
    case "$1" in
        normal) [ -e /tmp/gbv2-boot-confirmed ] && health_ready || stop 'local health not established';;
        maintenance) [ ! -e /tmp/gbv2-boot-confirmed ] && grep -Eq '^(/dev/root|/dev/dm-0) / squashfs ro[, ]' /proc/mounts || stop 'maintenance restricted to confirmed bare verified SquashFS';;
        *) stop 'unknown mode';;
    esac
}
[ "$(id -u)" = 0 ] || stop 'root required'
# Native SWUpdate invokes the hook after signature and hardware validation,
# before the image stream is written. Check again and persist the origin.
if [ "${1:-}" = preflight ]; then
    [ "$#" = 3 ] || stop 'invalid preflight'
    check_state "$2" "$3"
    file=$(mktemp); trap 'rm -f "$file"' EXIT
    printf 'update_origin=local\n' > "$file"
    write_env "$file" && read_env && [ "$origin" = local ] && [ -z "$action" ] && [ "$pending:$attempts:$report" = 0:0:0 ] || stop 'could not durably record local origin'
    exit 0
fi
[ "$#" -ge 2 ] || stop 'usage: gbv2-local-update check FILE | install FILE AUTHORISE-LOCAL-SWU | maintenance FILE AUTHORISE-LOCAL-MAINTENANCE'
cmd=$1; pkg=$2; mode=normal
case "$cmd:$#:${3:-}" in
    check:2:) ;;
    install:3:AUTHORISE-LOCAL-SWU) ;;
    maintenance:3:AUTHORISE-LOCAL-MAINTENANCE) mode=maintenance;;
    *) stop 'invalid command or explicit authorisation missing';;
esac
[ -f "$pkg" ] && [ ! -L "$pkg" ] && [ -s "$pkg" ] || stop 'package must be a regular nonempty file'
case "$pkg" in /*) ;; *) stop 'use absolute package path';; esac
[ -s /etc/swupdate-pub.pem ] || stop 'installed SWU trust key missing'
exec 9>/tmp/gbv2-update.lock
flock -n 9 || stop 'another update or boot confirmation is running'
pidof swupdate >/dev/null 2>&1 && stop 'another SWUpdate process is running'
read_cmdline "$(cat /proc/cmdline)" && board_ready || stop 'wrong board or slot'
target=$(local_target)
# Native check is dry run: no environment writes and no preflight hook.
# Permit signature verification even on an unhealthy/blocked boot.
swupdate -e "getbox-v2-beta,firmware-$target" -f /etc/gbv2/swupdate.cfg -M -m -c -i "$pkg" || stop 'native SWU check failed'
[ "$cmd" != check ] || exit 0
check_state "$mode" "$target"
case "$actual" in a) active=/dev/ubi0_9;; b) active=/dev/ubi0_10;; esac
before=$(sha256sum "$active") || stop 'cannot hash confirmed volume'
# The selected slot is fixed; do not start a cloud or web server or reboot.
swupdate -e "getbox-v2-beta,firmware-$target" -f /etc/gbv2/swupdate.cfg -M -m -P "/usr/sbin/gbv2-local-update preflight $mode $target" -i "$pkg" || stop 'install failed; inspect state, do not reboot automatically'
[ "$(sha256sum "$active")" = "$before" ] || stop 'confirmed volume changed'
read_env && [ "$actual" = "$confirmed" ] && [ "$pending:$attempts:$report:$origin" = 1:0:1:local ] && [ -z "$action" ] || stop 'unexpected durable post-install state; do not reboot'
printf 'GBV2: native local SWU installed into slot %s; confirmed slot %s unchanged. Trial pending; deliberate reboot required.\n' "$target" "$confirmed"
