@tool
extends Node3D

## Procedural first-level blockout and detail pass. The architectural shell is one
## CSGCombiner3D so its direct subtraction children create real doors, windows,
## and the exterior exit while the same node supplies static collision.

const Materials = preload("res://scripts/procedural_materials.gd")
const PropFactory = preload("res://scripts/prop_factory.gd")

const BUILDING_LENGTH: float = 40.0
const BUILDING_WIDTH: float = 16.0
const BUILDING_HALF_LENGTH: float = BUILDING_LENGTH * 0.5
const WALL_HEIGHT: float = 4.45
const UPPER_FLOOR_Y: float = 4.87
const UPPER_CEILING_Y: float = 9.53
const TOTAL_BUILDING_HEIGHT: float = 9.74
const CORRIDOR_HALF_WIDTH: float = 2.38
const SIDE_WALL_Z: float = BUILDING_WIDTH * 0.5 - 0.21
const ROOM_DOOR_CENTERS: Array[float] = [-10.0, -6.0, -2.0, 2.0, 6.0, 10.0, 14.0, 18.0]
const ROOM_DIVIDERS: Array[float] = [-12.0, -8.0, -4.0, 0.0, 4.0, 8.0, 12.0, 16.0]
const STORY_OFFSETS: Array[float] = [0.0, UPPER_FLOOR_Y]
const CORRIDOR_WALL_THICKNESS: float = 0.40
const EXTERIOR_WALL_THICKNESS: float = 0.42
const ROOM_PARTITION_THICKNESS: float = 0.34
const ROOM_PARTITION_CENTER_Z: float = (SIDE_WALL_Z + CORRIDOR_HALF_WIDTH) * 0.5
const ROOM_PARTITION_SPAN: float = SIDE_WALL_Z - CORRIDOR_HALF_WIDTH + 0.40
const CELL_DOOR_WIDTH: float = 1.52
const CELL_DOOR_HEIGHT: float = 2.66
const WINDOW_WIDTH: float = 2.42
const WINDOW_HEIGHT: float = 1.54
const WINDOW_CENTER_Y: float = 3.08
const LOBBY_WINDOW_CENTERS: Array[float] = [-18.0, -14.0]
const FOYER_CENTER_X: float = -16.0
const FOYER_LENGTH: float = 7.70
const FOYER_CLEAR_WIDTH: float = BUILDING_WIDTH + 0.40
const STAIR_BOTTOM_X: float = -19.15
const STAIR_TOP_X: float = -12.05
const STAIR_CENTER_Z: float = 0.0
const STAIR_WIDTH: float = 2.18
const STAIR_STEP_COUNT: int = 25
const YARD_START_X: float = BUILDING_HALF_LENGTH
const YARD_END_X: float = 36.0
const YARD_LENGTH: float = YARD_END_X - YARD_START_X
const YARD_CENTER_X: float = (YARD_START_X + YARD_END_X) * 0.5

@export var build_on_ready: bool = true
@export var build_collision: bool = true

var _generated_root: Node3D
var _flicker_lamp: OmniLight3D
var _flicker_clock: float = 0.0
var _flicker_remaining: float = 0.0
var _next_flicker_at: float = 8.0
var _flicker_rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_flicker_rng.seed = 240617
	if build_on_ready:
		build_level()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _flicker_lamp == null:
		return
	if _flicker_remaining > 0.0:
		_flicker_remaining -= delta
		_flicker_lamp.light_energy = _flicker_rng.randf_range(0.06, 0.42)
		if _flicker_remaining <= 0.0:
			_flicker_lamp.light_energy = 0.96
		return
	_flicker_clock += delta
	if _flicker_clock >= _next_flicker_at:
		_flicker_clock = 0.0
		_next_flicker_at = _flicker_rng.randf_range(5.0, 13.0)
		_flicker_remaining = _flicker_rng.randf_range(0.16, 0.42)


func build_level() -> void:
	var previous: Node = get_node_or_null("GeneratedAsylum")
	if previous != null:
		remove_child(previous)
		previous.free()
	_generated_root = Node3D.new()
	_generated_root.name = "GeneratedAsylum"
	add_child(_generated_root)
	_flicker_lamp = null

	_build_csg_shell()
	_build_floor_surfaces()
	_build_architecture_trim()
	_build_staircase()
	_build_doorways_and_windows()
	_build_engineering_networks()
	_build_room_dressing()
	_build_wear_and_decals()
	_build_lighting()
	_build_night_courtyard()


func _build_csg_shell() -> void:
	var shell: CSGCombiner3D = CSGCombiner3D.new()
	shell.name = "CSG_StJude_TwoStorey_SubtractiveArchitecture"
	shell.use_collision = build_collision
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var concrete: Material = Materials.cracked_concrete()
	var floor_core: Material = Materials.damp_floor_material()
	var upper_slab_y: float = UPPER_FLOOR_Y - 0.21
	var ceiling_slab_y: float = UPPER_CEILING_Y

	_add_csg_box(
		shell,
		Vector3(BUILDING_LENGTH + 0.55, 0.46, BUILDING_WIDTH + 0.35),
		Vector3(0.0, -0.23, 0.0),
		floor_core
	)
	_add_csg_box(
		shell,
		Vector3(BUILDING_LENGTH + 0.55, 0.42, BUILDING_WIDTH + 0.35),
		Vector3(0.0, upper_slab_y, 0.0),
		concrete
	)
	_add_csg_box(
		shell,
		Vector3(BUILDING_LENGTH + 0.55, 0.42, BUILDING_WIDTH + 0.35),
		Vector3(0.0, ceiling_slab_y, 0.0),
		concrete
	)

	for floor_y: float in STORY_OFFSETS:
		var wall_center_y: float = floor_y + WALL_HEIGHT * 0.5
		for side: float in [-1.0, 1.0]:
			_add_csg_box(
				shell,
				Vector3(BUILDING_LENGTH + 0.50, WALL_HEIGHT, EXTERIOR_WALL_THICKNESS),
				Vector3(0.0, wall_center_y, side * SIDE_WALL_Z),
				concrete
			)
			_add_csg_box(
				shell,
				Vector3(BUILDING_LENGTH, WALL_HEIGHT, CORRIDOR_WALL_THICKNESS),
				Vector3(0.0, wall_center_y, side * CORRIDOR_HALF_WIDTH),
				concrete
			)
			_add_csg_box(
				shell,
				Vector3(ROOM_PARTITION_THICKNESS, WALL_HEIGHT, ROOM_PARTITION_SPAN),
				Vector3(ROOM_DIVIDERS[0], wall_center_y, side * ROOM_PARTITION_CENTER_Z),
				concrete
			)
			for divider_index: int in range(1, ROOM_DIVIDERS.size()):
				_add_csg_box(
					shell,
					Vector3(ROOM_PARTITION_THICKNESS, WALL_HEIGHT, ROOM_PARTITION_SPAN),
					Vector3(
						ROOM_DIVIDERS[divider_index], wall_center_y, side * ROOM_PARTITION_CENTER_Z
					),
					concrete
				)
		_add_csg_box(
			shell,
			Vector3(EXTERIOR_WALL_THICKNESS, WALL_HEIGHT, BUILDING_WIDTH),
			Vector3(-BUILDING_HALF_LENGTH + EXTERIOR_WALL_THICKNESS * 0.5, wall_center_y, 0.0),
			concrete
		)
		_add_csg_box(
			shell,
			Vector3(EXTERIOR_WALL_THICKNESS, WALL_HEIGHT, BUILDING_WIDTH),
			Vector3(BUILDING_HALF_LENGTH - EXTERIOR_WALL_THICKNESS * 0.5, wall_center_y, 0.0),
			concrete
		)

		for door_x: float in ROOM_DOOR_CENTERS:
			for side: float in [-1.0, 1.0]:
				_add_csg_box(
					shell,
					Vector3(
						CELL_DOOR_WIDTH + 0.20,
						CELL_DOOR_HEIGHT + 0.16,
						CORRIDOR_WALL_THICKNESS + 0.80
					),
					Vector3(door_x, floor_y + CELL_DOOR_HEIGHT * 0.5, side * CORRIDOR_HALF_WIDTH),
					concrete,
					CSGShape3D.OPERATION_SUBTRACTION
				)
		for window_x: float in ROOM_DOOR_CENTERS + LOBBY_WINDOW_CENTERS:
			for side: float in [-1.0, 1.0]:
				_add_csg_box(
					shell,
					Vector3(WINDOW_WIDTH + 0.38, WINDOW_HEIGHT, EXTERIOR_WALL_THICKNESS + 0.60),
					Vector3(window_x, floor_y + WINDOW_CENTER_Y, side * SIDE_WALL_Z),
					concrete,
					CSGShape3D.OPERATION_SUBTRACTION
				)

		# Both corridor partitions open into the double-height intake lobby.
		for side: float in [-1.0, 1.0]:
			_add_csg_box(
				shell,
				Vector3(FOYER_LENGTH, WALL_HEIGHT + 0.12, CORRIDOR_WALL_THICKNESS + 0.80),
				Vector3(FOYER_CENTER_X, wall_center_y, side * CORRIDOR_HALF_WIDTH),
				concrete,
				CSGShape3D.OPERATION_SUBTRACTION
			)

	# Remove the upper slab above admissions; the stair run rises through this opening.
	_add_csg_box(
		shell,
		Vector3(FOYER_LENGTH, 0.76, FOYER_CLEAR_WIDTH),
		Vector3(FOYER_CENTER_X, upper_slab_y, 0.0),
		concrete,
		CSGShape3D.OPERATION_SUBTRACTION
	)

	# West-end intake slit and east-end egress cuts. The lower egress is subsequently welded shut.
	_add_csg_box(
		shell,
		Vector3(EXTERIOR_WALL_THICKNESS + 0.60, 2.15, 2.70),
		Vector3(-BUILDING_HALF_LENGTH + EXTERIOR_WALL_THICKNESS * 0.5, 1.08, 0.0),
		concrete,
		CSGShape3D.OPERATION_SUBTRACTION
	)
	_add_csg_box(
		shell,
		Vector3(EXTERIOR_WALL_THICKNESS + 0.60, 3.06, 2.70),
		Vector3(BUILDING_HALF_LENGTH - EXTERIOR_WALL_THICKNESS * 0.5, 1.53, 0.0),
		concrete,
		CSGShape3D.OPERATION_SUBTRACTION
	)
	_add_csg_box(
		shell,
		Vector3(EXTERIOR_WALL_THICKNESS + 0.60, 2.10, 3.16),
		Vector3(BUILDING_HALF_LENGTH - EXTERIOR_WALL_THICKNESS * 0.5, UPPER_FLOOR_Y + 3.22, 0.0),
		concrete,
		CSGShape3D.OPERATION_SUBTRACTION
	)

	# Rain court foundations and retaining walls remain part of the same collidable shell.
	_add_csg_box(
		shell,
		Vector3(YARD_LENGTH + 0.55, 0.46, BUILDING_WIDTH + 0.35),
		Vector3(YARD_CENTER_X, -0.23, 0.0),
		floor_core
	)
	_add_csg_box(
		shell, Vector3(YARD_LENGTH, 3.75, 0.36), Vector3(YARD_CENTER_X, 1.875, -7.80), concrete
	)
	_add_csg_box(
		shell, Vector3(YARD_LENGTH, 3.75, 0.36), Vector3(YARD_CENTER_X, 1.875, 7.80), concrete
	)
	_add_csg_box(
		shell, Vector3(0.40, 3.75, BUILDING_WIDTH), Vector3(YARD_END_X, 1.875, 0.0), concrete
	)
	_generated_root.add_child(shell)


