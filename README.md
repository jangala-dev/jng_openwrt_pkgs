# Jangala supplementary packages: GBV2 Beta / OpenWrt 25.12

This branch starts from the existing GBV2 package revision including the
libubootenv redundant-copy read error correction. Other package recipes are
unchanged.

The SWUpdate recipe now owns the signed GBV2 configuration previously
supplied by Builder (RSA signatures, hash verification, hardware check,
HawkBit/TLS, independent `swu_state`). The existing Builder override remains
until Builder switches to the new feed and final image contract. This is
**still SWUpdate 2021.04 and the old raw-MTD update contract**; it is not the
operational Greenwich configuration. No new release should use it.

Next: port SWUpdate 2026.12 and libubootenv 0.3.8 against their exact source
archives. Review the redundant read fix, UBI environment support and native
HawkBit action persistence; regenerate Kconfig, require the UBI handler,
verify all signed-update and TLS settings, and run against HawkBit 0.3.0M7.
Do not change source hashes by guessing or disable hash checking. The
`hawkbit` package is a RAUC DDI client, not the SWUpdate Suricatta client;
it is not needed by GBV2's chosen update architecture. Keep the package for
other products until separately reviewed.
