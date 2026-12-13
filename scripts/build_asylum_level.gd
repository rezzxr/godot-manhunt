@tool
extends Node3D

## St. Jude Asylum, night of the 22 October 2006 riot.
##
## The layout is *not* hand-placed here: `tools/plan_01_asylum.py` compiles the
## 85-room floor plan (ground floor, upper floor, basement tech block) and emits
## `scripts/level_plan_data.gd` with proven, watertight wall boxes, door cuts and
## window cuts. This script instantiates that data as batched surfaces + one
## static collision body, then dresses every room at human scale (3.6 m ceilings,
## 3.5 m corridors, 0.6 m walls) with procedural props, graffiti, light and debris.

const Materials = preload("res://scripts/procedural_materials.gd")
const PropFactory = preload("res://scripts/prop_factory.gd")
const Plan = preload("res://scripts/level_plan_data.gd")

# --- site -----------------------------------------------------------------
const YARD_X_MIN: float = -35.0
const YARD_X_MAX: float = 0.0
const YARD_Z_MIN: float = -22.0
const YARD_Z_MAX: float = 22.0
const FENCE_HEIGHT: float = 6.5
const FENCE_THICK: float = 0.35
const SHELL_BOTTOM: float = -4.4
const SHELL_TOP: float = 8.0
const ROOF_TOP: float = 8.0

# --- player-scale modules --------------------------------------------------
const GATE_WIDTH: float = 7.2
const GATE_HEIGHT: float = 3.4
const CEILING_PLATE: float = 0.02
const FLOOR_PLATE: float = Plan.SLAB
const COUNTER_TOP: float = 1.10
const DESK_TOP: float = 0.913
const LOCKER_TOP: float = 1.82

# --- lighting policy -------------------------------------------------------
const ROOM_LIGHT_ENERGY: float = 2.3
const ROOM_LIGHT_RANGE: float = 13.0
const FIXTURE_DROP: float = 0.04
const LIGHT_SPACING: float = 5.5
const SHADOW_LIGHT_BUDGET: int = 4

# --- micro-detail ----------------------------------------------------------
const DEBRIS_LIFT: float = 0.005
const GRAFFITI_HEIGHT: float = 1.55

@export var build_on_ready: bool = true
@export var build_architecture_collision: bool = true

var _generated: Node3D
var _arch_root: Node3D
var _prop_root: Node3D
var _detail_root: Node3D
var _mats: Dictionary = {}
var _batch: Dictionary = {}
var _collision_specs: Array = []
var _rooms: Array = []
var _rooms_by_name: Dictionary = {}
var _windows: Dictionary = {}
var _door_turns: Dictionary = {}
var _shadow_lights_used: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _flicker_lamp: OmniLight3D
var _flicker_base_energy: float = ROOM_LIGHT_ENERGY
var _flicker_clock: float = 0.0
var _flicker_remaining: float = 0.0
var _next_flicker_at: float = 4.0
var _flicker_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _lightning_light: OmniLight3D
var _lightning_clock: float = 0.0
var _next_lightning_at: float = 5.0
var _lightning_steps: Array[float] = []
var _lightning_step_clock: float = 0.0


func _ready() -> void:
	_flicker_rng.seed = 221006
	if build_on_ready:
		build_level()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_update_flicker(delta)
	_update_lightning(delta)


func _update_flicker(delta: float) -> void:
	if _flicker_lamp == null:
		return
	if _flicker_remaining > 0.0:
		_flicker_remaining -= delta
		_flicker_lamp.light_energy = _flicker_rng.randf_range(0.30, 1.25)
		if _flicker_remaining <= 0.0:
			_flicker_lamp.light_energy = _flicker_base_energy
		return
	_flicker_clock += delta
	if _flicker_clock >= _next_flicker_at:
		_flicker_clock = 0.0
		_next_flicker_at = _flicker_rng.randf_range(5.0, 15.0)
		_flicker_remaining = _flicker_rng.randf_range(0.35, 1.6)


func _update_lightning(delta: float) -> void:
	if _lightning_light == null:
		return
	_lightning_clock += delta
	if _lightning_step_clock > 0.0:
		_lightning_step_clock -= delta
		_lightning_light.light_energy = _lightning_steps[0] if _lightning_steps.size() > 0 else 0.0
		if _lightning_step_clock <= 0.0:
			_lightning_steps.remove_at(0)
			if _lightning_steps.size() > 0:
				_lightning_step_clock = _flicker_rng.randf_range(0.045, 0.13)
			else:
				_lightning_light.light_energy = 0.0
		return
	if _lightning_clock >= _next_lightning_at:
		_lightning_clock = 0.0
		_next_lightning_at = _flicker_rng.randf_range(7.0, 17.0)
		_lightning_steps = [
			_flicker_rng.randf_range(5.5, 8.5),
			0.0,
			_flicker_rng.randf_range(3.0, 6.0),
			_flicker_rng.randf_range(6.0, 9.0),
			0.0
		]
		_lightning_step_clock = 0.08


# --------------------------------------------------------------------------- #
# Build pipeline
# --------------------------------------------------------------------------- #
func build_level() -> void:
	var previous: Node = get_node_or_null("GeneratedAsylum")
	if previous != null:
		remove_child(previous)
		previous.free()
	_generated = Node3D.new()
	_generated.name = "GeneratedAsylum"
	add_child(_generated)
	_arch_root = Node3D.new()
	_arch_root.name = "ArchitectureSurfaces"
	_generated.add_child(_arch_root)
	_prop_root = Node3D.new()
	_prop_root.name = "Props"
	_generated.add_child(_prop_root)
	_detail_root = Node3D.new()
	_detail_root.name = "DecalsLightingAndYard"
	_generated.add_child(_detail_root)
	_flicker_lamp = null
	_lightning_light = null
	_shadow_lights_used = 0
	_rng.seed = 22102006
	_mats = _prepare_materials()
	_prepare_batches()
	_load_plan()
	_build_exterior_shell()
	_build_plan_solids()
	_build_floors_and_ceilings()
	_build_staircases()
	_build_openings_and_windows()
	_build_room_dressing()
	_build_graffiti()
	_build_micro_debris()
	_build_lighting()
	_build_yard()
	_flush_architecture()


func _prepare_materials() -> Dictionary:
	return {
		"plaster": Materials.hospital_plaster(),
		"tile": Materials.clinical_wall_tile(),
		"linoleum": Materials.matte_linoleum(),
		"concrete": Materials.cracked_concrete(),
		"ceiling": Materials.ceiling_paint(),
		"brick": Materials.exposed_brick(),
		"steel": Materials.brushed_steel(),
		"dark": Materials.dark_steel(),
		"wet": Materials.wet_yard_concrete(),
	}


func _prepare_batches() -> void:
	_batch.clear()
	_collision_specs.clear()
	for key: String in _mats.keys():
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batch[key] = tool


func _load_plan() -> void:
	_rooms.clear()
	_rooms_by_name.clear()
	for row: Array in Plan.ROOMS:
		var floor_index: int = int(row[2])
		var floor_y: float = _floor_height(floor_index)
		var room: Dictionary = {
			"name": String(row[0]),
			"kind": String(Plan.KIND_NAMES[int(row[1])]),
			"floor": floor_index,
			"x0": float(row[3]),
			"z0": float(row[4]),
			"x1": float(row[5]),
			"z1": float(row[6]),
			"floor_y": floor_y,
			"ceiling_y": floor_y + Plan.STOREY_CLEAR,
		}
		_rooms.append(room)
		_rooms_by_name[String(room["name"])] = room


func _floor_height(floor_index: int) -> float:
	if floor_index == 1:
		return Plan.FLOOR_UPPER
	if floor_index == -1:
		return Plan.FLOOR_BASEMENT
	return Plan.FLOOR_GROUND


func _room_center(room: Dictionary) -> Vector2:
	return Vector2(
		(float(room["x0"]) + float(room["x1"])) * 0.5, (float(room["z0"]) + float(room["z1"])) * 0.5
	)


func _room_width(room: Dictionary) -> float:
	return float(room["x1"]) - float(room["x0"])


func _room_depth(room: Dictionary) -> float:
	return float(room["z1"]) - float(room["z0"])


func _room_area(room: Dictionary) -> float:
	return _room_width(room) * _room_depth(room)


# --------------------------------------------------------------------------- #
# Batched box geometry: one merged surface per material, one collision body.
# --------------------------------------------------------------------------- #
func _box(key: String, center: Vector3, size: Vector3, collide: bool = true) -> void:
	if not _batch.has(key):
		return
	if size.x <= 0.0005 or size.y <= 0.0005 or size.z <= 0.0005:
		return
	var tool: SurfaceTool = _batch[key] as SurfaceTool
	var half: Vector3 = size * 0.5
	var x0: float = center.x - half.x
	var x1: float = center.x + half.x
	var y0: float = center.y - half.y
	var y1: float = center.y + half.y
	var z0: float = center.z - half.z
	var z1: float = center.z + half.z
	_face(
		tool,
		Vector3(x1, y0, z0),
		Vector3(x1, y1, z0),
		Vector3(x1, y1, z1),
		Vector3(x1, y0, z1),
		Vector3.RIGHT
	)
	_face(
		tool,
		Vector3(x0, y0, z0),
		Vector3(x0, y0, z1),
		Vector3(x0, y1, z1),
		Vector3(x0, y1, z0),
		Vector3.LEFT
	)
	_face(
		tool,
		Vector3(x0, y1, z0),
		Vector3(x0, y1, z1),
		Vector3(x1, y1, z1),
		Vector3(x1, y1, z0),
		Vector3.UP
	)
	_face(
		tool,
		Vector3(x0, y0, z0),
		Vector3(x1, y0, z0),
		Vector3(x1, y0, z1),
		Vector3(x0, y0, z1),
		Vector3.DOWN
	)
	_face(
		tool,
		Vector3(x0, y0, z1),
		Vector3(x1, y0, z1),
		Vector3(x1, y1, z1),
		Vector3(x0, y1, z1),
		Vector3.BACK
	)
	_face(
		tool,
		Vector3(x1, y0, z0),
		Vector3(x0, y0, z0),
		Vector3(x0, y1, z0),
		Vector3(x1, y1, z0),
		Vector3.FORWARD
	)
	if collide and build_architecture_collision:
		_collision_specs.append([center, size])


func _face(
	tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3
) -> void:
	_vertex(tool, a, normal)
	_vertex(tool, b, normal)
	_vertex(tool, c, normal)
	_vertex(tool, a, normal)
	_vertex(tool, c, normal)
	_vertex(tool, d, normal)


func _vertex(tool: SurfaceTool, point: Vector3, normal: Vector3) -> void:
	tool.set_normal(normal)
	tool.set_uv(Vector2((point.x + point.z) * 0.5, point.y * 0.5))
	tool.add_vertex(point)


func _flush_architecture() -> void:
	for key: String in _batch.keys():
		var tool: SurfaceTool = _batch[key] as SurfaceTool
		var mesh: ArrayMesh = tool.commit()
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.name = "MergedSurface_%s" % key
		instance.mesh = mesh
		instance.material_override = _mats[key] as Material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_arch_root.add_child(instance)
	_batch.clear()
	if not build_architecture_collision:
		return
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "AsylumShellCollision"
	for spec: Array in _collision_specs:
		var shape_node: CollisionShape3D = CollisionShape3D.new()
		var box_shape: BoxShape3D = BoxShape3D.new()
		box_shape.size = spec[1] as Vector3
		shape_node.shape = box_shape
		shape_node.position = spec[0] as Vector3
		body.add_child(shape_node)
	_generated.add_child(body)
	_collision_specs.clear()


# --------------------------------------------------------------------------- #
# Exterior shell: 0.6 m hermetic envelope from the basement footing to the roof,
# with every window and the welded gate bay cut out of it.
# --------------------------------------------------------------------------- #
func _build_exterior_shell() -> void:
	var bottom: float = SHELL_BOTTOM
	var top: float = SHELL_TOP
	# West and east façades run the full Z length; north and south close between.
	_build_facade("x", 0.0, 0.6, YARD_Z_MAX * -1.0, YARD_Z_MAX, bottom, top)
	_build_facade("x", 51.4, 52.0, YARD_Z_MAX * -1.0, YARD_Z_MAX, bottom, top)
	_build_facade("z", 21.4, 22.0, 0.6, 51.4, bottom, top)
	_build_facade("z", -22.0, -21.4, 0.6, 51.4, bottom, top)
	# Roof deck and parapet seal the sky off completely.
	_box(
		"concrete",
		Vector3(Plan.BUILDING_X1 * 0.5, ROOF_TOP - 0.2, 0.0),
		Vector3(Plan.BUILDING_X1, 0.4, 44.0)
	)
	for parapet: Array in [
		[Vector3(26.0, ROOF_TOP + 0.3, 22.0), Vector3(52.0, 0.6, 0.4)],
		[Vector3(26.0, ROOF_TOP + 0.3, -22.0), Vector3(52.0, 0.6, 0.4)],
		[Vector3(0.0, ROOF_TOP + 0.3, 0.0), Vector3(0.4, 0.6, 44.0)],
		[Vector3(52.0, ROOF_TOP + 0.3, 0.0), Vector3(0.4, 0.6, 44.0)]
	]:
		_box("concrete", parapet[0] as Vector3, parapet[1] as Vector3)
	# Foundation skirt so the building does not read as floating above the yard.
	_box("concrete", Vector3(26.0, -0.2, 0.0), Vector3(52.0, 0.4, 44.0), false)