func _add_csg_box(
	parent: CSGCombiner3D,
	size: Vector3,
	position: Vector3,
	material: Material,
	operation: int = CSGShape3D.OPERATION_UNION
) -> void:
	var box: CSGBox3D = CSGBox3D.new()
	box.size = size
	box.position = position
	box.material = material
	box.operation = operation
	parent.add_child(box)


func _build_floor_surfaces() -> void:
	var tile_material: StandardMaterial3D = Materials.dirty_tile()
	tile_material.vertex_color_use_as_albedo = true
	_add_mesh(
		_generated_root,
		PropFactory.make_tile_grid(Vector2(BUILDING_LENGTH, 4.30), 0.84, 701),
		tile_material,
		Vector3(0.0, 0.012, 0.0),
		"GroundFloorCorridorTileField"
	)
	for side: float in [-1.0, 1.0]:
		_add_mesh(
			_generated_root,
			PropFactory.make_tile_grid(
				Vector2(BUILDING_LENGTH, 5.12), 0.84, 709 + int(side * 10.0)
			),
			tile_material,
			Vector3(0.0, 0.013, side * ROOM_PARTITION_CENTER_Z),
			"GroundFloorCellTileField"
		)

	var upper_start_x: float = FOYER_CENTER_X + FOYER_LENGTH * 0.5
	var upper_length: float = BUILDING_HALF_LENGTH - upper_start_x
	var upper_center_x: float = (upper_start_x + BUILDING_HALF_LENGTH) * 0.5
	_add_mesh(
		_generated_root,
		PropFactory.make_tile_grid(Vector2(upper_length, 4.30), 0.84, 811),
		tile_material,
		Vector3(upper_center_x, UPPER_FLOOR_Y + 0.012, 0.0),
		"UpperFloorCorridorTileField"
	)
	for side: float in [-1.0, 1.0]:
		_add_mesh(
			_generated_root,
			PropFactory.make_tile_grid(Vector2(upper_length, 5.12), 0.84, 821 + int(side * 10.0)),
			tile_material,
			Vector3(upper_center_x, UPPER_FLOOR_Y + 0.013, side * ROOM_PARTITION_CENTER_Z),
			"UpperFloorCellTileField"
		)
	_add_mesh(
		_generated_root,
		PropFactory.make_tile_grid(Vector2(YARD_LENGTH, BUILDING_WIDTH - 0.50), 1.16, 809),
		tile_material,
		Vector3(YARD_CENTER_X, 0.014, 0.0),
		"RainCourtCrackedPaving"
	)

	for floor_y: float in STORY_OFFSETS:
		for door_x: float in ROOM_DOOR_CENTERS:
			for side: float in [-1.0, 1.0]:
				PropFactory.box_piece(
					_generated_root,
					Vector3(CELL_DOOR_WIDTH + 0.14, 0.035, 0.38),
					Vector3(door_x, floor_y + 0.038, side * CORRIDOR_HALF_WIDTH),
					Materials.rusted_metal(),
					Vector3.ZERO,
					false,
					"RecessedCellDoorThreshold"
				)
		for drain_x: float in [-8.0, 0.0, 8.0, 16.0]:
			var drain: Node3D = PropFactory.make_vent_grille(0.82, 0.12)
			drain.name = "CorridorFloorDrainGrille"
			drain.position = Vector3(drain_x, floor_y + 0.025, 0.0)
			drain.rotation.x = PI * 0.5
			_generated_root.add_child(drain)


func _build_architecture_trim() -> void:
	var paint: Material = Materials.chipped_paint()
	var concrete: Material = Materials.exposed_plaster()
	var rust: Material = Materials.rusted_metal()
	var room_start_x: float = FOYER_CENTER_X + FOYER_LENGTH * 0.5
	var room_end_x: float = BUILDING_HALF_LENGTH - 0.20
	var door_clearance: float = CELL_DOOR_WIDTH * 0.5 + 0.28

	for floor_y: float in STORY_OFFSETS:
		for side: float in [-1.0, 1.0]:
			var corridor_face_z: float = side * (CORRIDOR_HALF_WIDTH - 0.22)
			var cursor: float = room_start_x
			for door_x: float in ROOM_DOOR_CENTERS:
				var gap_start: float = door_x - door_clearance
				if gap_start > cursor + 0.12:
					_add_trim_segment(
						_generated_root,
						cursor,
						gap_start,
						corridor_face_z,
						floor_y + 0.15,
						0.16,
						0.18,
						paint,
						"LimestoneCellHallSkirting"
					)
					_add_trim_segment(
						_generated_root,
						cursor,
						gap_start,
						corridor_face_z,
						floor_y + 0.27,
						0.035,
						0.20,
						rust,
						"SkirtingRustReveal"
					)
				cursor = door_x + door_clearance
			if room_end_x > cursor + 0.12:
				_add_trim_segment(
					_generated_root,
					cursor,
					room_end_x,
					corridor_face_z,
					floor_y + 0.15,
					0.16,
					0.18,
					paint,
					"LimestoneCellHallSkirting"
				)
				_add_trim_segment(
					_generated_root,
					cursor,
					room_end_x,
					corridor_face_z,
					floor_y + 0.27,
					0.035,
					0.20,
					rust,
					"SkirtingRustReveal"
				)

			PropFactory.box_piece(
				_generated_root,
				Vector3(room_end_x - room_start_x, 0.11, 0.17),
				Vector3(
					(room_start_x + room_end_x) * 0.5, floor_y + WALL_HEIGHT - 0.36, corridor_face_z
				),
				paint,
				Vector3.ZERO,
				false,
				"RaisedCorridorCrownMoulding"
			)
			PropFactory.box_piece(
				_generated_root,
				Vector3(room_end_x - room_start_x, 0.045, 0.12),
				Vector3(
					(room_start_x + room_end_x) * 0.5, floor_y + WALL_HEIGHT - 0.54, corridor_face_z
				),
				rust,
				Vector3.ZERO,
				false,
				"CrownMouldingShadowReveal"
			)

			var exterior_face_z: float = side * (SIDE_WALL_Z - 0.28)
			for window_x: float in ROOM_DOOR_CENTERS + LOBBY_WINDOW_CENTERS:
				PropFactory.box_piece(
					_generated_root,
					Vector3(WINDOW_WIDTH + 0.26, 0.13, 0.28),
					Vector3(
						window_x,
						floor_y + WINDOW_CENTER_Y - WINDOW_HEIGHT * 0.5 - 0.12,
						exterior_face_z
					),
					paint,
					Vector3.ZERO,
					false,
					"HeavyWindowStoneSill"
				)
				PropFactory.box_piece(
					_generated_root,
					Vector3(WINDOW_WIDTH + 0.26, 0.11, 0.28),
					Vector3(
						window_x,
						floor_y + WINDOW_CENTER_Y + WINDOW_HEIGHT * 0.5 + 0.12,
						exterior_face_z
					),
					paint,
					Vector3.ZERO,
					false,
					"WornWindowLintel"
				)
				for jamb_offset: float in [-1.0, 1.0]:
					PropFactory.box_piece(
						_generated_root,
						Vector3(0.12, WINDOW_HEIGHT + 0.24, 0.25),
						Vector3(
							window_x + jamb_offset * (WINDOW_WIDTH * 0.5 + 0.10),
							floor_y + WINDOW_CENTER_Y,
							exterior_face_z
						),
						paint,
						Vector3.ZERO,
						false,
						"RustedWindowRevealPilaster"
					)

			for divider_x: float in ROOM_DIVIDERS:
				PropFactory.box_piece(
					_generated_root,
					Vector3(ROOM_PARTITION_THICKNESS + 0.08, 2.40, 0.20),
					Vector3(divider_x, floor_y + 1.24, side * ROOM_PARTITION_CENTER_Z),
					paint,
					Vector3.ZERO,
					false,
					"CellDividerCornerGuard"
				)

		for arch_x: float in [-8.0, -4.0, 0.0, 4.0, 8.0, 12.0, 16.0]:
			var arch: Node3D = PropFactory.make_corridor_arch(
				4.42, floor_y + 0.58, 3.34, arch_x, concrete
			)
			_generated_root.add_child(arch)
		for beam_x: float in [-11.8, -7.8, -3.8, 0.2, 4.2, 8.2, 12.2, 16.2, 19.4]:
			PropFactory.box_piece(
				_generated_root,
				Vector3(0.28, 0.34, 4.48),
				Vector3(beam_x, floor_y + WALL_HEIGHT - 0.20, 0.0),
				concrete,
				Vector3.ZERO,
				false,
				"ExposedCorridorCeilingCrossBeam"
			)
		for ceiling_x: float in [-8.0, 0.0, 8.0, 16.0]:
			for side: float in [-1.0, 1.0]:
				var vent: Node3D = PropFactory.make_ventilation_box()
				vent.position = Vector3(ceiling_x, floor_y + WALL_HEIGHT - 0.30, side * 0.82)
				_generated_root.add_child(vent)


