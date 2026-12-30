# Engine integration and pinned upstream sources

This project targets Godot 4.6 stable and Android ARM64 (Poco X3 class hardware). Native systems are selected by actual engine/platform compatibility, not by duplicating subsystems already shipped by Godot.

## Pinned upstream source repositories

| Upstream | Pinned revision | Runtime role |
|---|---|---|
| [JoltPhysics](https://github.com/jrouwe/JoltPhysics) | `89f6709ac5f0b6fdcde58a0adab966ca74ed3fda` | Godot 4.6's built-in Jolt Physics backend is explicitly selected in Project Settings. The upstream source is pinned for source review, reference tests and future engine-side work; a second physics server is not loaded into the game. |
| [Terrain3D](https://github.com/TokisanGames/Terrain3D) | `629bbd65526bbdc3d1aa371840c7028055c30b02` (v1.1.0-stable) | Editable clipmap terrain, streamed LOD regions, heightmap displacement, collision and terrain foliage instancing. Android binaries are taken from the matching upstream release package. |
| [Effekseer](https://github.com/effekseer/Effekseer) via [EffekseerForGodot4](https://github.com/effekseer/EffekseerForGodot4) | adapter `8706d2917c2487efac3a4943c16a10dfcfc5b127`; nested Effekseer source pinned by its submodule | Effect authoring/runtime for charge, sword trails, impact bursts and shockwaves. Android runtime is built from the official Godot 4 adapter. |
| [godot_voxel](https://github.com/Zylann/godot_voxel) | `75d3c6d996ed2331c80edcd8c3ebc947afc0f041` (v1.7x) | Smooth Transvoxel LOD volumes for caves, underground passages, destructible rock and runtime voxel edits. Android GDExtension package is built for Godot 4.5+ and ARM64. |
| [RecastNavigation](https://github.com/recastnavigation/recastnavigation) | `b4acaf060c35b1358733a6476f511097c87743f8` | Navigation mesh generation, tiled navigation and crowd/pathfinding reference. Runtime agents use Godot NavigationServer3D's Recast-backed navigation implementation; the upstream source is pinned for Detour/DetourCrowd integration and parity tests. |

## Why the runtime architecture is deliberate

- **Jolt:** Godot 4.6 includes Jolt Physics. The project explicitly selects it. Loading a second Jolt extension would create competing physics servers and is not the correct way to use the engine's Jolt implementation.
- **Recast:** Godot's NavigationServer3D bakes navigation meshes using its Recast-based backend. NPCs should use NavigationAgent3D and NavigationRegion3D rather than a parallel navigation world.
- **Terrain3D and Voxel Tools:** These are separate GDExtensions and need native libraries matching the Godot ABI and target architecture. CI installs their upstream Android release builds and the game keeps a procedural mesh fallback for development builds without the extensions.
- **Effekseer:** Use the official Godot 4 adapter, not the obsolete Godot 3 adapter. The adapter builds against Godot-cpp and the nested Effekseer source.

## Android build

The Android workflow checks out all submodules recursively, installs the matching Godot 4.6 export templates and Android NDK, stages the Terrain3D and Voxel Tools GDExtension packages, builds the Effekseer Android ARM64 runtime, validates native libraries and GDScript, then exports and verifies a signed APK.

All upstream repositories remain separate Git submodules so their original licenses, history and attribution are preserved. Do not copy their source into this repository as an untracked vendor dump.
