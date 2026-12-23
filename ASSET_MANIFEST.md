# Asset Manifest

Mercer Syndrome ships **no imported art, audio, animation or font files**. Everything is generated at
runtime by GDScript or authored as text. This keeps the repository small and makes every visual
property inspectable, at the cost of placeholder-grade fidelity.

## Shipped assets

| Asset | Type | Source |
| --- | --- | --- |
| `assets/icons/icon.svg` | Vector icon | Hand-authored SVG (rain, window, record) |
| `resources/shaders/vhs_atmosphere.gdshader` | Shader | Grain, scanlines, chromatic aberration, vignette |
| `resources/audio/default_bus_layout.tres` | Audio bus layout | Master / Music / Ambience / SFX / Voice |
| `resources/shaders/` | Text | Only the shader above |

## Generated at runtime

| Category | Generator | Notes |
| --- | --- | --- |
| Architecture | `scripts/world/level_builder.gd` | Floors, walls, windows, doors, ceilings, boundary collision |
| Props | `scripts/world/prop_factory.gd` | ~40 procedural pieces (beds, desks, shelves, boilers, tents…) |
| Materials | `scripts/world/material_library.gd` | Triplanar PBR concrete, plaster, tile, steel, fabric, paper, emissive |
| Characters | `scripts/characters/humanoid_rig.gd` | Joint hierarchy, primitive meshes, layered clothing, pose solver |
| Lighting | `scripts/world/lighting_rig.gd`, `scripts/lighting/light_flicker.gd` | Ceiling fixtures, emergency lights, lamp posts, flicker |
| Weather | `scripts/world/weather_system.gd` | Rain/snow/ash particles, fog, wind |
| Audio | `scripts/audio/procedural_audio.gd` | Synthesised streams: ambience, footsteps, impacts, UI, music, whispers |
| UI | `scripts/ui/ui_theme.gd` | StyleBoxes, colours, buttons, bars, labels |
| Environment | `scripts/environment/environment_profile.gd` | Fog, glow, tonemap, SSAO, adjustments per theme |

## Text/data assets

| Asset | Format | Count |
| --- | --- | --- |
| Documents | JSON | 33 |
| Dialogue trees | JSON | 13 |
| Pitty commentary lines | JSON | 51 (46 tags) |
| Items | JSON | 18 |
| Chapters | JSON | 8 |
| Endings | JSON | 3 |
| Level blueprints | JSON | 11 |

## Licensing / provenance

All content in this repository is original work created for this project. No third-party assets are
included. Godot itself is MIT-licensed and is not vendored here. Add an explicit project licence
before distributing binaries.
