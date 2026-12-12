@tool
extends Node3D

## Procedural first-level blockout and detail pass. The architectural shell is one
## CSGCombiner3D so its direct subtraction children create real doors, windows,
## and the exterior exit while the same node supplies static collision.

const Materials = preload("res://scripts/procedural_materials.gd")
const PropFactory = preload("res://scripts/prop_factory.gd")

const BUILDING_LENGTH: float = 40.0
const WALL_HEIGHT: float = 4.45
const CORRIDOR_HALF_WIDTH: float = 2.38
const SIDE_WALL_Z: float = 7.79
const ROOM_DOOR_CENTERS: PackedFloat32Array = PackedFloat32Array([-16.0, -8.0, 0.0, 8.0, 16.0])
const ROOM_DIVIDERS: PackedFloat32Array = PackedFloat32Array([-12.0, -4.0, 4.0, 12.0])
const YARD_START_X: float = 20.0
const YARD_END_X: float = 36.0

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
			_flicker_lamp.light_energy = 1.12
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
	_build_doorways_and_windows()
	_build_engineering_networks()
	_build_room_dressing()
	_build_wear_and_decals()
	_build_lighting()
	_build_night_courtyard()


func _build_csg_shell() -> void:
	var shell: CSGCombiner3D = CSGCombiner3D.new()
	shell.name = "CSG_StaticArchitecture_SubtractiveOpenings"
	shell.use_collision = build_collision
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var concrete: Material = Materials.cracked_concrete()
	var floor_core: Material = Materials.damp_floor_material()

	# Continuous slabs and wall masses are intentionally broken up by real reveals,
	# raised trims, pilasters, beams, and procedural surface layers added below.
	_add_csg_box(shell, Vector3(40.55, 0.46, 16.35), Vector3(0.0, -0.23, 0.0), floor_core)
	_add_csg_box(shell, Vector3(40.55, 0.42, 16.35), Vector3(0.0, 4.66, 0.0), concrete)
	_add_csg_box(
		shell,
		Vector3(BUILDING_LENGTH + 0.50, WALL_HEIGHT, 0.42),
		Vector3(0.0, WALL_HEIGHT * 0.5, -SIDE_WALL_Z),
		concrete
	)
	_add_csg_box(
		shell,
		Vector3(BUILDING_LENGTH + 0.50, WALL_HEIGHT, 0.42),
		Vector3(0.0, WALL_HEIGHT * 0.5, SIDE_WALL_Z),
		concrete
	)
	_add_csg_box(
		shell,
		Vector3(0.42, WALL_HEIGHT, BUILDING_WIDTH),
		Vector3(-19.79, WALL_HEIGHT * 0.5, 0.0),
		concrete
	)
	_add_csg_box(
		shell,
		Vector3(0.42, WALL_HEIGHT, BUILDING_WIDTH),
		Vector3(19.79, WALL_HEIGHT * 0.5, 0.0),
		concrete
	)

	# Room partitions; door voids are true CSG subtraction volumes below.
	_add_csg_box(
		shell,
		Vector3(BUILDING_LENGTH, WALL_HEIGHT, 0.40),
		Vector3(0.0, WALL_HEIGHT * 0.5, -CORRIDOR_HALF_WIDTH),
		concrete
	)
	_add_csg_box(
		shell,
		Vector3(BUILDING_LENGTH, WALL_HEIGHT, 0.40),
		Vector3(0.0, WALL_HEIGHT * 0.5, CORRIDOR_HALF_WIDTH),
		concrete
	)
	for divider_x: float in ROOM_DIVIDERS:
		_add_csg_box(
			shell,
			Vector3(0.34, WALL_HEIGHT, 5.22),
			Vector3(divider_x, WALL_HEIGHT * 0.5, -5.08),
			concrete
		)
		_add_csg_box(
			shell,
			Vector3(0.34, WALL_HEIGHT, 5.22),
			Vector3(divider_x, WALL_HEIGHT * 0.5, 5.08),
			concrete
		)

	# The attached exterior court is part of the same collision shell.
	_add_csg_box(shell, Vector3(16.55, 0.46, 16.35), Vector3(28.0, -0.23, 0.0), floor_core)
	_add_csg_box(shell, Vector3(16.0, 3.75, 0.36), Vector3(28.0, 1.875, -7.80), concrete)
	_add_csg_box(shell, Vector3(16.0, 3.75, 0.36), Vector3(28.0, 1.875, 7.80), concrete)
	_add_csg_box(shell, Vector3(0.40, 3.75, 16.0), Vector3(36.0, 1.875, 0.0), concrete)

	# Door openings in the corridor partitions and windows cut into each ward.
	for door_x: float in ROOM_DOOR_CENTERS:
		_add_csg_box(
			shell,
			Vector3(1.62, 2.72, 0.92),
			Vector3(door_x, 1.36, -CORRIDOR_HALF_WIDTH),
			concrete,
			CSGShape3D.OPERATION_SUBTRACTION
		)
		_add_csg_box(
			shell,
			Vector3(1.62, 2.72, 0.92),
			Vector3(door_x, 1.36, CORRIDOR_HALF_WIDTH),
			concrete,
			CSGShape3D.OPERATION_SUBTRACTION
		)
	for window_x: float in ROOM_DOOR_CENTERS:
		_add_csg_box(
			shell,
			Vector3(2.84, 1.54, 0.94),
			Vector3(window_x, 3.08, -SIDE_WALL_Z),
			concrete,
			CSGShape3D.OPERATION_SUBTRACTION
		)
		_add_csg_box(
			shell,
			Vector3(2.84, 1.54, 0.94),
			Vector3(window_x, 3.08, SIDE_WALL_Z),
			concrete,
			CSGShape3D.OPERATION_SUBTRACTION
		)
	# Exit to the rain court. The aperture is deliberately wider than a residential door.
	_add_csg_box(
		shell,
		Vector3(0.96, 3.06, 2.42),
		Vector3(19.79, 1.53, 0.0),
		concrete,
		CSGShape3D.OPERATION_SUBTRACTION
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
		PropFactory.make_tile_grid(Vector2(40.0, 4.30), 0.84, 701),
		tile_material,
		Vector3(0.0, 0.012, 0.0),
		"CorridorUnevenCeramicTileField"
	)
	_add_mesh(
		_generated_root,
		PropFactory.make_tile_grid(Vector2(40.0, 5.12), 0.84, 709),
		tile_material,
		Vector3(0.0, 0.013, -5.08),
		"NorthWardTileField"
	)
	_add_mesh(
		_generated_root,
		PropFactory.make_tile_grid(Vector2(40.0, 5.12), 0.84, 719),
		tile_material,
		Vector3(0.0, 0.013, 5.08),
		"SouthWardTileField"
	)
	_add_mesh(
		_generated_root,
		PropFactory.make_tile_grid(Vector2(16.0, 15.5), 1.16, 809),
		tile_material,
		Vector3(28.0, 0.014, 0.0),
		"RainCourtCrackedPaving"
	)

	# Hairline threshold strips and drainage slots break up the repetitive tile pattern.
	for door_x: float in ROOM_DOOR_CENTERS:
		PropFactory.box_piece(
			_generated_root,
			Vector3(1.62, 0.035, 0.38),
			Vector3(door_x, 0.038, -CORRIDOR_HALF_WIDTH),
			Materials.rusted_metal(),
			Vector3.ZERO,
			false,
			"RecessedDoorThreshold"
		)
		PropFactory.box_piece(
			_generated_root,
			Vector3(1.62, 0.035, 0.38),
			Vector3(door_x, 0.038, CORRIDOR_HALF_WIDTH),
			Materials.rusted_metal(),
			Vector3.ZERO,
			false,
			"RecessedDoorThreshold"
		)
	for drain_x: float in [-10.0, 6.0, 17.5]:
		var drain: Node3D = PropFactory.make_vent_grille(0.82, 0.12)
		drain.name = "FloorDrainGrille"
		drain.position = Vector3(drain_x, 0.025, 0.0)
		drain.rotation.x = PI * 0.5
		_generated_root.add_child(drain)


