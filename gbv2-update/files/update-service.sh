#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
set -eu
. /usr/libexec/gbv2/boot-state.sh
read_cmdline "$(cat /proc/cmdline)" || exit 1
exec 9>/tmp/gbv2-update.lock
flock -n 9 || exit 1
rm -f /tmp/gbv2-boot-confirmed
# A failed candidate eventually reboots. Normal firmware is left running
# when prerequisites are absent, so an operator can diagnose it.
for i in $(seq 1 24); do
    if health_ready && read_env && tx=$(confirmation); then
        if [ -n "$tx" ]; then
            file=$(mktemp); trap 'rm -f "$file"' EXIT
            printf '%s\n' "$tx" > "$file"
            previous_origin=$origin; previous_report=$report
            expected_report=2
            [ "$origin" != local ] || expected_report=0
            if write_env "$file" && read_env &&
                [ "$actual:$pending:$attempts:$report" = "$confirmed:0:0:$expected_report" ] && [ -z "$origin" ]; then
                rm -f "$file"; trap - EXIT
                if [ "$previous_origin:$previous_report" = local:3 ]; then
                    logger -t gbv2-update "local SWU rolled back; confirmed slot $confirmed healthy"
                elif [ "$previous_origin:$previous_report" = local:0 ]; then
                    logger -t gbv2-update "interrupted local SWU before trial; confirmed slot $confirmed healthy"
                else
                    logger -t gbv2-update "durable local health confirmation: slot $confirmed, report $report"
                fi
            else
                break
            fi
        fi
        touch /tmp/gbv2-boot-confirmed
        break
    fi
    sleep 5
done
if [ ! -e /tmp/gbv2-boot-confirmed ]; then
    logger -t gbv2-update 'local health or durable confirmation failed'
    [ "$trial" = 0 ] || reboot
    exit 1
fi
flock -u 9
# Existing application bootstrap supplies these inputs. Use only a validated
# HTTPS URL, token and stable controller MAC; no credential in the source tree.
while :; do
    url=$(jq -er '.hawkbit_url | strings' /data/configs/hawkbit.cfg 2>/dev/null) || url=
    token=$(jq -er '.hawkbit_key | strings' /data/configs/hawkbit.cfg 2>/dev/null) || token=
    id=$(tr -d ':' </sys/class/net/eth0/address 2>/dev/null) || id=
    case "$url" in https://*) ;; *) url=;; esac
    case "$url" in *[!a-zA-Z0-9:/._-]*) url=;; esac
    case "$token" in ''|*[!a-zA-Z0-9._~+-]*) token=;; esac
    case "$id" in *[!0-9a-f]*|'') id=;; esac
    if [ -n "$url" ] && [ -n "$token" ] && [ "${#id}" = 12 ] && [ -s /etc/swupdate-pub.pem ]; then break; fi
    sleep 10
done
# Acquire the same lock as the local installer before the cloud daemon.
flock -n 9 || exit 1
read_env && [ "$actual" = "$confirmed" ] && [ "$pending" = 0 ] && [ -z "$origin" ] && platform_idle && fip_ready || exit 1
case "$actual" in a) target=b;; b) target=a;; esac
# Do not expose the credential in process arguments. Libconfig strings here
# contain only the restricted characters checked above.
umask 077
cfg=$(mktemp /tmp/gbv2-swupdate.XXXXXX)
# Remove the example suricatta group before inserting the target settings.
sed '/^suricatta :/,$d' /etc/gbv2/swupdate.cfg > "$cfg"
printf 'suricatta : { tenant = "default"; nocheckcert = false; polldelay = 30; url = "%s"; id = "%s"; targettoken = "%s"; };\n' "$url" "$id" "$token" >> "$cfg"
exec swupdate -e "getbox-v2-beta,firmware-$target" -f "$cfg" -P /usr/libexec/gbv2/pre-update.sh -p reboot -M -m -u ''