func _add_trim_segment(
	parent: Node3D,
	start_x: float,
	end_x: float,
	wall_z: float,
	y: float,
	height: float,
	depth: float,
	material: Material,
	piece_name: String
) -> void:
	if end_x - start_x < 0.12:
		return
	PropFactory.box_piece(
		parent,
		Vector3(end_x - start_x, height, depth),
		Vector3((start_x + end_x) * 0.5, y, wall_z),
		material,
		Vector3.ZERO,
		false,
		piece_name
	)


func _build_doorways_and_windows() -> void:
	for story_index: int in range(STORY_OFFSETS.size()):
		var floor_y: float = STORY_OFFSETS[story_index]
		for side_index: int in range(2):
			var side: float = -1.0 if side_index == 0 else 1.0
			for door_index: int in range(ROOM_DOOR_CENTERS.size()):
				var door_x: float = ROOM_DOOR_CENTERS[door_index]
				var door_is_open: bool = (door_index + side_index + story_index) % 3 != 0
				var open_angle: float = 0.0
				if door_is_open:
					open_angle = -side * (0.72 + float((door_index + story_index) % 3) * 0.12)
				var cell_door: Node3D = PropFactory.make_cell_door(
					CELL_DOOR_WIDTH, CELL_DOOR_HEIGHT, open_angle
				)
				cell_door.position = Vector3(door_x, floor_y, side * CORRIDOR_HALF_WIDTH)
				_generated_root.add_child(cell_door)

				var cell_number: int = story_index * 16 + side_index * 8 + door_index + 1
				var room_code: String = "CELL %02d" % [cell_number]
				if story_index == 1 and is_equal_approx(door_x, -10.0) and side < 0.0:
					room_code = "DR. RIZOR"
				elif story_index == 1 and is_equal_approx(door_x, -6.0) and side > 0.0:
					room_code = "DR. CHEN"
				elif story_index == 1 and is_equal_approx(door_x, 2.0) and side < 0.0:
					room_code = "PHARMACY"
				elif story_index == 1 and is_equal_approx(door_x, 2.0) and side > 0.0:
					room_code = "RECORDS"
				var sign_yaw: float = 0.0 if side < 0.0 else PI
				_add_sign_panel(
					room_code,
					Vector3(door_x, floor_y + 2.98, side * (CORRIDOR_HALF_WIDTH - 0.21)),
					sign_yaw,
					1.74,
					0.34,
					Materials.dark_steel(),
					Color(0.76, 0.78, 0.68, 0.98),
					0.0031,
					23
				)

		for window_x: float in ROOM_DOOR_CENTERS + LOBBY_WINDOW_CENTERS:
			for side: float in [-1.0, 1.0]:
				var grille: Node3D = PropFactory.make_window_grille(
					WINDOW_WIDTH, WINDOW_HEIGHT - 0.12
				)
				grille.position = Vector3(
					window_x, floor_y + WINDOW_CENTER_Y, side * (SIDE_WALL_Z - 0.17)
				)
				if side > 0.0:
					grille.rotation.y = PI
				_generated_root.add_child(grille)

	# The intake plaque is a physical enamel sign; its text faces east into the lobby.
	_add_sign_panel(
		"ST. JUDE ASYLUM —\nTRANSFER: MERCER DEPT. OF HEALTH",
		Vector3(-BUILDING_HALF_LENGTH + EXTERIOR_WALL_THICKNESS + 0.06, 3.66, 0.0),
		PI * 0.5,
		6.10,
		0.86,
		Materials.dark_steel(),
		Color(0.79, 0.82, 0.72, 1.0),
		0.0030,
		28
	)
	_add_welded_exit_barrier()

	var exit_notice_yaw: float = -PI * 0.5
	_add_sign_panel(
		"EXIT — WELDED SHUT",
		Vector3(BUILDING_HALF_LENGTH - EXTERIOR_WALL_THICKNESS - 0.06, 3.42, 0.0),
		exit_notice_yaw,
		2.82,
		0.44,
		Materials.emergency_glow(),
		Color(1.0, 0.83, 0.67, 1.0),
		0.0036,
		27
	)

	# Broken upper egress looks down onto a rain-polished metal canopy and court.
	var broken_window: Node3D = PropFactory.make_broken_window_frame(3.16, 2.10)
	broken_window.name = "UpperEastBrokenWindowToRainCourt"
	broken_window.position = Vector3(
		BUILDING_HALF_LENGTH - EXTERIOR_WALL_THICKNESS - 0.05, UPPER_FLOOR_Y + 3.22, 0.0
	)
	broken_window.rotation.y = -PI * 0.5
	_generated_root.add_child(broken_window)
	var canopy: Node3D = PropFactory.make_service_awning(4.0, 2.35)
	canopy.name = "RainBeatenCanopyBelowBrokenUpperWindow"
	canopy.position = Vector3(BUILDING_HALF_LENGTH + 1.42, UPPER_FLOOR_Y + 2.30, 0.0)
	canopy.rotation.y = PI * 0.5
	_generated_root.add_child(canopy)


func _add_welded_exit_barrier() -> void:
	var barrier: Node3D = Node3D.new()
	barrier.name = "CourtyardExitWeldedSteelBarricade"
	var wall_x: float = BUILDING_HALF_LENGTH - EXTERIOR_WALL_THICKNESS - 0.10
	var steel: Material = Materials.brushed_steel()
	var dark: Material = Materials.dark_steel()
	var opening_width: float = 2.58
	var opening_height: float = 2.88

	for z_side: float in [-1.0, 1.0]:
		PropFactory.box_piece(
			barrier,
			Vector3(0.18, opening_height, 0.18),
			Vector3(wall_x, opening_height * 0.5, z_side * (opening_width * 0.5 - 0.08)),
			dark,
			Vector3.ZERO,
			false,
			"WeldedExitJambReinforcement"
		)
		PropFactory.box_piece(
			barrier,
			Vector3(0.24, 0.10, 0.24),
			Vector3(wall_x, opening_height + 0.04, z_side * (opening_width * 0.5 - 0.08)),
			steel,
			Vector3.ZERO,
			false,
			"ExitFrameRivetPlate"
		)

	for beam_y: float in [0.56, 1.34, 2.12, 2.76]:
		PropFactory.box_piece(
			barrier,
			Vector3(0.17, 0.16, opening_width),
			Vector3(wall_x, beam_y, 0.0),
			steel,
			Vector3.ZERO,
			false,
			"WeldedIBeamCrossbar"
		)
		PropFactory.box_piece(
			barrier,
			Vector3(0.20, 0.035, opening_width + 0.06),
			Vector3(wall_x, beam_y + 0.085, 0.0),
			dark,
			Vector3.ZERO,
			false,
			"BeamWeldedFlange"
		)
	for z_position: float in [-0.82, 0.0, 0.82]:
		PropFactory.box_piece(
			barrier,
			Vector3(0.16, opening_height, 0.15),
			Vector3(wall_x, opening_height * 0.5, z_position),
			steel,
			Vector3.ZERO,
			false,
			"WeldedVerticalRebar"
		)
	for diagonal_sign: float in [-1.0, 1.0]:
		var diagonal_length: float = Vector2(opening_height - 0.28, opening_width - 0.20).length()
		var diagonal_angle: float = atan2(
			-(opening_height - 0.28), diagonal_sign * (opening_width - 0.20)
		)
		PropFactory.box_piece(
			barrier,
			Vector3(0.22, 0.22, diagonal_length),
			Vector3(wall_x - 0.025, opening_height * 0.5, 0.0),
			steel,
			Vector3(diagonal_angle, 0.0, 0.0),
			false,
			"CrossWeldedSteelBrace"
		)
	_generated_root.add_child(barrier)

	var collision_body: StaticBody3D = StaticBody3D.new()
	collision_body.name = "SealedExitBarrierCollision"
	_add_collision_shape(
		collision_body,
		Vector3(0.30, opening_height, opening_width),
		Vector3(wall_x, opening_height * 0.5, 0.0),
		Vector3.ZERO
	)
	_generated_root.add_child(collision_body)

	_add_spark_emitter(Vector3(wall_x - 0.18, 1.36, -0.80), Vector3(0.45, 0.8, 0.1))
	_add_spark_emitter(Vector3(wall_x - 0.18, 2.13, 0.68), Vector3(-0.30, 0.7, -0.4))
	_add_spark_emitter(Vector3(wall_x - 0.18, 0.57, 0.15), Vector3(0.10, 0.95, 0.25))


func _add_spark_emitter(position: Vector3, direction: Vector3) -> void:
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	process.direction = direction.normalized()
	process.spread = 48.0
	process.initial_velocity_min = 0.7
	process.initial_velocity_max = 2.8
	process.gravity = Vector3(0.0, -4.5, 0.0)
	process.scale_min = 0.55
	process.scale_max = 1.25
	process.color = Color(1.0, 0.58, 0.19, 0.95)

	var spark_material: StandardMaterial3D = StandardMaterial3D.new()
	spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_material.albedo_color = Color(1.0, 0.63, 0.24, 1.0)
	spark_material.emission_enabled = true
	spark_material.emission = Color(1.0, 0.38, 0.09, 1.0)
	spark_material.emission_energy_multiplier = 3.2
	var spark_mesh: QuadMesh = QuadMesh.new()
	spark_mesh.size = Vector2(0.018, 0.16)
	spark_mesh.material = spark_material

	var sparks: GPUParticles3D = GPUParticles3D.new()
	sparks.name = "LiveWeldSparkParticles"
	sparks.amount = 28
	sparks.lifetime = 0.42
	sparks.explosiveness = 0.22
	sparks.emitting = true
	sparks.position = position
	sparks.visibility_aabb = AABB(Vector3(-1.5, -1.5, -1.5), Vector3(3.0, 3.0, 3.0))
	sparks.process_material = process
	sparks.draw_pass_1 = spark_mesh
	_generated_root.add_child(sparks)