func _build_architecture_trim() -> void:
	var paint: Material = Materials.chipped_paint()
	var concrete: Material = Materials.exposed_plaster()
	var rust: Material = Materials.rusted_metal()
	var door_centers: Array[float] = []
	for value: float in ROOM_DOOR_CENTERS:
		door_centers.append(value)

	# Layered skirting, chair rail, crown moulding, and jamb pilasters down both sides.
	for side: float in [-1.0, 1.0]:
		var wall_z: float = side * (CORRIDOR_HALF_WIDTH - 0.27)
		var pilaster_z: float = side * (CORRIDOR_HALF_WIDTH - 0.34)
		_add_split_trim(
			_generated_root,
			wall_z,
			0.14,
			0.16,
			0.18,
			door_centers,
			paint,
			"RaisedLimestoneSkirting"
		)
		_add_split_trim(
			_generated_root, wall_z, 0.25, 0.035, 0.205, door_centers, rust, "SkirtingRustReveal"
		)
		PropFactory.box_piece(
			_generated_root,
			Vector3(BUILDING_LENGTH, 0.12, 0.18),
			Vector3(0.0, 3.98, wall_z),
			paint,
			Vector3.ZERO,
			false,
			"LayeredCrownMoulding"
		)
		PropFactory.box_piece(
			_generated_root,
			Vector3(BUILDING_LENGTH, 0.055, 0.12),
			Vector3(0.0, 3.83, wall_z),
			rust,
			Vector3.ZERO,
			false,
			"CrownMouldingShadowReveal"
		)
		for door_x: float in ROOM_DOOR_CENTERS:
			for jamb_offset: float in [-0.91, 0.91]:
				var jamb_x: float = door_x + jamb_offset
				PropFactory.box_piece(
					_generated_root,
					Vector3(0.26, 3.46, 0.30),
					Vector3(jamb_x, 2.14, pilaster_z),
					paint,
					Vector3.ZERO,
					false,
					"RaisedDoorwayPilaster"
				)
				PropFactory.box_piece(
					_generated_root,
					Vector3(0.37, 0.15, 0.39),
					Vector3(jamb_x, 3.93, pilaster_z),
					concrete,
					Vector3.ZERO,
					false,
					"PilasterCapital"
				)
				PropFactory.box_piece(
					_generated_root,
					Vector3(0.12, 2.95, 0.055),
					Vector3(jamb_x, 2.13, pilaster_z - side * 0.20),
					rust,
					Vector3.ZERO,
					false,
					"PilasterInsetFluting"
				)
			# Additional raised wall panels between openings create depth rather than a flat corridor.
			for panel_x: float in [-19.0, -12.0, -4.0, 4.0, 12.0, 19.0]:
				PropFactory.box_piece(
					_generated_root,
					Vector3(0.07, 2.65, 0.06),
					Vector3(panel_x, 2.0, wall_z - side * 0.18),
					rust,
					Vector3.ZERO,
					false,
					"WallPanelVerticalReveal"
				)

	# Room-side skirting, corner guards, and raised window reveals.
	for side: float in [-1.0, 1.0]:
		var outer_z: float = side * (SIDE_WALL_Z - 0.30)
		PropFactory.box_piece(
			_generated_root,
			Vector3(39.6, 0.22, 0.18),
			Vector3(0.0, 0.16, outer_z),
			paint,
			Vector3.ZERO,
			false,
			"WardRoomStoneSkirting"
		)
		PropFactory.box_piece(
			_generated_root,
			Vector3(39.6, 0.07, 0.22),
			Vector3(0.0, 0.30, outer_z),
			rust,
			Vector3.ZERO,
			false,
			"WardRoomSkirtingReveal"
		)
		for divider_x: float in ROOM_DIVIDERS:
			PropFactory.box_piece(
				_generated_root,
				Vector3(0.20, 4.0, 0.18),
				Vector3(divider_x, 2.02, side * 5.08),
				paint,
				Vector3.ZERO,
				false,
				"RoomDividerCornerGuard"
			)
		for window_x: float in ROOM_DOOR_CENTERS:
			PropFactory.box_piece(
				_generated_root,
				Vector3(2.94, 0.13, 0.28),
				Vector3(window_x, 2.25, outer_z),
				paint,
				Vector3.ZERO,
				false,
				"WindowStoneApron"
			)
			PropFactory.box_piece(
				_generated_root,
				Vector3(2.94, 0.11, 0.28),
				Vector3(window_x, 3.92, outer_z),
				paint,
				Vector3.ZERO,
				false,
				"WindowStoneLintel"
			)

	# A sequence of shallow, ribbed plaster arches visually narrows the long ward.
	for arch_x: float in [-12.0, -4.0, 4.0, 12.0]:
		var arch: Node3D = PropFactory.make_corridor_arch(4.42, 0.48, 3.78, arch_x, paint)
		_generated_root.add_child(arch)
	for beam_x: float in [-18.0, -14.0, -10.0, -6.0, -2.0, 2.0, 6.0, 10.0, 14.0, 18.0]:
		PropFactory.box_piece(
			_generated_root,
			Vector3(0.30, 0.37, 15.45),
			Vector3(beam_x, 4.22, 0.0),
			concrete,
			Vector3.ZERO,
			false,
			"ExposedCeilingCrossBeam"
		)
		PropFactory.box_piece(
			_generated_root,
			Vector3(0.36, 0.075, 15.50),
			Vector3(beam_x, 4.01, 0.0),
			paint,
			Vector3.ZERO,
			false,
			"BeamLowerMoulding"
		)
	for ceiling_x: float in [-17.2, -9.2, -1.2, 6.8, 14.8]:
		var vent: Node3D = PropFactory.make_ventilation_box()
		vent.position = Vector3(ceiling_x, 4.0, -0.82)
		_generated_root.add_child(vent)


