# Seven gameplay engineering skills adapted for Godot

Source: [marginsystems/threejs-game-rendering](https://github.com/marginsystems/threejs-game-rendering), MIT licensed. The upstream project has 14 skills in total; this integration applies its seven gameplay/debugging skills to this game's Godot 4.6 architecture. The original TypeScript and Three.js runtime are not copied into the Android game.

## Adaptation map

| Upstream skill | Godot implementation |
|---|---|
| threejs-game-loop | Fixed 60 Hz physics, bounded catch-up configuration and Godot physics interpolation in `project.godot`. CharacterBody3D simulation stays in physics ticks; rendering/camera presentation remains separate. |
| threejs-performance | Runtime HUD keeps a rolling 180-frame sample and reports median and p95 frame times alongside physics time, draw calls, object count, memory and streamed chunk count. |
| threejs-asset-loading | `scripts/characters/character_asset_cache.gd` parses a source GLB once into a PackedScene and creates independent scene/skeleton instances for player and NPC actors. Failed parses are not cached, so later calls can retry. |
| threejs-input-handling | Touch buttons and joystick clear held state on application focus loss. Existing independent finger IDs and buffered jump requests preserve short taps and multi-touch actions. |
| threejs-multiplayer-sync | `scripts/network/remote_pose_track.gd` maps server timestamps to local time once, rejects stale snapshots, interpolates buffered transforms, holds the last pose, detects teleports and resets on reconnect. This is a reusable network presentation primitive; online transport/server authority are not yet implemented. |
| threejs-physics-collisions | `scripts/combat/contact_damage_gate.gd` applies pair-scoped repeat-damage cooldowns without disabling physics movement or collision resolution. Knockback remains integrated through CharacterBody3D velocity. |
| threejs-debugging | `scripts/diagnostics/gameplay_trace.gd` records ordered tick-indexed commands, build ID, seed and periodic state checkpoints. Player movement changes and combat actions feed the trace. |

## Verification

`tests/ci_smoke.gd` exercises fixed-tick settings, percentile sampling, independent cached skeleton instances, focus-loss recovery, timestamp interpolation/stale-packet rejection, pair damage cooldown and trace serialization.

## Integration boundaries

- Do not add Three.js to the Android runtime; Godot owns rendering, physics, input and scene lifecycle.
- Do not treat the remote-pose buffer as multiplayer networking. It only handles presentation once authoritative snapshots exist.
- Do not call the 400 procedural motion profiles 400 motion-capture clips. Imported CC0 animation assets still require validated retargeting before gameplay use.
- Performance changes must be compared at the same device, resolution, quality settings and camera path; report p50/p95 rather than claiming gains from draw-call counts alone.