func _add_collision_shape(
	body: StaticBody3D, size: Vector3, position: Vector3, rotation: Vector3
) -> void:
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.position = position
	collision.rotation = rotation
	body.add_child(collision)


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
		_generated_root,
		Vector3(width, height, 0.085),
		position,
		panel_material,
		Vector3(0.0, yaw, 0.0),
		false,
		"EnamelSignBacking"
	)
	for side_x: float in [-1.0, 1.0]:
		for side_y: float in [-1.0, 1.0]:
			var rivet: MeshInstance3D = MeshInstance3D.new()
			rivet.name = "SignPlateRivet"
			rivet.mesh = SphereMesh.new()
			rivet.scale = Vector3(0.022, 0.022, 0.012)
			rivet.material_override = Materials.brushed_steel()
			var rivet_offset: Vector3 = Vector3(
				side_x * (width * 0.5 - 0.07), side_y * (height * 0.5 - 0.06), 0.0
			)
			rivet.position = position + rivet_offset.rotated(Vector3.UP, yaw) + front * 0.052
			rivet.rotation.y = yaw
			_generated_root.add_child(rivet)
	_add_label(text_value, position + front * 0.052, yaw, text_color, pixel_size, font_size)


func _add_label(
	text_value: String,
	position: Vector3,
	yaw: float,
	color: Color,
	pixel_size: float,
	font_size: int = 26
) -> void:
	var label: Label3D = Label3D.new()
	label.name = "PlaqueText_FrontFacingUnmirrored"
	label.text = text_value
	label.position = position
	label.rotation.y = yaw
	label.pixel_size = pixel_size
	label.font_size = font_size
	label.modulate = color
	label.outline_size = 3
	label.outline_modulate = Color(0.035, 0.045, 0.042, 0.98)
	label.shaded = false
	label.double_sided = false
	label.no_depth_test = false
	_generated_root.add_child(label)


func _build_staircase() -> void:
	var stair_root: Node3D = Node3D.new()
	stair_root.name = "BroadConcreteIntakeStaircaseToUpperWard"
	var concrete: Material = Materials.cracked_concrete()
	var nosing_material: Material = Materials.rusted_metal()
	var step_run: float = (STAIR_TOP_X - STAIR_BOTTOM_X) / float(STAIR_STEP_COUNT)
	var step_rise: float = UPPER_FLOOR_Y / float(STAIR_STEP_COUNT)
	var step_mesh_root: Node3D = Node3D.new()
	step_mesh_root.name = "TreadRisersAndSteelNosings"
	stair_root.add_child(step_mesh_root)

	for step_index: int in range(STAIR_STEP_COUNT):
		var top_y: float = float(step_index + 1) * step_rise
		var step_center_x: float = STAIR_BOTTOM_X + (float(step_index) + 0.5) * step_run
		var step_front_x: float = STAIR_BOTTOM_X + float(step_index + 1) * step_run
		PropFactory.box_piece(
			step_mesh_root,
			Vector3(step_run + 0.035, 0.13, STAIR_WIDTH),
			Vector3(step_center_x, top_y - 0.065, STAIR_CENTER_Z),
			concrete,
			Vector3.ZERO,
			false,
			"CastConcreteStairTread"
		)
		PropFactory.box_piece(
			step_mesh_root,
			Vector3(0.075, step_rise, STAIR_WIDTH - 0.04),
			Vector3(step_front_x - 0.018, top_y - step_rise * 0.5, STAIR_CENTER_Z),
			concrete,
			Vector3.ZERO,
			false,
			"ChippedConcreteStairRiser"
		)
		PropFactory.box_piece(
			step_mesh_root,
			Vector3(0.035, 0.022, STAIR_WIDTH - 0.08),
			Vector3(step_front_x - 0.045, top_y - 0.008, STAIR_CENTER_Z),
			nosing_material,
			Vector3.ZERO,
			false,
			"WornBrassAntiSlipNosing"
		)
	PropFactory.combine_mesh_children(step_mesh_root)

	# The continuous slope lets CharacterBody3D climb while the cast treads read as steps.
	var stair_collision_body: StaticBody3D = StaticBody3D.new()
	stair_collision_body.name = "ContinuousStairSlopeCollision"
	var ramp_shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	var stair_half_width: float = STAIR_WIDTH * 0.5
	ramp_shape.points = PackedVector3Array(
		[
			Vector3(STAIR_BOTTOM_X, 0.0, STAIR_CENTER_Z - stair_half_width),
			Vector3(STAIR_BOTTOM_X, 0.0, STAIR_CENTER_Z + stair_half_width),
			Vector3(STAIR_TOP_X, 0.0, STAIR_CENTER_Z - stair_half_width),
			Vector3(STAIR_TOP_X, 0.0, STAIR_CENTER_Z + stair_half_width),
			Vector3(STAIR_TOP_X, UPPER_FLOOR_Y, STAIR_CENTER_Z - stair_half_width),
			Vector3(STAIR_TOP_X, UPPER_FLOOR_Y, STAIR_CENTER_Z + stair_half_width)
		]
	)
	var ramp_collision: CollisionShape3D = CollisionShape3D.new()
	ramp_collision.shape = ramp_shape
	stair_collision_body.add_child(ramp_collision)
	_generated_root.add_child(stair_collision_body)

	var rails: Node3D = Node3D.new()
	rails.name = "BrushedSteelStairHandrailsAndBalusters"
	var rail_material: Material = Materials.brushed_steel()
	for side: float in [-1.0, 1.0]:
		var rail_z: float = STAIR_CENTER_Z + side * (STAIR_WIDTH * 0.5 + 0.08)
		var rail_points: PackedVector3Array = PackedVector3Array()
		var midrail_points: PackedVector3Array = PackedVector3Array()
		for rail_index: int in range(6):
			var fraction: float = float(rail_index) / 5.0
			var rail_x: float = lerpf(STAIR_BOTTOM_X, STAIR_TOP_X, fraction)
			var rail_y: float = lerpf(0.0, UPPER_FLOOR_Y, fraction)
			rail_points.append(Vector3(rail_x, rail_y + 0.94, rail_z))
			midrail_points.append(Vector3(rail_x, rail_y + 0.48, rail_z))
		var upper_rail: Node3D = PropFactory.make_pipe_run(rail_points, 0.048, rail_material)
		upper_rail.name = "ContinuousSlopedHandrail"
		rail.add_child(upper_rail)
		var lower_rail: Node3D = PropFactory.make_pipe_run(midrail_points, 0.032, rail_material)
		lower_rail.name = "LowerStairGuardRail"
		rails.add_child(lower_rail)
		for post_index: int in range(13):
			var fraction: float = float(post_index) / 12.0
			var post_x: float = lerpf(STAIR_BOTTOM_X + 0.18, STAIR_TOP_X - 0.18, fraction)
			var progress: float = (post_x - STAIR_BOTTOM_X) / (STAIR_TOP_X - STAIR_BOTTOM_X)
			var floor_at_post: float = UPPER_FLOOR_Y * progress
			var post: Node3D = PropFactory.make_pipe_run(
				PackedVector3Array(
					[
						Vector3(post_x, floor_at_post + 0.10, rail_z),
						Vector3(post_x, floor_at_post + 0.94, rail_z)
					]
				),
				0.021,
				rail_material
			)
			post.name = "StairRailingBaluster"
			rails.add_child(post)
		var stringer_points: PackedVector3Array = PackedVector3Array(
			[
				Vector3(STAIR_BOTTOM_X, 0.10, rail_z),
				Vector3(STAIR_TOP_X, UPPER_FLOOR_Y - 0.10, rail_z)
			]
		)
		var concrete_stringer: Node3D = PropFactory.make_pipe_run(stringer_points, 0.115, concrete)
		concrete_stringer.name = "ConcreteStairStringer"
		rails.add_child(concrete_stringer)
	_generated_root.add_child(rails)

	# Guard rails protect the two open edges of the upper foyer, leaving the stair mouth clear.
	for side: float in [-1.0, 1.0]:
		var segment_start_z: float = side * (STAIR_WIDTH * 0.5 + 0.12)
		var segment_end_z: float = side * (CORRIDOR_HALF_WIDTH - 0.14)
		for rail_height: float in [UPPER_FLOOR_Y + 0.48, UPPER_FLOOR_Y + 1.02]:
			var edge_rail: Node3D = PropFactory.make_pipe_run(
				PackedVector3Array(
					[
						Vector3(STAIR_TOP_X, rail_height, segment_start_z),
						Vector3(STAIR_TOP_X, rail_height, segment_end_z)
					]
				),
				0.035 if rail_height < UPPER_FLOOR_Y + 0.7 else 0.048,
				rail_material
			)
			edge_rail.name = "UpperLandingSafetyRail"
			_generated_root.add_child(edge_rail)
		for post_z: float in [
			segment_start_z, (segment_start_z + segment_end_z) * 0.5, segment_end_z
		]:
			var post: Node3D = PropFactory.make_pipe_run(
				PackedVector3Array(
					[
						Vector3(STAIR_TOP_X, UPPER_FLOOR_Y + 0.08, post_z),
						Vector3(STAIR_TOP_X, UPPER_FLOOR_Y + 1.04, post_z)
					]
				),
				0.024,
				rail_material
			)
			post.name = "UpperLandingGuardPost"
			_generated_root.add_child(post)
	_generated_root.add_child(stair_root)


