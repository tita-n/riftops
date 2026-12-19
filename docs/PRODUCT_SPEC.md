# RIFT OPS — derived milestone product specification

## Source and scope

The assigned checkout at base commit `e59ee4b178c33cc549f23b218b690352d3c679e2` contained only `# riftops` in README.md. No separate design documents, issues, assets or alternate branches were present. This document therefore derives only from the assignment's explicit first-milestone requirements; unspecified values are prototype defaults, not claims about missing documents.

## Product goals

1. A playable third-person 3D Android action-shooter prototype.
2. Two phones can play a complete match over a private Wi-Fi hotspot without internet, cloud infrastructure or accounts.
3. The host owns combat and match outcomes; a client cannot directly submit damage or score changes.
4. Fedora Linux is the development target. Godot 4.x with GDScript is preferred, with ENet subject to technical validation.
5. Source, configuration, original assets, automated evidence, build logs, an installable APK where supported, and honest limitations accompany the implementation.

## Milestone acceptance criteria

| Requirement | Prototype implementation |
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

## Prototype rule defaults

- Match countdown: 3 s.
- Match duration: 180 s.
- Score limit: 5 eliminations.
- Rifle magazine: 12 rounds; automatic reload when empty; manual reload available.
- Movement speed: 5.4 m/s; camera FOV: 72 degrees.
- Network input rate: 30 Hz unreliable ordered-by-sequence intent; snapshots: 20 Hz unreliable; combat/lifecycle events: reliable.
- Input timeout: 0.75 s, after which remote movement/fire intent is cleared.
- Maximum callsign length: 12 characters; protocol version: 1.

## Out of scope for this milestone

Additional maps/weapons, teams, headshots, pickups, progression, matchmaking, service discovery, internet relay, host migration, spectators, more than two players, production signing/store release, and final-art production. These are recorded as limitations rather than silently represented as complete.
