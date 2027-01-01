# Technical architecture

## Engine decision

**Godot 4.5.1 standard edition with GDScript** is pinned for the prototype. It provides 3D physics, scene/resource tooling, Android export and built-in ENet high-level multiplayer without a separate networking dependency. The Compatibility (`gl_compatibility`) renderer targets older/mobile GPUs and avoids Forward+ features. The standard edition avoids a .NET runtime dependency on phones.

ENet validation is performed at two levels: automated real UDP/ENet RPC between two Godot processes on loopback, and a separate physical-hotspot checklist. Loopback success must not be reported as a two-phone test.

## Scene ownership

- `Main` owns menu/session lifetime and creates/closes the `ENetMultiplayerPeer`.
- `RiftGame` owns simulation, RPC endpoints, player nodes, input/snapshot clocks and presentation events.
- `MatchRules` is a scene-independent RefCounted model for phase, timers, authority coordination, damage, score, respawn and winners. It delegates per-slot ammunition/cooldown/reload/equip state to the player's weapon runtimes.
- `RiftWeaponDefinition`/`RiftWeaponCatalog` hold explicitly constructed shared mechanics; they contain no ammunition or timer state.
- `RiftWeaponRuntime` owns mutable ammo/cooldown/reload/equip/trigger state with an absolute fire schedule and semi-automatic latch.
- `PlayerState` is the serializable state shared by host snapshots and client mirrors. Each player owns exactly one chosen primary plus P-11, independent slot runtimes and an active weapon ID. Fire clocks advance for both slots; only the active slot advances equip/reload. Owner snapshots include both slots, while other peers receive active state only.
- `RiftPlayer` owns CharacterBody3D movement, imported/primitive presentation and the local third-person camera.
- `RiftArena` constructs collision and visual geometry from shared low-poly primitives/materials.
- `RiftHUD` owns multi-touch input and UI; `RiftEffects` owns short-lived tracers, impacts and audio players.
- `GameConfig` is the only autoload and stores local callsign/primary-weapon/LAN settings plus keyboard input mappings. It performs no network calls.

## Authority and frame flow

### Host / solo (60 Hz physics)

1. Advance `MatchRules` timers and phase.
2. Synchronize any authoritative respawn/teleport to bodies.
3. Sample local input, bot intent, or the latest validated remote packet.
4. Move authoritative CharacterBody3D actors and copy transforms back to `PlayerState`.
5. For fire intent, reject a blocked host-derived muzzle, enforce the active runtime's ammo/cooldown/reload/equip through `MatchRules`, then raycast from that muzzle toward the selected aim point with world/player collision.
6. Apply damage and score only on the host; emit shot/hit/kill/lifecycle events.
7. Broadcast unreliable snapshots at 20 Hz in LAN host mode.

### Client (60 Hz physics)

1. Sample touch/keyboard and predict only the local CharacterBody3D.
2. Send validated intent at 30 Hz with monotonically increasing sequence numbers and an optional camera-selected aim point.
3. Never execute damage/score rules locally or supply an authoritative shot origin.
4. Apply 20 Hz snapshots with input-sequence metadata, small local reconciliation corrections and exponential interpolation for remote actors.
5. Present reliable host combat events independently of snapshot arrival.

## RPC endpoints and trust boundaries

| RPC | Mode | Purpose | Validation |
|---|---|---|---|
| `join_request` | Any peer → host, reliable | Callsign/primary profile | Host session, sender ID, protocol version and sanitized primary |
| `submit_input` | Any peer → host, unreliable | Movement/aim-point/fire/reload/action intent | Sender owns state, version/types/ranges, finite values and sequence ordering; switch edges are deduplicated |
| `request_switch` | Any peer → host, reliable | Reliable primary ↔ P-11 request | Host session, sender ownership, v2, positive action ID and monotonic deduplication |
| `request_rematch` | Any peer → host, reliable | Rematch intent | Host session, connected sender and COMPLETE phase |
| `receive_snapshot` | Authority → clients, unreliable | Mirror state, input `seq`, active weapon and owner-only `slots` | Client mode, sender is peer 1, protocol version; personalized with `rpc_id` |
| `receive_event` | Authority → clients, reliable | Shot/hit/kill/phase/result presentation | Client mode and sender is peer 1 |