func _build_engineering_networks() -> void:
	var rust: Material = Materials.rusted_metal()
	var steel: Material = Materials.brushed_steel()
	var cable: Material = Materials.cable_material()
	var utility_start_x: float = FOYER_CENTER_X + FOYER_LENGTH * 0.5
	var utility_end_x: float = BUILDING_HALF_LENGTH - 0.30
	var utility_length: float = utility_end_x - utility_start_x
	var utility_center_x: float = (utility_start_x + utility_end_x) * 0.5

	for floor_y: float in STORY_OFFSETS:
		var ceiling_y: float = floor_y + WALL_HEIGHT
		for side: float in [-1.0, 1.0]:
			var main_pipe_points: PackedVector3Array = PackedVector3Array(
				[
					Vector3(utility_start_x, ceiling_y - 0.44, side * 1.76),
					Vector3(-4.0, ceiling_y - 0.44, side * 1.76),
					Vector3(6.0, ceiling_y - 0.50, side * 1.76),
					Vector3(utility_end_x, ceiling_y - 0.44, side * 1.76)
				]
			)
			var main_pipe: Node3D = PropFactory.make_pipe_run(
				main_pipe_points, 0.075, rust, steel, 4.2
			)
			main_pipe.name = "TwoStoreyFlangedSteamPipe"
			_generated_root.add_child(main_pipe)
			var return_pipe_points: PackedVector3Array = PackedVector3Array(
				[
					Vector3(utility_start_x, ceiling_y - 0.64, side * 1.98),
					Vector3(-6.0, ceiling_y - 0.64, side * 1.98),
					Vector3(3.0, ceiling_y - 0.70, side * 1.98),
					Vector3(utility_end_x, ceiling_y - 0.64, side * 1.98)
				]
			)
			var return_pipe: Node3D = PropFactory.make_pipe_run(
				return_pipe_points, 0.041, steel, rust, 5.8
			)
			return_pipe.name = "CondensateReturnPipeWithFlanges"
			_generated_root.add_child(return_pipe)
			PropFactory.box_piece(
				_generated_root,
				Vector3(utility_length, 0.13, 0.23),
				Vector3(utility_center_x, ceiling_y - 0.82, side * 1.39),
				Materials.dark_steel(),
				Vector3.ZERO,
				false,
				"PerforatedCableTray"
			)
			for hanger_x: float in [-10.0, -6.0, -2.0, 2.0, 6.0, 10.0, 14.0, 18.0]:
				PropFactory.box_piece(
					_generated_root,
					Vector3(0.045, 0.24, 0.28),
					Vector3(hanger_x, ceiling_y - 0.79, side * 1.39),
					rust,
					Vector3.ZERO,
					false,
					"CableTraySuspensionBracket"
				)

			for riser_x: float in [-8.0, 0.0, 8.0, 16.0]:
				var riser_points: PackedVector3Array = PackedVector3Array(
					[
						Vector3(riser_x, floor_y + 0.28, side * 2.04),
						Vector3(riser_x, floor_y + 2.40, side * 2.04),
						Vector3(riser_x + 0.08, ceiling_y - 0.82, side * 2.04),
						Vector3(riser_x + 0.08, ceiling_y - 0.46, side * 2.04)
					]
				)
				var riser: Node3D = PropFactory.make_pipe_run(riser_points, 0.050, rust, steel, 3.0)
				riser.name = "CellHallWaterRiserAndUnionFlanges"
				_generated_root.add_child(riser)
				var valve: Node3D = PropFactory.make_valve()
				valve.position = Vector3(riser_x, floor_y + 1.15, side * 2.02)
				if side > 0.0:
					valve.rotation.y = PI
				_generated_root.add_child(valve)

			var conduit_points: PackedVector3Array = PackedVector3Array(
				[
					Vector3(utility_start_x, floor_y + 3.42, side * 2.05),
					Vector3(-5.0, floor_y + 3.42, side * 2.05),
					Vector3(-4.80, floor_y + 3.27, side * 2.05),
					Vector3(6.0, floor_y + 3.27, side * 2.05),
					Vector3(utility_end_x, floor_y + 3.42, side * 2.05)
				]
			)
			var conduit: Node3D = PropFactory.make_pipe_run(conduit_points, 0.027, cable)
			conduit.name = "SurfaceCableConduitAndPullBoxes"
			_generated_root.add_child(conduit)

		for switch_x: float in [-8.0, 0.0, 8.0, 16.0]:
			for side: float in [-1.0, 1.0]:
				var switch_panel: Node3D = PropFactory.make_switch_panel()
				switch_panel.position = Vector3(
					switch_x, floor_y + 2.08, side * (CORRIDOR_HALF_WIDTH - 0.27)
				)
				if side > 0.0:
					switch_panel.rotation.y = PI
				_generated_root.add_child(switch_panel)

		for wire_index: int in range(5):
			var wire_x: float = -10.0 + float(wire_index) * 6.0
			var hanging: Node3D = PropFactory.make_hanging_wire(
				Vector3(wire_x, ceiling_y - 0.30, -0.90),
				Vector3(wire_x + 1.22, floor_y + 3.42, -0.28),
				0.38 + float(wire_index % 3) * 0.12,
				cable
			)
			hanging.name = "LooseSaggingCeilingWire"
			_generated_root.add_child(hanging)

	# The second-floor accident zone has a blown-open board, standing water and a leaking gas main.
	var emergency_panel: Node3D = PropFactory.make_emergency_electrical_panel()
	emergency_panel.position = Vector3(4.0, UPPER_FLOOR_Y + 2.50, -(CORRIDOR_HALF_WIDTH - 0.24))
	_generated_root.add_child(emergency_panel)
	_add_sign_panel(
		"HIGH VOLTAGE",
		Vector3(4.0, UPPER_FLOOR_Y + 3.34, -(CORRIDOR_HALF_WIDTH - 0.20)),
		0.0,
		1.72,
		0.36,
		Materials.warning_paint(),
		Color(0.96, 0.75, 0.43, 1.0),
		0.0036,
		25
	)
	var gas_main_points: PackedVector3Array = PackedVector3Array(
		[
			Vector3(utility_start_x, UPPER_FLOOR_Y + 3.44, 1.72),
			Vector3(-2.0, UPPER_FLOOR_Y + 3.44, 1.72),
			Vector3(3.8, UPPER_FLOOR_Y + 3.38, 1.72),
			Vector3(4.0, UPPER_FLOOR_Y + 3.22, 1.72),
			Vector3(utility_end_x, UPPER_FLOOR_Y + 3.22, 1.72)
		]
	)
	var gas_main: Node3D = PropFactory.make_pipe_run(
		gas_main_points, 0.064, Materials.warning_paint(), Materials.rusted_metal(), 3.8
	)
	gas_main.name = "UpperFloorYellowPaintedGasMain"
	_generated_root.add_child(gas_main)
	for gas_valve_x: float in [5.0, 10.0]:
		var gas_valve: Node3D = PropFactory.make_valve()
		gas_valve.position = Vector3(gas_valve_x, UPPER_FLOOR_Y + 3.13, 1.72)
		_generated_root.add_child(gas_valve)
	_add_sign_panel(
		"GAS MAIN",
		Vector3(8.0, UPPER_FLOOR_Y + 2.76, CORRIDOR_HALF_WIDTH - 0.20),
		PI,
		1.48,
		0.34,
		Materials.warning_paint(),
		Color(0.94, 0.72, 0.40, 1.0),
		0.0035,
		25
	)
	for emergency_x: float in [4.6, 6.7]:
		var bucket: Node3D = PropFactory.make_utility_bucket(true)
		bucket.position = Vector3(
			emergency_x, UPPER_FLOOR_Y + 0.18, -0.20 + (emergency_x - 4.6) * 0.42
		)
		bucket.rotation.y = float(emergency_x) * 0.14
		_generated_root.add_child(bucket)
	var emergency_lamp: OmniLight3D = _new_omni(
		"UpperFloorShortCircuitAmberFill",
		Vector3(5.6, UPPER_FLOOR_Y + 2.85, -1.68),
		Color(1.0, 0.38, 0.14, 1.0),
		0.88,
		5.0,
		false
	)
	_generated_root.add_child(emergency_lamp)


func _build_room_dressing() -> void:
	_build_reception_lobby()
	for story_index: int in range(STORY_OFFSETS.size()):
		for door_index: int in range(ROOM_DOOR_CENTERS.size()):
			var door_x: float = ROOM_DOOR_CENTERS[door_index]
			for side_index: int in range(2):
				var side: float = -1.0 if side_index == 0 else 1.0
				if story_index == 1 and _is_upper_service_room(door_x, side):
					continue
				_build_cell_interior(story_index, door_index, side_index, door_x, side)
	_build_upper_staff_and_pharmacy()


