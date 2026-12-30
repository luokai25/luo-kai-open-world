# Development Plan

## Current branch state
Godot 4.6 migration and first playable Spirit Forest slice: procedural terrain and collision, medieval settlement structures, river shader, instanced foliage, male/female skinned GLB fighters, third-person controller, basic enemy AI, NPC request loop, and Android release workflow.

## Next implementation gates
1. Add true walk, run, attack, dodge and idle animation clips; current rig motion is procedural bone posing.
2. Expand procedural architecture archetypes and settlement layouts; replace the starter four-house cluster with navigable village services and NPC schedules.
3. Add terrain material layers for rock, moss, soil and snow, plus cliff displacement and LOD streaming.
4. Add navigation baking and route-aware NPC/enemy movement.
5. Build the five connected cultivation zones and persistent landmark/world-memory state.
6. Expand combat into light/heavy/skill chains, hit-stop, knockback, breakable props and boss behavior.
7. Profile on Android hardware, tune draw calls and memory, and add persistent player/world saves.
8. Add online authority and shared-world features only after the offline gameplay loop is stable.

Every Android release must come from the tested `main` branch and include the exact commit SHA in its workflow output.
