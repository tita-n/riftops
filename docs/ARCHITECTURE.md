# Technical architecture

## Engine decision

**Godot 4.5.1 standard edition with GDScript** is pinned for the prototype. It provides 3D physics, scene/resource tooling, Android export and built-in ENet high-level multiplayer without a separate networking dependency. The Compatibility (`gl_compatibility`) renderer targets older/mobile GPUs and avoids Forward+ features. The standard edition avoids a .NET runtime dependency on phones.

ENet validation is performed at two levels: automated real UDP/ENet RPC between two Godot processes on loopback, and a separate physical-hotspot checklist. Loopback success must not be reported as a two-phone test.

## Scene ownership

- `Main` owns menu/session lifetime and creates/closes the `ENetMultiplayerPeer`.
- `RiftGame` owns simulation, RPC endpoints, player nodes, input/snapshot clocks and presentation events.
- `MatchRules` is a scene-independent RefCounted model for phase, timers, ammunition, damage, score, respawn and winners.
- `PlayerState` is the serializable state shared by host snapshots and client mirrors.
- `RiftPlayer` owns CharacterBody3D movement, primitive-mesh presentation and the local third-person camera.
- `RiftArena` constructs collision and visual geometry from shared low-poly primitives/materials.
- `RiftHUD` owns multi-touch input and UI; `RiftEffects` owns short-lived tracers, impacts and audio players.
- `GameConfig` is the only autoload and stores local callsign/LAN settings plus keyboard input mappings. It performs no network calls.

## Authority and frame flow

### Host / solo (60 Hz physics)

1. Advance `MatchRules` timers and phase.
2. Synchronize any authoritative respawn/teleport to bodies.
3. Sample local input, bot intent, or the latest validated remote packet.
4. Move authoritative CharacterBody3D actors and copy transforms back to `PlayerState`.
5. For held fire intent, enforce ammo/cooldown/reload in `MatchRules`, then perform a host physics raycast.
6. Apply damage and score only on the host; emit shot/hit/kill/lifecycle events.
7. Broadcast unreliable snapshots at 20 Hz in LAN host mode.

### Client (60 Hz physics)

1. Sample touch/keyboard and predict only the local CharacterBody3D.
2. Send validated intent at 30 Hz with monotonically increasing sequence numbers.
3. Never execute damage/score rules locally.
4. Apply 20 Hz snapshots with small local reconciliation corrections and exponential interpolation for remote actors.
5. Present reliable host combat events independently of snapshot arrival.

## RPC endpoints and trust boundaries

| RPC | Mode | Purpose | Validation |
|---|---|---|---|
| `join_request` | Any peer → host, reliable | Callsign/profile | Host session, sender ID, protocol version |
| `submit_input` | Any peer → host, unreliable | Movement/aim/fire/reload intent | Sender owns state, version/types/ranges, finite values, sequence ordering |
| `request_rematch` | Any peer → host, reliable | Rematch intent | Host session and connected sender |
| `receive_snapshot` | Authority → clients, unreliable | Full mirror state | Client mode, sender is peer 1, protocol version |
| `receive_event` | Authority → clients, reliable | Shot/hit/kill/phase/result presentation | Client mode and sender is peer 1 |

There is no RPC that accepts a client-provided position, health, damage, score or winner. Aim intent is necessarily client-controlled for a responsive shooter; this prototype does not claim anti-cheat or lag compensation.

## Combat and match state

`MatchRules` is the single source of truth on the host. The raycast is only an adjacency/hit query: `apply_damage` independently rechecks phase, actors, life state, self-damage and spawn protection. A lethal hit updates death/respawn state and attacker score before checking match completion. Time expiration determines a winner or draw from authoritative scores.

## Android/performance choices

- Arm64 only, minimum API 24, target API 35, landscape immersive mode.
- Compatibility renderer, no MSAA, low-segment primitive meshes, shared materials, two actors, one shadow-casting directional light.
- No runtime asset downloads, plug-ins, accounts, analytics or cloud SDKs.
- Short-lived effects free themselves; remote interpolation is exponential and frame-rate independent.
- Only `INTERNET` (required for sockets), `ACCESS_NETWORK_STATE`, and `ACCESS_WIFI_STATE` are requested; camera/microphone/storage permissions are not used.

## Verification architecture

1. **Deterministic unit/component tests:** protocol malformed inputs, timers, fire rate, ammo/reload, protection, damage, score, respawn, draw/winner, disconnect and snapshot round-trips.
2. **Headless component test:** real HUD event objects prove independent touch indices for move/look/fire/reload.
3. **Solo scene test:** actual scene tree and physics direct space state prove raycast hits, elimination, respawn and score-limit completion.
4. **Two-process LAN test:** real ENet server/client, actual `submit_input` RPC stream, host raycast/damage/score, snapshots and reliable events in both directions.
5. **Android pipeline:** clean import, Gradle export, `apksigner verify`, `aapt` package/SDK/launchable/permission checks, SHA-256 and log artifacts.
6. **Manual device gate:** two physical phones on an offline hotspot; explicitly not executed without devices.