func _build_reception_lobby() -> void:
	var lobby_height: float = TOTAL_BUILDING_HEIGHT - 0.72
	for lobby_x: float in [-18.5, -13.4]:
		for lobby_z: float in [-3.25, 3.25]:
			var column: Node3D = PropFactory.make_lobby_column(lobby_height)
			column.position = Vector3(lobby_x, 0.0, lobby_z)
			_generated_root.add_child(column)

	# Two temporary triage bays retain their tubular frames, canvas, cots and infusion stands.
	for tent_index: int in range(2):
		var tent_x: float = -17.25 if tent_index == 0 else -13.15
		var tent_z: float = -5.55 if tent_index == 0 else 5.55
		var tent: Node3D = PropFactory.make_triage_tent()
		tent.name = "TemporaryTriageTent_%02d" % [tent_index + 1]
		tent.position = Vector3(tent_x, 0.0, tent_z)
		_generated_root.add_child(tent)
		var cot: Node3D = PropFactory.make_gurney()
		cot.name = "TriageCotUnderCanvas"
		cot.position = Vector3(tent_x, 0.0, tent_z - 0.10)
		cot.rotation.y = PI * 0.5 if tent_index == 1 else 0.0
		_generated_root.add_child(cot)
		var iv_stand: Node3D = PropFactory.make_iv_stand()
		iv_stand.position = Vector3(tent_x + 0.72, 0.0, tent_z + 0.56)
		_generated_root.add_child(iv_stand)

	var reception_desk: Node3D = PropFactory.make_desk()
	reception_desk.name = "BrokenAdmissionsDesk_OverturnedCounterAndSplinteredPanels"
	reception_desk.position = Vector3(-13.35, 0.0, -2.68)
	reception_desk.rotation.y = -0.10
	_generated_root.add_child(reception_desk)
	PropFactory.box_piece(
		_generated_root,
		Vector3(1.08, 0.12, 0.46),
		Vector3(-13.65, 0.98, -2.62),
		Materials.old_wood(),
		Vector3(0.04, 0.06, -0.18),
		false,
		"SplitReceptionCounterTop"
	)
	PropFactory.box_piece(
		_generated_root,
		Vector3(0.78, 0.085, 0.13),
		Vector3(-12.85, 0.49, -3.28),
		Materials.old_wood(),
		Vector3(0.14, 0.0, 0.32),
		false,
		"BrokenDeskDrawerThrownAside"
	)
	PropFactory.box_piece(
		_generated_root,
		Vector3(0.62, 0.07, 0.18),
		Vector3(-13.05, 0.18, -3.57),
		Materials.old_wood(),
		Vector3(-0.10, 0.0, -0.22),
		false,
		"SplinteredDeskFacingOnFloor"
	)
	var foyer_crt: Node3D = PropFactory.make_crt_monitor()
	foyer_crt.position = Vector3(-13.35, 0.90, -2.54)
	_face_crt_toward(foyer_crt, Vector3(-13.35, 0.92, -1.65))
	_generated_root.add_child(foyer_crt)
	var overturned_bench_a: Node3D = PropFactory.make_waiting_bench(true)
	overturned_bench_a.position = Vector3(-18.45, 0.0, -2.85)
	overturned_bench_a.rotation.y = -0.28
	_generated_root.add_child(overturned_bench_a)
	var overturned_bench_b: Node3D = PropFactory.make_waiting_bench(true)
	overturned_bench_b.position = Vector3(-14.55, 0.0, 2.75)
	overturned_bench_b.rotation.y = 0.44
	_generated_root.add_child(overturned_bench_b)

	for cooler_position: Vector3 in [Vector3(-18.55, 0.0, 1.35), Vector3(-12.95, 0.0, -1.25)]:
		var cooler: Node3D = PropFactory.make_water_cooler()
		cooler.position = cooler_position
		_generated_root.add_child(cooler)
	for paper_index: int in range(3):
		var papers: Node3D = PropFactory.make_paper_scatter(11, 2206 + paper_index)
		papers.position = Vector3(
			-15.0 + float(paper_index) * 1.2, 0.012, -0.50 + float(paper_index) * 1.2
		)
		_generated_root.add_child(papers)
	var tipped_reception_chair: Node3D = PropFactory.make_chair(true)
	tipped_reception_chair.position = Vector3(-15.55, 0.33, -1.95)
	tipped_reception_chair.rotation.y = 0.62
	_generated_root.add_child(tipped_reception_chair)


func _is_upper_service_room(door_x: float, side: float) -> bool:
	if is_equal_approx(door_x, -10.0) and side < 0.0:
		return true
	if is_equal_approx(door_x, -6.0) and side > 0.0:
		return true
	if is_equal_approx(door_x, 2.0):
		return true
	return false


func _build_cell_interior(
	story_index: int, door_index: int, side_index: int, door_x: float, side: float
) -> void:
	var floor_y: float = STORY_OFFSETS[story_index]
	var cell_bed: Node3D = PropFactory.make_cell_bed()
	cell_bed.position = Vector3(door_x - 0.24, floor_y, side * 5.02)
	cell_bed.rotation.y = 0.04 * float((door_index + side_index) % 3 - 1)
	_generated_root.add_child(cell_bed)

	var sink: Node3D = PropFactory.make_sink_and_mirror()
	sink.name = "CellWallSinkAndPittedMirror"
	sink.position = Vector3(door_x - 1.30, floor_y, side * 7.02)
	if side > 0.0:
		sink.rotation.y = PI
	PropFactory.combine_mesh_children(sink)
	_generated_root.add_child(sink)

	var toilet: Node3D = PropFactory.make_stainless_toilet()
	toilet.position = Vector3(door_x + 1.22, floor_y, side * 6.86)
	if side > 0.0:
		toilet.rotation.y = PI
	_generated_root.add_child(toilet)

	var disturbance_seed: int = story_index * 64 + side_index * 24 + door_index
	if disturbance_seed % 3 == 0:
		var broken_chair: Node3D = PropFactory.make_chair(true)
		broken_chair.position = Vector3(door_x + 1.18, floor_y + 0.30, side * 4.08)
		broken_chair.rotation.y = float(door_index) * 0.27
		_generated_root.add_child(broken_chair)
	elif disturbance_seed % 3 == 1:
		var tipped_bucket: Node3D = PropFactory.make_utility_bucket(true)
		tipped_bucket.position = Vector3(door_x + 1.34, floor_y + 0.14, side * 4.18)
		tipped_bucket.rotation.y = float(door_index) * 0.19
		_generated_root.add_child(tipped_bucket)
	else:
		var overturned_tray: Node3D = PropFactory.make_table(
			0.72, 0.46, 0.40, Materials.rusted_metal()
		)
		overturned_tray.name = "RiotTippedMetalMealTrayTable"
		overturned_tray.position = Vector3(door_x + 1.26, floor_y, side * 4.22)
		overturned_tray.rotation.z = deg_to_rad(72.0)
		_generated_root.add_child(overturned_tray)
	if disturbance_seed % 2 == 0:
		var papers: Node3D = PropFactory.make_paper_scatter(5, 3100 + disturbance_seed)
		papers.position = Vector3(door_x + 0.95, floor_y + 0.012, side * 4.45)
		_generated_root.add_child(papers)


func _build_upper_staff_and_pharmacy() -> void:
	var floor_y: float = UPPER_FLOOR_Y
	var rizor_desk: Node3D = PropFactory.make_desk()
	rizor_desk.position = Vector3(-10.0, floor_y, -5.38)
	_generated_root.add_child(rizor_desk)
	var rizor_crt: Node3D = PropFactory.make_crt_monitor()
	rizor_crt.position = Vector3(-10.0, floor_y + 0.91, -5.30)
	_face_crt_toward(rizor_crt, Vector3(-10.0, floor_y + 0.90, -4.25))
	_generated_root.add_child(rizor_crt)
	var rizor_chair: Node3D = PropFactory.make_chair(false)
	rizor_chair.position = Vector3(-10.0, floor_y, -4.20)
	_generated_root.add_child(rizor_chair)
	var rizor_files: Node3D = PropFactory.make_archive_shelf(1.26, 2.08, 0.56)
	rizor_files.position = Vector3(-11.42, floor_y, -6.90)
	_generated_root.add_child(rizor_files)
	var rizor_documents: Node3D = PropFactory.make_paper_scatter(8, 40906)
	rizor_documents.position = Vector3(-10.15, floor_y + 0.914, -5.26)
	_generated_root.add_child(rizor_documents)

	var chen_desk: Node3D = PropFactory.make_desk()
	chen_desk.position = Vector3(-6.0, floor_y, 5.32)
	chen_desk.rotation.y = PI
	_generated_root.add_child(chen_desk)
	var chen_crt: Node3D = PropFactory.make_crt_monitor()
	chen_crt.position = Vector3(-6.0, floor_y + 0.91, 5.28)
	_face_crt_toward(chen_crt, Vector3(-6.0, floor_y + 0.90, 4.20))
	_generated_root.add_child(chen_crt)
	var chen_chair: Node3D = PropFactory.make_chair(false)
	chen_chair.position = Vector3(-6.0, floor_y, 4.18)
	chen_chair.rotation.y = PI
	_generated_root.add_child(chen_chair)
	var chen_cabinet: Node3D = PropFactory.make_cabinet(0.86, 1.96, 0.52, true)
	chen_cabinet.position = Vector3(-4.50, floor_y, 6.95)
	chen_cabinet.rotation.y = PI
	_generated_root.add_child(chen_cabinet)
	var chen_documents: Node3D = PropFactory.make_paper_scatter(7, 40907)
	chen_documents.position = Vector3(-6.12, floor_y + 0.914, 5.24)
	_generated_root.add_child(chen_documents)

	# Pharmacy 409-B: labeled steel racks, batch crates, microscopes and sample flasks.
	for shelf_x: float in [1.02, 3.16]:
		var pharmacy_shelf: Node3D = PropFactory.make_archive_shelf(1.68, 2.30, 0.78)
		pharmacy_shelf.position = Vector3(shelf_x, floor_y, -6.12)
		_generated_root.add_child(pharmacy_shelf)
		_add_sign_panel(
			"BATCH #409-B",
			Vector3(shelf_x, floor_y + 2.08, -5.70),
			0.0,
			1.48,
			0.30,
			Materials.warning_paint(),
			Color(0.92, 0.76, 0.48, 1.0),
			0.0032,
			21
		)
	var pharmacy_table: Node3D = PropFactory.make_table(1.82, 0.88, 0.78, Materials.brushed_steel())
	pharmacy_table.position = Vector3(1.95, floor_y, -4.32)
	_generated_root.add_child(pharmacy_table)
	var microscope: Node3D = PropFactory.make_lab_microscope()
	microscope.position = Vector3(1.55, floor_y + 0.81, -4.28)
	microscope.rotation.y = 0.22
	_generated_root.add_child(microscope)
	for flask_index: int in range(3):
		var flask: Node3D = PropFactory.make_lab_flask()
		flask.position = Vector3(2.22 + float(flask_index) * 0.34, floor_y + 0.81, -4.28)
		flask.rotation.z = 0.035 * float(flask_index - 1)
		_generated_root.add_child(flask)
	var pharmacy_crt: Node3D = PropFactory.make_crt_monitor()
	pharmacy_crt.position = Vector3(2.76, floor_y + 0.91, -4.35)
	_face_crt_toward(pharmacy_crt, Vector3(2.76, floor_y + 0.90, -3.55))
	_generated_root.add_child(pharmacy_crt)
	var batch_cabinet: Node3D = PropFactory.make_cabinet(0.78, 1.90, 0.48, true)
	batch_cabinet.position = Vector3(3.68, floor_y, -4.65)
	batch_cabinet.rotation.y = PI
	_generated_root.add_child(batch_cabinet)

	# Records hold: labeled dossiers, water-damaged filing drawers and scattered case notes.
	var records_shelf: Node3D = PropFactory.make_archive_shelf(2.80, 2.36, 0.82)
	records_shelf.position = Vector3(2.0, floor_y, 6.12)
	records_shelf.rotation.y = PI
	_generated_root.add_child(records_shelf)
	_add_sign_panel(
		"SEALED RECORDS",
		Vector3(2.0, floor_y + 2.12, 5.66),
		PI,
		2.10,
		0.32,
		Materials.dark_steel(),
		Color(0.70, 0.77, 0.69, 1.0),
		0.0030,
		21
	)
	var records_crt: Node3D = PropFactory.make_crt_monitor()
	records_crt.position = Vector3(1.30, floor_y + 0.91, 4.36)
	_face_crt_toward(records_crt, Vector3(1.30, floor_y + 0.90, 3.55))
	_generated_root.add_child(records_crt)
	var records_table: Node3D = PropFactory.make_table(1.52, 0.82, 0.78)
	records_table.position = Vector3(2.50, floor_y, 4.35)
	_generated_root.add_child(records_table)
	var records_papers: Node3D = PropFactory.make_paper_scatter(12, 40909)
	records_papers.position = Vector3(2.25, floor_y + 0.834, 4.33)
	_generated_root.add_child(records_papers)
	var records_cabinet: Node3D = PropFactory.make_cabinet(0.92, 1.98, 0.56, false)
	records_cabinet.position = Vector3(0.70, floor_y, 6.90)
	records_cabinet.rotation.y = PI
	_generated_root.add_child(records_cabinet)


