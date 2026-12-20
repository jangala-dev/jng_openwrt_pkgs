#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
set -eu
. /usr/libexec/gbv2/boot-state.sh
# Native Suricatta records action_id before this hook. Do not accept a local
# IPC transaction or a trial-state change without a matching healthy boot.
[ -e /tmp/gbv2-boot-confirmed ] && read_cmdline "$(cat /proc/cmdline)" &&
    board_ready && fip_ready && platform_idle && read_env && can_install
