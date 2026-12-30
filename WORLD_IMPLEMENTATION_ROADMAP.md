# World Implementation Roadmap

## Current playable region: Spirit Forest
The playable slice includes a displaced 160-metre terrain grid with collision, a forested valley, a shallow Spirit River corridor, the broken timber Spirit Bridge, a small timber-framed village, a well, and a moss shrine ring. Procedural houses include wall masses, timber framing, window openings, sills/ledges, doors, pitched roof planes and ridge beams. The river has a time-driven water shader. Forest trunks and layered crowns are MultiMesh-instanced. The terrain material blends grass, rock, moss and altitude-driven snow procedurally. A world clock advances day and season; weather rolls influence fog, lighting, settlement activity, threat and spiritual pressure.

## Five-zone world progression
1. **Spirit Forest** — village edge, Spirit River, Broken Spirit Bridge, Moss Shrine, herb slopes and old roots.
2. **Mist Ridge** — slate cliffs, fog, rope crossing, Wind Stair, Echo Cave and exposed switchbacks.
3. **Jade Sect Outer Grounds** — guarded terraces, training yard, archive steps, forge row and ceremonial channel.
4. **Soul Vale** — folded valleys, reflective pools, memory ruins, violet haze and spiritual echoes.
5. **Ascension Peak** — exposed summit, storm terraces, ritual pillars, sky bridges and tribulation circle.

## Engineering gates
- Replace the starter terrain with streamed chunks, layered rock/moss/soil/snow materials and LOD.
- Add route graphs and NavigationServer3D pathing for NPC schedules, patrols and enemy pursuit.
- Expand building archetypes and persistent construction/damage stages.
- Add true animation clips, combat hit reactions and physics-driven destructibles.
- Persist world memory, settlement state, player progression and quest outcomes.
- Profile and tune Android GPU, CPU, memory, thermal load and touch latency.