func _face_crt_toward(monitor: Node3D, target: Vector3) -> void:
	var direction: Vector3 = target - monitor.position
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return
	monitor.rotation.y = atan2(direction.x, direction.z)


func _build_wear_and_decals() -> void:
	var grime: Texture2D = Materials.grime_decal_texture()
	var plaster: Material = Materials.exposed_plaster()
	var graffiti_material: Material = Materials.dried_graffiti_pigment()
	var room_start_x: float = FOYER_CENTER_X + FOYER_LENGTH * 0.5

	for story_index: int in range(STORY_OFFSETS.size()):
		var floor_y: float = STORY_OFFSETS[story_index]
		for patch_index: int in range(18):
			var x_position: float = room_start_x + float((patch_index * 13) % 30) + 0.18
			var y_position: float = floor_y + 0.66 + float((patch_index * 11) % 23) * 0.12
			var width: float = 0.42 + float(patch_index % 4) * 0.19
			var height: float = 0.34 + float((patch_index + 2) % 5) * 0.15
			var side: float = -1.0 if patch_index % 2 == 0 else 1.0
			var wall_z: float = side * (CORRIDOR_HALF_WIDTH - 0.20)
			var peel: MeshInstance3D = MeshInstance3D.new()
			peel.name = "PeelingPaintExposingWetPlaster"
			peel.mesh = PropFactory.make_wall_peel_mesh(
				width, height, patch_index + story_index * 31 + 41
			)
			peel.material_override = plaster
			peel.position = Vector3(x_position, y_position, wall_z)
			if side > 0.0:
				peel.rotation.y = PI
			peel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_generated_root.add_child(peel)
			if patch_index % 3 == 0:
				var decal_yaw: float = PI if side > 0.0 else 0.0
				_add_decal(
					_generated_root,
					grime,
					Vector3(x_position + 0.38, y_position - 0.44, wall_z + side * 0.025),
					Vector3(0.82, 1.14, 0.18),
					Vector3(0.0, decal_yaw, 0.0),
					Color(0.62, 0.68, 0.62, 0.86)
				)

		# Every story receives original vector-painted scrawls, not font decals or Label3D graffiti.
		var graffiti_words: Array[String] = [
			"NO EXIT", "STILL HERE", "WE ARE HERE", "LOOK AWAY", "LET ME OUT", "RIZOR LIED"
		]
		for graffiti_index: int in range(6):
			var graffiti_x: float = -8.0 + float(graffiti_index) * 4.0
			var side: float = -1.0 if graffiti_index % 2 == 0 else 1.0
			var graffiti_text: String = graffiti_words[
				(graffiti_index + story_index * 2) % graffiti_words.size()
			]
			var graffiti_mesh: ArrayMesh = PropFactory.make_handwritten_graffiti(
				graffiti_text, 2.70, 0.88, 6100 + story_index * 100 + graffiti_index
			)
			var graffiti: MeshInstance3D = MeshInstance3D.new()
			graffiti.name = "HandPaintedRiotGraffiti_WithVariableBrushAndLongDrips"
			graffiti.mesh = graffiti_mesh
			graffiti.material_override = graffiti_material
			graffiti.position = Vector3(
				graffiti_x, floor_y + 2.14, side * (CORRIDOR_HALF_WIDTH - 0.27)
			)
			if side > 0.0:
				graffiti.rotation.y = PI
			graffiti.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_generated_root.add_child(graffiti)

		# Leaking window joints leave irregular water trails on each story's exterior plaster.
		for side: float in [-1.0, 1.0]:
			var exterior_wall_z: float = side * (SIDE_WALL_Z - 0.22)
			var exterior_yaw: float = PI if side > 0.0 else 0.0
			for window_x: float in ROOM_DOOR_CENTERS:
				_add_decal(
					_generated_root,
					grime,
					Vector3(window_x + 0.55, floor_y + 2.62, exterior_wall_z),
					Vector3(0.84, 1.36, 0.18),
					Vector3(0.0, exterior_yaw, 0.0),
					Color(0.48, 0.56, 0.54, 0.82)
				)

		for stain_index: int in range(18):
			var x_position: float = room_start_x + float((stain_index * 13) % 30) + 0.30
			var z_position: float = -1.72 + float((stain_index * 7) % 32) * 0.105
			var stain_width: float = 0.66 + float(stain_index % 4) * 0.25
			var stain_depth: float = 0.52 + float((stain_index + 2) % 3) * 0.21
			_add_decal(
				_generated_root,
				grime,
				Vector3(x_position, floor_y + 0.055, z_position),
				Vector3(stain_width, stain_depth, 0.16),
				Vector3(-PI * 0.5, 0.0, float(stain_index % 4) * 0.17),
				Color(0.62, 0.67, 0.62, 0.78)
			)

	# A wet, arcing short circuit has spread water and bucket sediment across the upper corridor.
	for puddle_index: int in range(5):
		var puddle_x: float = 4.0 + float(puddle_index % 3) * 1.45
		var puddle_z: float = -0.92 + float(puddle_index) * 0.46
		_add_decal(
			_generated_root,
			grime,
			Vector3(puddle_x, UPPER_FLOOR_Y + 0.058, puddle_z),
			Vector3(1.55 + float(puddle_index % 2) * 0.55, 0.94, 0.16),
			Vector3(-PI * 0.5, 0.0, float(puddle_index) * 0.22),
			Color(0.45, 0.55, 0.54, 0.88)
		)
	for puddle_index: int in range(6):
		var court_x: float = 22.4 + float(puddle_index) * 2.22
		_add_decal(
			_generated_root,
			grime,
			Vector3(court_x, 0.055, -4.7 + float(puddle_index % 4) * 2.6),
			Vector3(2.2, 1.25, 0.18),
			Vector3(-PI * 0.5, 0.0, 0.19 * float(puddle_index)),
			Color(0.46, 0.55, 0.54, 0.80)
		)


func _add_decal(
	parent: Node3D,
	texture: Texture2D,
	position: Vector3,
	size: Vector3,
	rotation: Vector3,
	tint: Color
) -> void:
	var decal: Decal = Decal.new()
	decal.name = "ProjectedDampGrime"
	decal.texture_albedo = texture
	decal.modulate = tint
	decal.position = position
	decal.rotation = rotation
	decal.size = size
	decal.upper_fade = 0.42
	decal.lower_fade = 0.35
	decal.normal_fade = 0.18
	parent.add_child(decal)


