# Known limitations — milestone 0.1.0

- No physical Android devices are attached to the execution sandbox. Device installation, touch ergonomics, hotspot discovery, real two-phone latency and thermal performance require the manual checklist in `DEVICE_TESTING.md`; automated loopback tests are not a substitute.
- The supplied checkout contained no design documents beyond the assignment text and a placeholder README. Implemented rules are derived from the explicit milestone requirements and documented in `PRODUCT_SPEC.md`.
- The CI APK is debug-signed with an ephemeral key. Produce a release-signed AAB/APK with a privately held upload key before store distribution.
- LAN requires a numeric host IPv4 address; there is no UDP broadcast discovery, mDNS, internet relay, NAT traversal or cloud matchmaking.
- Exactly two players are supported (host + one client). There are no teams, spectators, host migration or reconnect/session restoration.
- The host is authoritative for movement, raycasts, damage, ammunition, score and match state. Clients predict local movement and interpolate remote actors. This is LAN-oriented synchronization, not lag compensation or cheat-proof competitive networking.
- One hitscan rifle, one arena and one offline bot difficulty are included. Headshots, pickups, additional weapons, maps, persistent progression and accounts are outside this milestone.
- Audio and meshes are original procedural primitives/effects, intended for a functional prototype rather than final art direction.
- Android 7.0 (API 24) is the minimum; the export targets API 35 and arm64 only. No 32-bit or emulator x86 APK is produced by the pinned preset.
