# Phase 1 architecture — incremental target

## Status

**IN PROGRESS — P1.2 presentation boundary implemented; motor/weapon/camera extraction remains.**

The Phase 0 `Main` session owner, ENet transport, authoritative `MatchRules`, snapshot DTO and independent-process tests are retained. `RiftOperatorPresentation` now consumes imported Kestrel scenes and clip state without changing health, ammunition, position authority, damage or score; `RiftPlayer` retains collision and the original authoritative muzzle path. Offline `rig.py` is producer/test tooling only, not a runtime dependency. Further extraction occurs only where a concrete feature or test requires it.

## Target data flow

```text
Application / Main session lifecycle
              │
              ▼
Local touch/keyboard ──┐
Bot intent ────────────┼─> validated gameplay intent / sequenced network command
Remote network command ┘             │
                                     ▼
                         Host-authoritative gameplay
                          ├─ Character motor / stance
                          ├─ Weapon definitions + per-player runtime
                          ├─ Health / elimination / respawn
                          ├─ Score / match state
                          └─ Spawn and rematch rules
                                     │
                         accepted state + outcome events
                                     │
              ┌──────────────────────┴──────────────────────┐
              ▼                                             ▼
     Replicated gameplay state                     Local presentation
     snapshots / reliable outcomes                  ├─ operator + animation
              │                                     ├─ local camera
              └──────────────> remote presentation  ├─ weapon visuals
                                               ├─ pooled effects / audio
                                               └─ HUD / menus
```

## Ownership decisions

| Boundary | Phase 1 decision | Reason |
|---|---|---|
| Session | Keep `scripts/main.gd` as explicit owner of menu, peer creation, game instantiation and teardown | Working lifecycle and production-path LAN tests depend on it |
| Configuration | Retain the single existing `GameConfig` during migration; separate static definitions from mutable runtime and add validated/versioned settings | Avoid a big-bang autoload removal and circular dependencies |
| Static design data | Use immutable Godot `Resource` definitions for weapons, movement and graphics presets | Prevent shared ammunition/health and make balance reviewable |
| Runtime state | Keep per-player/per-weapon mutable state in authoritative models, never in shared definitions | Independent ammunition, reloading and switching |
| Character motor | Extract a narrow motor used by host and local prediction; keep `CharacterBody3D` collision behavior | Add stance/locomotion without replacing working movement wholesale |
| Presentation | Imported operator scene + animation controller consumes approved state; no animation callback grants ammo, damage or score | Presentation cannot alter authoritative outcomes |
| Camera | Local controller owns shoulder, zoom, sensitivity and shake; supplies intended aim point only | Camera remains local and cannot authorize firing through cover |
| Weapons | One definition/runtime/controller family first; host schedules fire/reload/equip | Prove modular behavior before three content variants |
| Hit evaluation | Camera target intent followed by real muzzle-path world/player queries on host | Preserve crosshair relationship without shooting through solid cover |
| Network | Keep current RPC path and ENet peer; version protocol deliberately when fields change | Preserve working offline multiplayer and independent-process tests |
| Events | Reliable lifecycle/damage/score outcomes; unreliable replaceable shot cosmetics where appropriate | Avoid reliable high-frequency particle/animation traffic |
| Effects/audio | Bounded local pools and buses driven by validated events | No networked shells, particles or skeletal transforms |
| UI | Native Control scenes, containers and shared Theme; settings are local and versioned | Functional responsive interface without a framework |
| Diagnostics | Development-only repeatable report/scene for frame/render/network metrics | No fabricated performance claims or normal-release developer clutter |

## Protocol migration rules

- Increment `RiftProtocol.VERSION` when old and new peers cannot safely interpret the same payload.
- Additive optional fields must have defaults and malformed-type/range validation.
- Clients submit intent, never authoritative position health, ammunition, damage, elimination, score or winner.
- Weapon selection and stance needed by remote presentation must be included in approved snapshots or reliable state events.
- Input sequence numbers identify intent; semi-automatic shots also need unambiguous edge/shot identity to prevent duplicates.
- Respawn/teleport and rematch explicitly reset presentation interpolation and transient weapon/animation state.
- No root-motion network position and no per-frame bone replication.

## Refactor gates

1. Existing 128 checks and real ENet combat remain green before and after each extraction.
2. New motor/weapon code gets deterministic tests before content variants are added.
3. Production menu/Main session creation remains the multiplayer test entry path.
4. No shared Resource contains mutable health, ammo, cooldown, reload or score.
5. No visual model or animation completion callback becomes an authority for gameplay.
6. Any protocol change records compatibility and updates both independent drivers.
