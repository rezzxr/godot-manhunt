# Mercer Syndrome — Game Design Document

Version 1.0 · Godot 4.7.2 · Forward+ · Windows x64 · English

## 1. Pitch

A third-person psychological stealth thriller about a disgraced scientist forced back into the
institution that ruined him. The horror is procedural, not supernatural: the building is ordinary,
the paperwork is damning, and the only voice that helps is the one that should not exist.

**Player fantasy:** move through a hostile, half-lit institution with nothing but a flashlight, a
body that tires, and a borrowed voice that is very good at telling you what to do.

## 2. Pillars

1. **The building is the antagonist.** Every level is a working institution with a purpose. Guards
   patrol because the institution employs them, not because a designer placed an encounter.
2. **Evidence over violence.** Progress is gated by documents and switches. Fighting is possible,
   noisy, punishing and never the efficient option.
3. **Pitty is useful and wrong.** The companion voice gives real tactical help while steadily
   claiming authorship of the player's decisions. The mechanical cost of help is the ending.
4. **No wasted space.** Seven themes of procedural props, one grid grammar, no corridors that exist
   only to pad runtime.

## 3. Story

### 3.1 Premise

Trial 0412, 11 February 2006. Lenny cut the stabiliser window of a Phase II compound from twelve
minutes to eight to keep the trial inside its funding window. It failed. Subject 409-B was diverted
from the trial under a second identifier ("409-A") and signed out by Dr. Chen. The donor organ used
for the follow-up series came from a patient registered as **PITTY**, survivor of Incident 19-04.

Lenny was suspended, then quietly erased from the record. Pitty did not die. What is left of him
moved into Lenny's auditory cortex and has been narrating ever since.

### 3.2 Chapters

| # | Title | Levels | Beat |
| --- | --- | --- | --- |
| 1 | SORTING POINT | yard → intake → escape | Lenny wakes during the storm; Pitty teaches him the building; the first records contradict the official chart |
| 2 | DRAINS AND INDUSTRIAL DISTRICT | industrial → dispatch | The asylum's waste was routed through Mercer City freight; batch invoices expose the diversion |
| 3 | THE OST ARCUES ARCHIVE | arcues | The trial archive is intact; Chen's stability memo admits the window was always eight minutes |
| 4 | VIJUDA | vijuda | The follow-up programme, the matrix map, Pitty's donor history |
| 5 | QUARANTINE | quarantine | Rizor's incineration order; the choice to trust Pitty with the quarantine doors |
| 6 | THE TRIAL | trial_ward | The interview transcript; the "original error" is a decision, not a mistake |
| 7 | RIZOR | rizor | Rizor's motive, Chen's confession, the destruction protocol |
| 8 | MERCER | mercer | Cut the suppression feeds, arm the purge console, choose who walks out |

### 3.3 Endings

Computed from the final choice, Pitty `balance`/`influence`, `trust`, recorded decisions and the
percentage of preserved evidence.

- **LENNY — The Name on the Record.** Balance high, Pitty's control limited, evidence preserved.
  Lenny testifies, names himself in the closure report and lives with the accuracy of it.
- **PITTY — The Voice That Stayed.** Influence high or balance collapsed. Pitty takes the final
  decision; the epilogue is smoother, warmer and not Lenny's.
- **MERCER — The Institution Survives.** Trust high, evidence thin, tracks balanced. The programme is
  renamed, the building reopens, and the record closes without anyone in it.

## 4. Core loop

Explore → observe patrols → read a document or flip a switch → open the gate → cross to the next
level. Optional documents and items reward thoroughness with evidence, commentary and supplies;
lethal noise escalates the sandbox until it is safer to hide than to fight.

## 5. Systems

### 5.1 Movement and body

- Third-person over-shoulder camera; walk 2.2 m/s, sprint 4.5 m/s, crouch 1.12 m/s.
- Stamina drains while sprinting, regenerates only when grounded and still; exhaustion slows recovery.
- Panic rises from threat pressure and falls in low visibility; high panic raises fatigue, camera
  sway and Pitty's commentary frequency.
- One flashlight with a slow-draining battery (0.52 %/s), rechargeable from batteries. Light helps
  navigation and raises guard detection range.
- Health does not regenerate; bandages, painkillers and rest spots are the only recovery.

### 5.2 Perception and stealth

- Guard cone with distance-weighted visibility, darkness penalty, crouch multiplier and flashlight
  penalty.
- Shared threat meter (`StealthDirector`) recomputed every 0.2 s from all guards: calm → suspicious →
  alerted → alarm.
- Noise events (doors, glass, takedowns, running, breaker panels) propagate to guards with a radius
  and investigate the loudest source.
- `H` cells are hide spots: entering breaks line of sight; a searching guard within 1.7 m checks the
  spot and can pull the player out.
- Takedowns require an unaware guard (`Q`). Lethal force is loud, slow and attracts attention.

