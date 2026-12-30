# Luo Kai: Open World

A mobile-first third-person cultivation RPG. This branch is the Godot 4.6 rebuild, not the legacy Godot 3 prototype.

## Playable vertical slice
- Procedural Spirit Forest terrain with displaced hills, physical ground collision, a river corridor, a broken timber bridge, shrine stones, and a small medieval timber-and-stone settlement.
- Procedural PBR environment, grass/rock/moss/snow terrain layers, fog, directional shadows, animated river shader, and instanced forest foliage for mobile rendering.
- A living world clock, seasonal weather rolls, day/night lighting, fog response, spiritual pressure, settlement activity and local threat.
- Two original skinned GLB fighter characters based on the supplied male/female front-side-back turnaround: navy layered robes, gold trim, armor details, boots, tied hair, facial features, 14-bone skeletons, embedded fabric texture, and skin weights.
- Third-person player movement, keyboard and touch D-pad, touch camera drag, dodge, sword strike, qi gathering, enemy health/attacks, NPC proximity interaction, and a starter request/reward loop.
- Android ARM64 release export through GitHub Actions.

## Controls
- Keyboard: WASD / arrows, J attack, K dodge, Space jump, Shift sprint, E interact, C cultivate.
- Touch: left directional pad; right-side attack, dodge, interact and qi buttons; drag the right side of the screen to rotate the camera.

## Build
Open with Godot 4.6 stable. The Android workflow installs the matching export templates and Android SDK, runs a headless startup check, exports a signed ARM64 APK, verifies the APK signature, and uploads it as a workflow artifact.

For a stable update signature, configure repository Actions secrets: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS`, `ANDROID_KEYSTORE_PASSWORD`, and `ANDROID_KEY_PASSWORD`. Without those secrets the workflow generates a temporary signing key; subsequent builds will not update-install over that APK.

## Scope note
This is a playable vertical slice foundation, not a finished seamless MMORPG. The five-zone world bible, realm progression, settlement ecology, and online systems remain design scope for subsequent implementation. The current scene instantiates the Spirit Forest slice only.
