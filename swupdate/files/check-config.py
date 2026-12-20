#!/usr/bin/env python3
"""Fail configuration if Kconfig silently drops any required release property."""
import sys
from pathlib import Path

cfg = dict(line.split("=", 1) for line in Path(sys.argv[1]).read_text().splitlines()
           if line.startswith("CONFIG_") and "=" in line)
required = """HW_COMPATIBILITY MTD LUA UBOOT BOOTLOADER_DEFAULT_UBOOT
BOOTLOADER_STATIC_LINKED UPDATE_STATE_CHOICE_BOOTLOADER SSL_IMPL_MBEDTLS
SIGNED_IMAGES HASH_VERIFY SIGALG_RSAPSS GBV2_C1_RSAPSS GBV2_PACKAGE_POLICY SURICATTA SURICATTA_SSL
SURICATTA_HAWKBIT CHANNEL_CURL CHANNEL_CURL_SSL LIBCONFIG UBIVOL GUNZIP BOOTLOADERHANDLER""".split()
forbidden = """SSL_IMPL_OPENSSL SSL_IMPL_WOLFSSL SSL_IMPL_GPGME BOOTLOADER_NONE SIGALG_CMS SIGALG_RAWRSA SIGALG_GPG WEBSERVER DOWNLOAD
UBIATTACH CFI RAW SSBLSWITCH SCRIPTS SHELLSCRIPTHANDLER
LUASCRIPTHANDLER LUAEXTERNAL""".split()
errors = [name for name in required if cfg.get("CONFIG_" + name) != "y"]
errors += [name for name in forbidden if cfg.get("CONFIG_" + name, "n") != "n"]
for name, value in {"UPDATE_STATE_BOOTLOADER": '"swu_state"',
                    "UBOOT_DEFAULTENV": '""',
                    "UBOOT_FWENV": '"/etc/fw_env.config"'}.items():
    if cfg.get("CONFIG_" + name) != value:
        errors.append(name)
if errors:
    sys.exit("Unsafe or incomplete GBV2 SWUpdate configuration: " + ", ".join(errors))
print("GBV2 SWUpdate configuration verified")