func _build_facade(
	axis: String,
	inner: float,
	outer: float,
	u_start: float,
	u_end: float,
	bottom: float,
	top: float
) -> void:
	var cuts: Array = []
	for row: Array in Plan.WINDOWS:
		var side: int = int(row[1])
		var matches: bool = (
			(axis == "x" and inner < 1.0 and side == 0)
			or (axis == "x" and inner > 50.0 and side == 1)
			or (axis == "z" and inner > 20.0 and side == 2)
			or (axis == "z" and inner < -20.0 and side == 3)
		)
		if not matches:
			continue
		var floor_y: float = _floor_height(int(row[0]))
		var u: float = float(row[2])
		var width: float = float(row[3])
		cuts.append(
			[
				u - width * 0.5,
				u + width * 0.5,
				floor_y + float(row[4]),
				floor_y + float(row[4]) + float(row[5])
			]
		)
	for row: Array in Plan.OPENINGS:
		if int(row[6]) != 3:
			continue
		if axis == "x" and inner > 1.0 and inner < 50.0:
			continue
		var gate_floor: float = _floor_height(int(row[0]))
		var gate_u: float = float(row[3])
		var gate_w: float = float(row[4])
		cuts.append(
			[gate_u - gate_w * 0.5, gate_u + gate_w * 0.5, gate_floor, gate_floor + float(row[5])]
		)
	if axis == "x" and inner < 1.0:
		cuts.append([-GATE_WIDTH * 0.5, GATE_WIDTH * 0.5, Plan.FLOOR_GROUND, GATE_HEIGHT])
	cuts.sort_custom(_sort_by_first_float)
	var cursor: float = u_start
	for cut: Array in cuts:
		var c0: float = maxf(float(cut[0]), u_start)
		var c1: float = minf(float(cut[1]), u_end)
		if c0 > cursor:
			_facade_piece(axis, inner, outer, cursor, c0, bottom, top)
		if c1 > c0:
			_facade_piece(axis, inner, outer, c0, c1, bottom, minf(float(cut[2]), top))
			_facade_piece(axis, inner, outer, c0, c1, maxf(float(cut[3]), bottom), top)
		cursor = maxf(cursor, c1)
	if cursor < u_end:
		_facade_piece(axis, inner, outer, cursor, u_end, bottom, top)


func _sort_by_first_float(a: Array, b: Array) -> bool:
	return float(a[0]) < float(b[0])


func _facade_piece(
	axis: String, inner: float, outer: float, u0: float, u1: float, y0: float, y1: float
) -> void:
	if u1 - u0 <= 0.001 or y1 - y0 <= 0.001:
		return
	var center_u: float = (u0 + u1) * 0.5
	var center_y: float = (y0 + y1) * 0.5
	if axis == "x":
		_box(
			"plaster",
			Vector3((inner + outer) * 0.5, center_y, center_u),
			Vector3(outer - inner, y1 - y0, u1 - u0)
		)
	else:
		_box(
			"plaster",
			Vector3(center_u, center_y, (inner + outer) * 0.5),
			Vector3(u1 - u0, y1 - y0, outer - inner)
		)


# --------------------------------------------------------------------------- #
# Interior walls (pre-split around every opening by the plan compiler).
# --------------------------------------------------------------------------- #
func _build_plan_solids() -> void:
	for row: Array in Plan.SOLIDS:
		var floor_y: float = _floor_height(int(row[0]))
		var x0: float = float(row[2])
		var z0: float = float(row[3])
		var x1: float = float(row[4])
		var z1: float = float(row[5])
		var y0: float = floor_y + float(row[6])
		var y1: float = floor_y + float(row[7])
		_box(
			"plaster",
			Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5),
			Vector3(x1 - x0, y1 - y0, z1 - z0)
		)


# --------------------------------------------------------------------------- #
# Floors and ceilings per room, with the two stair shafts punched out.
# --------------------------------------------------------------------------- #
func _room_hole(room: Dictionary) -> Array:
	if String(room["name"]) == "stair_hall_u":
		return Plan.STAIR_MAIN_HOLE
	if String(room["name"]) == "basement_stair":
		return Plan.STAIR_BASE_HOLE
	return []


func _build_floors_and_ceilings() -> void:
	for room: Dictionary in _rooms:
		var x0: float = float(room["x0"])
		var z0: float = float(room["z0"])
		var x1: float = float(room["x1"])
		var z1: float = float(room["z1"])
		var floor_y: float = float(room["floor_y"])
		var ceiling_y: float = float(room["ceiling_y"])
		var floor_key: String = _floor_material(room)
		var hole: Array = _room_hole(room)
		for rect: Array in _slab_with_hole(x0, z0, x1, z1, hole):
			_box(
				floor_key,
				Vector3(
					(float(rect[0]) + float(rect[2])) * 0.5,
					floor_y - FLOOR_PLATE * 0.5,
					(float(rect[1]) + float(rect[3])) * 0.5
				),
				Vector3(
					float(rect[2]) - float(rect[0]), FLOOR_PLATE, float(rect[3]) - float(rect[1])
				)
			)
		var ceiling_hole: Array = []
		if String(room["name"]) == "stair_hall":
			ceiling_hole = Plan.STAIR_MAIN_HOLE
		if String(room["name"]) == "b_stair_hall":
			ceiling_hole = Plan.STAIR_BASE_HOLE
		for rect: Array in _slab_with_hole(x0, z0, x1, z1, ceiling_hole):
			_box(
				"ceiling",
				Vector3(
					(float(rect[0]) + float(rect[2])) * 0.5,
					ceiling_y - CEILING_PLATE * 0.5,
					(float(rect[1]) + float(rect[3])) * 0.5
				),
				Vector3(
					float(rect[2]) - float(rect[0]), CEILING_PLATE, float(rect[3]) - float(rect[1])
				),
				false
			)


func _floor_material(room: Dictionary) -> String:
	match String(room["kind"]):
		"surgery", "ect", "morgue", "showers", "laundry":
			return "tile"
		"boiler", "mechanical", "cold_store", "storage", "workshop":
			return "concrete"
		"electrical":
			return "concrete"
		_:
			return "linoleum"


func _slab_with_hole(x0: float, z0: float, x1: float, z1: float, hole: Array) -> Array:
	if hole.size() != 4:
		return [[x0, z0, x1, z1]]
	var hx0: float = float(hole[0])
	var hz0: float = float(hole[1])
	var hx1: float = float(hole[2])
	var hz1: float = float(hole[3])
	if hx1 <= x0 or hx0 >= x1 or hz1 <= z0 or hz0 >= z1:
		return [[x0, z0, x1, z1]]
	var rects: Array = []
	if hx0 > x0:
		rects.append([x0, z0, minf(hx0, x1), z1])
	if hx1 < x1:
		rects.append([maxf(hx1, x0), z0, x1, z1])
	var mid_x0: float = maxf(hx0, x0)
	var mid_x1: float = minf(hx1, x1)
	if mid_x1 > mid_x0:
		if hz0 > z0:
			rects.append([mid_x0, z0, mid_x1, minf(hz0, z1)])
		if hz1 < z1:
			rects.append([mid_x0, maxf(hz1, z0), mid_x1, z1])
	return rects


# --------------------------------------------------------------------------- #
# Stairs: treads come from the plan compiler; railings are pipe runs.
# --------------------------------------------------------------------------- #
func _build_staircases() -> void:
	for row: Array in Plan.STEPS:
		var x0: float = float(row[1])
		var z0: float = float(row[2])
		var x1: float = float(row[3])
		var z1: float = float(row[4])
		var y0: float = float(row[5])
		var y1: float = float(row[6])
		if y1 <= y0:
			continue
		_box(
			"concrete",
			Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5),
			Vector3(x1 - x0, y1 - y0, z1 - z0)
		)
	_build_main_stair_railings()
	_build_basement_stair_railings()


func _build_main_stair_railings() -> void:
	var steel: Material = Materials.brushed_steel()
	var rise: float = 0.18
	var run: float = 0.28
	var rail: float = 1.02
	# Flight 1: west lane, climbing north from the ground landing at z 15.7.
	var flight1: PackedVector3Array = PackedVector3Array()
	for step: int in range(12):
		flight1.append(Vector3(20.66, rise * float(step) + rail, 15.70 - run * float(step)))
	_add_pipe_prop(flight1, 0.038, steel, "StairFlight1Handrail")
	# Flight 2: east lane, climbing back south toward the upper landing.
	var flight2: PackedVector3Array = PackedVector3Array()
	for step: int in range(12):
		flight2.append(Vector3(21.74, 2.0 + rise * float(step) + rail, 12.62 + run * float(step)))
	_add_pipe_prop(flight2, 0.038, steel, "StairFlight2Handrail")
	# Guard across the open north edge of the half landing.
	_add_pipe_prop(
		PackedVector3Array([Vector3(18.74, 2.0 + rail, 11.04), Vector3(23.66, 2.0 + rail, 11.04)]),
		0.038,
		steel,
		"StairHalfLandingGuardrail"
	)
	for baluster_x: float in [18.90, 20.40, 21.90, 23.50]:
		_add_pipe_prop(
			PackedVector3Array(
				[Vector3(baluster_x, 2.0, 11.04), Vector3(baluster_x, 2.0 + rail, 11.04)]
			),
			0.026,
			steel,
			"StairLandingBaluster"
		)
	# Upper floor guard along the east lip of the stair opening.
	_add_pipe_prop(
		PackedVector3Array([Vector3(23.66, 4.0 + rail, 9.90), Vector3(23.66, 4.0 + rail, 15.50)]),
		0.038,
		steel,
		"UpperFloorStairGuardrail"
	)
	for guard_z: float in [9.90, 11.20, 12.50, 13.80, 15.10]:
		_add_pipe_prop(
			PackedVector3Array([Vector3(23.66, 4.0, guard_z), Vector3(23.66, 4.0 + rail, guard_z)]),
			0.026,
			steel,
			"UpperFloorGuardBaluster"
		)
	# Newel posts where each flight starts.
	for newel: Array in [[Vector3(20.66, 0.0, 15.66), 1.10], [Vector3(21.74, 4.0, 15.66), 1.10]]:
		var base: Vector3 = newel[0] as Vector3
		_add_pipe_prop(
			PackedVector3Array([base, base + Vector3(0.0, float(newel[1]), 0.0)]),
			0.032,
			steel,
			"StairNewelPost"
		)


func _build_basement_stair_railings() -> void:
	var steel: Material = Materials.brushed_steel()
	var points: PackedVector3Array = PackedVector3Array()
	var run: float = 0.333
	var rise: float = 0.182
	for step: int in range(23):
		points.append(
			Vector3(Plan.STAIR_BASE_HOLE[0] + run * float(step), 1.02 - rise * float(step), -13.98)
		)
	_add_pipe_prop(points, 0.036, steel, "BasementStairHandrail")
	_add_pipe_prop(
		PackedVector3Array(
			[
				Vector3(Plan.STAIR_BASE_HOLE[0] + 0.04, Plan.FLOOR_BASEMENT + 1.02, -13.98),
				Vector3(Plan.STAIR_BASE_HOLE[0] + 0.04, Plan.FLOOR_BASEMENT + 1.02, -16.90)
			]
		),
		0.036,
		steel,
		"BasementStairLandingGuard"
	)
	for post_z: float in [-14.20, -15.55, -16.85]:
		_add_pipe_prop(
			PackedVector3Array(
				[
					Vector3(Plan.STAIR_BASE_HOLE[0] + 0.04, Plan.FLOOR_BASEMENT, post_z),
					Vector3(Plan.STAIR_BASE_HOLE[0] + 0.04, Plan.FLOOR_BASEMENT + 1.02, post_z)
				]
			),
			0.026,
			steel,
			"BasementStairBaluster"
		)


func _add_pipe_prop(
	points: PackedVector3Array, radius: float, material: Material, node_name: String
) -> void:
	if points.size() < 2:
		return
	var pipe: Node3D = PropFactory.make_pipe_run(points, radius, material, material, 3.0)
	pipe.name = node_name
	_prop_root.add_child(pipe)


# --------------------------------------------------------------------------- #
# Doorways, closed doors, wide-open barred cell gates and windows.
# --------------------------------------------------------------------------- #
func _build_openings_and_windows() -> void:
	for row: Array in Plan.OPENINGS:
		var floor_y: float = _floor_height(int(row[0]))
		var axis: int = int(row[1])
		var band: float = float(row[2])
		var u: float = float(row[3])
		var width: float = float(row[4])
		var height: float = float(row[5])
		var kind: int = int(row[6])
		if kind == 2:
			continue
		var center: Vector3 = (
			Vector3(u, floor_y, band + Plan.WALL * 0.5)
			if axis == 0
			else Vector3(band + Plan.WALL * 0.5, floor_y, u)
		)
		var turn: float = 0.0
		if axis == 0:
			turn = PI if int(round(u * 10.0)) % 2 == 0 else 0.0
		else:
			turn = -PI * 0.5 if int(round(u * 10.0)) % 2 == 0 else PI * 0.5
		if kind == 1:
			var gate: Node3D = PropFactory.make_cell_door(width, height, 1.48)
			gate.name = "CellGateThrownOpen"
			_add_prop_at(gate, center, turn)
		elif kind == 0:
			var door: Node3D = PropFactory.make_door_assembly(width, height, Plan.WALL, 1.16)
			door.name = "HeavyWardDoorLeftOpen"
			_add_prop_at(door, center, turn)
			_add_threshold(center, axis, width)
	# Cell number plates live on the corridor face of every cell gate.
	for room: Dictionary in _rooms:
		if String(room["kind"]) != "cell":
			continue
		var number: int = int(String(room["name"]).substr(5, 2))
		var z_center: float = _room_center(room).y
		_add_sign_panel(
			"CELL %02d" % number,
			Vector3(float(room["x1"]) + Plan.WALL + 0.02, float(room["floor_y"]) + 2.92, z_center),
			PI * 0.5,
			1.10,
			0.26,
			Materials.dark_steel(),
			Color(0.86, 0.87, 0.76, 0.98),
			0.0026,
			18
		)
	_build_windows()
	_build_room_plaques()


