# Milestone P1.4 — weapons, combat, audio and effects

## Current status — Checkpoint A bounded functional proof accepted

**Checkpoint A PASS at `4909f3dd889e761ed2a8cf48262065598436a9b6`; P1.4 overall remains PARTIAL.** [Run 53197345602 / job 164736297286](https://github.com/tita-n/riftops/actions/runs/53197345602) passed 411/411 unit checks, real scene and Checkpoint A physics, all three independent ENet pairs, both Compatibility render steps, asset validation, and Android export/verification. Push run 53197339330 also passed at the same SHA. The CI-reported candidate APK SHA-256 is `060d545d03f9cf3e83a7bea86142163ceae4c0bb7736ba36ee3f32cafbd191ae`.

The new proof covers exactly two selectable slots (chosen AR-7/VX-9 primary plus P-11), authoritative equip/switch/reload behavior, camera-point/host-muzzle/cover combat, measured movement reconciliation, reviewed functional stills, and an unpublished Android candidate. Exact metrics, artifact IDs, render hashes, lint comparison, and failed-attempt chronology are in **`checkpoint-a.md`**. Row-by-row limits are in `acceptance-matrix.md`.

The previously accepted partial baseline remains **historical and unchanged**: `f5382ab8415e57e72cc8cbe4a6dd9956ff657f7e` / run 52180175452 / job 161355483635, with functional code `952a3f5` / run 52179040716. It had 349/349 checks and no player-facing switch or two-stage muzzle/cover authority. It is not represented as Checkpoint A evidence.

---

## Historical accepted partial baseline — `f5382ab` / functional code `952a3f5`

The report below preserves the earlier partial P1.4 slice and its failed-attempt history. Statements that switch input is ignored, only active state mirrors, or two-stage aiming is not started describe **that historical baseline only** and are superseded for Checkpoint A by `checkpoint-a.md`.

## Historical status

**PARTIAL FUNCTIONAL PROOF — shared definitions, isolated active-weapon runtime state and authoritative AR-7 combat pass. P1.4 as a whole is not complete, and no final-art, device, performance or integrated-release acceptance is claimed.**

- Latest code evidence commit: `952a3f5e96b8c263d5eefe44a64b95e6597f3e71` (formatting-only wrap cleanup after the functional fix).
- Latest code evidence: [Actions run 52179040716 / job 161351842966](https://github.com/tita-n/riftops/actions/runs/52179040716), push event, **success in 2m59s**, completed `2026-12-27T22:12:57Z`; manual publishing skipped.
- Functional explicit-Resource fix: `45039d1ebace4be0fdbe83b64235712a85741a7e`, [run 52178279973 / job 161349420465](https://github.com/tita-n/riftops/actions/runs/52178279973), also successful.
- Governing requirements and row-by-row limits: `acceptance-matrix.md`. Current resume status: `progress.md`.

## Scope and deliberate decisions

- Godot 4.5.1 Standard/GDScript, Compatibility rendering, offline solo/host/join and the existing ENet authority model are preserved. No engine migration, cloud/account/runtime-download dependency or networking rewrite was introduced.
- Protocol remains **v2**. Snapshot weapon fields are additive and defaulted for older v2 test/saved snapshots; v1 peers are still rejected rather than silently reinterpreted.
- `ACTION_SWITCH` remains validated v2 input/motor-packet data but is deliberately **not consumed** by `RiftGame`. There is no player-facing selection RPC or new weapon-selection wire behavior in this slice. Any later selection change must be explicit and versioned.
- Normal damage comes from the attacker's active `RiftWeaponDefinition`. The explicit numeric `amount` override remains available for deterministic tests/tools and rejects invalid values.
- AR-7 is now the default. The retired Phase 0 VX-9 expectations—12 rounds, 34 damage, 0.22 s interval, 1.35 s reload and three-hit elimination—were deliberately replaced for current development by AR-7's 30 rounds, 27 damage, 650 RPM, 2.1 s reload and **four hits per 100-HP elimination**. The published Phase 0 APK was not changed.

## Definitions and actual coverage

| ID | Definition | Fire mode | Evidence in the 349-check suite | Not yet proved |
|---|---|---|---|---|
| `ar7` | AR-7 assault rifle; 27 damage, 650 RPM, 30 rounds, 2.1 s | Automatic | Definition validation; fractional-cadence schedule; ammo/reload; attacker damage; four-hit real-raycast eliminations; HUD/menu; solo and real ENet combat | Device feel, final presentation, two-stage muzzle aiming and integrated acceptance |
| `vx9` | VX-9 pulse rifle; 21 damage, 850 RPM, 32 rounds, 1.8 s | Automatic | Definition validation; independent player reload; attacker damage identity; active-weapon snapshot round-trip | Measured 850 RPM cadence, real-raycast/ENet VX-9 combat, player-facing selection and distinct presentation/audio |
| `p11` | P-11 semi-auto pistol; 29 damage, 400 RPM, 15 rounds, 1.4 s | Semi-automatic | Definition validation; press-edge/latch/release tests; host input-edge derivation and cleanup; attacker damage; HUD capacity | Measured 400 RPM cadence and full reload/scene/ENet coverage, player-facing selection and distinct presentation/audio |

These are shared mechanics/data definitions, not three completed player-facing weapons.

## Architecture implemented

- `RiftWeaponDefinition` is a shared `Resource` containing mechanics only. The catalog explicitly constructs AR-7/VX-9/P-11 through its parameterized `_init`, uses lowercase static variables and an explicit `match` ID lookup. It does not use sibling-static dictionary initialization.
- The abandoned `.tres` definitions and their generator/manifest/APK-check registrations remain removed. `assets/README.md` documents explicit construction; generator comparisons were byte-identical, existing GLB hashes stayed unchanged, and no asset changes are included in the final fix.
- Every `PlayerState` owns separate `RiftWeaponRuntime` instances for the three IDs. Definition Resources are shared; ammo, cooldown, reload and semi-auto latch are runtime state. Respawn resets all owned runtimes.
- Only the **active** runtime is ticked by `MatchRules` and mirrored in snapshots (`w`, `a`, `fc`, `rd`, `rl`). Holstered ammunition is preserved locally, but holstered timelines are not independently simulated or mirrored yet. Client mirroring never schedules authoritative shots.
- The active runtime uses an absolute fire schedule to preserve fractional RPM without accumulating idle/stall catch-up debt. P-11 uses press-edge/latch/release behavior; automatic weapons accept held input after cooldown.
- HUD ammunition/weapon text and the field manual derive from the active/default definition. The visible `SWITCH` control remains input-only and must not be represented as working selection.

## Failure chronology and fix evidence

- `ac8beb4` / run `51987700949` / job `160738494641` and `3ab5148` / run `51987959107` / job `160739316162` both failed startup with `Invalid access to property or key 'damage' on a base object of type 'Resource'`. Explicit typing alone did not fix the second attempt.
- The `.tres` approach was abandoned. Explicit Resource construction at `45039d1` passed the full CI path. The original loader/root cause was **not** proven, so no class-cache diagnosis is claimed.
- `952a3f5` only wrapped newly added long lines. Its exact-SHA run passed all required verification steps, providing a clean post-format code checkpoint.

## Historical automated evidence — run 52179040716 at `952a3f5`

- `UNIT_RESULT passed=349 failed=0 elapsed=0.405s`; clean import/parse and all later drivers loaded.
- `SCENE_SMOKE_EVIDENCE shots=10 hits=8 kills=2 score=5 phase=3`: real physics raycasts, two four-hit AR-7 eliminations, respawn, score-limit completion and rematch passed.
- Motor result PASS with zero failures: run `4.5000/4.5000`, sprint `6.8000/6.8000`, aim `3.0000/3.0000`, crouch `2.3000/2.3000`. Jump `1.1700 m`; slide `8.0000/0.6667/1.2500`; ceiling/camera PASS. Camera metrics: open-space distance `4.524 m`, wall distance `0.780 m`, separation `118.27 px`, target error `11.05 px`.
- Real ENet combat, peer `655730167`: client `score=1 deaths=1 shots=8 hits=8 kills=2 invalid_hits=0 weapon=ar7 ammo=26`; host/remote each scored one with one death, eight shots/hits, two kills, zero invalid hits and phase 2.
- Independent real ENet movement, peer `678430569`: host travel `7.6552 m`, jump `1.0733 m`, sprint/jump/crouch true. Client predicted travel `7.4350 m`, jump `1.0554 m`, correction `0.1985 m` (test bound `< 0.75 m`); authoritative position `(7.586965, 0.017262, 7.586965)` versus predicted `(7.727345, 0.017263, 7.727345)`. This is loopback evidence, not a physical hotspot or sustained-convergence result.
- Asset validation PASS: 16 assets, zero errors/warnings. Asset smoke, menu/combat Compatibility render and Kestrel render steps passed.
- Debug APK export/signature/package/API/ABI/permission verification passed. SHA-256 `ee2f01bf1e31e9a7cee2d0ab25982e4b4f2cf1d896d7db1d6ac3e44393b530ec`; package `org.riftops.prototype`, version `0.1.0`/`1`, minimum API 24/target 35, launchable `com.godot.game.GodotApp`, ARM64 native libraries. It is not published or physically installed.

## Historical direct visual review

Strict reconstruction sorted chunks numerically, validated Base64, expected byte counts, RIFF/WebP headers, full decoding and 960×540 dimensions before inspection. Latest ignored review copies:

- `build/review-52179040716/combat.png`: eight chunks, 19,932 WebP bytes, quality 0.40; WebP SHA-256 `96e4281da7b5668086de801b07db2d55f73c7ca48c71fd755a0ea083eb64cbd7`; PNG SHA-256 `60ba6df949185a03eeea19d5d6a565993c94d3c5773947ef17a84c5f56d77bbf`.
- `build/review-52179040716/kestrel-locomotion-render.png`: three chunks, 6,180 WebP bytes, quality 0.55; WebP SHA-256 `2e7017dcd9d5bb4e88e2ef88f0f43d8514104625ec1a36698f645090e8ebf1ba`; PNG SHA-256 `5cd2b336bffb2adcb87b11f88ae8ba1c4b8418d7e5f145631ec40bb5c23e25d1`.

The combat still directly shows `AR-7 // ASSAULT RIFLE`, `28 / 30`, and a target at `73 HP`, consistent with one 27-damage hit. Weapon/ammo text is clear of the touch controls. `SWITCH` is visible but remains non-functional by design in this slice. The Kestrel still shows two separated stylized/blocky operatives; it does not prove production art, normal-speed animation, foot planting or physical ergonomics. Menu and full asset-pipeline PNGs were not downloaded or reviewed.

The preceding functional run `52178279973` was also strictly decoded/reviewed. Combat WebP/PNG SHA-256 values are `67b84693481de44ed9197246d8fb855fc69e84d98569cfc54506c8ba98bb4102` / `c267cdb9a26dcf74fef742caf9daaec60e52047f6a31c30b5cbf8f839181a4a4`; Kestrel WebP/PNG values are `53069215c38051bcb57f4ab0287946c6dc4c3e9725808d25817bd764b014cdbc` / `01072b07fbde8ea43189fd69f03f7edba526271590d4e9a955a17ffa1f0bb740`.

## Historical artifact and publication evidence

| Run | Artifact | ID | Bytes | Digest |
|---|---|---:|---:|---|
| 52179040716 | `RiftOps-0.1.0-android-and-evidence` | 18003808046 | 30,562,931 | `sha256:7aa8a512e3189095b7a15d7c83153e741cf91ce89d4d99047c7891eb171cfd8a` |
| 52179040716 | `RiftOps-test-evidence-68` | 18003921505 | 440,564 | `sha256:42d73c1f4485d786baf57f19a6ac1555403874815fc3a0f093c860534619bda2` |
| 52178279973 | `RiftOps-0.1.0-android-and-evidence` | 18003606180 | 30,563,561 | `sha256:a0c07f2bd744a44fbc546715f3c23c2087e1a16d3fffc95fb20bd9af2e6ab7a2` |
| 52178279973 | `RiftOps-test-evidence-67` | 18003591622 | 441,101 | `sha256:3cfaadd02169bd4fb9143239bd7d3895d524b2b9418a7c361de8da5c9c19b518` |

These are metadata identities, not downloaded-content verification. A bounded `gh run download 52178279973` attempt failed with storage `EOF`; no artifact contents from either run are claimed as inspected. The earlier failed-run artifacts remain non-passing evidence and are not substituted for these green runs.

Published Phase 0 `riftops-android-prototype` remains a separate historical release at `d1ba73a81f9fdd0048b2bd4908ed34b85f562af1`; APK asset ID `908018344`, SHA-256 `b91c0cd7deebe7ba2cb63661df63f7eab98742f5024bf966f888436d5ac05af2`. At that historical checkpoint, no tag, release, PR or manual publish had been created or mutated for P1.4; draft PR #1 was opened later and remains separate.

## Historical local lint/parse result

Using ignored `gdtoolkit==4.8.0`, all changed GDScript files parsed after the wrap cleanup. The unmasked full changed-file `gdlint` comparison covered 13 files against P1.3 `39d253a`:

- Baseline: 143 findings. Initial P1.4: 167, including 24 additional line-length findings.
- After `952a3f5`: 138 findings, exit 1, with **zero positive per-file/rule deltas** and five fewer findings than baseline. The three new weapon scripts each reported zero findings.
- Thus the cleanup introduced no net new lint finding by that comparison, but the full lint command is **not green** because existing class-order/line-length/return-count/duplicate-load debt remains. CI does not invoke `gdlint`; its Godot parser/runtime steps are the passing evidence above.

Logs are ignored under `build/logs/p1.3-baseline-gdlint-39d253a-final.log`, `build/logs/p1.4-working-tree-gdlint-full-changed-files.log` and corresponding `.exit` files.

## Historical remaining gates at `f5382ab` — not the current task list

- Complete VX-9/P-11 measured cadence/reload and real-raycast/ENet coverage; retain explicit test/tool damage overrides.
- Design and explicitly version player-facing equip/switch behavior, including all holstered-state synchronization; currently switch input is ignored and only active state is mirrored.
- Add three mechanically/visually distinct presentations, handling, attachments and equip/switch transitions; do not infer final art from sockets or stills.
- Implement authoritative two-stage aim evaluation (camera target, then actual muzzle path/cover) on host and client. Current authority still uses the body/aim ray; the cosmetic muzzle is separate and render metrics do not prove two-stage aiming.
- Complete recoil/spread behavior, running audiovisual evidence, directional feedback/casings where appropriate, distinct weapon/UI/ambience audio, buses and bounded mixing.
- Replace or bound short-lived per-shot allocations with a demonstrated pooling/growth strategy; measure high-rate events/traffic and five-match growth. Existing timed cleanup and `max_polyphony=4` are not that proof.
- Physical Android installation/touch, two-phone hotspot/host loss, GPU/PSS/thermal/performance, normal-speed motion, final art and integrated RC acceptance remain unexecuted.
