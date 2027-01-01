# RIFT OPS — derived milestone product specification

## Source and scope

The assigned checkout at base commit `e59ee4b178c33cc549f23b218b690352d3c679e2` contained only `# riftops` in README.md. No separate design documents, issues, assets or alternate branches were present. The baseline below therefore derives only from the assignment's explicit first-milestone requirements; unspecified values are prototype defaults, not claims about missing documents. Later Phase 1 values come from the explicit phase directive and are separated in the current overlay.

## Current development overlay — Checkpoint A at `4909f3d`

The tables below preserve the **Phase 0 baseline**, not the current source defaults. Current development and the published APK must not be conflated:

| Area | Current source / unpublished candidate | Published Phase 0 release |
|---|---|---|
| Default combat | AR-7: 27 damage, 650 RPM, 30 rounds, 2.1 s reload; four hits per 100-HP elimination | VX-9: 34 damage, 0.22 s interval, 12 rounds, 1.35 s reload; three hits |
| Two-slot loadout | Exactly one AR-7/VX-9 primary plus P-11; host switching/equip, independent slot state and real ENet replication pass. Distinct final presentations, measured VX-9/P-11 cadence and full P-11 reload remain open | No additional weapon definitions |
| Movement | Normal 4.5 m/s, sprint 6.8, aim 3.0, crouch 2.3; jump/slide/camera/touch regressions and 0.0507 m final loopback correction passed | Original 5.4 m/s movement baseline |
| Protocol | v2 with validated action state, optional aim point, snapshot input sequence, owner-only slot state and reliable deduplicated switch requests | v1 baseline |
| Acceptance | Checkpoint A bounded functional proof at run `53197345602`; P1.4 overall remains partial, with no device/final-art/performance/integrated-RC acceptance | Phase 0 baseline evidence only |

See `phase1/checkpoint-a.md`, `phase1/acceptance-matrix.md`, and `phase1/milestone-p1.4.md` for governing current requirements, exact evidence, and historical context.

## Product goals

1. A playable third-person 3D Android action-shooter prototype.
2. Two phones can play a complete match over a private Wi-Fi hotspot without internet, cloud infrastructure or accounts.
3. The host owns combat and match outcomes; a client cannot directly submit damage or score changes.
4. Fedora Linux is the development target. Godot 4.x with GDScript is preferred, with ENet subject to technical validation.
5. Source, configuration, original assets, automated evidence, build logs, an installable APK where supported, and honest limitations accompany the implementation.

## Phase 0 milestone acceptance criteria — historical baseline

| Requirement | Phase 0 prototype implementation |
|---|---|
| Third-person 3D arena | 36 m bounded arena, primitive-mesh architecture/cover, four spawn pads, directional/omni lighting |
| Movement and camera | CharacterBody3D, acceleration/gravity/collision, collision-safe SpringArm3D camera |
| Touchscreen controls | Independent touch IDs for move, look, fire and reload; landscape HUD |
| One working firearm | VX-9 pulse rifle, 12 rounds, 0.22 s fire interval, 1.35 s reload, 80 m hitscan |
| Shooting and hit detection | Host physics raycast against world layer 1 and player layer 2 |
| Health and damage | 100 HP, 34 damage, three hits to eliminate; 1.5 s spawn protection |
| Respawning | 2.5 s delay, farthest available spawn point, restored health/ammo |
| Score tracking | Eliminations and deaths per operative; reliable kill feed |
| Two-player LAN host/join | ENet UDP 4757, numeric IPv4 join, host + exactly one client |
| Host-authoritative combat | Client intent only; host movement, raycasts, ammo, damage, score and phase |
| Match completion | First to 5 eliminations or highest score after 180 s; draw handling and rematch |
| Offline play | Solo mode with local bot; no runtime downloads or account system |
| Android deliverable | Arm64 debug APK via pinned Godot/Android toolchain when CI export succeeds |

## Phase 0 prototype rule defaults — historical baseline

- Match countdown: 3 s.
- Match duration: 180 s.
- Score limit: 5 eliminations.
- Rifle magazine: 12 rounds; automatic reload when empty; manual reload available.
- Movement speed: 5.4 m/s; camera FOV: 72 degrees.
- Network input rate: 30 Hz unreliable ordered-by-sequence intent; snapshots: 20 Hz unreliable; combat/lifecycle events: reliable.
- Input timeout: 0.75 s, after which remote movement/fire intent is cleared.
- Maximum callsign length: 12 characters; protocol version: 1.

## Out of scope for the Phase 0 milestone

Additional maps/weapons, teams, headshots, pickups, progression, matchmaking, service discovery, internet relay, host migration, spectators, more than two players, production signing/store release, and final-art production. These are recorded as limitations rather than silently represented as complete.
