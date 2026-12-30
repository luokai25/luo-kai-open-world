# Mobile Runtime Architecture

## Runtime target

The first quality target is a stable 60 FPS on a mid-range Android device in the Poco X3 performance class. The renderer remains Godot 4.6 GL Compatibility for broad mobile GPU support. The runtime panel reports measured FPS, process/physics frame time, draw calls, render objects, static memory and active streamed chunks. Device profiling is authoritative; APK size is not a frame-time metric.

## World streaming

- Terrain3D owns the large landscape clipmap and its near-player collision window.
- Vegetation, ground cover and decorative rocks are generated in deterministic 48 m chunks around the player.
- A 3 x 3 active window is used for the mobile balanced profile; one chunk is created per frame to cap burst work. Missing chunks in front of the third-person camera are prioritized ahead of chunks behind the player.
- Chunks outside a two-chunk retention radius are released. Deterministic coordinate seeds keep the same vegetation layout when a chunk is revisited.
- Each chunk batches trunks, canopy, grass and rocks into four MultiMeshes. Ground cover uses crossed, alpha-cutout grass cards. Only a small set of nearby tree trunks receive collision shapes.
- Voxel Tools underground terrain is activated on demand instead of allocating a second LOD terrain volume during every initial load.
- Static terrain, river, paths and settlement construction is staged over frames. Riverbank rocks are a single MultiMesh.

## Asset and shader budgets

- CC0 PBR source maps are reduced from 1K to 512 x 512 for mobile; the 1K source archives are still used during CI preparation.
- Packed normal/roughness channels remain in use. Terrain blending uses fewer procedural-noise evaluations.
- River shading no longer requests a screen-texture copy for fake screen-space reflections.
- Vegetation and river rocks do not cast real-time shadows. The nearest tree trunks may cast shadows.
- Quality presets alter streamed vegetation density and directional-shadow distance.

## Runtime validation

The CI smoke suite validates staged world startup, active chunk creation, lazy voxel activation, HUD hierarchy, independent multi-touch controls, player movement, grounded collision and combat. It cannot substitute for on-device profiling under sustained movement, camera rotation, combat and thermal load. Use the in-game PERF control to inspect actual draw calls and frame times on the handset.
