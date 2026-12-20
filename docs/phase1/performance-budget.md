# Phase 1 performance budget and measurement plan

## Status

**INSTRUMENTATION NOT STARTED — no Phase 1 performance improvement or budget attainment is claimed.**  
Baseline APK size is recorded in `baseline-audit.md`; baseline frame time, PSS, traffic, thermals and repeated-match growth were not measured.

## Engineering targets

These are targets, not results. Actual test devices must be named before final assessment.

| Metric | Low tier | Recommended tier |
|---|---:|---:|
| Sustained gameplay | 30 FPS | 60 FPS where sustainable |
| Frame-time target | 33.33 ms | 16.67 ms |
| 95th-percentile frame time | ≤40 ms | ≤20 ms |
| 99th-percentile frame time | ≤60 ms | ≤33.3 ms |
| Test duration | 20 minutes | 30 minutes |
| Gameplay process PSS | Target ≤900 MB | Target ≤900 MB |
| Retained growth over five warmed-up matches | ≤50 MB | Preferably ≤25 MB |
| Client outgoing gameplay traffic | Target ≤10 KB/s | Target ≤10 KB/s |
| Client incoming gameplay traffic | Target ≤35 KB/s | Target ≤35 KB/s |
| Phase 1 APK | Target ≤300 MB | Investigate substantial excess |
| Crashes / unhandled script errors | 0 / 0 | 0 / 0 |

## Initial scene budgets

| Metric | Starting budget |
|---|---:|
| Typical visible triangles | approximately 300k–600k |
| Typical draw calls | approximately 100–180 |
| Main shadow-casting lights | 1 |
| Dynamic effects | bounded by quality preset |

Budgets will be adjusted only with measurements and documented reasons. Batching will not be forced when it increases visible geometry or harms culling.

## Required quality behavior

### Low

- 30 FPS target and reduced render resolution where supported.
- Reduced shadow distance/quality and cosmetic particle/effect counts.
- Reduced expensive material features while preserving materials, actors, cover and combat readability.

### Medium

- 60 FPS target where sustained, standard rendering resolution where affordable.
- Better shadow distance/lighting, intended materials and standard bounded effects.

A setting is acceptable only when it changes actual rendering behavior and produces a measurable appropriate cost difference. Low quality must not remove gameplay collision or authoritative rules.

## Instrumentation to implement

Development-only display or exportable local report:

- FPS, frame-time distribution, physics/script timing.
- Rendering objects/primitives/draw calls and active effect count.
- Memory estimates; Android PSS through an approved device route where available.
- Multiplayer role, peers, RTT, incoming/outgoing traffic and reconciliation corrections.
- Graphics preset, render scale, frame cap, resolution, scene/route and build commit.

Normal release menus will not show developer diagnostics. An accessible owner-facing test summary may expose only understandable results.

## Comparable measurement protocol

1. Record baseline and changed builds on the same authored route/scene and quality preset; never compare an empty yard to a full arena and call the difference optimization.
2. Warm up, then record the full specified duration and early/late intervals for thermal degradation.
3. Report mean/95th/99th frame time, not only average FPS; include resolution, render scale, preset, cap, device, Android version and thermal conditions.
4. Run five warmed-up complete matches/rematches and report retained memory growth and effect/resource cleanup.
5. Measure actual ENet payload/traffic over representative movement/combat; do not estimate bandwidth from update rates alone.
6. Record APK exact bytes and SHA-256; assess the 300 MB target without hiding raw masters in the runtime package.
7. Physical Android results remain separate from Xvfb/Mesa and desktop results. No sustained Android claim without an approved device.

## Optimization candidates after measurement

Imported LODs, visibility ranges, frustum/occlusion culling where effective, selective MultiMesh, shared materials, static mesh organization, limited shadows, supported baked lighting, texture resolution/mipmaps/compression, reduced transparent overdraw, bounded effect pools, lower per-frame allocation and controlled skeleton/audio update cost.