func _add_threshold(center: Vector3, axis: int, width: float) -> void:
	var size: Vector3 = (
		Vector3(width, 0.03, Plan.WALL) if axis == 0 else Vector3(Plan.WALL, 0.03, width)
	)
	_box("steel", center + Vector3(0.0, 0.015, 0.0), size, false)


func _build_windows() -> void:
	for row: Array in Plan.WINDOWS:
		var floor_index: int = int(row[0])
		var floor_y: float = _floor_height(floor_index)
		var side: int = int(row[1])
		var u: float = float(row[2])
		var width: float = float(row[3])
		var sill: float = floor_y + float(row[4])
		var height: float = float(row[5])
		var kind: int = int(row[6])
		var center_y: float = sill + height * 0.5
		var center: Vector3 = Vector3.ZERO
		var into_room: float = 0.0
		match side:
			0:
				center = Vector3(0.3, center_y, u)
				into_room = PI * 0.5
			1:
				center = Vector3(51.7, center_y, u)
				into_room = -PI * 0.5
			2:
				center = Vector3(u, center_y, 21.7)
				into_room = PI
			_:
				center = Vector3(u, center_y, -21.7)
				into_room = 0.0
		if kind == 2:
			var bars: Node3D = PropFactory.make_escape_bent_bars(width + 0.5, height + 0.35)
			bars.name = "EscapeWindowBarsBentOutward"
			_add_prop_at(bars, center, into_room + PI)
			var frame: Node3D = PropFactory.make_broken_window_frame(width, height)
			frame.name = "TornEscapeWindowFrame"
			_add_prop_at(frame, center, into_room)
		elif kind == 1:
			var grille: Node3D = PropFactory.make_window_grille(width, height)
			grille.name = "RustedBarredCellWindow"
			_add_prop_at(grille, center, into_room)
		else:
			var grille: Node3D = PropFactory.make_window_grille(width, height)
			grille.name = "PaintedShutWindow"
			_add_prop_at(grille, center, into_room)
		var sill_size: Vector3 = (
			Vector3(0.34, 0.09, width + 0.3) if side <= 1 else Vector3(width + 0.3, 0.09, 0.34)
		)
		_box("concrete", Vector3(center.x, sill - 0.045, center.z), sill_size, false)


func _build_room_plaques() -> void:
	for room: Dictionary in _rooms:
		var label: String = _room_label(String(room["name"]))
		if label.is_empty():
			continue
		var opening: Array = _room_door_opening(room)
		if opening.size() == 0:
			continue
		var axis: int = int(opening[0])
		var u: float = float(opening[2])
		var door_height: float = float(opening[4])
		var floor_y: float = float(room["floor_y"])
		var position: Vector3 = Vector3.ZERO
		var yaw: float = 0.0
		if axis == 0:
			if absf(float(opening[1]) - (float(room["z0"]) - Plan.WALL)) < 0.05:
				position = Vector3(u, floor_y + door_height + 0.34, float(room["z0"]) + 0.02)
				yaw = 0.0
			else:
				position = Vector3(u, floor_y + door_height + 0.34, float(room["z1"]) - 0.02)
				yaw = PI
		else:
			if absf(float(opening[1]) - (float(room["x0"]) - Plan.WALL)) < 0.05:
				position = Vector3(float(room["x0"]) + 0.02, floor_y + door_height + 0.34, u)
				yaw = PI * 0.5
			else:
				position = Vector3(float(room["x1"]) - 0.02, floor_y + door_height + 0.34, u)
				yaw = -PI * 0.5
		_add_sign_panel(
			label,
			position,
			yaw,
			minf(2.35, maxf(1.30, float(label.length()) * 0.115)),
			0.30,
			Materials.chipped_paint(),
			Color(0.22, 0.26, 0.24, 1.0),
			0.0026,
			19
		)


func _room_door_opening(room: Dictionary) -> Array:
	var x0: float = float(room["x0"])
	var z0: float = float(room["z0"])
	var x1: float = float(room["x1"])
	var z1: float = float(room["z1"])
	for row: Array in Plan.OPENINGS:
		if int(row[0]) != int(room["floor"]):
			continue
		var axis: int = int(row[1])
		var band: float = float(row[2])
		var u: float = float(row[3])
		var width: float = float(row[4])
		if axis == 0:
			if (
				(absf(band - (z0 - Plan.WALL)) < 0.05 or absf(band - z1) < 0.05)
				and u - width * 0.5 >= x0 - 0.05
				and u + width * 0.5 <= x1 + 0.05
			):
				return [axis, band, u, width, float(row[5])]
		else:
			if (
				(absf(band - (x0 - Plan.WALL)) < 0.05 or absf(band - x1) < 0.05)
				and u - width * 0.5 >= z0 - 0.05
				and u + width * 0.5 <= z1 + 0.05
			):
				return [axis, band, u, width, float(row[5])]
	return []


func _room_label(room_name: String) -> String:
	var labels: Dictionary = {
		"surgery": "SURGERY / OPERATING",
		"ect": "E.C.T. TREATMENT",
		"morgue": "MORGUE / PATHOLOGY",
		"boiler": "BOILER & GENERATOR",
		"laundry": "LAUNDRY",
		"canteen": "MESS HALL / CANTEEN",
		"showers": "SHOWER BLOCK",
		"records": "MEDICAL RECORDS",
		"supply": "SUPPLY STORE",
		"workshop": "WORKSHOP",
		"hv_breach": "HIGH VOLTAGE / BREACH",
		"rizor_office": "DR. E. RIZOR",
		"chen_office": "DR. M. CHEN",
		"pharmacy": "PHARMACY #409-B",
		"vijuda_lab": "PROJECT VIJUDA",
		"observation": "OBSERVATION WARD",
		"archive": "ARCHIVE",
		"mech_room": "MECHANICAL",
		"day_room": "DAY ROOM",
		"group_therapy": "GROUP THERAPY",
		"seclusion_1": "SECLUSION 1",
		"seclusion_2": "SECLUSION 2",
		"staff_dorm": "STAFF DORMITORY",
		"store_b": "STORE",
		"b_workshop": "WORKSHOP",
		"b_archive": "DEAD ARCHIVE",
		"b_generator": "GENERATOR HALL",
		"b_plant": "PUMP ROOM",
		"b_boiler": "STEAM PLANT",
		"b_water_tank": "WATER TANK",
		"b_store_w_n": "COLD STORAGE",
		"b_store_w_s": "STORAGE",
		"b_store_1": "STORAGE",
		"b_store_2": "STORAGE",
		"b_store_3": "STORAGE",
		"b_store_4": "MORTUARY OVERFLOW",
		"gate_vestibule": "INTAKE",
		"lobby": "INTAKE & SORTING",
	}
	return String(labels.get(room_name, ""))


# --------------------------------------------------------------------------- #
# Placement helpers - every prop's Y is its support surface by construction.
# --------------------------------------------------------------------------- #
func _add_prop(node: Node3D, x: float, z: float, floor_y: float, yaw: float = 0.0) -> Node3D:
	return _add_prop_at(node, Vector3(x, floor_y, z), yaw)


func _add_prop_at(node: Node3D, position: Vector3, yaw: float = 0.0) -> Node3D:
	node.position = position
	node.rotation.y = yaw
	_prop_root.add_child(node)
	PropFactory.combine_mesh_children(node)
	return node


func _wall_point(room: Dictionary, side: String, u: float, inset: float) -> Vector3:
	var floor_y: float = float(room["floor_y"])
	match side:
		"w":
			return Vector3(float(room["x0"]) + inset, floor_y, u)
		"e":
			return Vector3(float(room["x1"]) - inset, floor_y, u)
		"n":
			return Vector3(u, floor_y, float(room["z0"]) + inset)
		_:
			return Vector3(u, floor_y, float(room["z1"]) - inset)


func _wall_yaw(side: String) -> float:
	match side:
		"w":
			return PI * 0.5
		"e":
			return -PI * 0.5
		"s":
			return PI
		_:
			return 0.0


func _new_omni(
	position: Vector3, energy: float, range_value: float, shadows: bool, color: Color
) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.position = position
	light.light_color = color
	light.light_energy = energy
	light.omni_range = range_value
	light.omni_attenuation = 1.35
	light.shadow_enabled = shadows
	light.light_indirect_energy = 0.25
	if shadows:
		light.shadow_bias = 0.045
		light.shadow_normal_bias = 1.4
	return light


func _add_sign_panel(
	text_value: String,
	position: Vector3,
	yaw: float,
	width: float,
	height: float,
	panel_material: Material,
	text_color: Color,
	pixel_size: float,
	font_size: int
) -> void:
	var front: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	PropFactory.box_piece(
		_detail_root,
		Vector3(width, height, 0.06),
		position,
		panel_material,
		Vector3(0.0, yaw, 0.0),
		false,
		"EnamelSignBacking"
	)
	var label: Label3D = Label3D.new()
	label.name = "PlaqueText"
	label.text = text_value
	label.position = position + front * 0.045
	label.rotation.y = yaw
	label.pixel_size = pixel_size
	label.font_size = font_size
	label.modulate = text_color
	label.outline_size = 3
	label.outline_modulate = Color(0.04, 0.05, 0.045, 0.98)
	label.shaded = false
	label.double_sided = false
	_detail_root.add_child(label)


# --------------------------------------------------------------------------- #
# Room dressing: every room in the plan gets its own lived-in set.
# --------------------------------------------------------------------------- #
func _build_room_dressing() -> void:
	for room: Dictionary in _rooms:
		match String(room["kind"]):
			"corridor":
				_dress_corridor(room)
			"cell":
				_dress_cell(room)
			"lobby":
				_dress_lobby(room)
			"vestibule":
				_dress_vestibule(room)
			"surgery":
				_dress_surgery(room)
			"ect":
				_dress_ect(room)
			"morgue":
				_dress_morgue(room)
			"boiler":
				_dress_boiler(room)
			"laundry":
				_dress_laundry(room)
			"canteen":
				_dress_canteen(room)
			"showers":
				_dress_showers(room)
			"stairwell":
				_dress_stairwell(room)
			"office":
				_dress_office(room)
			"pharmacy":
				_dress_pharmacy(room)
			"lab":
				_dress_lab(room)
			"ward":
				_dress_ward(room)
			"archive":
				_dress_archive(room)
			"storage":
				_dress_storage(room)
			"electrical":
				_dress_electrical(room)
			"mechanical":
				_dress_mechanical(room)
			"seclusion":
				_dress_seclusion(room)
			"staff":
				_dress_staff(room)
			"workshop":
				_dress_workshop(room)
			"cold_store":
				_dress_cold_store(room)
			_:
				_dress_generic(room)


func _room_seed(room: Dictionary) -> int:
	return int(absf(float(String(room["name"]).hash()))) % 100000


func _inset_frame(room: Dictionary) -> Array:
	var inset: float = 0.42
	return [
		float(room["x0"]) + inset,
		float(room["z0"]) + inset,
		float(room["x1"]) - inset,
		float(room["z1"]) - inset
	]


func _scatter(room: Dictionary, kind: String, count: int, seed_offset: int) -> void:
	var frame: Array = _inset_frame(room)
	var area: Vector2 = Vector2(
		maxf(0.8, float(frame[2]) - float(frame[0])), maxf(0.8, float(frame[3]) - float(frame[1]))
	)
	var field: MultiMeshInstance3D = PropFactory.make_scatter_field(
		kind, count, _room_seed(room) + seed_offset, area
	)
	field.position = Vector3(
		(float(frame[0]) + float(frame[2])) * 0.5,
		float(room["floor_y"]) + DEBRIS_LIFT - 0.010,
		(float(frame[1]) + float(frame[3])) * 0.5
	)
	_detail_root.add_child(field)


func _paper_pile(room: Dictionary, x: float, z: float, count: int, yaw: float) -> void:
	var papers: Node3D = PropFactory.make_paper_scatter(count, _room_seed(room) + count)
	papers.name = "ScatteredCaseFiles"
	_add_prop(papers, x, z, float(room["floor_y"]) + DEBRIS_LIFT, yaw)


