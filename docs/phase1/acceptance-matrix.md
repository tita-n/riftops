# Phase 1 acceptance matrix

## Status legend

- **BASELINE PASS:** existing Phase 0 behavior passed fresh baseline run #20; this does not imply Phase 1 completion.
- **NOT STARTED:** no implementation/evidence yet.
- **IN PROGRESS:** work has begun but acceptance is incomplete.
- **BLOCKED:** a genuine external dependency prevents this specific evidence gate; dependent implementation may continue.
- **PASS:** exact requirement implemented and verified with cited evidence.
- **PASS (PROOF):** a narrow functional/pipeline proof passed; it does not imply final art, normal-speed motion, device or performance acceptance.

No item below is marked PASS merely because a document or placeholder exists.

## P1.0 — audit and baseline

| ID | Requirement | Status | Evidence / remaining work |
|---|---|---|---|
| 0.1 | Audit actual repository, branches, release identity, architecture and ownership | PASS | `baseline-audit.md`; remote/local/tag commit and release asset metadata verified |
| 0.2 | Reproduce clean baseline through real test/build entry points | PASS | [Run 50688295719](https://github.com/tita-n/riftops/actions/runs/50688295719), success; 128/128, solo, ENet, render and Android checks |
| 0.3 | Record exact existing functionality, data flow, gaps, tools and limitations | PASS | `baseline-audit.md`, `architecture.md`, `performance-budget.md` |
| 0.4 | Establish durable progress and acceptance documents | PASS | This matrix and `progress.md`; update after every milestone |
| 0.5 | Commit audit before structural refactoring | PASS | P1.0 audit commit `7a63bd1ff90389b1c273f333b0fc508c2e0d9dd4` pushed before P1.1 implementation |
| 0.6 | Directly review baseline rendered captures | BLOCKED | Baseline PNGs/pixel checks exist but Azure download returns `EOF`; newer bounded Checks-api WebP transport does not retroactively review these baseline captures |

## P1.1 — asset pipeline and architecture

| ID | Requirement | Status | Acceptance evidence required |
|---|---|---|---|
| 1.1 | Reproducible original/licensed asset source→runtime pipeline; raw sources excluded from game export | PASS (PROOF) | Byte-reproducible generator; CI runs 50689595815/50689988443 and explicit APK source-exclusion gate passed |
| 1.2 | Godot 4.5.1-compatible GLB/glTF and verified conversion route for any FBX/OBJ | PASS (GLB PROOF) | Actual Godot 4.5.1 import passed; no FBX/OBJ route or support is claimed |
| 1.3 | PBR texture/material standards, color spaces, normals, mipmaps and deliberate compression | IN PROGRESS | Embedded maps import/render; final color-space/mipmap/compression measurements remain |
| 1.4 | Rig/skeleton/skin/animation and attachment validation | PASS (PROOF) | Run 50909540569: 22 bones, 14/14 clips changing poses on three rigs; aim/magazine socket measurements passed |
| 1.5 | Audio import, buses and low-latency short effects/longer ambience route | IN PROGRESS | WAV import/playback passed; buses/ambience and device latency remain |
| 1.6 | License/provenance register and attribution | IN PROGRESS | Original register/hashes/notices pass; in-game credits and future external records remain |
| 1.7 | Offline automated asset tests integrated into CI | PASS (PROOF) | Eight stdlib tests plus validator/Godot/socket/APK gates passed in run 50909540569 |
| 1.8 | Prove pipeline with static model + rigged animated humanoid + weapon + PBR material + sound in Godot and APK | PASS (PROOF) | Godot render/playback and explicit APK content gate passed in run 50689988443 |
| 1.9 | Incremental architecture with clear authority/presentation/session boundaries | IN PROGRESS | Operator presentation plus deterministic motor/camera boundaries implemented and solo/ENet tests pass; modular weapon extraction remains |

## P1.2 — Kestrel operator and animation

| ID | Requirement | Status | Acceptance evidence required |
|---|---|---|---|
| 2.1 | Production-quality original/licensed rigged Kestrel operator, not primitives/mannequin | IN PROGRESS | Original custom skinned/PBR geometry is integrated; latest separated side view was directly reviewed and still finds blocky/stylized art; final front/rear/side art acceptance open |
| 2.2 | Two visually distinct appearance variants sharing compatible rig/collision | PASS (PROOF) | Alpha/Beta gear and palettes directly reviewed in the separated side view; identical 22 joints/rest transforms/attachments and deterministic in-game selection tested |
| 2.3 | Convincing idle, locomotion, sprint, jump/air, crouch, slide and aim poses | IN PROGRESS | All required clips change real bone poses; normal-speed gameplay/pose quality and foot planting not yet accepted |
| 2.4 | Fire, reload, equip/switch, hit/death and respawn presentation | IN PROGRESS | Clips and controller event tests pass, including reload magazine target and death/respawn stow; equip/switch gameplay awaits P1.4 |
| 2.5 | Smooth transitions/blending and correct feet/hands/weapon attachments | IN PROGRESS | Complete tracks/blends and near-zero aim socket error verified; mid-reload error 0.01395 m; normal-speed/foot review open |
| 2.6 | Animation remains presentation-only and performs acceptably on target tiers | IN PROGRESS | Authority boundaries and original solo/ENet regressions pass; target-tier cost is unmeasured |

## P1.3 — movement, camera and touch

| ID | Requirement | Status | Acceptance evidence required |
|---|---|---|---|
| 3.1 | Normal movement target 4.5 m/s | PASS (PROOF) | Run 51985387157: real CharacterBody measurement 4.5000/4.5000; integrated/device acceptance remains separate |
| 3.2 | Sprint target 6.8 m/s | PASS (PROOF) | Same run: 6.8000/6.8000 measured/instantaneous |
| 3.3 | Aiming target 3.0 m/s | PASS (PROOF) | Same run: 3.0000/3.0000 measured/instantaneous |
| 3.4 | Crouch target 2.3 m/s with appropriate collision/pose | PASS (PROOF) | 2.3000/2.3000, short capsule and ceiling-blocked standing passed; final pose/normal-speed foot review remains under 2.3/2.5 |
| 3.5 | Slide initial speed approximately 8.0 m/s, duration 0.65 s, cooldown 1.25 s | PASS (PROOF) | Measured 8.0000 m/s, 0.6667 s at 60 Hz, 1.2500 s cooldown and short capsule; normal-speed recording remains |
| 3.6 | Jump height approximately 1.1 m with responsive air control/landing | PASS (PROOF) | Real scene 1.1700 m with landing and air-control checks; ENet jump 1.0733 m host / 1.0682 m client; device feel remains |
| 3.7 | Improved third-person camera: collision, shoulder/aim behavior, sensitivity and restrained shake | PASS (PROOF) | Open/wall distance 4.524/0.780 m, target separation 118.27 px, crosshair error 11.05 px; corrected still directly reviewed; desktop/touch motion recordings remain |
| 3.8 | Independent multitouch move/look plus sprint/jump/crouch/slide/aim/fire/reload/switch | PASS (PROOF) | Simultaneous synthetic ownership/drag/action tests and three layout sizes passed in 218/218; physical ergonomics not tested |
| 3.9 | Touch cancellation, focus loss, pause and connection loss clear stuck input | PASS (PROOF) | Focus/pause and real game→HUD connection-cleanup component regressions passed; physical cancellation and independent-process host loss remain |
| 3.10 | Host/client movement remains responsive and convergent | PASS (PROOF) | Independent-process loopback ENet passed with 0.0844 m correction; physical hotspot and sustained convergence remain separate |

Balance targets are initial values; tuning and results are recorded in `milestone-p1.3.md`. **P1.3 functional proof is complete at run 51985387157, but no row above constitutes final physical-device, normal-speed motion or integrated-release acceptance.**

## P1.4 — weapons, combat, audio and effects

| ID | Requirement | Status | Acceptance evidence required |
|---|---|---|---|
| 4.1 | AR-7: 27 damage, 650 RPM, 30-round magazine, 2.1 s reload | NOT STARTED | Definition review plus measured rate/damage/ammo/reload tests |
| 4.2 | VX-9: 21 damage, 850 RPM, 32-round magazine, 1.8 s reload | NOT STARTED | Same |
| 4.3 | P-11: 29 damage, 400 RPM, 15-round magazine, 1.4 s reload | NOT STARTED | Same plus distinct semi-automatic/input-edge behavior if applicable |
| 4.4 | Three mechanically and visually distinct weapons with independent runtime state | NOT STARTED | Models, fire modes, handling, switching and per-player ammo/reload tests |
| 4.5 | Modular weapon definition/runtime/controller architecture | NOT STARTED | One family proven first; shared Resources contain no mutable ammo/cooldown |
| 4.6 | Responsive fire, reload, equip/switch and recoil/spread behavior | NOT STARTED | Input/rate/transition tests and motion capture |
| 4.7 | Authoritative two-stage aim evaluation: camera target then actual muzzle path/cover | NOT STARTED | Crosshair/cover/muzzle obstruction tests on host and client |
| 4.8 | Authoritative damage, eliminations, scoring, respawn and rematch | BASELINE PASS / EXTENSION NOT STARTED | Existing flow passed #20; new weapons/states need equivalent and expanded tests |
| 4.9 | Hit markers, directional damage, tracers, impacts, muzzle flash, shells/casings where appropriate, elimination/respawn feedback | NOT STARTED | Running-game audiovisual evidence and event validation |
| 4.10 | Distinct weapon/handling/impact/UI/ambience audio with buses and bounded mixing | NOT STARTED | Offline playback evidence and bus/level settings tests |
| 4.11 | Bounded/pooled effects; no unbounded per-shot allocation or reliable cosmetic flood | NOT STARTED | Five-match growth and high-rate event/traffic measurements |

## P1.5 — Rift Foundry

| ID | Requirement | Status | Acceptance evidence required |
|---|---|---|---|
| 5.1 | One authored industrial Rift-energy arena with central landmark/reactor | NOT STARTED | Running-game route/landmark captures |
| 5.2 | Two spawn zones and at least three meaningful routes including flank and elevation | NOT STARTED | Top-down/route documentation plus playable traversal recording |
| 5.3 | Modular environment kit, props, cover, catwalks, pipes, markings and coherent materials | NOT STARTED | Asset register and in-game captures; no primitive-scatter substitute |
| 5.4 | Collision, navigation, spawn safety and combat readability | NOT STARTED | Traversal/spawn/line-of-sight tests and solo/LAN play evidence |
| 5.5 | Low/medium quality preserve geometry, collision and gameplay | NOT STARTED | Comparable captures and metric reports |

## P1.6 — interface and player journey

| ID | Requirement | Status | Acceptance evidence required |
|---|---|---|---|
| 6.1 | Cohesive native theme, typography, icons, responsive landscape layouts and safe areas | NOT STARTED | 16:9/18:9/20:9 captures and layout tests |
| 6.2 | Polished main menu, solo/host/join lobby, loadout/appearance selection and credits | NOT STARTED | Complete journey recording and interaction tests |
| 6.3 | HUD: health, current/reserve ammunition, weapon, score/time/phase, hit/damage/kill/respawn feedback | NOT STARTED | Solo and multiplayer captures plus state tests |
| 6.4 | Settings: graphics, audio, sensitivity/inversion, controls and persistence | NOT STARTED | Round-trip/corrupt-save tests and actual rendered/audio effect |
| 6.5 | Pause, results, rematch, leave/reconnect error journeys | BASELINE PARTIAL / EXTENSION NOT STARTED | Existing pause/results/rematch/leave passed baseline; full polished journey and lifecycle tests pending |
| 6.6 | Useful solo training with understandable bot behavior and practice feedback | BASELINE PARTIAL / EXTENSION NOT STARTED | Existing offline bot passed; training options/goals/feedback and usability evidence pending |
| 6.7 | Required attribution and license notices accessible in-game | NOT STARTED | Credits journey and register cross-check |

## P1.7 — networking, Android and performance

| ID | Requirement | Status | Acceptance evidence required |
|---|---|---|---|
| 7.1 | Preserve completely offline solo/host/join and existing ENet listen-server foundation | BASELINE PASS | Run #20; no cloud/account/runtime downloads introduced |
| 7.2 | Validate movement, combat, score, death/respawn, match completion and rematch convergence | PARTIAL BASELINE / EXTENSION NOT STARTED | #20 covers combat/death/score; full lifecycle/convergence tests pending |
| 7.3 | Validate join, departure, host loss, restart and five consecutive matches | NOT STARTED | Independent-process tests with explicit results |
| 7.4 | Validate malformed/stale input, protocol compatibility and authority boundaries | PARTIAL BASELINE / EXTENSION NOT STARTED | Existing unit validation; new weapon/stance/shot fields and attacks pending |
| 7.5 | Development diagnostics for FPS/frame time/render/resources/network/memory | NOT STARTED | Repeatable local report with build/scene/preset metadata |
| 7.6 | Functional low/medium graphics presets and frame cap | NOT STARTED | Actual behavior and comparable measurements |
| 7.7 | Meet agreed frame-time, memory, traffic and APK budgets | BLOCKED FOR FINAL DEVICE PASS | No approved physical Android performance device; desktop/CI measurements still required |
| 7.8 | Installable ARM64 APK with verified package/signature/permissions | BASELINE PASS / CANDIDATE PROOF | Run 51985387157 exported and verified ARM64/package/signature/permissions, SHA-256 `114937a23a33eef2c225090e4d7ad4907d9e404d3ffb3bc3b4b4f9d4829a5f0a`; physical installation and integrated RC remain |
| 7.9 | Physical offline launch, touch and two-phone hotspot validation | BLOCKED | Requires real devices; loopback is not a substitute |
| 7.10 | Sustained Android GPU, PSS, thermal and five-match stability evidence | BLOCKED | Requires real devices and instrumentation |

## P1.8 — integrated release candidate

| ID | Requirement | Status | Acceptance evidence required |
|---|---|---|---|
| 8.1 | Integrated vertical slice with all dependent milestones complete | NOT STARTED | Clean full-suite run on exact RC commit |
| 8.2 | Automated regression and asset tests, with no hidden failures/skips | NOT STARTED | Exact counts/logs/artifact links |
| 8.3 | Genuine visual and motion evidence for operator, weapons, arena, UI, combat and multiplayer | NOT STARTED | Running-game image/video set; source/concept images do not substitute |
| 8.4 | Exact APK bytes/SHA-256, package/API/ABI and offline installation evidence | NOT STARTED | Distinct Phase 1 candidate artifact and device report |
| 8.5 | Known limitations, provenance, balance changes and milestone reports complete | IN PROGRESS | Initial documents exist; final accurate updates pending |
| 8.6 | Publish a distinct `riftops-phase1-rc1` draft/RC without touching Phase 0 | NOT STARTED | Requires integrated acceptance and appropriate release authorization; no `--clobber` path for Phase 0 |

## Final release rule

The presence of an APK, green headless tests, generated source assets or nonblank screenshots is not sufficient for final acceptance. Physical-device, visual/motion, performance and licensing gates must be reported separately. Any unexecuted gate remains explicit in the RC notes.