func _add_split_trim(
	parent: Node3D,
	wall_z: float,
	y: float,
	height: float,
	depth: float,
	door_centers: Array[float],
	material: Material,
	label: String
) -> void:
	var cursor: float = -19.95
	for door_x: float in door_centers:
		var segment_end: float = door_x - 0.94
		if segment_end - cursor > 0.12:
			var segment_length: float = segment_end - cursor
			PropFactory.box_piece(
				parent,
				Vector3(segment_length, height, depth),
				Vector3((cursor + segment_end) * 0.5, y, wall_z),
				material,
				Vector3.ZERO,
				false,
				label
			)
		cursor = door_x + 0.94
	if 19.95 - cursor > 0.12:
		var final_length: float = 19.95 - cursor
		PropFactory.box_piece(
			parent,
			Vector3(final_length, height, depth),
			Vector3((cursor + 19.95) * 0.5, y, wall_z),
			material,
			Vector3.ZERO,
			false,
			label
		)


func _build_doorways_and_windows() -> void:
	for side: float in [-1.0, 1.0]:
		for door_index: int in range(ROOM_DOOR_CENTERS.size()):
			var door_x: float = ROOM_DOOR_CENTERS[door_index]
			var door: Node3D = PropFactory.make_door_assembly(
				1.46, 2.68, 0.40, 1.18 if (door_index + int(side)) % 2 == 0 else -1.12
			)
			door.position = Vector3(door_x, 1.34, side * CORRIDOR_HALF_WIDTH)
			if side > 0.0:
				door.rotation.y = PI
			_generated_root.add_child(door)
			var sign_text: String = _room_sign_text(side, door_index)
			_add_label(
				sign_text,
				Vector3(door_x, 3.08, side * (CORRIDOR_HALF_WIDTH - 0.23)),
				PI if side < 0.0 else 0.0,
				Color(0.62, 0.68, 0.61, 0.92),
				0.0038
			)

		for window_index: int in range(ROOM_DOOR_CENTERS.size()):
			var window_x: float = ROOM_DOOR_CENTERS[window_index]
			var grille: Node3D = PropFactory.make_window_grille(2.52, 1.32)
			grille.position = Vector3(window_x, 3.07, side * (SIDE_WALL_Z - 0.17))
			if side > 0.0:
				grille.rotation.y = PI
			_generated_root.add_child(grille)
			_add_label(
				"WARD 0%d" % [window_index + 1],
				Vector3(window_x, 3.88, side * (SIDE_WALL_Z - 0.28)),
				PI if side < 0.0 else 0.0,
				Color(0.52, 0.59, 0.54, 0.82),
				0.0048
			)

	# Heavy emergency exit frame, safety push bar, hinges and red luminous sign.
	var exit_frame: Node3D = PropFactory.make_door_assembly(2.2, 2.9, 0.5, 1.35)
	exit_frame.name = "CourtyardExitFireDoorFrame"
	exit_frame.position = Vector3(19.78, 1.45, 0.0)
	exit_frame.rotation.y = -PI * 0.5
	_generated_root.add_child(exit_frame)
	PropFactory.box_piece(
		_generated_root,
		Vector3(0.62, 0.16, 0.08),
		Vector3(19.52, 3.48, 0.0),
		Materials.emergency_glow(),
		Vector3(0.0, PI * 0.5, 0.0),
		false,
		"EXIT_LightBox"
	)
	_add_label("EXIT", Vector3(19.51, 3.48, 0.0), PI * 0.5, Color(1.0, 0.23, 0.12, 1.0), 0.006)


func _room_sign_text(side: float, index: int) -> String:
	if side < 0.0:
		match index:
			0:
				return "ADMISSIONS / 01"
			1:
				return "WARD 6A / OBSERVATION"
			2:
				return "PROCEDURE / NO ENTRY"
			3:
				return "ISOLATION / 04"
			_:
				return "RECORDS / 05"
	match index:
		0:
			return "RECEPTION / NIGHT"
		1:
			return "WARD 6B / 02"
		2:
			return "WASHROOM"
		3:
			return "STAFF / LOCKED"
		_:
			return "SUPPLY / 05"


func _build_engineering_networks() -> void:
	var rust: Material = Materials.rusted_metal()
	var steel: Material = Materials.brushed_steel()
	var cable: Material = Materials.cable_material()
	for side: float in [-1.0, 1.0]:
		var main_pipe_points: PackedVector3Array = PackedVector3Array(
			[
				Vector3(-19.0, 4.02, side * 1.73),
				Vector3(-5.0, 4.02, side * 1.73),
				Vector3(7.0, 3.96, side * 1.73),
				Vector3(19.0, 4.02, side * 1.73)
			]
		)
		var main_pipe: Node3D = PropFactory.make_pipe_run(main_pipe_points, 0.075, rust, steel, 4.4)
		main_pipe.name = "OverheadSteamPipe_FlangeBolts"
		_generated_root.add_child(main_pipe)
		var return_pipe_points: PackedVector3Array = PackedVector3Array(
			[
				Vector3(-19.0, 3.83, side * 1.96),
				Vector3(-7.0, 3.83, side * 1.96),
				Vector3(2.0, 3.76, side * 1.96),
				Vector3(19.0, 3.83, side * 1.96)
			]
		)
		var return_pipe: Node3D = PropFactory.make_pipe_run(
			return_pipe_points, 0.040, steel, rust, 6.0
		)
		return_pipe.name = "NarrowReturnPipe"
		_generated_root.add_child(return_pipe)
		PropFactory.box_piece(
			_generated_root,
			Vector3(39.2, 0.13, 0.24),
			Vector3(0.0, 3.70, side * 1.38),
			Materials.dark_steel(),
			Vector3.ZERO,
			false,
			"PerforatedCableTray"
		)
		for tray_rib: float in [-17.0, -13.0, -9.0, -5.0, -1.0, 3.0, 7.0, 11.0, 15.0, 19.0]:
			PropFactory.box_piece(
				_generated_root,
				Vector3(0.04, 0.19, 0.28),
				Vector3(tray_rib, 3.70, side * 1.38),
				rust,
				Vector3.ZERO,
				false,
				"CableTrayHanger"
			)

		for riser_x: float in [-12.0, -4.0, 4.0, 12.0]:
			var riser_points: PackedVector3Array = PackedVector3Array(
				[
					Vector3(riser_x, 0.33, side * 2.02),
					Vector3(riser_x, 2.84, side * 2.02),
					Vector3(riser_x + 0.10, 3.30, side * 2.02),
					Vector3(riser_x + 0.10, 4.00, side * 2.02)
				]
			)
			var riser: Node3D = PropFactory.make_pipe_run(riser_points, 0.052, rust, steel, 2.8)
			riser.name = "WallWaterRiserAndFlanges"
			_generated_root.add_child(riser)
			var valve: Node3D = PropFactory.make_valve()
			valve.position = Vector3(riser_x, 1.12, side * 1.99)
			if side > 0.0:
				valve.rotation.y = PI
			_generated_root.add_child(valve)

		var conduit_points: PackedVector3Array = PackedVector3Array(
			[
				Vector3(-18.5, 3.36, side * 2.09),
				Vector3(-9.0, 3.36, side * 2.09),
				Vector3(-8.75, 3.25, side * 2.09),
				Vector3(-2.0, 3.25, side * 2.09),
				Vector3(10.0, 3.36, side * 2.09),
				Vector3(19.0, 3.36, side * 2.09)
			]
		)
		var conduit: Node3D = PropFactory.make_pipe_run(conduit_points, 0.028, cable)
		conduit.name = "SurfaceCableConduit"
		_generated_root.add_child(conduit)

	for wire_index: int in range(7):
		var wire_x: float = -11.5 + float(wire_index) * 4.0
		var hanging: Node3D = PropFactory.make_hanging_wire(
			Vector3(wire_x, 4.10, -0.88),
			Vector3(wire_x + 1.45, 3.44, -0.30),
			0.48 + float(wire_index % 3) * 0.13,
			cable
		)
		hanging.name = "LooseSaggingCeilingWire"
		_generated_root.add_child(hanging)

	for switch_x: float in [-18.0, -6.0, 6.0, 18.0]:
		for side: float in [-1.0, 1.0]:
			var panel: Node3D = PropFactory.make_switch_panel()
			panel.position = Vector3(switch_x, 2.18, side * (CORRIDOR_HALF_WIDTH - 0.08))
			if side > 0.0:
				panel.rotation.y = PI
			_generated_root.add_child(panel)

	var duct: Node3D = PropFactory.make_ventilation_box()
	duct.name = "BentDuctBesideCeilingBreak"
	duct.position = Vector3(1.5, 3.87, 0.48)
	duct.rotation.y = 0.16
	_generated_root.add_child(duct)


func _build_room_dressing() -> void:
	# North wards: reception, observation, procedure room, isolation, chart archive.
	var reception: Node3D = PropFactory.make_desk()
	reception.position = Vector3(-16.2, 0.0, -5.65)
	reception.rotation.y = PI
	_generated_root.add_child(reception)
	var reception_crt: Node3D = PropFactory.make_crt_monitor()
	reception_crt.position = Vector3(-16.25, 0.90, -5.55)
	reception_crt.rotation.y = 0.0
	_generated_root.add_child(reception_crt)
	var reception_chair: Node3D = PropFactory.make_chair(true)
	reception_chair.position = Vector3(-14.55, 0.08, -5.35)
	reception_chair.rotation.y = -0.42
	_generated_root.add_child(reception_chair)
	_add_wall_clock(Vector3(-18.0, 3.25, -7.44), 0.0)

	var observation_bed: Node3D = PropFactory.make_gurney()
	observation_bed.position = Vector3(-8.0, 0.0, -5.60)
	observation_bed.rotation.y = 0.32
	_generated_root.add_child(observation_bed)
	var observation_locker: Node3D = PropFactory.make_cabinet(0.72, 1.72, 0.45, true)
	observation_locker.position = Vector3(-10.9, 0.0, -6.62)
	observation_locker.rotation.y = 0.12
	_generated_root.add_child(observation_locker)
	var fallen_chair: Node3D = PropFactory.make_chair(true)
	fallen_chair.position = Vector3(-5.30, 0.30, -4.45)
	fallen_chair.rotation.y = 1.0
	_generated_root.add_child(fallen_chair)

	var procedure_table: Node3D = PropFactory.make_table(
		1.42, 0.76, 0.82, Materials.brushed_steel()
	)
	procedure_table.position = Vector3(-0.10, 0.0, -5.52)
	procedure_table.rotation.y = -0.18
	_generated_root.add_child(procedure_table)
	var procedure_trolley: Node3D = PropFactory.make_gurney()
	procedure_trolley.position = Vector3(2.20, 0.0, -6.30)
	procedure_trolley.rotation.y = PI * 0.5
	_generated_root.add_child(procedure_trolley)
	var procedure_crt: Node3D = PropFactory.make_crt_monitor()
	procedure_crt.position = Vector3(-0.1, 0.88, -5.52)
	_generated_root.add_child(procedure_crt)
	var procedure_switch: Node3D = PropFactory.make_switch_panel()
	procedure_switch.position = Vector3(1.9, 2.45, -7.48)
	procedure_switch.rotation.y = PI
	_generated_root.add_child(procedure_switch)

	var isolation_bed: Node3D = PropFactory.make_gurney()
	isolation_bed.position = Vector3(8.0, 0.0, -5.55)
	isolation_bed.rotation.y = PI
	_generated_root.add_child(isolation_bed)
	var isolation_cabinet: Node3D = PropFactory.make_cabinet(0.82, 1.86, 0.50, true)
	isolation_cabinet.position = Vector3(10.65, 0.0, -6.70)
	isolation_cabinet.rotation.y = PI
	_generated_root.add_child(isolation_cabinet)
	_add_wall_clock(Vector3(6.45, 3.27, -7.47), 0.0)

	var records_desk: Node3D = PropFactory.make_desk()
	records_desk.position = Vector3(16.15, 0.0, -5.52)
	records_desk.rotation.y = PI
	_generated_root.add_child(records_desk)
	var records_cabinet: Node3D = PropFactory.make_cabinet(0.76, 1.9, 0.48, false)
	records_cabinet.position = Vector3(18.45, 0.0, -6.55)
	_generated_root.add_child(records_cabinet)
	var records_crt: Node3D = PropFactory.make_crt_monitor()
	records_crt.position = Vector3(16.15, 0.92, -5.52)
	records_crt.rotation.y = 0.0
	_generated_root.add_child(records_crt)

	# South rooms: nurse station, ward bed, tile washroom, staff room, supply cage.
	var nurse_desk: Node3D = PropFactory.make_desk()
	nurse_desk.position = Vector3(-16.0, 0.0, 5.70)
	_generated_root.add_child(nurse_desk)
	var nurse_crt: Node3D = PropFactory.make_crt_monitor()
	nurse_crt.position = Vector3(-16.0, 0.92, 5.70)
	nurse_crt.rotation.y = PI
	_generated_root.add_child(nurse_crt)
	var nurse_chair: Node3D = PropFactory.make_chair(true)
	nurse_chair.position = Vector3(-13.85, 0.28, 4.60)
	nurse_chair.rotation.y = -0.72
	_generated_root.add_child(nurse_chair)
	_add_wall_clock(Vector3(-17.3, 3.24, 7.43), PI)

	var south_bed: Node3D = PropFactory.make_gurney()
	south_bed.position = Vector3(-8.0, 0.0, 5.64)
	south_bed.rotation.y = PI * 0.83
	_generated_root.add_child(south_bed)
	var south_locker: Node3D = PropFactory.make_cabinet(0.74, 1.75, 0.46, true)
	south_locker.position = Vector3(-10.82, 0.0, 6.58)
	south_locker.rotation.y = PI
	_generated_root.add_child(south_locker)

	for sink_x: float in [-1.10, 1.10]:
		var sink: Node3D = PropFactory.make_sink_and_mirror()
		sink.position = Vector3(sink_x, 0.0, 7.0)
		sink.rotation.y = PI
		_generated_root.add_child(sink)
	var washroom_cabinet: Node3D = PropFactory.make_cabinet(0.62, 1.6, 0.38, false)
	washroom_cabinet.position = Vector3(2.55, 0.0, 4.35)
	washroom_cabinet.rotation.y = -PI * 0.5
	_generated_root.add_child(washroom_cabinet)
	_add_wall_label(
		"BASIN / 03", Vector3(0.0, 3.44, 7.43), PI, Color(0.59, 0.63, 0.58, 0.9), 0.0055
	)

	var staff_table: Node3D = PropFactory.make_table(1.46, 0.82, 0.76)
	staff_table.position = Vector3(7.8, 0.0, 5.35)
	_generated_root.add_child(staff_table)
	var staff_crt: Node3D = PropFactory.make_crt_monitor()
	staff_crt.position = Vector3(7.8, 0.85, 5.35)
	staff_crt.rotation.y = PI
	_generated_root.add_child(staff_crt)
	var staff_chair: Node3D = PropFactory.make_chair(true)
	staff_chair.position = Vector3(6.05, 0.12, 4.50)
	staff_chair.rotation.y = PI * 0.62
	_generated_root.add_child(staff_chair)
	var staff_locker: Node3D = PropFactory.make_cabinet(0.72, 1.84, 0.48, true)
	staff_locker.position = Vector3(10.5, 0.0, 6.57)
	_generated_root.add_child(staff_locker)

	var supply_cabinet_a: Node3D = PropFactory.make_cabinet(0.80, 1.92, 0.48, true)
	supply_cabinet_a.position = Vector3(14.25, 0.0, 6.58)
	supply_cabinet_a.rotation.y = PI
	_generated_root.add_child(supply_cabinet_a)
	var supply_cabinet_b: Node3D = PropFactory.make_cabinet(0.76, 1.78, 0.44, false)
	supply_cabinet_b.position = Vector3(17.20, 0.0, 6.58)
	supply_cabinet_b.rotation.y = PI
	_generated_root.add_child(supply_cabinet_b)
	var tipped_supply_chair: Node3D = PropFactory.make_chair(true)
	tipped_supply_chair.position = Vector3(15.50, 0.25, 4.45)
	tipped_supply_chair.rotation.y = 0.65
	_generated_root.add_child(tipped_supply_chair)

	# A small handful of corridor obstructions reads as abandoned but leaves a navigable lane.
	var corridor_cart: Node3D = PropFactory.make_gurney()
	corridor_cart.position = Vector3(-2.6, 0.0, 0.78)
	corridor_cart.rotation.y = PI * 0.50
	_generated_root.add_child(corridor_cart)
	var corridor_chair: Node3D = PropFactory.make_chair(true)
	corridor_chair.position = Vector3(6.0, 0.18, -0.44)
	corridor_chair.rotation.y = 0.2
	_generated_root.add_child(corridor_chair)
	var corridor_crt: Node3D = PropFactory.make_crt_monitor()
	corridor_crt.position = Vector3(11.6, 0.025, 0.58)
	corridor_crt.rotation.y = -0.35
	_generated_root.add_child(corridor_crt)
	var corridor_cabinet: Node3D = PropFactory.make_cabinet(0.72, 1.72, 0.44, true)
	corridor_cabinet.position = Vector3(14.0, 0.0, -1.18)
	corridor_cabinet.rotation.y = PI * 0.5
	_generated_root.add_child(corridor_cabinet)

	# Isolation straps and restraint loops, kept as small details rather than gameplay props.
	for restraint_x: float in [7.45, 8.55]:
		PropFactory.box_piece(
			_generated_root,
			Vector3(0.10, 0.045, 0.38),
			Vector3(restraint_x, 0.91, -5.55),
			Materials.rusted_metal(),
			Vector3(0.0, 0.0, -0.08),
			false,
			"LeatherRestraintStrap"
		)
		PropFactory.box_piece(
			_generated_root,
			Vector3(0.05, 0.08, 0.06),
			Vector3(restraint_x, 0.93, -5.55),
			Materials.brushed_steel(),
			Vector3.ZERO,
			false,
			"StrapBuckle"
		)


