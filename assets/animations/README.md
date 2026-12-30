# Character animation sources

## KinemIQ Free Game Animations (CC0)

The Android build downloads the GLB archive from:

- https://huggingface.co/datasets/Kinemiq/free-game-animations
- https://github.com/Kinemiq/free-game-animations

The archive contains 35 humanoid game animations on a shared 66-bone skeleton, exported at 30 fps. It is CC0 1.0 and may be used commercially. The original source is Quaternius' Universal Animation Library. Credit is appreciated but not required.

The CI build stages the downloaded GLB files under `assets/animations/kinemiq_cc0/` before Godot import/export. They are real source animation assets; they are not yet considered retargeted onto Luo's fighter rigs until the retarget validation passes.

## CMU Graphics Lab Motion Capture Database

Potential expansion source: https://mocap.cs.cmu.edu/

The CMU database provides 2,605 trials across locomotion, interaction, sports, scenarios and other categories. CMU permits inclusion in commercial products but prohibits reselling the motion data directly, including converted forms. Requested acknowledgment:

> The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.

Any CMU-derived clips must retain source/trial identifiers and this acknowledgment. Do not package the full raw dataset as a separately downloadable product.

## Procedural movement catalogue

`scripts/characters/motion_catalog.gd` defines 200 named movement families with two deterministic parameter variants each (400 entries). These are procedural profiles, not 400 independent motion-capture recordings.
