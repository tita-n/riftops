# Phase 1 durable progress

## Current milestone

**MILESTONE:** P1.1 asset pipeline/architecture (P1.0 complete)
**STATUS:** IN PROGRESS — original direct-glTF/PBR/provenance proof and offline validators implemented; Godot CI verification pending
**BASELINE COMMIT:** `d1ba73a81f9fdd0048b2bd4908ed34b85f562af1`  
**P1.0 AUDIT COMMIT:** `7a63bd1ff90389b1c273f333b0fc508c2e0d9dd4`
**BRANCH:** `arena/ef4f8f81-riftops` (fixed by the execution environment; no alternate branch created)  
**PULL REQUEST:** not opened yet

## Baseline evidence

- Fresh non-publishing baseline: [Actions run 50688295719](https://github.com/tita-n/riftops/actions/runs/50688295719), success on unmodified `d1ba73a`.
- 128/128 unit/component checks; solo physics/rematch; independent real ENet combat in both directions; Xvfb render capture; arm64 APK export and integrity checks.
- Fresh baseline APK SHA-256: `f6e50f98f9319f631834cc2d0376709f547b026c70754e4bd35103a5a066b85d`.
- Published Phase 0 `riftops-android-prototype` remains unchanged. **Do not edit, upload to, retag or delete that release or its assets.**
- Actual architecture/data flow, environment, weaknesses and visual-evidence limitations: `docs/phase1/baseline-audit.md`.
- Final requirement statuses: `docs/phase1/acceptance-matrix.md`.

## Workspace resume note

The assignment began with a shallow local `HEAD=e59ee4b` and uncommitted files while the remote was `d1ba73a`. All 52 files were verified byte-identical to remote `d1ba73a`; the current branch ref/index was fast-forwarded without source changes. Current expected state is clean at `d1ba73a` plus only the new P1.0 documentation commit(s). If this differs, stop and compare before overwriting anything.

## Implementation constraints for continuation

- Retain Godot 4.5.1 Standard/GDScript, Compatibility renderer unless a measured blocker is approved, ENet and offline operation.
- Do not migrate engines, upgrade Godot, add cloud/account/runtime-download dependencies or rewrite networking without a demonstrated defect.
- Do not modify published Phase 0 artifacts. Phase 1 uses a distinct candidate tag such as `riftops-phase1-rc1`, initially draft/RC only.
- Keep application identifier/signing decisions explicit; never commit credentials or signing keys.
- Preserve working Phase 0 tests and functionality. Add tests incrementally; never conceal failed/skipped checks.
- Temporary primitives/integration models cannot satisfy final art acceptance.
- No performance claim without comparable measurements; no physical Android claim without physical devices.
- The environment fixes the current branch. Use coherent commits and a PR from this branch rather than the directive's suggested alternate branch names.

## Next bounded tasks — P1.1

1. Run the new P1.1 commit through non-publishing CI; fix actual Godot 4.5.1 parse/import/skeleton/animation/material issues rather than assuming the binary validator is sufficient.
2. Verify the imported proof set renders through Xvfb and is included in the ARM64 APK; inspect exact logs, counts, hashes and artifact evidence.
3. Keep the existing 128 checks and real ENet suite green; record any failed/skipped check explicitly.
4. After the pipeline proof passes, begin P1.2 with the shared Kestrel rig, two appearance variants and the full required animation state set. Pipeline-proof geometry remains labeled temporary until visual review.
5. Verify any future FBX/OBJ route against the pinned editor before claiming support; incorrect skinning/animation must use a reproducible conversion route. No external asset is allowed without verified license provenance.

## Later dependency order

P1.2 shared Kestrel rig/two variants/animation → P1.3 motor/camera/touch → P1.4 modular weapons/combat/audio → P1.5 Rift Foundry → P1.6 interface/player journey → P1.7 network lifecycle/performance → P1.8 integrated acceptance and distinct RC.

## Blockers

- Physical Android devices and approved performance test hardware.
- Direct visual review of remote captures in this sandbox due asset-download `EOF`; CI capture itself works.
- Local Godot/Android dependencies are absent; CI is available for Godot/Android. The Blender wheel is installed only in ignored `.venv` but cannot load without system X11/OpenGL libraries; the committed stdlib direct-glTF route works locally and needs no Blender.

No blocker prevents beginning P1.1 original asset-pipeline work.