There is no RPC that accepts a client-provided position, health, damage, score, winner or authoritative shot origin. Aim-point intent is client-controlled for responsiveness, but the host derives the muzzle and performs cover/hit queries. This prototype does not claim anti-cheat or lag compensation.

## Combat and match state

`MatchRules` coordinates the single authoritative host state. The raycast is only an adjacency/hit query: `apply_damage` independently rechecks phase, actors, life state, self-damage and spawn protection. Normal damage comes from the attacker's active definition; an explicit numeric override remains for tests/tools. AR-7 is the current default and requires four 27-damage hits to eliminate 100 HP. A lethal hit updates death/respawn state and attacker score before checking match completion. Time expiration determines a winner or draw from authoritative scores.

Checkpoint A firing uses a camera-ray aim point followed by a host-derived active-weapon muzzle. A `0.08 m` world-shape query and chest-to-muzzle ray reject embedded/separated muzzles before firing; the host then performs the world/player ray toward the selected point. Ordinary cover can consume a round and produce an impact without player damage. The cosmetic muzzle remains presentation-only. `ACTION_SWITCH` is consumed by the host with reliable request deduplication. Both slots preserve independent state; active equip/reload and owner-only holstered snapshots use additive/defaulted v2 fields.

## Android/performance choices

- Arm64 only, minimum API 24, target API 35, landscape immersive mode.
- Compatibility renderer, no MSAA, low-segment primitive meshes, shared materials, two actors, one shadow-casting directional light.
- No runtime asset downloads, plug-ins, accounts, analytics or cloud SDKs.
- Short-lived effects free themselves; remote interpolation is exponential and frame-rate independent.
- Only `INTERNET` (required for sockets), `ACCESS_NETWORK_STATE`, and `ACCESS_WIFI_STATE` are requested; camera/microphone/storage permissions are not used.

## Verification architecture

1. **Deterministic unit/component tests:** protocol malformed inputs, timers, shared weapon definitions, isolated runtime state, fire cadence, ammo/reload, semi-automatic edges, protection, damage, score, respawn, draw/winner, disconnect and additive snapshot round-trips/defaults.
2. **Headless component tests:** real HUD event objects prove independent touch indices and duplicate-fire handling; phone-sized menu geometry proves scrolling and Join visibility.
3. **Solo scene test:** actual scene tree and physics direct space state prove raycast hits, elimination, respawn, score-limit completion and a fresh rematch.
4. **Checkpoint A scene:** real camera/muzzle queries prove VX-9/P-11 damage, semi-auto behavior, fake-origin rejection, ordinary-cover impact and embedded-muzzle rejection.
5. **Three two-process LAN pairs:** real Host/Join buttons create production `Main`/ENet sessions for independent movement/reconciliation, loadout/switch/reload/P-11 combat, and bidirectional AR-7 combat. Actual input RPC streams, host raycasts/damage/score, personalized snapshots and reliable events are verified.
6. **Rendered smoke:** Xvfb/Mesa software OpenGL captures and pixel-checks menu and live-combat PNGs; the combat driver asserts first-shot target/hit/damage and settles presentation before capture. Bounded combat/Kestrel WebP annotations are strictly reconstructed and directly reviewed. This does not replace an Android GPU/device test or normal-speed motion review.
7. **Android pipeline:** clean import, Gradle export, `apksigner verify`, `aapt` package/SDK/launchable/permission checks, direct ZIP native-ABI inspection, SHA-256 and log artifacts.
8. **Manual device gate:** two physical phones on an offline hotspot; explicitly not executed without devices.

## Current evidence boundary

The latest Checkpoint A code evidence is `4909f3dd889e761ed2a8cf48262065598436a9b6`, verified by [run 53197345602](https://github.com/tita-n/riftops/actions/runs/53197345602) with 411/411 checks, three real ENet pairs, reviewed functional renders and APK steps. It proves only the bounded scope in `phase1/checkpoint-a.md`; P1.4 overall remains partial. See `VALIDATION.md` and `phase1/acceptance-matrix.md`; physical-device, final-art/audio, performance and integrated-release acceptance remain open. The earlier `f5382ab`/`952a3f5` partial baseline is retained as history in `phase1/milestone-p1.4.md`.
