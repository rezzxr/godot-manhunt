# Level Table

All maps are ASCII grids of 2.5 m cells. `rows × columns` is the blueprint array shape, not metres.
Cells: 7,472 across 11 levels. Guards: 37. Documents placed: 33.

| ID | Scene | Ch | Size | Theme | Indoor | Guards | Docs | Objectives | Switches | Items | Gate flag |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `ch01_yard` | `scenes/hospital/ch01_yard.tscn` | 1 | 24×32 | asylum | no | 3 | 2 | 2 | 0 | 3 | — |
| `ch01_intake` | `scenes/hospital/ch01_intake.tscn` | 1 | 22×34 | hospital | yes | 3 | 3 | 2 | 1 | 4 | `ch01_intake_ready` |
| `ch01_escape` | `scenes/hospital/ch01_escape.tscn` | 1 | 20×30 | basement | yes | 3 | 1 | 2 | 2 | 3 | `dock_open` |
| `ch02_industrial` | `scenes/mercer_city/ch02_industrial.tscn` | 2 | 24×34 | city | no | 4 | 2 | 3 | 2 | 3 | `warehouse_open` |
| `ch02_dispatch` | `scenes/mercer_city/ch02_dispatch.tscn` | 2 | 20×32 | warehouse (city) | yes | 3 | 3 | 2 | 1 | 4 | `ch02_ready` |
| `ch03_arcues` | `scenes/ost_arcues/ch03_arcues.tscn` | 3 | 22×32 | archive | yes | 3 | 5 | 3 | 1 | 3 | `ch03_ready` |
| `ch04_vijuda` | `scenes/ost_arcues/ch04_vijuda.tscn` | 4 | 22×32 | lab | yes | 4 | 5 | 2 | 1 | 5 | `ch04_ready` |
| `ch05_quarantine` | `scenes/mercer_city/ch05_quarantine.tscn` | 5 | 20×30 | hospital | yes | 3 | 3 | 2 | 1 | 4 | `ch05_ready` |
| `ch06_trial_ward` | `scenes/ost_arcues/ch06_trial_ward.tscn` | 6 | 20×32 | hospital | yes | 4 | 3 | 2 | 1 | 3 | `ch06_ready` |
| `ch07_rizor` | `scenes/ost_arcues/ch07_rizor.tscn` | 7 | 18×28 | asylum | yes | 2 | 3 | 3 | 2 | 1 | `ch07_ready` |
| `ch08_mercer` | `scenes/ost_arcues/ch08_mercer.tscn` | 8 | 22×34 | finale | yes | 5 | 3 | 3 | 3 | 2 | `suppression_off` |

## Special gates

- `ch01_escape`: substation breaker chain sets `substation_on`; the dock exit requires `dock_open`.
- `ch02_industrial`: bolt cutters (`bolt_cutters`) open the warehouse chain → `warehouse_open`.
- `ch08_mercer`: both suppression switches start ON; switching them OFF sets `suppression_off`, which
  arms the one-shot `purge_console`. The purge console starts the final choice dialogue.

## Spawns

Every map has exactly one `P` cell, registered as `"start"` and `"<level_id>_start"`. Level scripts can
add further anchors (`O` → `anchor_N`) and elevators (`E` → `elevator_N`). The save system restores the
last spawn id or an exact transform.