func _dress_corridor(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var z0: float = float(room["z0"])
	var x1: float = float(room["x1"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	var ceiling_y: float = float(room["ceiling_y"])
	var width: float = x1 - x0
	var depth: float = z1 - z0
	var steel: Material = Materials.brushed_steel()
	var rust: Material = Materials.rusted_metal()
	var along_x: bool = width > depth
	# Pipes under the ceiling, clamped to the wall side of the corridor.
	var pipe_points: PackedVector3Array = PackedVector3Array()
	if along_x:
		pipe_points.append(Vector3(x0 + 0.05, ceiling_y - 0.32, z0 + 0.42))
		pipe_points.append(Vector3(x1 - 0.05, ceiling_y - 0.32, z0 + 0.42))
	else:
		pipe_points.append(Vector3(x0 + 0.42, ceiling_y - 0.32, z0 + 0.05))
		pipe_points.append(Vector3(x0 + 0.42, ceiling_y - 0.32, z1 - 0.05))
	_add_pipe_prop(pipe_points, 0.075, rust, "CorridorSteamMain")
	var return_points: PackedVector3Array = PackedVector3Array()
	if along_x:
		return_points.append(Vector3(x0 + 0.05, ceiling_y - 0.30, z0 + 0.72))
		return_points.append(Vector3(x1 - 0.05, ceiling_y - 0.30, z0 + 0.72))
	else:
		return_points.append(Vector3(x0 + 0.70, ceiling_y - 0.30, z0 + 0.05))
		return_points.append(Vector3(x0 + 0.70, ceiling_y - 0.30, z1 - 0.05))
	_add_pipe_prop(return_points, 0.045, steel, "CorridorReturnLine")
	# Wall vents, clocks and caged lamps break up the long runs.
	var length: float = maxf(width, depth)
	var count: int = maxi(1, int(length / 6.0))
	for index: int in range(count):
		var u: float = (float(index) + 0.5) / float(count)
		var along: float = lerpf(0.0, length, u)
		var vent: Node3D = PropFactory.make_vent_grille(0.72, 0.42)
		vent.name = "CorridorVent"
		if along_x:
			_add_prop_at(vent, Vector3(x0 + along + 1.0, floor_y + 2.55, z1 - 0.03), PI)
		else:
			_add_prop_at(vent, Vector3(x1 - 0.03, floor_y + 2.55, z0 + along + 1.0), -PI * 0.5)
		if index % 2 == 0:
			var clock: Node3D = PropFactory.make_wall_clock()
			clock.name = "StoppedCorridorClock"
			if along_x:
				_add_prop_at(clock, Vector3(x0 + along + 2.2, floor_y + 2.35, z0 + 0.02), 0.0)
			else:
				_add_prop_at(clock, Vector3(x0 + 0.02, floor_y + 2.35, z0 + along + 2.2), PI * 0.5)
	if _room_seed(room) % 3 == 0:
		var gurney: Node3D = PropFactory.make_gurney()
		gurney.name = "AbandonedCorridorGurney"
		if along_x:
			_add_prop(
				gurney, lerpf(x0 + 1.6, x1 - 1.6, 0.32), (z0 + z1) * 0.5 + 0.35, floor_y, 0.12
			)
		else:
			_add_prop(
				gurney, (x0 + x1) * 0.5 + 0.3, lerpf(z0 + 1.6, z1 - 1.6, 0.32), floor_y, PI * 0.5
			)
	var bucket: Node3D = PropFactory.make_utility_bucket(_room_seed(room) % 2 == 0)
	bucket.name = "CorridorBucket"
	if along_x:
		_add_prop(bucket, x1 - 1.2, z1 - 0.8, floor_y, 0.0)
	else:
		_add_prop(bucket, x0 + 0.9, z1 - 1.4, floor_y, 0.0)
	_scatter(room, "paper", 14, 3)
	_scatter(room, "butt", 18, 5)


func _dress_cell(room: Dictionary) -> void:
	var frame: Array = _inset_frame(room)
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	var center_x: float = (x0 + x1) * 0.5
	var center_z: float = (z0 + z1) * 0.5
	var seed_value: int = _room_seed(room)
	# Steel cot with mattress, pillow and blanket against the outer wall.
	var cot: Node3D = PropFactory.make_cell_bed()
	cot.name = "BoltedCellCot"
	_add_prop(cot, center_x - 0.20, z1 - 0.80, floor_y, PI * 0.5)
	# Floor-anchored stool beside the cot.
	var stool: Node3D = PropFactory.make_stool()
	stool.name = "FixedCellStool"
	_add_prop(stool, x0 + 0.90, z1 - 1.80, floor_y, 0.0)
	# Small stainless basin with a cracked mirror on the outer wall.
	var sink: Node3D = PropFactory.make_sink_and_mirror()
	sink.name = "CellBasinAndMirror"
	_add_prop_at(sink, _wall_point(room, "n", center_x - 0.15, 0.42), 0.0)
	# Stainless toilet in the far corner.
	var toilet: Node3D = PropFactory.make_stainless_toilet()
	toilet.name = "StainlessCellToilet"
	_add_prop_at(toilet, _wall_point(room, "n", x1 - 0.72, 0.52), 0.0)
	# Cast-iron radiator under the barred courtyard window.
	var radiator: Node3D = PropFactory.make_radiator(1.10)
	radiator.name = "CellRadiator"
	_add_prop_at(radiator, _wall_point(room, "w", center_z, 0.20), PI * 0.5)
	if seed_value % 4 == 0:
		var bucket: Node3D = PropFactory.make_utility_bucket(seed_value % 8 == 0)
		bucket.name = "CellSlopBucket"
		_add_prop(bucket, frame[2] - 0.35, frame[1] + 0.40, floor_y, 0.0)
	if seed_value % 3 == 0:
		var blanket: Node3D = PropFactory.make_blanket_stack()
		blanket.name = "FoldedCellBlankets"
		_add_prop(blanket, x0 + 0.70, z0 + 0.55, floor_y, 0.4)
	if seed_value % 5 == 0:
		var crutch: Node3D = PropFactory.make_crutch()
		crutch.name = "LeftCrutch"
		_add_prop(crutch, frame[2] - 0.45, z1 - 0.45, floor_y, 1.2)
	_paper_pile(room, center_x, center_z + 0.4, 5, 0.3)
	_scatter(room, "pill", 10, 7)
	_scatter(room, "bandage", 4, 11)


func _dress_lobby(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	# Four fat concrete columns on a 6 m grid.
	for column_x: float in [x0 + 3.2, x0 + 11.2]:
		for column_z: float in [z0 + 5.8, z1 - 4.4]:
			var column: Node3D = PropFactory.make_lobby_column(3.6)
			column.name = "LobbyConcreteColumn"
			_add_prop(column, column_x, column_z, floor_y, 0.0)
	# P-shaped reception counter: front run, west return, open passage at the east.
	var counter_front: Node3D = PropFactory.make_counter_segment(5.2, 0.74, COUNTER_TOP)
	counter_front.name = "ReceptionCounterFrontRun"
	_add_prop(counter_front, x0 + 5.2, z1 - 2.05, floor_y, PI)
	var counter_west: Node3D = PropFactory.make_counter_segment(1.9, 0.74, COUNTER_TOP)
	counter_west.name = "ReceptionCounterWestReturn"
	_add_prop(counter_west, x0 + 2.55, z1 - 1.25, floor_y, PI * 0.5)
	for index: int in range(3):
		var monitor_x: float = x0 + 3.55 + float(index) * 1.65
		var monitor: Node3D = PropFactory.make_crt_monitor()
		monitor.name = "IntakeTerminalCRT"
		_add_prop(monitor, monitor_x, z1 - 2.20, COUNTER_TOP, 0.0)
		var keyboard: Node3D = PropFactory.make_keyboard()
		keyboard.name = "IntakeKeyboard"
		_add_prop(keyboard, monitor_x, z1 - 1.92, COUNTER_TOP, 0.0)
		var folders: Node3D = PropFactory.make_folder_stack(3 + index)
		folders.name = "IntakeFolderStack"
		_add_prop(folders, monitor_x + 0.55, z1 - 2.30, COUNTER_TOP, 0.2)
		var chair: Node3D = PropFactory.make_chair(index == 1)
		chair.name = "IntakeClerkChair"
		_add_prop(chair, monitor_x, z1 - 0.55, floor_y, PI)
	var phone: Node3D = PropFactory.make_desk_phone()
	phone.name = "ReceptionTelephone"
	_add_prop(phone, x0 + 2.85, z1 - 1.25, COUNTER_TOP, PI * 0.5)
	var desk_lamp: Node3D = PropFactory.make_desk_lamp()
	desk_lamp.name = "ReceptionDeskLamp"
	_add_prop(desk_lamp, x0 + 2.45, z1 - 2.18, COUNTER_TOP, 0.0)
	# The big flat enamel transfer sign over the counter.
	_add_sign_panel(
		"ST. JUDE ASYLUM — TRANSFER: MERCER DEPT. OF HEALTH",
		Vector3(x0 + 7.6, floor_y + 3.02, z1 - 0.02),
		PI,
		11.4,
		0.60,
		Materials.washed_enamel(),
		Color(0.93, 0.88, 0.72, 1.0),
		0.0042,
		26
	)
	# Three closed A-frame canvas tents in the sorting camp.
	for tent_index: int in range(3):
		var tent_x: float = x0 + 3.4 + float(tent_index) * 4.4
		var tent: Node3D = PropFactory.make_pyramid_tent(3.8, 2.8, 2.2, true, 410 + tent_index)
		tent.name = "SortingCampTent"
		_add_prop(tent, tent_x, z0 + 3.6, floor_y, 0.0)
		var cot: Node3D = PropFactory.make_cell_bed()
		cot.name = "TentCot"
		_add_prop(cot, tent_x - 0.35, z0 + 3.6, floor_y, PI * 0.5)
		var iv_stand: Node3D = PropFactory.make_iv_stand()
		iv_stand.name = "TentIVStand"
		_add_prop(iv_stand, tent_x + 1.05, z0 + 2.55, floor_y, 0.0)
		var crate: Node3D = PropFactory.make_med_crate(0.52, 0.36, 0.38)
		crate.name = "TentFieldCrate"
		_add_prop(crate, tent_x + 1.05, z0 + 4.55, floor_y, 0.3)
		var floodlight: Node3D = PropFactory.make_portable_floodlight()
		floodlight.name = "TentWorkLight"
		_add_prop(floodlight, tent_x - 1.05, z0 + 4.55, floor_y, 2.4)
	# Waiting benches, one tipped, along the middle of the hall.
	for bench_index: int in range(4):
		var bench: Node3D = PropFactory.make_waiting_bench(bench_index == 3)
		bench.name = "IntakeWaitingBench"
		_add_prop(bench, x0 + 3.0 + float(bench_index) * 2.05, z0 + 8.1, floor_y, 0.0)
	for gurney_index: int in range(2):
		var gurney: Node3D = PropFactory.make_gurney()
		gurney.name = "OverturnedIntakeGurney"
		_add_prop(
			gurney,
			x1 - 2.4,
			z0 + 7.2 + float(gurney_index) * 2.3,
			floor_y,
			0.6 + float(gurney_index)
		)
		if gurney_index == 0:
			gurney.rotation.z = 0.06
			gurney.rotation.x = -1.42
			gurney.position.y = floor_y + 0.46
	var cooler: Node3D = PropFactory.make_water_cooler()
	cooler.name = "IntakeWaterCooler"
	_add_prop(cooler, x0 + 14.9, z1 - 1.25, floor_y, PI)
	var screen: Node3D = PropFactory.make_medical_privacy_screen()
	screen.name = "TriagePrivacyScreen"
	_add_prop(screen, x0 + 9.5, z1 - 3.0, floor_y, 0.7)
	for crutch_index: int in range(3):
		var crutch: Node3D = PropFactory.make_crutch()
		crutch.name = "DiscardedCrutch"
		_add_prop(
			crutch,
			x1 - 1.1 - float(crutch_index) * 0.28,
			z0 + 7.0 + float(crutch_index) * 0.3,
			floor_y,
			0.4 + float(crutch_index) * 0.9
		)
	_paper_pile(room, x0 + 6.4, z0 + 5.1, 12, 0.2)
	_paper_pile(room, x0 + 8.2, z1 - 3.4, 8, 1.1)
	_scatter(room, "paper", 26, 13)
	_scatter(room, "butt", 22, 17)
	_scatter(room, "shard", 14, 19)


func _dress_vestibule(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	var gates: Node3D = PropFactory.make_welded_gate(GATE_WIDTH, GATE_HEIGHT)
	gates.name = "WeldedShutCourtyardGates"
	_add_prop_at(gates, Vector3(x0 + 0.55, floor_y, 0.0), -PI * 0.5)
	_add_sign_panel(
		"COURTYARD GATES — SEALED BY ORDER OF THE WARDEN",
		Vector3(x0 + 0.62, floor_y + 3.45, 0.0),
		PI * 0.5,
		4.4,
		0.42,
		Materials.warning_paint(),
		Color(0.95, 0.80, 0.48, 1.0),
		0.0032,
		22
	)
	_add_spark_emitter(Vector3(x0 + 0.72, floor_y + 1.45, -1.7), Vector3(0.8, 0.45, -0.2))
	_add_spark_emitter(Vector3(x0 + 0.72, floor_y + 2.85, 1.5), Vector3(0.8, 0.50, 0.2))
	for crate_index: int in range(3):
		var crate: Node3D = PropFactory.make_supply_stack(2, 2)
		crate.name = "SandbagSupplyStack"
		_add_prop(crate, x1 - 1.1, z0 + 1.4 + float(crate_index) * 1.5, floor_y, 0.2)
	var puddle: MeshInstance3D = PropFactory.make_liquid_puddle(1.6, 2.3)
	puddle.name = "RainWaterInsideTheGates"
	puddle.position = Vector3(x0 + 2.2, floor_y + 0.02, 0.6)
	_detail_root.add_child(puddle)
	for crutch_index: int in range(4):
		var crutch: Node3D = PropFactory.make_crutch()
		crutch.name = "AbandonedCrutch"
		_add_prop(
			crutch,
			x0 + 1.6 + float(crutch_index) * 0.35,
			z1 - 1.2,
			floor_y,
			0.3 + float(crutch_index) * 0.7
		)
	_paper_pile(room, x0 + 3.0, 0.3, 10, 0.8)
	_scatter(room, "shard", 18, 23)
	_scatter(room, "butt", 12, 29)


func _dress_surgery(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	var ceiling_y: float = float(room["ceiling_y"])
	var center_x: float = (x0 + x1) * 0.5
	for table_index: int in range(2):
		var table_z: float = lerpf(z0 + 2.2, z1 - 2.2, float(table_index))
		var operating_table: Node3D = PropFactory.make_operating_table()
		operating_table.name = "ReinforcedOperatingTable"
		_add_prop(operating_table, center_x - 0.4, table_z, floor_y, 0.0)
		var lamp: Node3D = PropFactory.make_surgical_lamp(Plan.STOREY_CLEAR)
		lamp.name = "ShadowlessSurgicalLamp"
		_add_prop_at(lamp, Vector3(center_x - 0.4, floor_y, table_z), 0.0)
		var lamp_light: OmniLight3D = _new_omni(
			Vector3(center_x - 0.4, ceiling_y - 1.05, table_z),
			3.1,
			8.0,
			false,
			Color(0.93, 0.97, 0.93)
		)
		_detail_root.add_child(lamp_light)
		var trolley: Node3D = PropFactory.make_instrument_trolley()
		trolley.name = "ChromeInstrumentTrolley"
		_add_prop(trolley, center_x + 1.35, table_z + 0.9, floor_y, 0.3)
		var oxygen: Node3D = PropFactory.make_oxygen_cylinder()
		oxygen.name = "OxygenCylinder"
		_add_prop(oxygen, x0 + 0.65, table_z - 1.05, floor_y, 0.0)
	for cabinet_index: int in range(2):
		var cabinet: Node3D = PropFactory.make_cabinet(1.0, 1.85, 0.5, true)
		cabinet.name = "GlassInstrumentCabinet"
		_add_prop_at(
			cabinet, _wall_point(room, "e", z0 + 2.0 + float(cabinet_index) * 2.4, 0.36), -PI * 0.5
		)
	var stool: Node3D = PropFactory.make_stool()
	stool.name = "SurgicalStool"
	_add_prop(stool, x0 + 2.1, z1 - 1.2, floor_y, 1.0)
	var screen: Node3D = PropFactory.make_medical_privacy_screen()
	screen.name = "SurgicalPrivacyScreen"
	_add_prop(screen, x1 - 1.0, z0 + 1.1, floor_y, 1.1)
	var supplies: Node3D = PropFactory.make_supply_stack(5, 2)
	supplies.name = "SterileSupplyStack"
	_add_prop(supplies, x0 + 0.9, z0 + 0.9, floor_y, 0.2)
	_add_wall_decal(
		Vector3(x0 + 0.02, floor_y + 1.6, z1 - 2.6), Vector2(2.6, 2.0), PI * 0.5, 2, 601
	)
	_add_floor_decal(
		Vector3(center_x - 0.4, floor_y + 0.02, (z0 + z1) * 0.5), Vector2(3.2, 2.4), 0.7, 0, 607
	)
	_scatter(room, "shard", 16, 31)


func _dress_ect(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	var ceiling_y: float = float(room["ceiling_y"])
	var chair: Node3D = PropFactory.make_ect_chair()
	chair.name = "StrappedElectroshockChair"
	_add_prop(chair, (x0 + x1) * 0.5, (z0 + z1) * 0.5, floor_y, 0.0)
	var machine: Node3D = PropFactory.make_ect_machine()
	machine.name = "ECTGeneratorCabinet"
	_add_prop_at(machine, _wall_point(room, "e", (z0 + z1) * 0.5, 0.55), -PI * 0.5)
	for cable_index: int in range(3):
		var cable: Node3D = PropFactory.make_hanging_wire(
			Vector3(x1 - 0.55, ceiling_y - 0.65, (z0 + z1) * 0.5 - 0.5 + float(cable_index) * 0.5),
			Vector3((x0 + x1) * 0.5 + 0.3, floor_y + 1.15, (z0 + z1) * 0.5),
			0.45,
			Materials.cable_material()
		)
		cable.name = "DanglingECTCable"
		_prop_root.add_child(cable)
	var couch: Node3D = PropFactory.make_cell_bed()
	couch.name = "ECTObservationCouch"
	_add_prop(couch, x0 + 1.1, z1 - 1.5, floor_y, PI * 0.5)
	var screen: Node3D = PropFactory.make_medical_privacy_screen()
	screen.name = "ECTPrivacyScreen"
	_add_prop(screen, x0 + 1.9, z1 - 2.9, floor_y, 0.2)
	var trolley: Node3D = PropFactory.make_instrument_trolley()
	trolley.name = "ECTCart"
	_add_prop(trolley, x0 + 2.2, z0 + 1.0, floor_y, 0.8)
	var bucket: Node3D = PropFactory.make_utility_bucket()
	bucket.name = "ECTBucket"
	_add_prop(bucket, x1 - 0.8, z1 - 0.8, floor_y, 0.0)
	_add_floor_decal(
		Vector3((x0 + x1) * 0.5, floor_y + 0.02, (z0 + z1) * 0.5), Vector2(2.2, 1.8), 0.4, 5, 609
	)
	_scatter(room, "paper", 12, 37)


func _dress_morgue(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	for cooler_index: int in range(2):
		var cooler: Node3D = PropFactory.make_morgue_cooler_wall(4.4, 2.55)
		cooler.name = "RefrigeratedDrawerBank"
		_add_prop_at(
			cooler, _wall_point(room, "n", x0 + 2.6 + float(cooler_index) * 4.6, 0.30), 0.0
		)
	for table_index: int in range(2):
		var table: Node3D = PropFactory.make_autopsy_table()
		table.name = "StainlessAutopsyTable"
		_add_prop(table, x0 + 2.6 + float(table_index) * 4.2, z0 + 5.6, floor_y, 0.0)
	var scale: Node3D = PropFactory.make_balance_scale()
	scale.name = "MorgueBalanceScale"
	_add_prop(scale, x0 + 1.0, z1 - 1.1, floor_y, 0.0)
	for shelf_index: int in range(2):
		var shelf: Node3D = PropFactory.make_shelving_unit(1.8, 0.45, 4, true)
		shelf.name = "SpecimenJarShelf"
		_add_prop_at(
			shelf, _wall_point(room, "e", z0 + 2.0 + float(shelf_index) * 2.2, 0.32), -PI * 0.5
		)
	var gurney: Node3D = PropFactory.make_gurney()
	gurney.name = "SheetCoveredGurney"
	_add_prop(gurney, x1 - 1.4, z1 - 1.5, floor_y, 0.9)
	var drain: Node3D = PropFactory.make_vent_grille(0.5, 0.5)
	drain.name = "AutopsyFloorDrain"
	_add_prop_at(drain, Vector3((x0 + x1) * 0.5, floor_y + 0.01, z0 + 5.6), 0.0)
	_add_floor_decal(Vector3(x0 + 4.7, floor_y + 0.02, z0 + 5.6), Vector2(3.4, 2.6), 0.3, 1, 611)
	_scatter(room, "jar", 10, 41)


func _dress_boiler(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	var ceiling_y: float = float(room["ceiling_y"])
	var rust: Material = Materials.rusted_metal()
	var steel: Material = Materials.brushed_steel()
	for boiler_index: int in range(2):
		var boiler_z: float = z0 + 3.1 + float(boiler_index) * 5.2
		var boiler: Node3D = PropFactory.make_steam_boiler(1.15, 3.35)
		boiler.name = "RivetedSteamBoiler"
		_add_prop(boiler, x0 + 2.1, boiler_z, floor_y, float(boiler_index) * PI)
		var ladder: Node3D = PropFactory.make_service_ladder(3.3)
		ladder.name = "BoilerServiceLadder"
		_add_prop(ladder, x0 + 3.35, boiler_z, floor_y, 0.0)
		var gauge: Node3D = PropFactory.make_pressure_gauge()
		gauge.name = "BoilerPressureGauge"
		_add_prop_at(gauge, Vector3(x0 + 3.3, floor_y + 2.5, boiler_z - 0.5), PI * 0.5)
		var valve: Node3D = PropFactory.make_valve(Materials.emergency_glow())
		valve.name = "RedSteamValve"
		_add_prop_at(valve, Vector3(x0 + 3.3, floor_y + 1.9, boiler_z + 0.6), PI * 0.5)
	# Main steam header with drops to both boilers.
	var header: PackedVector3Array = PackedVector3Array(
		[
			Vector3(x0 + 1.2, ceiling_y - 0.45, z0 + 1.4),
			Vector3(x1 - 1.0, ceiling_y - 0.45, z0 + 1.4),
			Vector3(x1 - 1.0, ceiling_y - 0.45, z1 - 1.4)
		]
	)
	_add_pipe_prop(header, 0.13, rust, "SteamHeaderMain")
	var gas_main: PackedVector3Array = PackedVector3Array(
		[Vector3(x0 + 1.2, floor_y + 2.65, z1 - 0.35), Vector3(x1 - 0.6, floor_y + 2.65, z1 - 0.35)]
	)
	_add_pipe_prop(gas_main, 0.09, steel, "GasMain")
	for valve_index: int in range(3):
		var gas_valve: Node3D = PropFactory.make_valve(Materials.emergency_glow())
		gas_valve.name = "GasMainValve"
		_add_prop_at(
			gas_valve,
			Vector3(x0 + 2.0 + float(valve_index) * 2.8, floor_y + 2.65, z1 - 0.35),
			-PI * 0.5
		)
	var generator: Node3D = PropFactory.make_diesel_generator()
	generator.name = "DieselGenerator"
	_add_prop(generator, x1 - 2.2, z0 + 2.6, floor_y, 0.0)
	for cabinet_index: int in range(2):
		var cabinet: Node3D = PropFactory.make_transformer_cabinet(2.05)
		cabinet.name = "TransformerCabinet"
		_add_prop_at(
			cabinet, _wall_point(room, "e", z0 + 5.6 + float(cabinet_index) * 1.9, 0.34), -PI * 0.5
		)
	var panel: Node3D = PropFactory.make_emergency_electrical_panel()
	panel.name = "EmergencyDistributionPanel"
	_add_prop_at(panel, _wall_point(room, "s", x0 + 4.4, 0.10), PI)
	var bucket: Node3D = PropFactory.make_utility_bucket(true)
	bucket.name = "TippedBoilerBucket"
	_add_prop(bucket, x1 - 3.2, z1 - 1.2, floor_y, 0.0)
	_scatter(room, "shard", 10, 43)


func _dress_laundry(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	for washer_index: int in range(4):
		var washer: Node3D = PropFactory.make_industrial_washer()
		washer.name = "IndustrialDrumWasher"
		_add_prop_at(
			washer, _wall_point(room, "n", x0 + 1.6 + float(washer_index) * 2.1, 0.72), 0.0
		)
	for cart_index: int in range(2):
		var cart: Node3D = PropFactory.make_linen_cart()
		cart.name = "OverflowingLinenCart"
		_add_prop(cart, x0 + 2.0 + float(cart_index) * 4.6, z1 - 1.6, floor_y, 0.4)
	for stack_index: int in range(2):
		var stack: Node3D = PropFactory.make_blanket_stack()
		stack.name = "FoldedLaundryStack"
		_add_prop(stack, x1 - 1.0, z0 + 1.4 + float(stack_index) * 1.1, floor_y, 0.2)
	var detergent: Node3D = PropFactory.make_supply_stack(4, 3)
	detergent.name = "DetergentDrums"
	_add_prop(detergent, x0 + 0.9, z1 - 1.3, floor_y, 0.1)
	var bucket: Node3D = PropFactory.make_utility_bucket()
	bucket.name = "LaundryBucket"
	_add_prop(bucket, x1 - 2.0, z1 - 0.9, floor_y, 0.0)
	_scatter(room, "paper", 8, 47)


func _dress_canteen(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	for table_index: int in range(3):
		var table_x: float = x0 + 1.6 + float(table_index) * 3.2
		var table: Node3D = PropFactory.make_table(1.55, 3.0, 0.76)
		table.name = "LongCanteenTable"
		_add_prop(table, table_x, (z0 + z1) * 0.5, floor_y, 0.0)
		for bench_side: float in [-1.0, 1.0]:
			var bench: Node3D = PropFactory.make_waiting_bench(
				bench_side > 0.0 and table_index == 1
			)
			bench.name = "CanteenBench"
			_add_prop(bench, table_x + bench_side * 0.95, (z0 + z1) * 0.5, floor_y, PI * 0.5)
	var hatch: Node3D = PropFactory.make_serving_hatch(1.5, 1.05)
	hatch.name = "GratedServingHatch"
	_add_prop_at(hatch, _wall_point(room, "n", x1 - 2.2, 0.10), 0.0)
	var trays: Node3D = PropFactory.make_supply_stack(4, 3)
	trays.name = "TrayStack"
	_add_prop(trays, x1 - 1.2, z1 - 1.2, floor_y, 0.2)
	var tipped_chair: Node3D = PropFactory.make_chair(true)
	tipped_chair.name = "OverturnedCanteenChair"
	_add_prop(tipped_chair, x0 + 1.2, z1 - 1.3, floor_y, 0.6)
	var bucket: Node3D = PropFactory.make_utility_bucket()
	bucket.name = "CanteenSlopBucket"
	_add_prop(bucket, x1 - 2.4, z1 - 0.9, floor_y, 0.0)
	_add_floor_decal(Vector3(x0 + 4.6, floor_y + 0.02, z1 - 1.6), Vector2(2.8, 2.2), 0.9, 1, 613)
	_scatter(room, "paper", 18, 53)
	_scatter(room, "butt", 10, 59)


func _dress_showers(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	for stall_index: int in range(3):
		var stall_x: float = x0 + 0.95 + float(stall_index) * 1.45
		var stall: Node3D = PropFactory.make_shower_stall(1.30, 2.0, 2.12)
		stall.name = "TiledShowerCubicle"
		_add_prop_at(stall, Vector3(stall_x, floor_y, z0 + 1.05), PI)
		var mirror: Node3D = PropFactory.make_sink_and_mirror()
		mirror.name = "CrackedShowerMirror"
		_add_prop_at(mirror, _wall_point(room, "s", stall_x, 0.42), PI)
	var bench: Node3D = PropFactory.make_waiting_bench()
	bench.name = "ShowerBench"
	_add_prop(bench, x0 + 2.6, z1 - 1.2, floor_y, 0.0)
	var bucket: Node3D = PropFactory.make_utility_bucket(true)
	bucket.name = "ShowerBucket"
	_add_prop(bucket, x1 - 0.9, z1 - 1.1, floor_y, 0.0)
	_add_floor_decal(Vector3(x0 + 2.6, floor_y + 0.02, z0 + 2.6), Vector2(3.0, 3.4), 0.2, 4, 617)
	_scatter(room, "shard", 20, 61)


func _dress_stairwell(room: Dictionary) -> void:
	var center: Vector2 = _room_center(room)
	var floor_y: float = float(room["floor_y"])
	var hole: Array = _room_hole(room)
	var spot: Vector2 = Vector2(center.x + 1.8, float(room["z1"]) - 1.3)
	if hole.size() == 4:
		# Keep dressing on solid floor outside the stair shaft.
		spot = Vector2(
			minf(float(room["x1"]) - 0.9, maxf(float(hole[2]) + 1.1, center.x)),
			float(room["z1"]) - 1.3
		)
	var bucket: Node3D = PropFactory.make_utility_bucket(true)
	bucket.name = "StairwellBucket"
	_add_prop(bucket, spot.x, spot.y, floor_y, 0.0)
	if hole.is_empty():
		_paper_pile(room, center.x - 1.4, center.y - 2.6, 6, 0.5)
		_scatter(room, "butt", 12, 67)


func _dress_office(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	var desk_x: float = (x0 + x1) * 0.5
	var desk_z: float = z0 + 1.65
	var desk: Node3D = PropFactory.make_desk()
	desk.name = "CuratorDesk"
	_add_prop(desk, desk_x, desk_z, floor_y, PI)
	var chair: Node3D = PropFactory.make_leather_chair()
	chair.name = "CuratorLeatherChair"
	_add_prop(chair, desk_x, desk_z + 0.95, floor_y, 0.0)
	var monitor: Node3D = PropFactory.make_crt_monitor()
	monitor.name = "CuratorCRT"
	_add_prop(monitor, desk_x - 0.25, desk_z - 0.05, DESK_TOP, PI)
	var keyboard: Node3D = PropFactory.make_keyboard()
	keyboard.name = "CuratorKeyboard"
	_add_prop(keyboard, desk_x - 0.25, desk_z + 0.28, DESK_TOP, PI)
	var lamp: Node3D = PropFactory.make_desk_lamp()
	lamp.name = "CuratorDeskLamp"
	_add_prop(lamp, desk_x + 0.62, desk_z - 0.18, DESK_TOP, 0.0)
	var phone: Node3D = PropFactory.make_desk_phone()
	phone.name = "CuratorTelephone"
	_add_prop(phone, desk_x + 0.55, desk_z + 0.22, DESK_TOP, 0.4)
	var folders: Node3D = PropFactory.make_folder_stack(4)
	folders.name = "PatientDossiers"
	_add_prop(folders, desk_x - 0.62, desk_z + 0.18, DESK_TOP, 0.3)
	var bookcase: Node3D = PropFactory.make_bookcase(1.9, 2.05, 0.42)
	bookcase.name = "CaseFilesBookcase"
	_add_prop_at(bookcase, _wall_point(room, "w", z0 + 1.6, 0.24), PI * 0.5)
	var corkboard: Node3D = PropFactory.make_cork_board(1.7, 1.15)
	corkboard.name = "BrainDiagramCorkBoard"
	_add_prop_at(corkboard, Vector3(desk_x, floor_y + 1.85, z0 + 0.03), 0.0)
	var filing: Node3D = PropFactory.make_filing_cabinet(4)
	filing.name = "DossierFilingCabinet"
	_add_prop_at(filing, _wall_point(room, "e", z1 - 1.3, 0.28), -PI * 0.5)
	var guest: Node3D = PropFactory.make_leather_chair()
	guest.name = "PatientChair"
	_add_prop(guest, desk_x + 1.3, desk_z + 1.6, floor_y, -0.7)
	_add_floor_decal(Vector3(desk_x, floor_y + 0.02, desk_z + 1.7), Vector2(2.2, 1.8), 0.6, 4, 619)
	_scatter(room, "paper", 10, 71)


func _dress_pharmacy(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	for shelf_index: int in range(4):
		var shelf: Node3D = PropFactory.make_shelving_unit(1.7, 0.46, 5, true)
		shelf.name = "Batch409BPharmacyShelf"
		_add_prop_at(shelf, Vector3(x0 + 1.3 + float(shelf_index) * 2.3, floor_y, z0 + 0.32), 0.0)
	for stack_index: int in range(3):
		var stack: Node3D = PropFactory.make_supply_stack(4, 4)
		stack.name = "SealedBatchCrateStack"
		_add_prop(stack, x1 - 1.2, z0 + 1.2 + float(stack_index) * 1.5, floor_y, 0.1)
	var cabinet: Node3D = PropFactory.make_filing_cabinet(4)
	cabinet.name = "ControlledDrugsCabinet"
	_add_prop_at(cabinet, _wall_point(room, "e", (z0 + z1) * 0.5, 0.30), -PI * 0.5)
	var table: Node3D = PropFactory.make_table(1.4, 0.8, 0.78)
	table.name = "DispensingTable"
	_add_prop(table, x0 + 2.2, z1 - 1.2, floor_y, 0.0)
	var pill_stack: Node3D = PropFactory.make_pill_blister(6)
	pill_stack.name = "LooseBlisterPacks"
	_add_prop(pill_stack, x0 + 2.2, z1 - 1.2, 0.833, 0.0)
	var bottle_row: Node3D = PropFactory.make_med_bottle_row(7, 921)
	bottle_row.name = "MedicineBottleRow"
	_add_prop(bottle_row, x0 + 3.0, z1 - 1.15, 0.833, 0.0)
	_add_sign_panel(
		"BATCH #409-B",
		Vector3(x0 + 2.2, floor_y + 2.35, z0 + 0.02),
		0.0,
		2.2,
		0.48,
		Materials.warning_paint(),
		Color(0.95, 0.86, 0.60, 1.0),
		0.0034,
		24
	)
	_scatter(room, "pill", 24, 73)


func _dress_lab(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	for bench_index: int in range(2):
		var bench: Node3D = PropFactory.make_lab_bench(2.6, 0.85)
		bench.name = "ProjectViJudaLabBench"
		_add_prop(bench, x0 + 2.3 + float(bench_index) * 3.6, z0 + 1.0, floor_y, PI)
	var centrifuge: Node3D = PropFactory.make_centrifuge()
	centrifuge.name = "LabCentrifuge"
	_add_prop(centrifuge, x0 + 2.3, z0 + 1.05, 0.91, 0.0)
	var microscope: Node3D = PropFactory.make_lab_microscope()
	microscope.name = "LabMicroscope"
	_add_prop(microscope, x0 + 5.9, z0 + 1.05, 0.91, 0.4)
	var tubes: Node3D = PropFactory.make_test_tube_rack()
	tubes.name = "BloodSampleRack"
	_add_prop(tubes, x0 + 4.1, z0 + 1.05, 0.91, 0.0)
	for flask_index: int in range(3):
		var flask: Node3D = PropFactory.make_lab_flask()
		flask.name = "ReagentFlask"
		_add_prop(flask, x0 + 1.1 + float(flask_index) * 0.6, z1 - 0.9, floor_y, 0.0)
	for cabinet_index: int in range(2):
		var cabinet: Node3D = PropFactory.make_cabinet(1.1, 1.9, 0.5, cabinet_index == 0)
		cabinet.name = "ViJudaSupplyCabinet"
		_add_prop_at(
			cabinet, _wall_point(room, "e", z0 + 1.4 + float(cabinet_index) * 1.5, 0.36), -PI * 0.5
		)
	var shelf: Node3D = PropFactory.make_shelving_unit(1.8, 0.5, 5, false)
	shelf.name = "ProjectViJudaFilesShelf"
	_add_prop_at(shelf, _wall_point(room, "s", x1 - 1.6, 0.34), PI)
	var puddle: MeshInstance3D = PropFactory.make_liquid_puddle(1.1, 0.8)
	puddle.name = "SpilledReagentPuddle"
	puddle.position = Vector3(x0 + 3.4, floor_y + 0.02, z0 + 2.2)
	_detail_root.add_child(puddle)
	_add_sign_panel(
		"PROJECT VIJUDA — CLEARANCE 4 ONLY",
		Vector3(x0 + 2.6, floor_y + 2.55, z1 - 0.02),
		PI,
		3.4,
		0.40,
		Materials.emergency_glow(),
		Color(1.0, 0.90, 0.78, 1.0),
		0.0030,
		20
	)
	_scatter(room, "shard", 12, 79)


func _dress_ward(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	var beds: int = maxi(2, int((z1 - z0) / 3.1))
	for bed_index: int in range(beds):
		var bed_z: float = lerpf(z0 + 1.3, z1 - 1.3, float(bed_index) / float(maxi(1, beds - 1)))
		var cot: Node3D = PropFactory.make_cell_bed()
		cot.name = "WardBed"
		_add_prop(cot, x0 + 1.2, bed_z, floor_y, PI * 0.5)
		if bed_index % 2 == 0:
			var screen: Node3D = PropFactory.make_medical_privacy_screen()
			screen.name = "WardPrivacyScreen"
			_add_prop(screen, x0 + 2.35, bed_z + 1.3, floor_y, 0.0)
			var iv_stand: Node3D = PropFactory.make_iv_stand()
			iv_stand.name = "WardIVStand"
			_add_prop(iv_stand, x0 + 0.55, bed_z - 0.95, floor_y, 0.0)
			var bottle: Node3D = PropFactory.make_iv_bottle()
			bottle.name = "IVBottle"
			_add_prop(bottle, x0 + 0.55, bed_z - 0.95, 1.40, 0.0)
	var table: Node3D = PropFactory.make_table(1.6, 0.9, 0.76)
	table.name = "WardTable"
	_add_prop(table, x1 - 1.6, (z0 + z1) * 0.5, floor_y, 0.0)
	for chair_index: int in range(2):
		var chair: Node3D = PropFactory.make_chair(chair_index == 1)
		chair.name = "WardChair"
		_add_prop(chair, x1 - 2.5 + float(chair_index) * 1.8, (z0 + z1) * 0.5 + 1.0, floor_y, 0.4)
	var locker: Node3D = PropFactory.make_cabinet(0.9, 1.7, 0.45, true)
	locker.name = "PatientLocker"
	_add_prop_at(locker, _wall_point(room, "e", z1 - 1.2, 0.28), -PI * 0.5)
	_paper_pile(room, x1 - 1.8, z0 + 1.2, 8, 0.6)
	_scatter(room, "bandage", 8, 83)


func _dress_archive(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	var shelves: int = maxi(2, int((x1 - x0) / 2.4))
	for shelf_index: int in range(shelves):
		var shelf: Node3D = PropFactory.make_archive_shelf(2.0, 2.2, 0.5)
		shelf.name = "RecordsShelf"
		_add_prop_at(
			shelf,
			_wall_point(
				room,
				"n",
				lerpf(x0 + 1.4, x1 - 1.4, float(shelf_index) / float(maxi(1, shelves - 1))),
				0.34
			),
			0.0
		)
	for cabinet_index: int in range(2):
		var cabinet: Node3D = PropFactory.make_filing_cabinet(4)
		cabinet.name = "ArchiveFileCabinet"
		_add_prop_at(
			cabinet, _wall_point(room, "e", z0 + 2.0 + float(cabinet_index) * 1.4, 0.30), -PI * 0.5
		)
	var table: Node3D = PropFactory.make_table(1.8, 0.9, 0.78)
	table.name = "ArchiveReadingTable"
	_add_prop(table, (x0 + x1) * 0.5, (z0 + z1) * 0.5, floor_y, 0.0)
	var stack: Node3D = PropFactory.make_supply_stack(5, 3)
	stack.name = "BoxedRecords"
	_add_prop(stack, x0 + 1.0, z1 - 1.0, floor_y, 0.2)
	_paper_pile(room, (x0 + x1) * 0.5, (z0 + z1) * 0.5 + 1.2, 14, 0.4)
	_scatter(room, "paper", 26, 89)


func _dress_storage(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	for shelf_index: int in range(3):
		var shelf: Node3D = PropFactory.make_shelving_unit(1.8, 0.5, 4, shelf_index % 2 == 0)
		shelf.name = "StoreShelf"
		_add_prop_at(shelf, Vector3(x0 + 1.3 + float(shelf_index) * 2.1, floor_y, z0 + 0.34), 0.0)
	for stack_index: int in range(3):
		var stack: Node3D = PropFactory.make_supply_stack(3, 3)
		stack.name = "SupplyCrateStack"
		_add_prop(
			stack, x0 + 1.2 + float(stack_index) * 1.9, z1 - 1.2, floor_y, 0.1 * float(stack_index)
		)
	var crate: Node3D = PropFactory.make_med_crate(0.8, 0.6, 0.6)
	crate.name = "MedicalCrate"
	_add_prop(crate, x1 - 1.0, z1 - 1.0, floor_y, 0.4)
	_scatter(room, "paper", 10, 97)


func _dress_electrical(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	var ceiling_y: float = float(room["ceiling_y"])
	# The accident: three cabinets torn open, charred cable ends, a wet floor.
	for cabinet_index: int in range(3):
		var cabinet: Node3D = PropFactory.make_open_hv_cabinet()
		cabinet.name = "OpenHighVoltageCabinet"
		_add_prop_at(
			cabinet, _wall_point(room, "n", x0 + 1.6 + float(cabinet_index) * 2.4, 0.36), 0.0
		)
		var charred: Node3D = PropFactory.make_hanging_wire(
			Vector3(x0 + 1.6 + float(cabinet_index) * 2.4, floor_y + 2.2, z0 + 0.5),
			Vector3(x0 + 2.4 + float(cabinet_index) * 2.4, floor_y + 0.35, z0 + 1.9),
			0.35,
			Materials.charred_material()
		)
		charred.name = "CharredCableEnd"
		_prop_root.add_child(charred)
	var puddle: MeshInstance3D = PropFactory.make_liquid_puddle(2.6, 2.0)
	puddle.name = "RoofLeakPuddleUnderBreach"
	puddle.position = Vector3(x0 + 3.6, floor_y + 0.015, z0 + 3.6)
	_detail_root.add_child(puddle)
	var drip: Node3D = PropFactory.make_hanging_wire(
		Vector3(x0 + 3.6, ceiling_y - 0.05, z0 + 3.6),
		Vector3(x0 + 3.6, floor_y + 1.05, z0 + 3.6),
		0.02,
		Materials.dirty_glass()
	)
	drip.name = "RoofLeakDrip"
	_prop_root.add_child(drip)
	var mop_bucket: Node3D = PropFactory.make_utility_bucket(true)
	mop_bucket.name = "OverturnedJanitorBucket"
	_add_prop(mop_bucket, x0 + 5.6, z0 + 3.9, floor_y, 0.0)
	var mop: Node3D = PropFactory.make_pipe_run(
		PackedVector3Array(
			[
				Vector3(x0 + 5.9, floor_y + 0.04, z0 + 4.3),
				Vector3(x0 + 4.6, floor_y + 0.04, z0 + 4.9)
			]
		),
		0.024,
		Materials.old_wood()
	)
	mop.name = "DroppedMopHandle"
	_prop_root.add_child(mop)
	var gas_main: PackedVector3Array = PackedVector3Array(
		[Vector3(x0 + 0.36, floor_y + 1.95, z1 - 0.2), Vector3(x1 - 0.2, floor_y + 1.95, z1 - 0.2)]
	)
	_add_pipe_prop(gas_main, 0.075, Materials.warning_paint(), "GasMainRun")
	for valve_index: int in range(3):
		var valve: Node3D = PropFactory.make_valve(Materials.emergency_glow())
		valve.name = "GasMainValve"
		_add_prop_at(
			valve, Vector3(x0 + 1.6 + float(valve_index) * 2.4, floor_y + 1.95, z1 - 0.2), -PI * 0.5
		)
	var panel: Node3D = PropFactory.make_switch_panel()
	panel.name = "HighVoltageSwitchPanel"
	_add_prop_at(panel, _wall_point(room, "w", (z0 + z1) * 0.5, 0.10), PI * 0.5)
	_add_sign_panel(
		"HIGH VOLTAGE — DO NOT ENTER",
		Vector3(x1 - 0.02, floor_y + 2.30, z0 + 1.6),
		-PI * 0.5,
		1.9,
		0.36,
		Materials.warning_paint(),
		Color(1.0, 0.88, 0.55, 1.0),
		0.0030,
		20
	)
	_scatter(room, "shard", 18, 101)
	_scatter(room, "butt", 10, 103)


func _dress_mechanical(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	var ceiling_y: float = float(room["ceiling_y"])
	var generator: Node3D = PropFactory.make_diesel_generator()
	generator.name = "DieselGeneratingSet"
	_add_prop(generator, x0 + 2.4, (z0 + z1) * 0.5, floor_y, 0.0)
	for cabinet_index: int in range(2):
		var cabinet: Node3D = PropFactory.make_transformer_cabinet(2.0)
		cabinet.name = "TransformerBank"
		_add_prop_at(
			cabinet, _wall_point(room, "e", z0 + 1.6 + float(cabinet_index) * 1.8, 0.34), -PI * 0.5
		)
	var riser: PackedVector3Array = PackedVector3Array(
		[Vector3(x0 + 0.5, ceiling_y - 0.4, z0 + 0.5), Vector3(x1 - 0.5, ceiling_y - 0.4, z0 + 0.5)]
	)
	_add_pipe_prop(riser, 0.11, Materials.rusted_metal(), "MechanicalHeaderPipe")
	var gauge: Node3D = PropFactory.make_pressure_gauge()
	gauge.name = "HeaderPressureGauge"
	_add_prop_at(gauge, Vector3(x0 + 0.5, floor_y + 2.3, z0 + 0.5), 0.0)
	var bucket: Node3D = PropFactory.make_utility_bucket()
	bucket.name = "MechanicalBucket"
	_add_prop(bucket, x1 - 1.2, z1 - 1.1, floor_y, 0.0)
	_scatter(room, "paper", 8, 107)


func _dress_seclusion(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	var cot: Node3D = PropFactory.make_cell_bed()
	cot.name = "SeclusionCot"
	_add_prop(cot, (x0 + x1) * 0.5, z1 - 1.1, floor_y, PI * 0.5)
	var bucket: Node3D = PropFactory.make_utility_bucket(true)
	bucket.name = "SeclusionBucket"
	_add_prop(bucket, x1 - 0.8, z0 + 0.9, floor_y, 0.0)
	var stool: Node3D = PropFactory.make_stool()
	stool.name = "SeclusionStool"
	_add_prop(stool, x0 + 0.8, z0 + 0.9, floor_y, 0.0)
	_scatter(room, "bandage", 6, 109)


func _dress_staff(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	for locker_index: int in range(4):
		var locker: Node3D = PropFactory.make_cabinet(0.8, 1.8, 0.45, locker_index % 2 == 0)
		locker.name = "StaffLocker"
		_add_prop_at(locker, Vector3(x0 + 1.0 + float(locker_index) * 0.9, floor_y, z0 + 0.3), 0.0)
	var table: Node3D = PropFactory.make_table(1.5, 0.85, 0.78)
	table.name = "StaffTable"
	_add_prop(table, (x0 + x1) * 0.5, (z0 + z1) * 0.5 + 0.4, floor_y, 0.0)
	for chair_index: int in range(3):
		var chair: Node3D = PropFactory.make_chair(chair_index == 2)
		chair.name = "StaffChair"
		_add_prop(chair, x0 + 1.4 + float(chair_index) * 0.95, (z0 + z1) * 0.5 - 0.5, floor_y, 0.0)
	var cot: Node3D = PropFactory.make_cell_bed()
	cot.name = "OnCallCot"
	_add_prop(cot, x1 - 0.95, z1 - 1.2, floor_y, PI * 0.5)
	var kettle: Node3D = PropFactory.make_med_bottle_row(4, 331)
	kettle.name = "MugsAndFlasks"
	_add_prop(kettle, (x0 + x1) * 0.5 + 0.3, (z0 + z1) * 0.5 + 0.4, 0.833, 0.0)
	_scatter(room, "paper", 12, 113)


func _dress_workshop(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	var bench: Node3D = PropFactory.make_table(2.6, 0.9, 0.82)
	bench.name = "WorkshopBench"
	_add_prop(bench, x0 + 2.2, z0 + 1.3, floor_y, PI)
	for vise_index: int in range(2):
		var crate: Node3D = PropFactory.make_med_crate(0.5, 0.4, 0.4)
		crate.name = "WorkshopCrate"
		_add_prop(crate, x0 + 1.0 + float(vise_index) * 1.1, z1 - 1.2, floor_y, 0.2)
	var shelf: Node3D = PropFactory.make_shelving_unit(1.9, 0.5, 4, false)
	shelf.name = "ToolShelf"
	_add_prop_at(shelf, _wall_point(room, "e", z0 + 1.4, 0.34), -PI * 0.5)
	var drum: Node3D = PropFactory.make_supply_stack(2, 3)
	drum.name = "SolventDrums"
	_add_prop(drum, x1 - 1.3, z1 - 1.2, floor_y, 0.0)
	_scatter(room, "shard", 12, 127)


func _dress_cold_store(room: Dictionary) -> void:
	var x0: float = float(room["x0"])
	var x1: float = float(room["x1"])
	var z0: float = float(room["z0"])
	var z1: float = float(room["z1"])
	var floor_y: float = float(room["floor_y"])
	for shelf_index: int in range(3):
		var shelf: Node3D = PropFactory.make_shelving_unit(1.8, 0.5, 4, true)
		shelf.name = "ColdStoreShelf"
		_add_prop_at(shelf, Vector3(x0 + 1.2 + float(shelf_index) * 2.1, floor_y, z0 + 0.34), 0.0)
	var gurney: Node3D = PropFactory.make_gurney()
	gurney.name = "ColdStoreGurney"
	_add_prop(gurney, (x0 + x1) * 0.5, z1 - 1.5, floor_y, 0.0)
	var jar_shelf: Node3D = PropFactory.make_shelving_unit(1.6, 0.45, 4, true)
	jar_shelf.name = "SpecimenJarCabinet"
	_add_prop_at(jar_shelf, _wall_point(room, "e", z1 - 1.4, 0.32), -PI * 0.5)
	_add_sign_panel(
		"COLD STORE — 4 C",
		Vector3((x0 + x1) * 0.5, floor_y + 2.4, z1 - 0.03),
		PI,
		1.8,
		0.34,
		Materials.chipped_paint(),
		Color(0.84, 0.88, 0.86, 1.0),
		0.0030,
		18
	)
	_scatter(room, "jar", 8, 131)


func _dress_generic(room: Dictionary) -> void:
	var center: Vector2 = _room_center(room)
	var floor_y: float = float(room["floor_y"])
	var crate: Node3D = PropFactory.make_supply_stack(3, 2)
	crate.name = "SupplyStack"
	_add_prop(crate, center.x, center.y, floor_y, 0.0)
	var bucket: Node3D = PropFactory.make_utility_bucket()
	bucket.name = "GenericBucket"
	_add_prop(bucket, center.x + 1.2, center.y + 0.8, floor_y, 0.0)
	_scatter(room, "paper", 6, 137)


# --------------------------------------------------------------------------- #
# Decals, graffiti, micro debris
# --------------------------------------------------------------------------- #
func _build_graffiti() -> void:
	var slogans: Array[String] = ["RIOT", "VIJUDA", "409-B", "NO ESCAPE", "WAKE UP", "MERCER LIED"]
	var slogan_index: int = 0
	for room: Dictionary in _rooms:
		if String(room["kind"]) in ["stairwell"]:
			continue
		var sides: Array[String] = ["n", "s", "w", "e"]
		if _room_area(room) < 12.0:
			sides = ["n"]
		for side: String in sides:
			var span: Array = _side_span(room, side)
			var span_length: float = float(span[1]) - float(span[0])
			if span_length < 3.2:
				continue
			var width: float = minf(3.1, span_length - 2.2)
			var height: float = 0.95
			var u: float = (float(span[0]) + float(span[1])) * 0.5
			if not _wall_clear(room, side, u, width + 0.6):
				var shifted: float = u + span_length * 0.22
				if _wall_clear(room, side, shifted, width + 0.6):
					u = shifted
				else:
					continue
			if _room_seed(room) % 2 == 0 and side != "n":
				continue
			var text: String = slogans[slogan_index % slogans.size()]
			slogan_index += 1
			var quad: MeshInstance3D = PropFactory.make_graffiti_quad(
				text, width, height, _room_seed(room) + slogan_index, slogan_index % 2 == 0
			)
			quad.position = _graffiti_point(room, side, u)
			quad.rotation.y = _wall_yaw(side)
			_detail_root.add_child(quad)
	# Grime and blood streaks anywhere a wall is free.
	for room: Dictionary in _rooms:
		var side: String = ["n", "s", "w", "e"][_room_seed(room) % 4]
		var span: Array = _side_span(room, side)
		var u: float = (float(span[0]) + float(span[1])) * 0.5 + float(_room_seed(room) % 5) * 0.3
		if not _wall_clear(room, side, u, 2.2):
			continue
		var decal: MeshInstance3D = PropFactory.make_wall_decal(
			Vector2(1.8, 2.1), _room_seed(room) % 7, _room_seed(room) + 3
		)
		decal.position = _graffiti_point(room, side, u) + Vector3(0.0, -0.45, 0.0)
		decal.rotation.y = _wall_yaw(side)
		decal.position += Vector3(sin(decal.rotation.y), 0.0, cos(decal.rotation.y)) * 0.002
		_detail_root.add_child(decal)


func _side_span(room: Dictionary, side: String) -> Array:
	if side == "n" or side == "s":
		return [float(room["x0"]), float(room["x1"])]
	return [float(room["z0"]), float(room["z1"])]


func _side_line(room: Dictionary, side: String) -> float:
	match side:
		"w":
			return float(room["x0"])
		"e":
			return float(room["x1"])
		"n":
			return float(room["z0"])
		_:
			return float(room["z1"])


func _side_band(room: Dictionary, side: String) -> float:
	match side:
		"w", "n":
			return _side_line(room, side) - Plan.WALL
		_:
			return _side_line(room, side)


func _graffiti_point(room: Dictionary, side: String, u: float) -> Vector3:
	var y: float = float(room["floor_y"]) + GRAFFITI_HEIGHT
	match side:
		"w":
			return Vector3(float(room["x0"]) + 0.035, y, u)
		"e":
			return Vector3(float(room["x1"]) - 0.035, y, u)
		"n":
			return Vector3(u, y, float(room["z0"]) + 0.035)
		_:
			return Vector3(u, y, float(room["z1"]) - 0.035)


func _wall_clear(room: Dictionary, side: String, u: float, width: float) -> bool:
	var span: Array = _side_span(room, side)
	var half: float = width * 0.5
	if u - half < float(span[0]) + 0.35 or u + half > float(span[1]) - 0.35:
		return false
	var axis: int = 0 if (side == "n" or side == "s") else 1
	var band: float = _side_band(room, side)
	for row: Array in Plan.OPENINGS:
		if int(row[0]) != int(room["floor"]) or int(row[1]) != axis:
			continue
		if absf(float(row[2]) - band) > 0.05:
			continue
		var clear_gap: float = (width + float(row[4])) * 0.5 + 0.25
		if absf(float(row[3]) - u) < clear_gap:
			return false
	var side_index: int = {"w": 0, "e": 1, "n": 2, "s": 3}[side]
	for row: Array in Plan.WINDOWS:
		if int(row[1]) != side_index or int(row[0]) != int(room["floor"]):
			continue
		var clear_window: float = (width + float(row[3])) * 0.5 + 0.25
		if absf(float(row[2]) - u) < clear_window:
			return false
	return true


func _add_wall_decal(
	position: Vector3, size: Vector2, yaw: float, kind: int, seed_value: int
) -> void:
	var decal: MeshInstance3D = PropFactory.make_wall_decal(size, kind, seed_value)
	decal.position = position
	decal.rotation.y = yaw
	_detail_root.add_child(decal)


func _add_floor_decal(
	position: Vector3, size: Vector2, yaw: float, kind: int, seed_value: int
) -> void:
	var decal: MeshInstance3D = PropFactory.make_floor_decal(size, kind, seed_value)
	decal.position = position
	decal.rotation = Vector3(-PI * 0.5, yaw, 0.0)
	_detail_root.add_child(decal)


func _build_micro_debris() -> void:
	# Paper trails and blood drags along the main circulation routes.
	for room: Dictionary in _rooms:
		if String(room["kind"]) != "corridor":
			continue
		var frame: Array = _inset_frame(room)
		for index: int in range(3):
			var x: float = lerpf(
				float(frame[0]) + 0.4, float(frame[2]) - 0.4, (float(index) + 0.5) / 3.0
			)
			var z: float = lerpf(
				float(frame[1]) + 0.4, float(frame[3]) - 0.4, (float(index) + 0.3) / 3.0
			)
			var decal: MeshInstance3D = PropFactory.make_floor_decal(
				Vector2(1.6, 1.2), _room_seed(room) + index, 5
			)
			decal.position = Vector3(x, float(room["floor_y"]) + DEBRIS_LIFT, z)
			decal.rotation = Vector3(-PI * 0.5, float(index) * 0.9, 0.0)
			_detail_root.add_child(decal)


# --------------------------------------------------------------------------- #
# Lighting: flush fluorescent fixtures in every room, four shadowed key lights.
# --------------------------------------------------------------------------- #
func _build_lighting() -> void:
	var fixture_material: Material = Materials.dark_steel()
	var tube_material: Material = Materials.fluorescent_tube()
	for room: Dictionary in _rooms:
		var width: float = _room_width(room)
		var depth: float = _room_depth(room)
		var columns: int = maxi(1, int(round(width / LIGHT_SPACING)))
		var rows: int = maxi(1, int(round(depth / LIGHT_SPACING)))
		for column: int in range(columns):
			for row: int in range(rows):
				var x: float = float(room["x0"]) + width * (float(column) + 0.5) / float(columns)
				var z: float = float(room["z0"]) + depth * (float(row) + 0.5) / float(rows)
				if _inside_hole(room, x, z):
					continue
				var shadowed: bool = _wants_shadow_light(room, x, z)
				_attach_fixture(room, x, z, shadowed, fixture_material, tube_material)
	# One dying ballast in the north corridor keeps flickering.
	_lightning_light = _new_omni(
		Vector3(-14.0, 15.0, 0.0), 0.0, 120.0, false, Color(0.80, 0.86, 1.0)
	)
	_lightning_light.omni_attenuation = 1.1
	_detail_root.add_child(_lightning_light)


func _ceiling_hole_for(room: Dictionary) -> Array:
	if String(room["name"]) == "stair_hall":
		return Plan.STAIR_MAIN_HOLE
	if String(room["name"]) == "b_stair_hall":
		return Plan.STAIR_BASE_HOLE
	return []


func _inside_hole(room: Dictionary, x: float, z: float) -> bool:
	return _point_in_hole(_room_hole(room), x, z) or _point_in_hole(_ceiling_hole_for(room), x, z)


func _point_in_hole(hole: Array, x: float, z: float) -> bool:
	if hole.size() != 4:
		return false
	return (
		x > float(hole[0]) - 0.2
		and x < float(hole[2]) + 0.2
		and z > float(hole[1]) - 0.2
		and z < float(hole[3]) + 0.2
	)


func _wants_shadow_light(room: Dictionary, x: float, z: float) -> bool:
	if _shadow_lights_used >= SHADOW_LIGHT_BUDGET:
		return false
	var name: String = String(room["name"])
	var center: Vector2 = _room_center(room)
	if absf(x - center.x) > 1.2 or absf(z - center.y) > 1.2:
		return false
	if name == "lobby" or name == "stair_hall" or name == "cell_cor_north" or name == "corr_vc_1":
		_shadow_lights_used += 1
		return true
	return false


func _attach_fixture(
	room: Dictionary,
	x: float,
	z: float,
	shadowed: bool,
	fixture_material: Material,
	tube_material: Material
) -> void:
	var ceiling_y: float = float(room["ceiling_y"])
	var fixture: Node3D = PropFactory.make_ceiling_fixture(1.55, 0.24)
	fixture.name = "FlushFluorescentFixture"
	fixture.position = Vector3(x, ceiling_y - FIXTURE_DROP, z)
	if _room_width(room) > _room_depth(room):
		fixture.rotation.y = 0.0
	else:
		fixture.rotation.y = PI * 0.5
	var housing: Node3D = fixture.get_node_or_null("Housing")
	if housing != null and housing is MeshInstance3D:
		(housing as MeshInstance3D).material_override = fixture_material
	var tube: Node3D = fixture.get_node_or_null("Tube")
	if tube != null and tube is MeshInstance3D:
		(tube as MeshInstance3D).material_override = tube_material
	_detail_root.add_child(fixture)
	var light: OmniLight3D = _new_omni(
		Vector3(x, ceiling_y - 0.26, z),
		ROOM_LIGHT_ENERGY,
		ROOM_LIGHT_RANGE,
		shadowed,
		Color(0.94, 0.97, 0.93)
	)
	_detail_root.add_child(light)
	if String(room["name"]) == "corr_nc_1" and _flicker_lamp == null:
		_flicker_lamp = light
		_flicker_base_energy = ROOM_LIGHT_ENERGY


# --------------------------------------------------------------------------- #
# Yard: fenced, rain-soaked, closed sightlines in every direction.
# --------------------------------------------------------------------------- #
func _build_yard() -> void:
	# Wet concrete apron.
	_box(
		"wet",
		Vector3((YARD_X_MIN + YARD_X_MAX) * 0.5, -0.2, 0.0),
		Vector3(YARD_X_MAX - YARD_X_MIN, 0.4, YARD_Z_MAX - YARD_Z_MIN)
	)
	# 6.5 m brick fence with a barbed-wire crown.
	_build_fence_run(
		Vector3(YARD_X_MIN, 0.0, YARD_Z_MIN), Vector3(YARD_X_MIN, 0.0, YARD_Z_MAX), "x"
	)
	_build_fence_run(
		Vector3(YARD_X_MIN, 0.0, YARD_Z_MIN), Vector3(YARD_X_MAX, 0.0, YARD_Z_MIN), "z"
	)
	_build_fence_run(
		Vector3(YARD_X_MIN, 0.0, YARD_Z_MAX), Vector3(YARD_X_MAX, 0.0, YARD_Z_MAX), "z"
	)
	# Corner guard tower.
	var tower: Node3D = PropFactory.make_guard_tower(FENCE_HEIGHT)
	tower.name = "YardCornerGuardTower"
	_add_prop(tower, YARD_X_MIN + 2.6, YARD_Z_MAX - 2.6, 0.0, -PI * 0.25)
	# Abandoned ambulance, dumpsters and barricades.
	var ambulance: Node3D = PropFactory.make_ambulance_van()
	ambulance.name = "AbandonedAmbulance"
	_add_prop(ambulance, -24.0, 8.5, 0.0, 0.85)
	var van_light: OmniLight3D = _new_omni(
		Vector3(-24.0, 1.6, 8.5), 0.9, 7.0, false, Color(0.95, 0.72, 0.42)
	)
	_detail_root.add_child(van_light)
	for dumpster_data: Array in [[-9.5, -15.0, 0.2], [-9.9, -17.6, 0.1], [-28.5, -14.5, 1.4]]:
		var dumpster: Node3D = PropFactory.make_dumpster()
		dumpster.name = "OverflowingDumpster"
		_add_prop(
			dumpster, float(dumpster_data[0]), float(dumpster_data[1]), 0.0, float(dumpster_data[2])
		)
	for barrier_index: int in range(5):
		var barrier: Node3D = PropFactory.make_concrete_barrier(2.4)
		barrier.name = "ConcreteBarricade"
		_add_prop(barrier, -4.2 - float(barrier_index) * 2.7, 15.5, 0.0, 0.0)
	for puddle_data: Array in [
		[-6.0, 0.0, 3.2, 4.6],
		[-13.0, -6.0, 2.8, 3.4],
		[-22.0, 12.0, 4.2, 3.0],
		[-30.0, -4.0, 3.0, 3.8]
	]:
		var puddle: MeshInstance3D = PropFactory.make_liquid_puddle(
			float(puddle_data[2]) * 0.5, float(puddle_data[3]) * 0.5
		)
		puddle.name = "YardRainPuddle"
		puddle.position = Vector3(float(puddle_data[0]), 0.012, float(puddle_data[1]))
		_detail_root.add_child(puddle)
	# Pole floodlights.
	for light_data: Array in [[-6.0, 17.0], [-6.0, -17.0], [-31.0, 0.0], [-20.0, -19.0]]:
		var pole: Node3D = PropFactory.make_street_floodlight(7.0)
		pole.name = "YardPoleFloodlight"
		_add_prop(pole, float(light_data[0]), float(light_data[1]), 0.0, 0.0)
		var flood: OmniLight3D = _new_omni(
			Vector3(float(light_data[0]), 6.6, float(light_data[1])),
			2.6,
			17.0,
			_shadow_lights_used < SHADOW_LIGHT_BUDGET,
			Color(0.82, 0.90, 1.0)
		)
		if flood.shadow_enabled:
			_shadow_lights_used += 1
		_detail_root.add_child(flood)
	# Canopy below the bent-bar escape window (upper hall, west façade, z -3.4).
	var canopy: Node3D = PropFactory.make_service_awning(4.4, 2.4)
	canopy.name = "RainBeatenCanopyBelowEscapeWindow"
	canopy.position = Vector3(-1.25, 3.45, -3.4)
	canopy.rotation.y = -PI * 0.5
	_prop_root.add_child(canopy)
	_box("concrete", Vector3(-1.25, 3.42, -3.4), Vector3(2.5, 0.10, 4.4))
	# Trash and crates blown around the yard.
	for crate_index: int in range(6):
		var crate: Node3D = PropFactory.make_med_crate(0.6, 0.4, 0.5)
		crate.name = "YardDebrisCrate"
		_add_prop(
			crate,
			-3.0 - float(crate_index) * 4.2,
			3.4 + sin(float(crate_index) * 1.7) * 3.0,
			0.0,
			float(crate_index) * 0.6
		)
	# Yellow cordon tape stakes at the sealed gates.
	for stake_index: int in range(4):
		var stake: Node3D = PropFactory.make_pipe_run(
			PackedVector3Array(
				[
					Vector3(-1.4 - float(stake_index) * 0.1, 0.0, -4.2 + float(stake_index) * 2.8),
					Vector3(-1.4 - float(stake_index) * 0.1, 1.1, -4.2 + float(stake_index) * 2.8)
				]
			),
			0.03,
			Materials.warning_paint()
		)
		stake.name = "CordonStake"
		_prop_root.add_child(stake)


func _build_fence_run(start: Vector3, end: Vector3, axis: String) -> void:
	var length: float = (end - start).length()
	var center: Vector3 = (start + end) * 0.5
	var size: Vector3 = (
		Vector3(FENCE_THICK, FENCE_HEIGHT, length + FENCE_THICK)
		if axis == "x"
		else Vector3(length + FENCE_THICK, FENCE_HEIGHT, FENCE_THICK)
	)
	_box("brick", Vector3(center.x, FENCE_HEIGHT * 0.5, center.z), size)
	var wire: Node3D = PropFactory.make_barbed_wire_run(
		start + Vector3(0.0, FENCE_HEIGHT + 0.12, 0.0),
		end + Vector3(0.0, FENCE_HEIGHT + 0.12, 0.0),
		0.18
	)
	wire.name = "BarbedWireCrown"
	_prop_root.add_child(wire)
	for post_index: int in range(int(length / 6.0) + 1):
		var t: float = float(post_index) / float(maxi(1, int(length / 6.0)))
		var post_position: Vector3 = start.lerp(end, t)
		_add_pipe_prop(
			PackedVector3Array(
				[
					post_position + Vector3(0.0, FENCE_HEIGHT, 0.0),
					post_position + Vector3(0.0, FENCE_HEIGHT + 0.55, 0.0)
				]
			),
			0.028,
			Materials.dark_steel(),
			"BarbedWireSupportPost"
		)


# --------------------------------------------------------------------------- #
# Small runtime effects
# --------------------------------------------------------------------------- #
func _add_spark_emitter(position: Vector3, direction: Vector3) -> void:
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	process.direction = direction.normalized()
	process.spread = 48.0
	process.initial_velocity_min = 0.7
	process.initial_velocity_max = 2.8
	process.gravity = Vector3(0.0, -8.0, 0.0)
	process.scale_min = 0.4
	process.scale_max = 1.0
	process.color = Color(1.0, 0.72, 0.32, 1.0)
	var particle: GPUParticles3D = GPUParticles3D.new()
	particle.name = "WeldingSparks"
	particle.amount = 18
	particle.lifetime = 0.85
	particle.position = position
	particle.process_material = process
	particle.visibility_aabb = AABB(Vector3(-1.5, -1.5, -1.5), Vector3(3.0, 3.0, 3.0))
	var spark_mesh: BoxMesh = BoxMesh.new()
	spark_mesh.size = Vector3(0.018, 0.018, 0.06)
	var spark_material: StandardMaterial3D = StandardMaterial3D.new()
	spark_material.albedo_color = Color(1.0, 0.78, 0.38, 1.0)
	spark_material.emission_enabled = true
	spark_material.emission = Color(1.0, 0.55, 0.16, 1.0)
	spark_material.emission_energy_multiplier = 3.2
	spark_mesh.material = spark_material
	particle.draw_pass_1 = spark_mesh
	_detail_root.add_child(particle)
