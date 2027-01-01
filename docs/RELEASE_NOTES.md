# RIFT OPS 0.1.0 — Android prototype

Offline-first Godot 4.5.1 prototype with a third-person 3D arena, responsive touch deployment menu, multi-touch controls, VX-9 hitscan rifle, health/damage, respawning, scoring, match completion/rematch, solo bot, and two-player host-authoritative ENet LAN play.

## Install

1. Download `RiftOps-0.1.0-debug.apk` on an **arm64 Android 7.0+** device.
2. If an earlier CI prototype is already installed, uninstall it first: each build uses an ephemeral debug certificate and Android will reject an update signed by a different key.
3. Allow installation from the browser/file manager and install the APK. Launch in landscape; scroll the deployment page if needed.

This is a **debug-signed prototype**, not a production/release-signed APK. Android may display a security warning because the signing certificate is an ephemeral CI debug certificate.

## Two-phone offline match

1. Install the same APK on both phones.
2. Enable Wi-Fi hotspot on phone A and connect phone B to that hotspot. Internet/mobile data is not needed.
3. On phone A choose **HOST WI-FI MATCH**. Its waiting screen shows detected local IPv4 candidate(s). If none appear, find the hotspot IPv4 in Android's hotspot details or a local network utility.
4. On phone B enter that numeric IPv4 address and choose **JOIN HOST**. Keep UDP port `4757` unchanged on both phones.
5. The match starts after the host and one client connect. Test movement, aim, fire, reload, damage, respawn, score, result and rematch on both devices.

## Verification and limits

The recorded CI candidate passed 128/128 unit/component checks, real solo physics/rematch, bidirectional real-ENet combat through the production Host/Join path, software OpenGL render smoke, and APK signature/package/API/permission/arm64 checks. See the repository's `docs/VALIDATION.md` for exact run evidence.

**No physical-phone test has been performed.** Loopback ENet and Xvfb rendering do not prove hotspot connectivity, touch ergonomics, Android GPU performance or thermal behavior. Complete `docs/DEVICE_TESTING.md` before treating the two-phone objective as validated.

The prerelease includes the APK, standalone `RiftOps-0.1.0-debug.apk.sha256`, menu/combat PNGs, JUnit XML and `riftops-build-logs.tar.gz` with all logs. The release tag points to the exact source commit used by the manual publish run. Use the attached SHA file; every CI export has a different ephemeral signing key.
