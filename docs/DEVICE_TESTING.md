# Physical-device test checklist

**Not executed in the sandbox:** no Android device or `adb` connection is available. Use this checklist on two physical arm64 phones and record actual results rather than assuming CI loopback coverage proves device behavior.

**Scope:** the steps below target current Checkpoint A source/candidate evidence at `4909f3dd889e761ed2a8cf48262065598436a9b6` (run `53197345602`, CI-reported APK SHA-256 `060d545d03f9cf3e83a7bea86142163ceae4c0bb7736ba36ee3f32cafbd191ae`). That candidate is unpublished. The separate published Phase 0 APK remains at `d1ba73a` with legacy VX-9 12-round/34-damage/**three-hit** rules; do not confuse its results with current source.

## 1. Install and solo

1. On each phone, enable developer options and permit installation of the debug APK from the download source. Uninstall any earlier CI prototype first because its ephemeral signing key will differ.
2. Build or obtain the exact current candidate through an authorized channel and verify its SHA-256 before installing `RiftOps-0.1.0-debug.apk` (Android 7.0+, arm64). It is not attached to the Phase 0 release. Launch in landscape and scroll the deployment page if a control is below the visible area.
3. Enter a callsign, choose an AR-7 or VX-9 primary, and choose **SOLO TRAINING**.
4. Verify: left stick moves; right-side drag looks; FIRE and RELOAD work simultaneously with movement; camera does not clip through arena walls; four AR-7 hits at 27 damage each eliminate the 100-HP bot; the 30-round magazine/2.1 s reload, health and score update; death and 2.5 s respawn work; first to 5 or 03:00 shows the result and REMATCH works. Verify `SWITCH` toggles the chosen primary ↔ P-11 with the defined equip delay, cancels the outgoing reload, and preserves slot ammunition. P-11 requires distinct semi-auto presses and applies 29 damage. Record any visual mismatch because the imported presentation still uses the AR-7 model. If intentionally testing the old published Phase 0 APK instead, its legacy expectation is three VX-9 hits at 34 damage with a 12-round magazine and no current-slot behavior.
5. Background/resume the app, open the tactical menu with **II**, and confirm it can abort cleanly.

## 2. Find the offline host address

1. Phone A enables its Wi-Fi hotspot. Phone B joins that hotspot; both disable mobile data to prove independence from internet.
2. Choose **HOST WI-FI MATCH** on phone A and read the IPv4 candidate(s) on its waiting screen. If Android does not expose the hotspot interface to Godot, use the hotspot details or a local network utility instead. Common values include `192.168.43.1`, `192.168.1.1`, or another private range; do not assume one value or blindly choose a mobile-data interface.
3. Confirm both phones can reach that address over the local Wi-Fi network. No internet ping or cloud service is required.

## 3. Two-phone ENet match

1. On phone A choose an AR-7 or VX-9 primary and **HOST WI-FI MATCH**, UDP `4757`.
2. On phone B choose its primary, enter phone A's numeric IPv4 address and UDP `4757`, then **JOIN HOST**. Primary changes are accepted while waiting, not mid-match.
3. Verify both enter the countdown and see two operatives. Move each phone independently and confirm remote interpolation.
4. Fire from both phones. Confirm hit markers, four-hit AR-7 damage/eliminations, kill feed, ammunition and scores agree on both devices. Switch each phone between its chosen primary and P-11; verify host-authoritative active identity, equip delay, independent ammunition and reload cancellation replicate correctly. Confirm a P-11 press applies 29 damage and a held trigger does not repeatedly fire.
5. Verify death/respawn on both devices and finish a match by score or timer. Choose **REMATCH** on either phone and verify both enter a fresh countdown with scores reset.
6. Toggle phone B Wi-Fi off: phone A must return to waiting without crashing. Rejoin and verify a fresh match can start.

## Record

Record phone models/Android versions, hotspot IP range, APK SHA-256, approximate latency/jitter, frame rate/temperature, any crashes, and a short screen recording. Please attach those results to the GitHub issue/PR; they are currently **untested**.

## Desktop developer controls

WASD/arrows move, mouse looks, left mouse/Space fires, R reloads, Shift sprints, J jumps, C/Ctrl crouches, V slides, Q aims, Tab switches primary ↔ P-11 and Escape opens the tactical menu. These controls aid Fedora development but do not replace the touch checklist.