func _build_lighting() -> void:
	for story_index: int in range(STORY_OFFSETS.size()):
		var floor_y: float = STORY_OFFSETS[story_index]
		for light_index: int in range(4):
			var light_x: float = -8.0 + float(light_index) * 8.0
			var fixture: Node3D = PropFactory.make_fluorescent_fixture()
			fixture.position = Vector3(light_x, floor_y + WALL_HEIGHT - 0.16, 0.0)
			_generated_root.add_child(fixture)
			var ceiling_light: OmniLight3D = _new_omni(
				"SicklyCeilingPool_Story%d" % [story_index + 1],
				Vector3(light_x, floor_y + 3.78, 0.0),
				Color(0.71, 0.86, 0.74, 1.0),
				0.96,
				6.6,
				false
			)
			_generated_root.add_child(ceiling_light)
			if story_index == 0 and light_index == 1:
				_flicker_lamp = ceiling_light

		# Four low-energy room pools cover alternating bays without shadow-map cost.
		for room_index: int in range(4):
			var room_x: float = ROOM_DOOR_CENTERS[room_index * 2]
			var room_side: float = -1.0 if room_index % 2 == 0 else 1.0
			var room_fixture: Node3D = PropFactory.make_fluorescent_fixture()
			room_fixture.position = Vector3(room_x, floor_y + WALL_HEIGHT - 0.20, room_side * 5.10)
			room_fixture.scale = Vector3(0.72, 0.72, 0.72)
			_generated_root.add_child(room_fixture)
			var room_light: OmniLight3D = _new_omni(
				"ReadableWardCellFill_Story%d" % [story_index + 1],
				Vector3(room_x, floor_y + 3.35, room_side * 5.10),
				Color(0.67, 0.79, 0.72, 1.0),
				0.52,
				4.3,
				false
			)
			_generated_root.add_child(room_light)

		# Cold rain light skims a small subset of barred windows and reveals each cell silhouette.
		for side: float in [-1.0, 1.0]:
			for window_x: float in [-6.0, 10.0]:
				var moonbeam: SpotLight3D = SpotLight3D.new()
				moonbeam.name = "BlueRainLightThroughCellWindow"
				moonbeam.position = Vector3(window_x, floor_y + 2.85, side * (SIDE_WALL_Z + 0.42))
				moonbeam.rotation.y = PI if side < 0.0 else 0.0
				moonbeam.light_color = Color(0.40, 0.60, 0.69, 1.0)
				moonbeam.light_energy = 1.05
				moonbeam.spot_range = 6.2
				moonbeam.spot_angle = 48.0
				moonbeam.spot_angle_attenuation = 0.80
				moonbeam.shadow_enabled = false
				_generated_root.add_child(moonbeam)

		# Red emergency lamps keep both ends and the switch corners readable in the haze.
		for emergency_x: float in [-10.0, 14.0]:
			var emergency_lamp: OmniLight3D = _new_omni(
				"LowRedEmergencyCornerFill",
				Vector3(emergency_x, floor_y + 2.72, -1.95),
				Color(0.86, 0.24, 0.16, 1.0),
				0.34,
				3.8,
				false
			)
			_generated_root.add_child(emergency_lamp)

	# The admissions rotunda is double height, so its fixtures hang near the roof slab.
	var lobby_fixture: Node3D = PropFactory.make_fluorescent_fixture()
	lobby_fixture.position = Vector3(-15.7, TOTAL_BUILDING_HEIGHT - 0.46, 0.0)
	_generated_root.add_child(lobby_fixture)
	var lobby_fill: OmniLight3D = _new_omni(
		"DoubleHeightAdmissionsPool",
		Vector3(-15.7, TOTAL_BUILDING_HEIGHT - 1.10, 0.0),
		Color(0.68, 0.83, 0.77, 1.0),
		1.08,
		8.0,
		false
	)
	_generated_root.add_child(lobby_fill)
	for side: float in [-1.0, 1.0]:
		for window_x: float in LOBBY_WINDOW_CENTERS:
			var lobby_beam: SpotLight3D = SpotLight3D.new()
			lobby_beam.name = "StormLightThroughAdmissionsWindow"
			lobby_beam.position = Vector3(window_x, 3.0, side * (SIDE_WALL_Z + 0.42))
			lobby_beam.rotation.y = PI if side < 0.0 else 0.0
			lobby_beam.light_color = Color(0.43, 0.62, 0.69, 1.0)
			lobby_beam.light_energy = 1.30
			lobby_beam.spot_range = 8.0
			lobby_beam.spot_angle = 54.0
			lobby_beam.shadow_enabled = false
			_generated_root.add_child(lobby_beam)

	var exit_lamp: OmniLight3D = _new_omni(
		"RedEmergencyExitSpill",
		Vector3(BUILDING_HALF_LENGTH - 1.1, 2.72, 0.0),
		Color(0.96, 0.19, 0.11, 1.0),
		0.82,
		5.4,
		false
	)
	_generated_root.add_child(exit_lamp)
	var yard_lamp: OmniLight3D = _new_omni(
		"SodiumLampInRainCourt",
		Vector3(YARD_CENTER_X, 3.5, 4.7),
		Color(0.68, 0.79, 0.68, 1.0),
		1.22,
		9.5,
		false
	)
	_generated_root.add_child(yard_lamp)
	var broken_window_light: SpotLight3D = SpotLight3D.new()
	broken_window_light.name = "ColdRainShaftThroughBrokenUpperWindow"
	broken_window_light.position = Vector3(BUILDING_HALF_LENGTH + 0.34, UPPER_FLOOR_Y + 3.14, 0.0)
	broken_window_light.rotation.y = PI * 0.5
	broken_window_light.light_color = Color(0.42, 0.61, 0.69, 1.0)
	broken_window_light.light_energy = 1.7
	broken_window_light.spot_range = 8.8
	broken_window_light.spot_angle = 56.0
	broken_window_light.shadow_enabled = false
	_generated_root.add_child(broken_window_light)
	_build_window_rain()


func _build_window_rain() -> void:
	var rain_process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	rain_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rain_process.emission_box_extents = Vector3(BUILDING_HALF_LENGTH - 1.0, 5.6, 0.72)
	rain_process.direction = Vector3(0.02, -1.0, 0.0)
	rain_process.spread = 2.6
	rain_process.initial_velocity_min = 9.5
	rain_process.initial_velocity_max = 13.5
	rain_process.gravity = Vector3(0.12, -1.1, 0.0)
	rain_process.scale_min = 0.72
	rain_process.scale_max = 1.28
	rain_process.color = Color(0.52, 0.67, 0.76, 0.48)

	var rain_material: StandardMaterial3D = StandardMaterial3D.new()
	rain_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_material.albedo_color = Color(0.50, 0.67, 0.77, 0.42)
	rain_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_material.emission_enabled = true
	rain_material.emission = Color(0.17, 0.29, 0.36, 1.0)
	rain_material.emission_energy_multiplier = 0.28
	var rain_mesh: QuadMesh = QuadMesh.new()
	rain_mesh.size = Vector2(0.016, 0.34)
	rain_mesh.material = rain_material
	for side: float in [-1.0, 1.0]:
		var rain_sheet: GPUParticles3D = GPUParticles3D.new()
		rain_sheet.name = "StormRainCurtainBeyondCellWindows"
		rain_sheet.position = Vector3(0.0, 7.4, side * (SIDE_WALL_Z + 1.05))
		rain_sheet.amount = 260
		rain_sheet.lifetime = 0.92
		rain_sheet.preprocess = 0.8
		rain_sheet.explosiveness = 0.0
		rain_sheet.local_coords = true
		rain_sheet.emitting = true
		rain_sheet.visibility_aabb = AABB(Vector3(-21.0, -8.0, -1.2), Vector3(42.0, 16.0, 2.4))
		rain_sheet.process_material = rain_process
		rain_sheet.draw_pass_1 = rain_mesh
		_generated_root.add_child(rain_sheet)


func _new_omni(
	light_name: String,
	position: Vector3,
	color: Color,
	energy: float,
	range_value: float,
	shadows: bool
) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.name = light_name
	light.position = position
	light.light_color = color
	light.light_energy = energy
	light.omni_range = range_value
	light.omni_attenuation = 1.42
	light.shadow_enabled = shadows
	light.light_indirect_energy = 0.18
	return light


func _build_night_courtyard() -> void:
	# A drainage channel and a broken service gate make the east opening read as outside.
	PropFactory.box_piece(
		_generated_root,
		Vector3(15.0, 0.11, 0.18),
		Vector3(28.0, 0.03, -6.85),
		Materials.rusted_metal(),
		Vector3.ZERO,
		false,
		"CourtDrainChannel"
	)
	for x_position: float in [22.0, 25.0, 28.0, 31.0, 34.0]:
		var drain_slot: Node3D = PropFactory.make_vent_grille(0.74, 0.12)
		drain_slot.position = Vector3(x_position, 0.08, -6.85)
		drain_slot.rotation.x = PI * 0.5
		_generated_root.add_child(drain_slot)

	for side: float in [-1.0, 1.0]:
		for fence_index: int in range(7):
			var fence: Node3D = PropFactory.make_fence_section(2.10, 2.95)
			fence.position = Vector3(21.10 + float(fence_index) * 2.10, 0.0, side * 7.52)
			if side > 0.0:
				fence.rotation.y = PI
			_generated_root.add_child(fence)
		for post_index: int in range(9):
			var post_x: float = 20.6 + float(post_index) * 1.78
			PropFactory.box_piece(
				_generated_root,
				Vector3(0.14, 3.2, 0.14),
				Vector3(post_x, 0.15, side * 7.63),
				Materials.rusted_metal(),
				Vector3.ZERO,
				false,
				"FenceEndPost"
			)
			PropFactory.box_piece(
				_generated_root,
				Vector3(0.25, 0.09, 0.25),
				Vector3(post_x, 3.31, side * 7.63),
				Materials.rusted_metal(),
				Vector3.ZERO,
				false,
				"FencePostSpearCap"
			)

	# Broken sheet-metal service gate and a hanging lock chain at the far boundary.
	for side: float in [-1.0, 1.0]:
		PropFactory.box_piece(
			_generated_root,
			Vector3(0.12, 3.0, 0.12),
			Vector3(35.0, 1.50, side * 2.8),
			Materials.rusted_metal(),
			Vector3.ZERO,
			false,
			"CourtyardGateHingePost"
		)
	for x_position: float in [34.35, 35.0, 35.65]:
		PropFactory.box_piece(
			_generated_root,
			Vector3(0.065, 2.7, 0.08),
			Vector3(x_position, 1.40, 0.0),
			Materials.rusted_metal(),
			Vector3(0.0, 0.0, 0.035),
			false,
			"GateBar"
		)
	PropFactory.box_piece(
		_generated_root,
		Vector3(1.7, 0.11, 0.11),
		Vector3(35.0, 2.76, 0.0),
		Materials.rusted_metal(),
		Vector3.ZERO,
		false,
		"GateHeaderRail"
	)
	var chain: Node3D = PropFactory.make_hanging_wire(
		Vector3(34.85, 2.0, 0.09), Vector3(35.2, 1.20, 0.09), 0.12, Materials.rubber()
	)
	chain.name = "PadlockChainHangingLoose"
	_generated_root.add_child(chain)
	var padlock: Node3D = PropFactory.make_switch_panel()
	padlock.name = "WeatheredGatePadlockDetail"
	padlock.scale = Vector3(0.32, 0.32, 0.32)
	padlock.position = Vector3(35.02, 1.72, 0.16)
	_generated_root.add_child(padlock)

	# A single exterior cone and wet concrete bounce carry the eye through the doorway.
	var yard_spot: SpotLight3D = SpotLight3D.new()
	yard_spot.name = "NightRainCourtFogCone"
	yard_spot.position = Vector3(27.5, 5.6, 0.5)
	yard_spot.rotation.x = -PI * 0.5
	yard_spot.light_color = Color(0.48, 0.62, 0.67, 1.0)
	yard_spot.light_energy = 1.15
	yard_spot.spot_range = 13.0
	yard_spot.spot_angle = 64.0
	yard_spot.shadow_enabled = false
	_generated_root.add_child(yard_spot)


func _add_mesh(
	parent: Node3D, mesh: ArrayMesh, material: Material, position: Vector3, node_name: String
) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance
