# Spirit Valley CC0 PBR material library

Generated deterministically by `python3 tools/prepare_pbr_textures.py` before Godot resource import. Source archives are 1K JPG PBR sets from ambientCG, licensed CC0 1.0 Universal.

| Asset | Use | Source |
|---|---|---|
| Grass002 | meadow terrain | https://ambientcg.com/view?id=Grass002 |
| Ground106 | soil and river banks | https://ambientcg.com/view?id=Ground106 |
| Rock038 | exposed rock | https://ambientcg.com/view?id=Rock038 |
| Wood035 | aged structural timber and roof shingles | https://ambientcg.com/view?id=Wood035 |
| Plaster007 | weathered lime plaster | https://ambientcg.com/view?id=Plaster007 |
| PavingStones153 | medieval village roads and square | https://ambientcg.com/view?id=PavingStones153 |
| Bricks113A | stone brick foundations, chimneys and walls | https://ambientcg.com/view?id=Bricks113A |

`*_albedo_height.png` packs RGB albedo plus displacement in alpha. `*_nrm_roughness.png` packs OpenGL normal RGB (AO folded into vector length) plus roughness in alpha for Terrain3D. `*_roughness.png` is a separate grayscale roughness map for StandardMaterial3D.
