# Character Pipeline

The supplied male/female fighter turnaround is the canonical visual reference. The project stores two independently authored binary glTF assets as compressed `.glb.gz` source files in `assets/characters/`; CI restores the `.glb` files before validation and export. Each asset has PBR material groups, an embedded navy woven-fabric texture, UVs, a 14-joint articulated hierarchy, JOINTS_0/WEIGHTS_0 skin attributes, and inverse bind matrices.

The rigs cover pelvis, spine, chest, neck, head, both upper/lower arms, and both upper/lower legs. A Godot procedural motion driver poses these joints for breathing, gait, and strike anticipation. The player has a fitted sword attachment on the right forearm. NPCs use the female fighter asset as the first named human NPC archetype.

The current geometry is a lightweight first production pass designed for mobile. It includes layered robe volumes, shoulder armor, bracers, belt, gold edging, facial features, tied hair, boots, and trim. Dedicated authored animation clips, cloth simulation, facial blendshapes, and high-resolution sculpt detail remain later quality gates.
