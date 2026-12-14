@tool
extends Node3D

## Compiles the two ASCII floor maps into a sealed, collision-backed asylum.
## One character is one 2.5 m square module; architecture is assembled from modular meshes.

const Materials = preload("res://scripts/procedural_materials.gd")
const PropFactory = preload("res://scripts/prop_factory.gd")

const CELL_SIZE: float = 2.5
const FLOOR_HEIGHT: float = 3.6
const WALL_HEIGHT: float = 3.6
const WALL_THICKNESS: float = 0.4
const MAP_WIDTH: int = 16
const MAP_HEIGHT: int = 12
const ORIGIN_X: float = -20.0
const ORIGIN_Z: float = -15.0
const STAIR_RISERS: int = 20
const STAIR_RISE: float = FLOOR_HEIGHT / float(STAIR_RISERS)
const STAIR_GOING: float = CELL_SIZE / 2.0

const FLOOR_1_MAP: Array[String] = [
	"WWWWWWWWWWWWWWWW",
	"W......#.#.#.#.W",
	"WPT....#B#B#B#BW",
	"W...T..#D#D#D#DW",
	"W....R.D.......W",
	"W..............W",
	"WD#D#D#D#D#D#DDW",
	"WB#B#B#B#S#M#K.W",
	"W.#.#.#.#.#.#..W",
	"W#######D#####.W",
	"W.....LL.......W",
	"WWWWWWWWWWWWWWWW",
]

const FLOOR_2_MAP: Array[String] = [
	"WWWWWWWWWWWWWWWW",
	"W......#.#.#.#.W",
	"W......#B#B#B#BW",
	"W......#D#D#D#DW",
	"W......D.......W",
	"W..............W",
	"W##D###D###D##.W",
	"W.C...#X...#...W",
	"W.....#....#...W",
	"W...D.#CXX.#...W",
	"W.....LL.......W",
	"WWWWWWWWWWWWWWWW",
]

const GRAFFITI: Array[String] = ["RIOT", "VIJUDA", "409-B", "NO ESCAPE"]

@export var build_on_ready: bool = true
@export var build_collision: bool = true

var _generated: Node3D
var _architecture: Node3D
var _props: Node3D
var _details: Node3D
var _materials: Dictionary = {}
var _collision_bodies: Array[StaticBody3D] = []
var _player_spawn: Vector3 = Vector3(-16.25, 0.1, -8.75)


func _ready() -> void:
	if build_on_ready:
		build_level()


func build_level() -> void:
	_validate_maps()
	var previous: Node = get_node_or_null("GeneratedAsylum")
	if previous != null:
		remove_child(previous)
		previous.free()
	_generated = Node3D.new()
	_generated.name = "GeneratedAsylum"
	add_child(_generated)
	_architecture = Node3D.new()
	_architecture.name = "ModularArchitecture"
	_generated.add_child(_architecture)
	_props = Node3D.new()
	_props.name = "Props"
	_generated.add_child(_props)
	_details = Node3D.new()
	_details.name = "GraffitiAndLighting"
	_generated.add_child(_details)
	_materials = {
		"wall": Materials.hospital_plaster(),
		"concrete": Materials.cracked_concrete(),
		"floor": Materials.matte_linoleum(),
		"ceiling": Materials.ceiling_paint(),
		"brick": Materials.exposed_brick(),
		"steel": Materials.brushed_steel(),
		"paint": Materials.hospital_wainscot(),
	}
	_collision_bodies.clear()
	for floor_index: int in range(2):
		var body: StaticBody3D = StaticBody3D.new()
		body.name = "Floor%dCollision" % (floor_index + 1)
		_architecture.add_child(body)
		_collision_bodies.append(body)
		_build_floor(FLOOR_1_MAP if floor_index == 0 else FLOOR_2_MAP, floor_index)
		_build_floor_props(FLOOR_1_MAP if floor_index == 0 else FLOOR_2_MAP, floor_index)
	_build_staircase()
	_build_exterior_fence()
	_build_graffiti()
	_build_lights()
	_update_player_spawn()


func _validate_maps() -> void:
	for floor_map: Array[String] in [FLOOR_1_MAP, FLOOR_2_MAP]:
		assert(floor_map.size() == MAP_HEIGHT, "ASCII floor maps must be 12 rows high")
		for row: String in floor_map:
			assert(row.length() == MAP_WIDTH, "Every ASCII map row must be 16 cells wide")
			for column: int in range(MAP_WIDTH):
				assert("#W.DPTRBSMKLCX".contains(row.substr(column, 1)), "Unknown ASCII map symbol")
		assert(floor_map[0].count("W") == MAP_WIDTH)
		assert(floor_map[MAP_HEIGHT - 1].count("W") == MAP_WIDTH)
		for row_index: int in range(1, MAP_HEIGHT - 1):
			assert(floor_map[row_index].begins_with("W") and floor_map[row_index].ends_with("W"))
	for column: int in range(MAP_WIDTH):
		assert(FLOOR_1_MAP[10].substr(column, 1) == FLOOR_2_MAP[10].substr(column, 1))


func _build_floor(floor_map: Array[String], floor_index: int) -> void:
	var floor_y: float = float(floor_index) * FLOOR_HEIGHT
	var body: StaticBody3D = _collision_bodies[floor_index]
	for row_index: int in range(MAP_HEIGHT):
		for column: int in range(MAP_WIDTH):
			var symbol: String = floor_map[row_index].substr(column, 1)
			var center: Vector3 = _cell_center(column, row_index, floor_y)
			if symbol != "L" or floor_index == 0:
				_add_box(
					_architecture,
					center + Vector3(0.0, -0.08, 0.0),
					Vector3(CELL_SIZE, 0.16, CELL_SIZE),
					_materials["floor"] as Material,
					body,
					"FloorTile_%d_%d_%d" % [floor_index, column, row_index]
				)
			if symbol != "L" or floor_index == 1:
				_add_box(
					_architecture,
					center + Vector3(0.0, FLOOR_HEIGHT + 0.06, 0.0),
					Vector3(CELL_SIZE, 0.12, CELL_SIZE),
					_materials["ceiling"] as Material,
					null,
					"CeilingTile_%d_%d_%d" % [floor_index, column, row_index]
				)
			if symbol == "#":
				_add_partition_wall(floor_map, column, row_index, floor_y, body)
			elif symbol == "W":
				if _is_corner_cell(column, row_index):
					_add_corner_wall(column, row_index, floor_y, body)
				else:
					_add_window_wall(column, row_index, floor_y, floor_index, body)
			elif symbol == "D":
				_add_open_doorway(floor_map, column, row_index, floor_y)
			if symbol == "P":
				_player_spawn = Vector3(center.x, 0.1, center.z)


func _add_partition_wall(
	floor_map: Array[String], column: int, row: int, floor_y: float, body: StaticBody3D
) -> void:
	var left_wall: bool = column > 0 and floor_map[row].substr(column - 1, 1) == "#"
	var right_wall: bool = column < MAP_WIDTH - 1 and floor_map[row].substr(column + 1, 1) == "#"
	var north_wall: bool = row > 0 and floor_map[row - 1].substr(column, 1) == "#"
	var south_wall: bool = row < MAP_HEIGHT - 1 and floor_map[row + 1].substr(column, 1) == "#"
	var center: Vector3 = _cell_center(column, row, floor_y) + Vector3(0.0, WALL_HEIGHT * 0.5, 0.0)
	var material: Material = _materials["wall"] as Material
	if left_wall or right_wall or not (north_wall or south_wall):
		_add_box(
			_architecture,
			center,
			Vector3(CELL_SIZE, WALL_HEIGHT, WALL_THICKNESS),
			material,
			body,
			"PartitionWall_X"
		)
	if north_wall or south_wall:
		_add_box(
			_architecture,
			center,
			Vector3(WALL_THICKNESS, WALL_HEIGHT, CELL_SIZE),
			material,
			body,
			"PartitionWall_Z"
		)


func _is_corner_cell(column: int, row: int) -> bool:
	return (column == 0 or column == MAP_WIDTH - 1) and (row == 0 or row == MAP_HEIGHT - 1)


func _add_corner_wall(column: int, row: int, floor_y: float, body: StaticBody3D) -> void:
	var cell_center: Vector3 = _cell_center(column, row, floor_y)
	var boundary_x: float = ORIGIN_X if column == 0 else ORIGIN_X + float(MAP_WIDTH) * CELL_SIZE
	var boundary_z: float = ORIGIN_Z if row == 0 else ORIGIN_Z + float(MAP_HEIGHT) * CELL_SIZE
	var horizontal_center: Vector3 = Vector3(cell_center.x, floor_y + WALL_HEIGHT * 0.5, boundary_z)
	var vertical_center: Vector3 = Vector3(boundary_x, floor_y + WALL_HEIGHT * 0.5, cell_center.z)
	_add_box(
		_architecture,
		horizontal_center,
		Vector3(CELL_SIZE, WALL_HEIGHT, WALL_THICKNESS),
		_materials["wall"] as Material,
		body,
		"ExteriorCornerWall"
	)
	_add_box(
		_architecture,
		vertical_center,
		Vector3(WALL_THICKNESS, WALL_HEIGHT, CELL_SIZE),
		_materials["wall"] as Material,
		body,
		"ExteriorCornerWall"
	)


func _add_window_wall(
	column: int, row: int, floor_y: float, floor_index: int, body: StaticBody3D
) -> void:
	var horizontal: bool = column > 0 and column < MAP_WIDTH - 1
	var center: Vector3 = _cell_center(column, row, floor_y)
	if row == 0:
		center.z = ORIGIN_Z
	elif row == MAP_HEIGHT - 1:
		center.z = ORIGIN_Z + float(MAP_HEIGHT) * CELL_SIZE
	elif column == 0:
		center.x = ORIGIN_X
	else:
		center.x = ORIGIN_X + float(MAP_WIDTH) * CELL_SIZE
	var axis_vector: Vector3 = Vector3.RIGHT if horizontal else Vector3.BACK
	var wall_size: Vector3 = (
		Vector3(CELL_SIZE, WALL_HEIGHT, WALL_THICKNESS)
		if horizontal
		else Vector3(WALL_THICKNESS, WALL_HEIGHT, CELL_SIZE)
	)
	var window_width: float = 1.64
	var sill_y: float = 0.92
	var window_height: float = 1.35
	var window_top: float = sill_y + window_height
	var side_width: float = (CELL_SIZE - window_width) * 0.5
	_add_box(
		_architecture,
		center + Vector3(0.0, sill_y * 0.5, 0.0),
		Vector3(wall_size.x, sill_y, wall_size.z),
		_materials["brick"] as Material,
		body,
		"WindowSillWall"
	)
	_add_box(
		_architecture,
		center + Vector3(0.0, (window_top + WALL_HEIGHT) * 0.5, 0.0),
		Vector3(wall_size.x, WALL_HEIGHT - window_top, wall_size.z),
		_materials["wall"] as Material,
		body,
		"WindowHeaderWall"
	)
	for side: float in [-1.0, 1.0]:
		var offset: Vector3 = axis_vector * side * (window_width + side_width) * 0.5
		_add_box(
			_architecture,
			center + offset + Vector3(0.0, sill_y + window_height * 0.5, 0.0),
			(
				Vector3(side_width, window_height, WALL_THICKNESS)
				if horizontal
				else Vector3(WALL_THICKNESS, window_height, side_width)
			),
			_materials["wall"] as Material,
			body,
			"WindowJambWall"
		)
	var window_center: Vector3 = center + Vector3(0.0, sill_y + window_height * 0.5, 0.0)
	var is_escape_window: bool = (
		floor_index == 1 and row == MAP_HEIGHT - 1 and column == MAP_WIDTH - 2
	)
	if is_escape_window:
		var broken: Node3D = PropFactory.make_broken_window_frame(window_width, window_height)
		broken.name = "BrokenUpperHallWindow"
		broken.position = window_center
		if not horizontal:
			broken.rotation.y = PI * 0.5
		_props.add_child(broken)
	else:
		var grille: Node3D = PropFactory.make_window_grille(window_width, window_height)
		grille.name = "RainFacingBarredWindow"
		grille.position = window_center
		if not horizontal:
			grille.rotation.y = PI * 0.5
		_props.add_child(grille)
		var opening_size: Vector3 = (
			Vector3(window_width, window_height, 0.12)
			if horizontal
			else Vector3(0.12, window_height, window_width)
		)
		_add_collision_shape(body, window_center, opening_size)
	# Rain-darkened exterior brick returns keep every sightline enclosed.
	_add_box(
		_architecture,
		center + Vector3(0.0, 0.035, 0.0),
		Vector3(wall_size.x, 0.07, wall_size.z),
		_materials["brick"] as Material,
		null,
		"ExteriorWindowDrip"
	)


func _add_open_doorway(floor_map: Array[String], column: int, row: int, floor_y: float) -> void:
	var horizontal: bool = _wall_runs_x(floor_map, column, row)
	var center: Vector3 = _cell_center(column, row, floor_y)
	var frame: Node3D = PropFactory.make_door_assembly(1.75, 2.45, WALL_THICKNESS, 1.35)
	frame.name = "WideOpenDoorway"
	frame.position = center
	frame.position.y = floor_y
	if not horizontal:
		frame.rotation.y = PI * 0.5
	_props.add_child(frame)


func _wall_runs_x(floor_map: Array[String], column: int, row: int) -> bool:
	var left_wall: bool = column > 0 and floor_map[row].substr(column - 1, 1) == "#"
	var right_wall: bool = column < MAP_WIDTH - 1 and floor_map[row].substr(column + 1, 1) == "#"
	var north_wall: bool = row > 0 and floor_map[row - 1].substr(column, 1) == "#"
	var south_wall: bool = row < MAP_HEIGHT - 1 and floor_map[row + 1].substr(column, 1) == "#"
	return left_wall or right_wall or not (north_wall or south_wall)


func _build_floor_props(floor_map: Array[String], floor_index: int) -> void:
	var floor_y: float = float(floor_index) * FLOOR_HEIGHT
	for row_index: int in range(1, MAP_HEIGHT - 1):
		for column: int in range(1, MAP_WIDTH - 1):
			var symbol: String = floor_map[row_index].substr(column, 1)
			var center: Vector3 = _cell_center(column, row_index, floor_y)
			match symbol:
				"T":
					_add_prop(
						PropFactory.make_pyramid_tent(2.2, 2.2, 1.8, true, row_index * 17 + column),
						center,
						"FieldTriageTent"
					)
					var cot: Node3D = PropFactory.make_cell_bed()
					cot.name = "TentFoldingCot"
					cot.position = center
					cot.rotation.y = PI * 0.5
					cot.scale = Vector3(0.76, 0.76, 0.76)
					_props.add_child(cot)
					var medical_kit: Node3D = PropFactory.make_med_crate(0.46, 0.34, 0.32)
					medical_kit.name = "TentFirstAidKit"
					medical_kit.position = center + Vector3(0.0, 0.0, 0.70)
					_props.add_child(medical_kit)
				"R":
					_build_reception(center)
				"B":
					_build_bed_and_sink(center, row_index, column)
				"S":
					_add_prop(PropFactory.make_operating_table(), center, "SurgicalTable")
					_add_prop(PropFactory.make_surgical_lamp(3.55), center, "CeilingShadowlessLamp")
				"M":
					_build_morgue(center)
				"K":
					_add_prop(
						PropFactory.make_steam_boiler(0.88, 2.85),
						center + Vector3(0.0, -0.30, 0.0),
						"BoilerRoomSteamBoiler"
					)
				"C":
					_build_curator_desk(center, row_index)
				"X":
					_build_crate_or_electrical(center, floor_index, row_index)


func _build_reception(center: Vector3) -> void:
	var desk: Node3D = PropFactory.make_counter_segment(2.15, 0.82, 1.10)
	desk.name = "AdmissionsReceptionCounter"
	desk.position = center
	_props.add_child(desk)
	for monitor_x: float in [-0.56, 0.56]:
		var monitor: Node3D = PropFactory.make_crt_monitor()
		monitor.name = "ReceptionCRT"
		monitor.position = center + Vector3(monitor_x, 1.10, -0.08)
		_props.add_child(monitor)
	var sign: MeshInstance3D = _label_panel(
		"ST. JUDE ASYLUM — TRANSFER: MERCER DEPT. OF HEALTH", 2.2, 0.38, Color(0.14, 0.25, 0.22)
	)
	sign.position = center + Vector3(0.0, 2.2, -0.82)
	_details.add_child(sign)


func _build_bed_and_sink(center: Vector3, row: int, column: int) -> void:
	var bed: Node3D = PropFactory.make_cell_bed()
	bed.name = "CellCot_MattressAndPillow"
	bed.position = center + Vector3(-0.48, 0.0, 0.0)
	_props.add_child(bed)
	var sink: Node3D = PropFactory.make_sink_and_mirror()
	sink.name = "CellWallSink"
	sink.position = center + Vector3(0.76, 0.0, -0.62)
	_props.add_child(sink)
	if (row + column) % 2 == 0:
		var toilet: Node3D = PropFactory.make_stainless_toilet()
		toilet.name = "CellToilet"
		toilet.position = center + Vector3(0.76, 0.0, 0.65)
		_props.add_child(toilet)


func _build_morgue(center: Vector3) -> void:
	var cooler: Node3D = PropFactory.make_morgue_cooler_wall(2.15, 1.7)
	cooler.name = "MorgueRefrigeratedDrawerBank"
	cooler.position = center + Vector3(0.0, 0.0, -0.65)
	_props.add_child(cooler)
	var table: Node3D = PropFactory.make_autopsy_table()
	table.name = "StainlessSectionTable"
	table.position = center + Vector3(0.0, 0.0, 0.60)
	_props.add_child(table)


func _build_curator_desk(center: Vector3, row: int) -> void:
	var desk: Node3D = PropFactory.make_desk()
	desk.name = "DrRizorDesk" if row == 7 else "DrChenDesk"
	desk.position = center + Vector3(0.0, 0.0, 0.12)
	_props.add_child(desk)
	var monitor: Node3D = PropFactory.make_crt_monitor()
	monitor.name = "CuratorCRT"
	monitor.position = center + Vector3(0.0, 0.92, -0.10)
	_props.add_child(monitor)
	var chair: Node3D = PropFactory.make_leather_chair()
	chair.name = "CuratorChair"
	chair.position = center + Vector3(0.0, 0.0, 0.85)
	_props.add_child(chair)
	var office_sign: MeshInstance3D = _label_panel(
		"DR. RIZOR" if row == 7 else "DR. CHEN", 1.15, 0.24, Color(0.18, 0.28, 0.24)
	)
	office_sign.position = center + Vector3(0.0, 2.05, -0.82)
	_details.add_child(office_sign)


func _build_crate_or_electrical(center: Vector3, floor_index: int, row: int) -> void:
	if floor_index == 1 and row == 7:
		var panel: Node3D = PropFactory.make_emergency_electrical_panel()
		panel.name = "HIGH VOLTAGE OpenSwitchboard"
		panel.position = center + Vector3(0.0, 0.85, -0.74)
		_props.add_child(panel)
		var warning_sign: MeshInstance3D = _label_panel(
			"HIGH VOLTAGE", 1.2, 0.26, Color(0.74, 0.52, 0.13)
		)
		warning_sign.position = center + Vector3(0.0, 2.0, -0.48)
		_details.add_child(warning_sign)
		var puddle: MeshInstance3D = PropFactory.make_liquid_puddle(0.78, 0.56)
		puddle.name = "ElectrifiedLeakPuddle"
		puddle.position = center + Vector3(0.0, 0.012, 0.50)
		_details.add_child(puddle)
	else:
		var crate: Node3D = PropFactory.make_med_crate(1.35, 1.35, 1.20)
		crate.name = "Batch409B_ChemicalSupplyCrate"
		crate.position = center
		_props.add_child(crate)
		var label: MeshInstance3D = _label_panel("BATCH #409-B", 1.0, 0.20, Color(0.45, 0.18, 0.12))
		label.position = center + Vector3(0.0, 0.92, 0.66)
		_details.add_child(label)


func _build_staircase() -> void:
	var first_center: Vector3 = _cell_center(6, 10, 0.0)
	var stair_start_x: float = first_center.x - CELL_SIZE * 0.5
	var stair_z: float = first_center.z
	var stair_material: Material = Materials.brushed_steel()
	var step_mesh: BoxMesh = BoxMesh.new()
	step_mesh.size = Vector3(STAIR_GOING, STAIR_RISE, 0.96)
	for index: int in range(STAIR_RISERS):
		var tread: MeshInstance3D = MeshInstance3D.new()
		tread.name = "StairTread_%02d" % index
		tread.mesh = step_mesh
		tread.material_override = stair_material
		tread.position = Vector3(
			stair_start_x + STAIR_GOING * (float(index) + 0.5),
			STAIR_RISE * (float(index) + 0.5),
			stair_z
		)
		_architecture.add_child(tread)
		var collider: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = step_mesh.size
		collider.shape = shape
		collider.position = tread.position
		_collision_bodies[0].add_child(collider)
	for side: float in [-0.64, 0.64]:
		var start: Vector3 = Vector3(stair_start_x, 0.92, stair_z + side)
		var end: Vector3 = Vector3(
			stair_start_x + CELL_SIZE * 2.0, FLOOR_HEIGHT + 0.92, stair_z + side
		)
		_add_pipe(start, end, 0.035, Materials.brushed_steel(), "StairHandrail")


func _build_exterior_fence() -> void:
	var yard: MeshInstance3D = MeshInstance3D.new()
	yard.name = "RainSoakedCourtyardApron"
	var yard_mesh: BoxMesh = BoxMesh.new()
	yard_mesh.size = Vector3(54.0, 0.20, 44.0)
	yard.mesh = yard_mesh
	yard.material_override = Materials.wet_yard_concrete()
	yard.position = Vector3(0.0, -0.32, 0.0)
	_details.add_child(yard)
	var yard_body: StaticBody3D = StaticBody3D.new()
	yard_body.name = "CourtyardGroundCollision"
	_architecture.add_child(yard_body)
	_add_collision_shape(yard_body, yard.position, yard_mesh.size)
	var fence_material: Material = Materials.exposed_brick()
	var fence_body: StaticBody3D = StaticBody3D.new()
	fence_body.name = "CourtyardFenceCollision"
	_architecture.add_child(fence_body)
	for side: int in range(4):
		var center: Vector3
		var size: Vector3
		match side:
			0:
				center = Vector3(0.0, 3.0, -21.0)
				size = Vector3(54.0, 6.0, 0.38)
			1:
				center = Vector3(0.0, 3.0, 21.0)
				size = Vector3(54.0, 6.0, 0.38)
			2:
				center = Vector3(-26.8, 3.0, 0.0)
				size = Vector3(0.38, 6.0, 42.0)
			_:
				center = Vector3(26.8, 3.0, 0.0)
				size = Vector3(0.38, 6.0, 42.0)
		_add_box(_details, center, size, fence_material, fence_body, "SixMeterBrickPerimeterFence")
	_add_rain_region("CourtyardRain_North", Vector3(0.0, 7.5, -18.0), Vector3(26.0, 7.0, 2.5))
	_add_rain_region("CourtyardRain_South", Vector3(0.0, 7.5, 18.0), Vector3(26.0, 7.0, 2.5))
	_add_rain_region("CourtyardRain_West", Vector3(-23.0, 7.5, 0.0), Vector3(2.5, 7.0, 15.0))
	_add_rain_region("CourtyardRain_East", Vector3(23.0, 7.5, 0.0), Vector3(2.5, 7.0, 15.0))


func _add_rain_region(node_name: String, center: Vector3, extents: Vector3) -> void:
	var rain: GPUParticles3D = GPUParticles3D.new()
	rain.name = node_name
	rain.amount = 120
	rain.lifetime = 1.2
	rain.position = center
	rain.visibility_aabb = AABB(
		Vector3(-extents.x, -extents.y, -extents.z),
		Vector3(extents.x * 2.0, extents.y * 2.0 + 3.0, extents.z * 2.0)
	)
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = extents
	process.direction = Vector3.DOWN
	process.spread = 2.0
	process.initial_velocity_min = 10.0
	process.initial_velocity_max = 15.0
	process.gravity = Vector3(0.0, -0.8, 0.0)
	rain.process_material = process
	var drops: QuadMesh = QuadMesh.new()
	drops.size = Vector2(0.018, 0.40)
	var drop_material: StandardMaterial3D = StandardMaterial3D.new()
	drop_material.albedo_color = Color(0.52, 0.68, 0.78, 0.6)
	drop_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_material.roughness = 0.88
	drops.material = drop_material
	rain.draw_pass_1 = drops
	_details.add_child(rain)


func _build_graffiti() -> void:
	for floor_index: int in range(2):
		var floor_map: Array[String] = FLOOR_1_MAP if floor_index == 0 else FLOOR_2_MAP
		var floor_y: float = float(floor_index) * FLOOR_HEIGHT
		for row: int in range(1, MAP_HEIGHT - 1):
			for column: int in range(1, MAP_WIDTH - 1):
				if floor_map[row].substr(column, 1) != "#":
					continue
				for neighbor: Vector2i in [
					Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)
				]:
					var next_column: int = column + neighbor.x
					var next_row: int = row + neighbor.y
					if (
						floor_map[next_row].substr(next_column, 1)
						not in [".", "D", "P", "T", "R", "B", "S", "M", "K", "L", "C", "X"]
					):
						continue
					var decal: MeshInstance3D = PropFactory.make_graffiti_quad(
						GRAFFITI[(column + row + floor_index) % GRAFFITI.size()],
						0.86,
						0.34,
						2200 + row * 17 + column,
						false
					)
					var wall_center: Vector3 = _cell_center(column, row, floor_y)
					var open_center: Vector3 = _cell_center(next_column, next_row, floor_y)
					var toward_open: Vector3 = (open_center - wall_center).normalized()
					decal.position = (
						wall_center
						+ toward_open * (WALL_THICKNESS * 0.5 + 0.012)
						+ Vector3(0.0, 1.6, 0.0)
					)
					decal.basis = Basis.looking_at(-toward_open, Vector3.UP)
					_details.add_child(decal)


