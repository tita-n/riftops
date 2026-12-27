# Technical architecture

## Engine decision

**Godot 4.5.1 standard edition with GDScript** is pinned for the prototype. It provides 3D physics, scene/resource tooling, Android export and built-in ENet high-level multiplayer without a separate networking dependency. The Compatibility (`gl_compatibility`) renderer targets older/mobile GPUs and avoids Forward+ features. The standard edition avoids a .NET runtime dependency on phones.

ENet validation is performed at two levels: automated real UDP/ENet RPC between two Godot processes on loopback, and a separate physical-hotspot checklist. Loopback success must not be reported as a two-phone test.

## Scene ownership

- `Main` owns menu/session lifetime and creates/closes the `ENetMultiplayerPeer`.
- `RiftGame` owns simulation, RPC endpoints, player nodes, input/snapshot clocks and presentation events.
- `MatchRules` is a scene-independent RefCounted model for phase, timers, authority coordination, damage, score, respawn and winners. It delegates active ammunition/cooldown/reload state to the player's weapon runtime.
- `RiftWeaponDefinition`/`RiftWeaponCatalog` hold explicitly constructed shared mechanics; they contain no ammunition or timer state.
- `RiftWeaponRuntime` owns mutable ammo/cooldown/reload/trigger state with an absolute fire schedule and semi-automatic latch.
- `PlayerState` is the serializable state shared by host snapshots and client mirrors. Each player owns per-weapon runtimes and an active weapon ID; only the active runtime ticks and mirrors.
- `RiftPlayer` owns CharacterBody3D movement, imported/primitive presentation and the local third-person camera.
- `RiftArena` constructs collision and visual geometry from shared low-poly primitives/materials.
- `RiftHUD` owns multi-touch input and UI; `RiftEffects` owns short-lived tracers, impacts and audio players.
- `GameConfig` is the only autoload and stores local callsign/LAN settings plus keyboard input mappings. It performs no network calls.

## Authority and frame flow

### Host / solo (60 Hz physics)

1. Advance `MatchRules` timers and phase.
2. Synchronize any authoritative respawn/teleport to bodies.
3. Sample local input, bot intent, or the latest validated remote packet.
4. Move authoritative CharacterBody3D actors and copy transforms back to `PlayerState`.
5. For fire intent, enforce the active runtime's ammo/cooldown/reload through `MatchRules`, then perform a host physics raycast.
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
| `submit_input` | Any peer → host, unreliable | Movement/aim/fire/reload/action intent | Sender owns state, version/types/ranges, finite values, sequence ordering; switch is validated but not consumed |
| `request_rematch` | Any peer → host, reliable | Rematch intent | Host session, connected sender and COMPLETE phase |
| `receive_snapshot` | Authority → clients, unreliable | Full mirror state plus additive active-weapon fields | Client mode, sender is peer 1, protocol version |
| `receive_event` | Authority → clients, reliable | Shot/hit/kill/phase/result presentation | Client mode and sender is peer 1 |

There is no RPC that accepts a client-provided position, health, damage, score or winner. Aim intent is necessarily client-controlled for a responsive shooter; this prototype does not claim anti-cheat or lag compensation.

## Combat and match state

`MatchRules` coordinates the single authoritative host state. The raycast is only an adjacency/hit query: `apply_damage` independently rechecks phase, actors, life state, self-damage and spawn protection. Normal damage comes from the attacker's active definition; an explicit numeric override remains for tests/tools. AR-7 is the current default and requires four 27-damage hits to eliminate 100 HP. A lethal hit updates death/respawn state and attacker score before checking match completion. Time expiration determines a winner or draw from authoritative scores.

Current firing uses one host body/aim ray. The visual muzzle is used for cosmetic shot origin only; the required camera-target then actual-muzzle-path/cover evaluation remains unimplemented. `ACTION_SWITCH` is validated v2 transport but intentionally ignored. Only active ammo/cooldown/reload state is mirrored with additive/defaulted v2 fields; holstered timelines are not yet simulated or synchronized, and no selection RPC exists.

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
4. **Two-process LAN tests:** the real Host/Join buttons create the production `Main`/ENet sessions; actual `submit_input` RPC streams, host raycasts/damage/score, snapshots and reliable events are verified in both directions, with independent movement/convergence coverage.
5. **Rendered smoke:** Xvfb/Mesa software OpenGL captures and pixel-checks menu and live-combat PNGs. Bounded combat/Kestrel WebP annotations are strictly reconstructed and directly reviewed when available. This supplements, but does not replace, an Android GPU/device test or normal-speed motion review.
6. **Android pipeline:** clean import, Gradle export, `apksigner verify`, `aapt` package/SDK/launchable/permission checks, direct ZIP native-ABI inspection, SHA-256 and log artifacts.
7. **Manual device gate:** two physical phones on an offline hotspot; explicitly not executed without devices.

## Current evidence boundary

The latest code checkpoint is `952a3f5e96b8c263d5eefe44a64b95e6597f3e71`, verified by [run 52179040716](https://github.com/tita-n/riftops/actions/runs/52179040716) with 349/349 checks and real ENet/render/APK steps. It proves only the bounded P1.4 slice described above. See `VALIDATION.md` and `phase1/milestone-p1.4.md`; physical-device, final-art/audio, performance and integrated-release acceptance remain open.