func _add_wall_clock(position: Vector3, yaw: float) -> void:
	var clock: Node3D = PropFactory.make_wall_clock()
	clock.position = position
	clock.rotation.y = yaw
	_generated_root.add_child(clock)


func _build_wear_and_decals() -> void:
	var grime: Texture2D = Materials.grime_decal_texture()
	var graffiti: Texture2D = Materials.graffiti_decal_texture()
	var plaster: Material = Materials.exposed_plaster()
	var rust: Material = Materials.rusted_metal()

	for patch_index: int in range(22):
		var x_position: float = -18.0 + float((patch_index * 17) % 36)
		var y_position: float = 0.74 + float((patch_index * 11) % 25) * 0.12
		var width: float = 0.42 + float(patch_index % 4) * 0.19
		var height: float = 0.36 + float((patch_index + 2) % 5) * 0.16
		var side: float = -1.0 if patch_index % 2 == 0 else 1.0
		var wall_z: float = side * (CORRIDOR_HALF_WIDTH - 0.22)
		var peel: MeshInstance3D = MeshInstance3D.new()
		peel.name = "PeelingPaintExposingWetPlaster"
		peel.mesh = PropFactory.make_wall_peel_mesh(width, height, patch_index + 41)
		peel.material_override = plaster
		peel.position = Vector3(x_position, y_position, wall_z)
		if side > 0.0:
			peel.rotation.y = PI
		peel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_generated_root.add_child(peel)
		if patch_index % 3 == 0:
			_add_decal(
				_generated_root,
				grime,
				Vector3(x_position + 0.38, y_position - 0.45, wall_z - side * 0.015),
				Vector3(0.82, 1.18, 0.22),
				Vector3(0.0, PI if side < 0.0 else 0.0, 0.0),
				Color(0.56, 0.61, 0.56, 0.85)
			)

	# Water intrusion tracks with irregular spurs and corrosion bloom at floor level.
	for leak_x: float in [-16.8, -9.4, -1.2, 7.2, 15.3]:
		for side: float in [-1.0, 1.0]:
			var base_z: float = side * (CORRIDOR_HALF_WIDTH - 0.22)
			var drip_points: PackedVector3Array = PackedVector3Array(
				[
					Vector3(leak_x, 3.42, base_z),
					Vector3(leak_x + 0.04, 2.88, base_z),
					Vector3(leak_x - 0.03, 2.25, base_z),
					Vector3(leak_x + 0.02, 1.45, base_z),
					Vector3(leak_x + 0.14, 0.76, base_z)
				]
			)
			var drip: Node3D = PropFactory.make_pipe_run(drip_points, 0.014, rust)
			drip.name = "CorrosionRunoffStreak"
			_generated_root.add_child(drip)

	for graffiti_x: float in [-13.5, -3.1, 9.6, 17.2]:
		for side: float in [-1.0, 1.0]:
			var wall_z: float = side * (CORRIDOR_HALF_WIDTH - 0.22)
			_add_decal(
				_generated_root,
				graffiti,
				Vector3(graffiti_x, 1.82, wall_z),
				Vector3(0.98, 0.78, 0.24),
				Vector3(0.0, PI if side < 0.0 else 0.0, 0.0),
				Color(0.82, 0.53, 0.40, 0.88)
			)
			_add_label(
				"DON'T LOOK",
				Vector3(graffiti_x, 1.80, wall_z - side * 0.04),
				PI if side < 0.0 else 0.0,
				Color(0.38, 0.16, 0.13, 0.85),
				0.007
			)

	# Smudged footprints and pooled damp patches on tiles are projected Decals.
	for stain_index: int in range(18):
		var x_position: float = -17.4 + float((stain_index * 13) % 35)
		var z_position: float = -1.65 + float((stain_index * 7) % 32) * 0.105
		var stain_width: float = 0.76 + float(stain_index % 4) * 0.29
		var stain_depth: float = 0.62 + float((stain_index + 2) % 3) * 0.24
		_add_decal(
			_generated_root,
			grime,
			Vector3(x_position, 0.055, z_position),
			Vector3(stain_width, stain_depth, 0.18),
			Vector3(-PI * 0.5, 0.0, float(stain_index % 4) * 0.17),
			Color(0.58, 0.62, 0.57, 0.82)
		)
	for puddle_index: int in range(5):
		var puddle_x: float = 23.0 + float(puddle_index) * 2.6
		_add_decal(
			_generated_root,
			grime,
			Vector3(puddle_x, 0.055, -4.4 + float(puddle_index % 3) * 3.7),
			Vector3(2.1, 1.25, 0.2),
			Vector3(-PI * 0.5, 0.0, 0.23 * float(puddle_index)),
			Color(0.40, 0.49, 0.47, 0.77)
		)

	# Stained plaster above the ward windows and a few red-brown hand marks.
	for side: float in [-1.0, 1.0]:
		for window_x: float in ROOM_DOOR_CENTERS:
			_add_decal(
				_generated_root,
				grime,
				Vector3(window_x + 0.8, 3.25, side * (SIDE_WALL_Z - 0.24)),
				Vector3(1.35, 0.72, 0.26),
				Vector3(0.0, PI if side < 0.0 else 0.0, 0.0),
				Color(0.52, 0.57, 0.53, 0.80)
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
	decal.name = "ProjectedDampGrimeOrGraffiti"
	decal.texture_albedo = texture
	decal.modulate = tint
	decal.position = position
	decal.rotation = rotation
	decal.size = size
	decal.upper_fade = 0.42
	decal.lower_fade = 0.35
	decal.normal_fade = 0.18
	parent.add_child(decal)


func _add_wall_label(
	text_value: String, position: Vector3, yaw: float, color: Color, pixel_size: float
) -> void:
	_add_label(text_value, position, yaw, color, pixel_size)


func _add_label(
	text_value: String, position: Vector3, yaw: float, color: Color, pixel_size: float
) -> void:
	var label: Label3D = Label3D.new()
	label.name = "FadedInstitutionalSignage"
	label.text = text_value
	label.position = position
	label.rotation.y = yaw
	label.pixel_size = pixel_size
	label.font_size = 34
	label.modulate = color
	label.outline_size = 4
	label.outline_modulate = Color(0.045, 0.055, 0.052, 0.95)
	label.shaded = true
	label.no_depth_test = false
	_generated_root.add_child(label)


func _build_lighting() -> void:
	# Cold, soft ambient pools keep corners legible without filling every shadow.
	for light_index: int in range(5):
		var light_x: float = -16.0 + float(light_index) * 8.0
		var fixture: Node3D = PropFactory.make_fluorescent_fixture()
		fixture.position = Vector3(light_x, 4.28, 0.0)
		_generated_root.add_child(fixture)
		var ceiling_light: OmniLight3D = _new_omni(
			"SicklyCeilingPool",
			Vector3(light_x, 3.92, 0.0),
			Color(0.72, 0.86, 0.74, 1.0),
			1.12,
			7.3,
			false
		)
		_generated_root.add_child(ceiling_light)
		if light_index == 2:
			_flicker_lamp = ceiling_light

	# Room fixtures are lower-energy and unshadowed; one shadowed flashlight does the close work.
	for side: float in [-1.0, 1.0]:
		for room_x: float in ROOM_DOOR_CENTERS:
			var room_fixture: Node3D = PropFactory.make_fluorescent_fixture()
			room_fixture.position = Vector3(room_x, 4.25, side * 5.05)
			room_fixture.scale = Vector3(0.72, 0.72, 0.72)
			_generated_root.add_child(room_fixture)
			var room_light: OmniLight3D = _new_omni(
				"DimWardFill",
				Vector3(room_x, 3.70, side * 5.05),
				Color(0.68, 0.79, 0.70, 1.0),
				0.66,
				4.9,
				false
			)
			_generated_root.add_child(room_light)

	# Two cold window shafts and small corner fills preserve silhouettes in the wards.
	for side: float in [-1.0, 1.0]:
		for window_x: float in [-8.0, 8.0]:
			var moonbeam: SpotLight3D = SpotLight3D.new()
			moonbeam.name = "BlueMoonlightThroughBrokenGlass"
			moonbeam.position = Vector3(window_x, 3.0, side * 8.12)
			moonbeam.rotation.y = PI if side < 0.0 else 0.0
			moonbeam.light_color = Color(0.43, 0.61, 0.69, 1.0)
			moonbeam.light_energy = 1.7
			moonbeam.spot_range = 8.0
			moonbeam.spot_angle = 48.0
			moonbeam.shadow_enabled = false
			_generated_root.add_child(moonbeam)

	var exit_lamp: OmniLight3D = _new_omni(
		"RedEmergencyExitSpill",
		Vector3(18.7, 2.8, 0.0),
		Color(0.92, 0.18, 0.10, 1.0),
		0.75,
		5.0,
		false
	)
	_generated_root.add_child(exit_lamp)
	var yard_lamp: OmniLight3D = _new_omni(
		"SodiumLampInRainCourt",
		Vector3(28.0, 3.45, 4.8),
		Color(0.66, 0.79, 0.67, 1.0),
		1.30,
		9.0,
		false
	)
	_generated_root.add_child(yard_lamp)
	var rim_fill_left: OmniLight3D = _new_omni(
		"SoftCornerBounce_Left",
		Vector3(-18.0, 2.7, 0.0),
		Color(0.45, 0.59, 0.64, 1.0),
		0.34,
		6.5,
		false
	)
	var rim_fill_right: OmniLight3D = _new_omni(
		"SoftCornerBounce_Right",
		Vector3(16.5, 2.65, 0.0),
		Color(0.54, 0.66, 0.61, 1.0),
		0.30,
		6.5,
		false
	)
	_generated_root.add_child(rim_fill_left)
	_generated_root.add_child(rim_fill_right)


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
