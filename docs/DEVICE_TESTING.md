# Physical-device test checklist

**Not executed in the sandbox:** no Android device or `adb` connection is available. Use this checklist on two physical arm64 phones and record actual results rather than assuming CI loopback coverage proves device behavior.

## 1. Install and solo

1. On each phone, enable developer options and permit installation of the debug APK from the download source. Uninstall any earlier CI prototype first because its ephemeral signing key will differ.
2. Install `RiftOps-0.1.0-debug.apk` (Android 7.0+, arm64). Launch in landscape and scroll the deployment page if a control is below the visible area.
3. Enter a callsign and choose **SOLO TRAINING**.
4. Verify: left stick moves; right-side drag aims; FIRE and RELOAD work simultaneously with movement; camera does not clip through arena walls; three rifle hits eliminate the bot; health/ammo/score update; death and 2.5 s respawn work; first to 5 or 03:00 shows the result and REMATCH works.
5. Background/resume the app, open the tactical menu with **II**, and confirm it can abort cleanly.

## 2. Find the offline host address

1. Phone A enables its Wi-Fi hotspot. Phone B joins that hotspot; both disable mobile data to prove independence from internet.
2. Choose **HOST WI-FI MATCH** on phone A and read the IPv4 candidate(s) on its waiting screen. If Android does not expose the hotspot interface to Godot, use the hotspot details or a local network utility instead. Common values include `192.168.43.1`, `192.168.1.1`, or another private range; do not assume one value or blindly choose a mobile-data interface.
3. Confirm both phones can reach that address over the local Wi-Fi network. No internet ping or cloud service is required.

## 3. Two-phone ENet match

1. On phone A choose **HOST WI-FI MATCH**, UDP `4757`.
2. On phone B enter phone A's numeric IPv4 address and UDP `4757`, then **JOIN HOST**.
3. Verify both enter the countdown and see two operatives. Move each phone independently and confirm remote interpolation.
4. Fire from both phones. Confirm hit markers, damage, eliminations, kill feed, ammunition and scores agree on both devices.
5. Verify death/respawn on both devices and finish a match by score or timer. Choose **REMATCH** on either phone and verify both enter a fresh countdown with scores reset.
6. Toggle phone B Wi-Fi off: phone A must return to waiting without crashing. Rejoin and verify a fresh match can start.

## Record

Record phone models/Android versions, hotspot IP range, APK SHA-256, approximate latency/jitter, frame rate/temperature, any crashes, and a short screen recording. Please attach those results to the GitHub issue/PR; they are currently **untested**.

## Desktop developer controls

WASD/arrows move, mouse aims, left mouse fires, R reloads, Escape opens the tactical menu. These controls aid Fedora development but do not replace the touch checklist.