### 5.3 Pitty

- Two tracks: `balance` (Lenny in control) and `influence` (Pitty in control), plus `trust`.
- 46 tagged commentary lines selected by context, weighted by personality, cooldown-gated (8 s).
- Choices can grant trust, shift tracks, set flags, record decisions and hand over control.
- High influence changes subtitle voice, unlocks Pitty-authored choices and shortcuts.
- `get_tier()` returns FRACTURED / STABLE / BLURRING / PITTY DOMINANT for the HUD.

### 5.4 Documents and evidence

- 33 documents across six types (memo, log, transcript, invoice, order, report) with evidence weights.
- Collecting one fires context commentary, sets its story flags, opens the reader and marks it filed.
- Level gates require specific documents and/or switch states; the gate sets a story flag and the exit
  checks that flag.
- Archive (`J`) lists everything recovered; evidence ratio feeds the ending and the pause menu.

### 5.5 Dialogue

- 13 trees, node graph with `next`, `choices`, per-node and per-choice `effects`.
- Speakers are colour-coded; Pitty's lines are visually distinct.
- The world pauses while a tree is active; choices are `1`–`4` or mouse.
- Dialogue never blocks a checkpoint autosave; death restores the last checkpoint, not the last line.

### 5.6 Inventory and items

18 items across medical, tool, key and narrative categories. Medical items are used from the
inventory panel; tools unlock switches and interaction options; keys and documents are story-bound.

### 5.7 Saves

Autosave slot 0 on checkpoints, chapter transitions and level ready; five manual slots with metadata
(chapter, level, difficulty, play time, evidence). Quick save/load use the manual slot cursor. Save
version 3 stores game state, documents, inventory, story flags, Pitty state, objectives, NPC/world
state and player transform.

### 5.8 UI

HUD: objectives headline, exposure/threat meter, Pitty tier, health/stamina/panic, flashlight battery,
interaction prompt, subtitles, toasts, chapter banner, death overlay, VHS post-process. Overlays:
pause, save/load, settings, inventory, document reader, archive list, objectives log.

## 6. Content and level grammar

11 blueprints, seven themes (`asylum`, `basement`, `city`, `archive`, `lab`, `hospital`, `finale`),
2.5 m cells at 3.6 m storey height. The grammar includes walls, windows, floors, doors, tents,
reception desks, beds, surgery tables, morgue drawers, boilers, archive shelves, gurneys, hide spots,
breaker panels, vents, lamps, elevators, industrial dressing, barriers, puddles and catwalks.

Levels are generated in `LevelBuilder` (geometry, collisions, props, lighting, graffiti) and baked by
`NavBuilder`; runtime wiring comes from the blueprint (guards, routes, documents, items, switches,
triggers, checkpoints, gates, exits). See `docs/LEVELS.md` for the per-level table.

## 7. Audio

Fully procedural: rain, wind, hospital hum, ventilation, electrical buzz, thunder, footsteps per
surface, doors, paper, glass, body falls, UI clicks, alarms, whispers and three music beds (explore,
tension, finale). Music and ambience cross-fade; dialogue ducks the bed. No sample files exist.

## 8. Difficulty

| Mode | Guard awareness | Damage taken | Pitty cooldown | Supplies |
| --- | --- | --- | --- | --- |
| Assisted | 0.75× | 0.65× | 0.7× | +1 bandage per level at the spawn |
| Standard | 1.0× | 1.0× | 1.0× | baseline |
| Severe | 1.25× | 1.4× | 1.35× | baseline |

Difficulty is stored in saves and applied on load. Guard awareness scales their detection rate,
damage scales `PlayerController.take_damage`, the Pitty cooldown scales commentary frequency, and
Assisted adds one bandage at each level's spawn cell.

## 9. Accessibility and options

Subtitles on/off, detection meter on/off, camera shake, invert Y, mouse sensitivity, separate music/
ambience/SFX/voice volumes, brightness, vsync, window mode, five quality presets (three implemented
levels), rebindable through `project.godot` input map. No colour-only cues for threat states (text +
bar).

## 10. Production constraints

- GDScript only, typed where practical, tabs, no CSG, procedural materials with triplanar UVs.
- No external art or audio assets; the only binary-ish asset is `assets/icons/icon.svg`.
- Generated JSON is authoritative at runtime but is produced by Python tools committed alongside it.
- Everything must survive `python3 tools/project_validator/validate_project.py` with zero errors.

## 11. Known gaps / next milestone

1. Authored character models and a real ragdoll (`PhysicalBoneSimulator3D`) to replace the primitive
   rig and the stylised collapse.
2. Voice acting or a stronger formant synth for Pitty.
3. Steam/Windows export preset and icon sizes; the project currently ships only the SVG icon.
4. Localisation pass and fuller credits (the current screen is a static provenance list).
5. Gamepad bindings (keyboard/mouse only in this build) and a rebinding UI.
