# RIFT OPS Checkpoint A — bounded functional acceptance

## Status

**PASS (CHECKPOINT A FUNCTIONAL PROOF)** at code commit `4909f3dd889e761ed2a8cf48262065598436a9b6`.

- Primary evidence: [pull-request run 53197345602 / job 164736297286](https://github.com/tita-n/riftops/actions/runs/53197345602), **success**. The import/unit/scene/ENet step, both Compatibility render steps, asset checks, and Android export/verification passed; manual publication was skipped.
- Corroborating push evidence: [run 53197339330 / job 164736276129](https://github.com/tita-n/riftops/actions/runs/53197339330), also **success** at the same SHA.
- This accepts only the Checkpoint A scope below. **P1.4 as a whole remains partial**: final weapon art/audio, measured VX-9/P-11 cadence, full P-11 reload completion, effects bounds, physical devices, performance, and integrated-release gates remain open.
- The previously accepted partial P1.4 baseline remains distinct: `f5382ab8415e57e72cc8cbe4a6dd9956ff657f7e`, [run 52180175452 / job 161355483635](https://github.com/tita-n/riftops/actions/runs/52180175452), with 349/349 checks and a 0.1219 m movement correction. Its functional code checkpoint was `952a3f5` / run 52179040716. That baseline did not have player-facing switching or two-stage muzzle/cover authority and is not substituted for the new evidence.

Governing row-by-row status is in `acceptance-matrix.md`; the older partial-proof report remains in `milestone-p1.4.md` as history.

## Acceptance summary

| Gate | Status | Exact evidence and limit |
|---|---|---|
| A1 — two-slot selection and switching | PASS (FUNCTIONAL PROOF) | Exactly one AR-7/VX-9 primary plus P-11; menu persistence, host switch/equip, reload cancellation, independent slot state, owner snapshots, and real ENet replication passed |
| A2 — authoritative cover-safe combat | PASS (FUNCTIONAL PROOF) | Real camera/muzzle physics scene passed VX-9/P-11 damage, fake-origin rejection, ordinary-cover impact, and embedded-muzzle rejection; client-supplied origins are not trusted |
| A3 — real two-process ENet | PASS (LOOPBACK PROOF) | Independent host/client processes passed movement, loadout/switch/reload/combat, and bidirectional AR-7 combat markers; this is not a two-phone hotspot test |
| A4 — measured movement reconciliation | PASS (ONE-TICK PROXY PROOF) | 105 samples; final correction 0.0507 m against the unchanged `< 0.75 m` test bound, with median/p95/max and one-tick lag proxies recorded below |
| A5 — scene and render evidence | PASS (FUNCTIONAL STILL PROOF) | Real scene regression and Checkpoint A physics passed; strictly reconstructed combat still shows the asserted first hit and 73 HP target; no normal-speed/final-art claim |
| A6 — Android debug APK | PASS (CANDIDATE PROOF) | CI exported and verified ARM64/package/signature/API/permissions; exact CI-reported hash and artifact identities below; no physical installation |
| A7 — regression and lint hygiene | PASS (BOUNDED PROOF) | 411/411 unit/component checks and zero positive per-file/rule lint deltas against `f5382ab`; full `gdlint` remains non-green from inherited debt |

## Implemented behavior and deliberate limits

- The menu selects AR-7 or VX-9 as the primary and always pairs it with P-11. The unchosen primary is not a third selectable slot. `GameConfig.primary_weapon` is sanitized and persisted as a StringName-compatible ID.
- Equip targets are AR-7 `0.45 s`, VX-9 `0.35 s`, and P-11 `0.25 s`. Damage/RPM/magazine/reload/fire-mode remain AR-7 `27/650/30/2.1/automatic`, VX-9 `21/850/32/1.8/automatic`, and P-11 `29/400/15/1.4/semi-automatic`.
- The host consumes SWITCH/Tab. A reliable switch request supplements unreliable input and is deduplicated by action ID. Switching cancels the outgoing reload, preserves each slot's ammunition and absolute fire schedule, and applies the incoming equip gate. Holstered fire clocks advance, but holstered reload/equip clocks do not. Respawn/rematch restore both magazines and deploy the chosen primary.
- Protocol remains **v2** with additive optional aim-point `ap`, snapshot input `seq`, equip state, and per-owner `slots`. Snapshots use per-peer `rpc_id`; only the owner payload includes private holstered slot state. Older compatible v2 test/saved snapshots retain defaults; v1 peers are still rejected.
- Stage one is a real camera physics ray selecting an aim point. Stage two derives the shot origin from the host-owned body/aim transform and active definition. A `0.08 m` world-shape overlap plus chest-to-muzzle ray rejects an embedded/separated muzzle before ammo, cooldown, damage, or shot events. Ordinary cover between muzzle and target permits a real impact shot/ammo consumption but no player damage.
- The imported operator presentation still instantiates the AR-7 weapon scene. Checkpoint A proves mechanics, HUD identity, and authoritative muzzle behavior; it does **not** prove three distinct final weapon models, equip animations, or final presentation.

## Exact automated evidence — run 53197345602 at `4909f3d`

- `UNIT_RESULT passed=411 failed=0 elapsed=0.442s`.
- `SCENE_SMOKE_EVIDENCE shots=10 hits=8 kills=2 score=5 phase=3`: real AR-7 raycast eliminations, respawn, score-limit completion, and rematch passed.
- `CHECKPOINT_A_SCENE_EVIDENCE shots=3 failures=0 vx9_damage=21 p11_damage=29 cover=blocked muzzle=blocked` and `CHECKPOINT_A_SCENE_RESULT PASS`.
- Motor PASS with zero failures: run `4.5000/4.5000`, sprint `6.8000/6.8000`, aim `3.0000/3.0000`, crouch `2.3000/2.3000`; jump `1.1700 m`; slide `8.0000/0.6667/1.2500`; ceiling/camera PASS. Camera open/wall distance `4.524/0.780 m`, separation `118.27 px`, target error `11.05 px`.
- Asset validation PASS: `errors=0 warnings=0 assets=16`. Asset smoke/render and menu/combat Compatibility render steps passed.

### Independent real ENet processes

| Pair | Peer | Passed evidence |
|---|---:|---|
| Loadout host | 2131216000 | `health=71.0 p11_ammo=14 vx9_ammo=32 reload_seen=true equip_seen=true` |
| Loadout client | 2131216000 | `weapon=vx9 p11_ammo=14 vx9_ammo=32 host_health=71.0 reload_seen=true` |
| Combat host | 1556153353 | `host_score=1 remote_score=1 host_deaths=1 remote_deaths=1 shots=8 hits=8 kills=2 invalid_hits=0 phase=2` |
| Combat client | 1556153353 | `score=1 deaths=1 shots=8 hits=8 kills=2 invalid_hits=0 weapon=ar7 ammo=26` |
| Movement host | 1169667657 | `travel=7.2559 jump_height=1.0783 sprint=true jump=true crouch=true` |
| Movement client | 1169667657 | `predicted_travel=7.2011 predicted_jump=1.1541 crouch=true correction=0.0507` |

`tools/run_lan_tests.sh` requires both process exit codes and all six host/client pass markers. `tools/run_checks.sh` consolidates them into two notices so GitHub's ten-annotation step limit does not hide later pairs.

### Movement reconciliation measurements

| Metric | Value |
|---|---:|
| Authoritative position | `(7.120358, 0.016999, 8.74825)` |
| Predicted position | `(7.154171, 0.016989, 8.785965)` |
| Final correction | `0.0507 m` |
| Route correction median / p95 / max | `0.2004 / 0.4583 / 0.5376 m` |
| One-tick median / p95 / max proxy | `0.3137 / 0.5868 / 0.6721 m` |
| Samples | `105` |

The `< 0.75 m` assertion remains unchanged and applies to final correction. One-tick values are explicitly a lag proxy, not a physical-network latency measurement or proof of sustained convergence.

## Direct visual review

Chunks from run 53197345602 were sorted numerically, strict-Base64 decoded, checked against expected byte counts and RIFF/WebP headers, fully decoded with Pillow, and verified at 960×540 before inspection. Ignored review copies and hashes are under `build/review-53197345602/`; the reconstruction report is `build/logs/ci-53197345602-render-reconstruction.log`.

- `combat.png`: eight chunks, 20,946 WebP bytes, quality `0.45`; WebP SHA-256 `23b5e5b6d649dc773bdcfbaa7f9fc4e04d314b36893249234efe50edab992a80`; PNG SHA-256 `69d9fbf6ddf722ec3829d9fb89e5df7a9e6e464d0d2323f6e6d3b2067520dce3`. The still directly shows `AR-7 // ASSAULT RIFLE`, `29 / 30`, target `73 HP`, and a visible hit marker. The driver asserts first-shot target 2, a hit event, and 27 damage before capture.
- `kestrel-locomotion-render.png`: three chunks, 6,622 WebP bytes, quality `0.55`; WebP SHA-256 `97acce3e357cf6d64b4a45662ba861f49fec16d8a42be365ecd0a813fa9f7469`; PNG SHA-256 `4eb2d480ccdb9e3802bbfca74602b057e47bbe5e87cdde7832d2f5e6e35b81d8`. Two separated operatives remain stylized/blocky; this does not establish production art, normal-speed animation, foot planting, or ergonomics.

The menu and full asset-pipeline PNGs exist as artifact entries, but their contents were not downloaded or directly reviewed. Artifact ZIP/raw-log transport remains an evidence limitation; no content inspection is claimed from metadata alone.

## APK and artifact identities

CI reported `build/RiftOps-0.1.0-debug.apk` SHA-256 `060d545d03f9cf3e83a7bea86142163ceae4c0bb7736ba36ee3f32cafbd191ae`. Package `org.riftops.prototype`, versionCode `1`, versionName `0.1.0`, minimum SDK `24`, target/compile SDK `35`, launchable activity `com.godot.game.GodotApp`, and ARM64 native libraries passed the export verification step.

| Artifact | ID | Bytes | Digest |
|---|---:|---:|---|
| `RiftOps-0.1.0-android-and-evidence` | 18424881320 | 30,611,558 | `sha256:aeeed7285786c43d75e07dd6f714ca08527f0dc6eb9f9d87d6cf7bed8b5aa3c4` |
| `RiftOps-test-evidence-92` | 18423937799 | 462,302 | `sha256:f90a1fae4239e6c1764438541bf0bea337b083ae5062c12581c96978a9cf1682` |

These are CI/API identities, not independently downloaded-content verification. The APK is unpublished and has not been physically installed.

## Lint and evidence-hardening chronology

Using ignored `gdtoolkit==4.8.0`, the normalized comparison covered the 17 changed files present at `f5382ab` plus three new Checkpoint A test drivers:

- Baseline: 119 findings. Current: 109 findings across the 20-file current set.
- **Zero new or increased per-file/rule/message deltas.** The three new drivers have zero findings.
- Full `gdlint` still exits 1 for inherited debt: 72 line-length, 34 class-order, one no-else-return, one duplicated-load, and one max-returns finding. CI's Godot parser/runtime steps, not full `gdlint`, are the passing runtime evidence.
- At `65ab1bb`, runs 53197158237/53197164774 passed gameplay and ENet but failed the newly strengthened first-shot render assertions. The render driver had fired immediately after teleporting CharacterBodies. `4909f3d` added the same three-physics-frame settle used by Checkpoint A and then passed both exact-SHA runs. The failed runs remain recorded; no failed check is counted as acceptance.

Logs are ignored under `build/logs/checkpoint-a-lint-baseline.log`, `build/logs/checkpoint-a-parser-latest.log`, and `build/logs/ci-53197345602-*.json`.

## Remaining gates

- Measure VX-9 850 RPM and P-11 400 RPM cadence; complete a full P-11 1.4 s reload test. Real ENet VX-9 firing and broader malformed/adversarial authority coverage remain separate.
- Complete three mechanically and visually distinct offline weapon presentations, including distinct VX-9/P-11 models and equip/switch motion; finish recoil/spread acceptance, directional/casing feedback where appropriate, distinct audio/buses/mixing, and measured bounded/pooled effects.
- Complete multiplayer match/rematch convergence, departure/host-loss/restart and five-match lifecycle evidence.
- Physical Android installation/touch, two-phone hotspot, GPU/PSS/thermal/performance, normal-speed motion, final art, and integrated RC acceptance remain unexecuted.

## Published Phase 0 preservation

After the green run, the release API still reported prerelease `riftops-android-prototype` at `d1ba73a81f9fdd0048b2bd4908ed34b85f562af1`. APK asset ID `908018344` remains SHA-256 `b91c0cd7deebe7ba2cb63661df63f7eab98742f5024bf966f888436d5ac05af2`. No Phase 0 tag, release, or asset was mutated, and no Phase 1 release was published.