func _build_lights() -> void:
	for floor_index: int in range(2):
		var floor_map: Array[String] = FLOOR_1_MAP if floor_index == 0 else FLOOR_2_MAP
		var floor_y: float = float(floor_index) * FLOOR_HEIGHT
		for row: int in range(1, MAP_HEIGHT - 1):
			for column: int in range(1, MAP_WIDTH - 1):
				var symbol: String = floor_map[row].substr(column, 1)
				if symbol in ["#", "W", "L"]:
					continue
				var key_fixture: bool = symbol in ["B", "R", "S", "M", "K", "C", "X"]
				if not key_fixture and (row % 2 == 0 or column % 2 == 0):
					continue
				var center: Vector3 = _cell_center(column, row, floor_y)
				var fixture: Node3D = PropFactory.make_ceiling_fixture(1.15, 0.20)
				fixture.name = "CeilingMountedLightFixture"
				fixture.position = center + Vector3(0.0, 3.55, 0.0)
				_details.add_child(fixture)
				var light: OmniLight3D = OmniLight3D.new()
				light.name = "ReadableWarmFluorescentLight"
				light.position = center + Vector3(0.0, 3.34, 0.0)
				light.light_color = Color(0.88, 0.95, 0.89)
				light.light_energy = 1.25
				light.omni_range = 5.4
				_details.add_child(light)
	var stair_center: Vector3 = _cell_center(6, 10, FLOOR_HEIGHT)
	var stair_fixture: Node3D = PropFactory.make_ceiling_fixture(1.7, 0.24)
	stair_fixture.name = "StairwellCeilingFixture"
	stair_fixture.position = stair_center + Vector3(0.0, 3.55, 0.0)
	_details.add_child(stair_fixture)
	var stair_light: OmniLight3D = OmniLight3D.new()
	stair_light.name = "StairwellLandingLight"
	stair_light.position = stair_center + Vector3(0.0, 3.34, 0.0)
	stair_light.light_color = Color(0.90, 0.96, 0.91)
	stair_light.light_energy = 2.0
	stair_light.omni_range = 9.0
	_details.add_child(stair_light)


func _update_player_spawn() -> void:
	var player: Node3D = get_node_or_null("../Player") as Node3D
	if player == null:
		player = get_node_or_null("Player") as Node3D
	if player != null:
		player.position = _player_spawn


func _cell_center(column: int, row: int, floor_y: float) -> Vector3:
	return Vector3(
		ORIGIN_X + (float(column) + 0.5) * CELL_SIZE,
		floor_y,
		ORIGIN_Z + (float(row) + 0.5) * CELL_SIZE
	)


func _add_box(
	parent: Node3D,
	center: Vector3,
	size: Vector3,
	material: Material,
	collision_body: StaticBody3D,
	piece_name: String
) -> void:
	if size.x <= 0.001 or size.y <= 0.001 or size.z <= 0.001:
		return
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = piece_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = center
	parent.add_child(instance)
	if collision_body != null and build_collision:
		var collision: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		collision.position = center
		collision_body.add_child(collision)


func _add_collision_shape(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	if not build_collision:
		return
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.position = center
	body.add_child(collision)


func _add_prop(node: Node3D, position: Vector3, node_name: String) -> void:
	node.name = node_name
	node.position = position
	_props.add_child(node)


func _add_pipe(
	start: Vector3, end: Vector3, radius: float, material: Material, node_name: String
) -> void:
	var pipe: Node3D = PropFactory.make_pipe_run(PackedVector3Array([start, end]), radius, material)
	pipe.name = node_name
	_architecture.add_child(pipe)


func _label_panel(text: String, width: float, height: float, color: Color) -> MeshInstance3D:
	var panel: MeshInstance3D = MeshInstance3D.new()
	panel.name = "EnamelSign_" + text.replace(" ", "_")
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = Vector2(width, height)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = material
	panel.mesh = mesh
	var text_label: Label3D = Label3D.new()
	text_label.name = "SignLettering"
	text_label.text = text
	text_label.font_size = 30
	text_label.pixel_size = 0.004
	text_label.modulate = Color(0.88, 0.86, 0.72)
	text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text_label.position.z = 0.012
	panel.add_child(text_label)
	return panel
