# Luo Kai: Open World

A landscape-only, third-person medieval cultivation RPG rebuilt on Godot 4.6 for Android ARM64.

## Current playable foundation
- Landscape-only presentation (1280×720 logical viewport; Android portrait rotation is locked out).
- Explicit Godot 4.6 Jolt Physics backend.
- Recast-backed navigation through NavigationServer3D / NavigationAgent3D.
- Procedural Spirit Forest terrain, hills, a river corridor, broken timber bridge, shrine stones and medieval timber-and-stone settlement.
- Procedural PBR terrain layers, fog, directional shadows, animated river shader and instanced forest foliage.
- Living world clock, seasonal weather, day/night lighting, fog response, spiritual pressure, settlement activity and local threat.
- Original skinned male and female GLB fighters based on the supplied front/side/back turnaround, with embedded fabric textures and 14-bone skeletons.
- Third-person movement, touch controls, dodge, qi gathering, enemy AI, NPC interaction and a starter request/reward loop.\n- Charged combat: hold for exactly 40 physics frames; a charged hit applies a 10-physics-frame hit-stop at 0.08 time scale, launches a radial shockwave, knocks enemies back and breaks nearby destructible props into rigid-body fragments.\n- Effekseer runtime integration for the qi charge, sword ribbon and impact/shockwave effects, with lightweight Godot visual fallbacks.

## Engine dependencies
The pinned upstream engine repositories and the actual Godot integration strategy are documented in [ENGINE_INTEGRATION.md](ENGINE_INTEGRATION.md). Third-party licenses are recorded in [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md).

## Controls
- Keyboard: WASD / arrows, J attack, K dodge, Space jump, Shift sprint, E interact, C cultivate.
- Touch: left directional pad; right-side attack, dodge, interact and qi buttons; drag the right side of the screen to rotate the camera.

## Build
Open with Godot 4.6 stable. The Android workflow installs matching export templates and Android SDK/NDK, stages or builds the native GDExtensions, runs headless validation, exports a signed ARM64 APK and verifies the APK signature.

For a stable update signature, configure repository Actions secrets: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS`, `ANDROID_KEYSTORE_PASSWORD`, and `ANDROID_KEY_PASSWORD`. Without those secrets, CI uses a temporary signing key and a later APK cannot update-install over it.

## Scope
The current build is a playable Spirit Forest foundation, not a finished seamless MMORPG. Full multi-zone streaming, persistent settlement simulation, large-scale ecology and online systems remain active development work.
