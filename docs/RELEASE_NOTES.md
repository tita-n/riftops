# RIFT OPS 0.1.0 — Android prototype

Offline-first Godot 4.5.1 prototype with a third-person 3D arena, touch controls, VX-9 hitscan rifle, health/damage, respawning, scoring, match completion, solo bot, and two-player host-authoritative ENet LAN play.

## Install

Download `RiftOps-0.1.0-debug.apk` on an arm64 Android 7.0+ device, allow installation from the browser/file manager, and install. This is a **debug-signed prototype**, not a production/release-signed APK. Android may display a security warning because the signing certificate is an ephemeral CI debug certificate.

## Two-phone offline match

1. Install the same APK on both phones.
2. Enable Wi-Fi hotspot on phone A and connect phone B to that hotspot. Internet/mobile data is not needed.
3. On phone A choose **HOST WI-FI MATCH**. On phone B enter phone A's numeric hotspot IPv4 address (commonly `192.168.43.1`, but Android devices vary) and choose **JOIN HOST**.
4. Keep UDP port `4757` unchanged on both phones. The match starts after the host and one client connect.

See `docs/DEVICE_TESTING.md` for the verification checklist and `docs/KNOWN_LIMITATIONS.md` for prototype boundaries. Build logs, JUnit XML and the APK SHA-256 are attached to this prerelease and retained in CI artifacts.
