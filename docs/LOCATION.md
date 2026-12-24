# Location design — St. Jude Asylum, October 2006

## Intent

A believable, dilapidated rural hospital yard at night in October 2006. The scene is deliberately
low-tech and grounded: sodium and fluorescent light, wet asphalt, galvanised steel, painted plaster,
wired glass, canvas and worn office furniture. There are no zombies, occult symbols, neon, cyberpunk
devices or post-2006 gadgets.

The build is a **location**, not a game loop. The only player-facing verb is walking and looking.

## Plan

North is −Z (toward the corridor); the player starts at the south end of the yard looking north.

```
                         z = −28  ┌──────── end wall ────────┐
                                  │        corridor          │
                         z = −20  │  office (west)  ┌───────┤
                                  │  x −6…−2        │       │
                         z = −18  │        Lenny ●  │ door  │
                                  │  Pitty ● Rizor ●│       │
                         z = −16  └─────────────────┤       │
                                  │                 │       │
                         z = −8   │       corridor  ├───────┤ guard post
                                  │                 │ x 2…6 │
                         z = −6   │                 │ door  │
                         z = −4   │                 └───────┤
                                  │                         │
                         z = 0    └── façade / ER entrance ─┘
                                  ▓ canopy  ▓ door  ▓ sign
                         z = 2    ░░░░ wet courtyard ░░░░░░░
                         z = 6    ░░░░      tent ▓▓▓▓      ░
                         z = 8    ░░░░           ▓▓▓▓      ░
                         z = 10   ░░░░  tent entrance ▓▓    ░
                         z = 17   ░░░░       ● player       ░
                         z = 20   └──────── back wall ──────┘
                                  x = −10                 x = 10
```

### Courtyard (x −10…10, z 0…20)

- 25 four-metre asphalt slabs, each a separate instance of `asphalt_section.glb`.
- Eight puddle meshes at slightly different yaw angles; all use the same wet asphalt family with a
  low-roughness water material.
- Two-storey perimeter wall bays on the west, east and south sides. The façade is the north side.
- A 6 × 4 m canvas triage tent on the east side (canvas x 2…8, z 6…10; guy lines reach farther).
  Its entrance faces the player. Inside: a field cot and a warm work lamp.
- Three static guards, one at the ER door, one in the corridor and one in the guard post.

### Emergency entrance (z 0)

- 5.2 m steel canopy with four posts, corrugated roof, fascia and an underside lamp.
- Hanging `EMERGENCY` sign under the canopy edge; the large `ST. JUDE ASYLUM` casting sign sits above
  the door on the upper façade.
- Half-open wired-glass door (104° open, hinged on the left) with a lever handle and a warm threshold
  light behind it.
- Two steel windows on the upper storey, one either side of the sign.

### Main corridor (x −2…2, z 0…−28)

- Seven 4 × 4 m floor and ceiling modules; the ceiling underside is at y = 3 m.
- Modular wall bays on both sides: painted plaster, twin bump rails, skirting, bolts and two hairline
  crack meshes per bay.
- Four 4 m pipe runs near the ceiling with clamps, brackets and a valve wheel.
- Four fluorescent fixtures and a service breaker panel; the ceiling carries cable trays, three cable
  runs, vent grilles and pipe collars.
- A hospital cot parked against the west wall at z ≈ −3.7, leaving a 2.7 m walking lane.
- A guard stands at x −1.25, z −11.3, facing the entrance.

### Guard post (x 2…6, z −4…−8)

- Separate room off the corridor's east side, entered through a steel door at z −6.
- Steel desk against the far wall, task chair, two CRTs, desktop PC, keyboard, corded phone and a
  cable bundle under the desk.
- A guard stands inside the doorway, facing the corridor.

### Curator's office (x −6…−2, z −16…−20)

- Separate room off the corridor's west side, entered at z −18.
- Steel desk against the far wall, chair, CRT, desktop PC, keyboard, phone, folders and a four-drawer
  archive cabinet with a second stack of folders on top.
- Dr Rizor stands beside the desk at x −5.35, z −18.0, facing the door. Pitty stands just inside at
  x −3.15, z −17.2.

## Lighting

The scene uses **Forward+**, a graded night sky (`ProceduralSkyMaterial`, AgX tonemapping), a dim blue
moon key, and twenty-two local lights. Six lights cast shadows (moon, canopy, one corridor fixture, guard
desk, office desk, tent lamp); the rest are cheap fill lights.

| Area | Lights | Purpose |
|---|---|---|
| Yard | cool 22 m fill at y 5.2, two corner fills, moon | Readable wet ground without flattening the dark |
| ER entrance | warm canopy omni, threshold fill, down/out spot | The warm/cool contrast seen from the yard |
| Corridor | four cool fluorescent pools + three small mid fills + a down-corridor spot | No black corners; pools of light between bays |
| Guard post | green-white ceiling fill, warm desk lamp, CRT glow | Practical light and a cold screen accent |
| Office | green-white ceiling fill, warm desk lamp, door fill | Same, plus a pool at the doorway |
| Tent | warm work lamp | Canvas glows from inside; visible from the yard |

Environment: volumetric fog (density 0.012, 52 m), exponential height fog, SSAO, SSR (36 steps) for the
puddles and wet floor, glow for the signs and screens. Rain is a `GPUParticles3D` box emitter confined to
the courtyard so it does not fall through the corridor ceiling. A 60 s rain/thunder WAV loops at −11 dB.

## Materials and construction

Every surface is textured, not flat-shaded:

- Albedo, roughness, metallic, normal and ambient-occlusion maps are generated procedurally at 256 px
  by `tools/blender/common.py` and embedded in each GLB.
- Wall paint is a faded institutional green with grime gradients and patchy peeling; trim is a darker
  green-grey. Asphalt is near-black with crack albedo, normal breakup and low roughness in puddles.
- Steel is galvanised or painted with rust at edges; canvas has a woven normal map and cloth
  displacement; linen is creased; CRT glass is dark and slightly reflective.

## Budget and target

- 29 unique GLB assets, reused by instancing; the scene has 225 nodes including lights, collisions and
  six character instances.
- 45.1 MiB of GLBs, 23.8 MiB of `.blend` sources, 150 generated texture PNGs.
- Target: **45–60 FPS at 1920 × 1080 on a GTX 1650 (4 GB)**, Forward+, MSAA 2×, volumetric fog on.
  If the GPU is slower, the first things to turn down are volumetric fog, SSR and MSAA — not the
  geometry or texture resolution.
- Static meshes only; no skinning, no animation clips, no LODs. Characters are 6–10 k vertices each and
  are intended to be read at 2–8 m.

## Deliberate exclusions

No interactables, no doors that open, no notes to pick up, no HUD, no objectives, no enemy perception,
no navmesh, no dialogue, no inventory. The single script in `scripts/` only walks and looks.
