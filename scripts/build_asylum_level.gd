@tool
extends Node3D

## Macro- and micro-rework of level 01: the 84 x 44 m St. Jude Asylum complex.
## One CSGCombiner3D shell (all unions first, then all subtractions) supplies the
## hermetic two-storey architecture and its collision; props, lighting, decals,
## graffiti and micro-detail are layered on top under `GeneratedAsylum`.

const Materials = preload("res://scripts/procedural_materials.gd")
const PropFactory = preload("res://scripts/prop_factory.gd")

# --- Complex footprint: 84 x 44 m (yard 35 x 44 + building 49 x 30) ---------
const COMPLEX_LENGTH: float = 84.0
const COMPLEX_WIDTH: float = 44.0
const COMPLEX_Z_HALF: float = 22.0
const YARD_X_MIN: float = -35.0
const YARD_X_MAX: float = 0.0
const YARD_LENGTH: float = 35.0

# --- Building outer shell ---------------------------------------------------
const BUILDING_X_MIN: float = 0.0
const BUILDING_X_MAX: float = 49.0
const WEST_SECTION_X_MAX: float = 23.4
const WEST_Z_HALF: float = 13.7
const EAST_Z_HALF: float = 18.0
const EXTERIOR_WALL: float = 0.7
const PARTITION_WALL: float = 0.35

# --- Atrium interior (nominal 22 x 26 m, double height 9.6 m) ---------------
const ATRIUM_X_MIN: float = 0.7
const ATRIUM_X_MAX: float = 22.7
const ATRIUM_Z_HALF: float = 13.0
const ATRIUM_CENTER_X: float = 11.7

# --- Vertical levels --------------------------------------------------------
const GROUND_Y: float = 0.0
const UPPER_FLOOR_Y: float = 4.8
const UPPER_CEILING_Y: float = 4.4
const ROOF_Y: float = 9.6
const ROOF_UNDER_Y: float = 9.2
const WAINSCOT_HEIGHT: float = 1.35

# --- Upper gallery ring around the atrium void ------------------------------
const VOID_X_MIN: float = 3.2
const VOID_X_MAX: float = 20.2
const VOID_Z_HALF: float = 10.5

# --- East wing interior (wings B and C) -------------------------------------
const EAST_X_MIN: float = 23.4
const EAST_X_MAX: float = 48.3
const EAST_INTERIOR_Z_HALF: float = 17.3
const EAST_CENTER_X: float = 35.85

# --- Ground floor: two cell corridors and the cell banks --------------------
const CELL_PARTITION_Z: float = 12.125
const CORRIDOR_N_SOUTH_WALL_Z: float = 7.425
const CELL_WIDTH: float = 4.15
const CELL_CENTERS: Array[float] = [25.475, 29.625, 33.775, 37.925, 42.075, 46.225]
const MIDDLE_NORTH_WALL_X: Array[float] = [25.95, 32.4, 36.0, 41.6]
const MIDDLE_SOUTH_WALL_X: Array[float] = [25.95, 31.5, 35.5, 41.0]
const ROOM_DOOR_NORTH_X: Array[float] = [29.0, 34.2, 38.8, 45.0]
const ROOM_DOOR_SOUTH_X: Array[float] = [28.7, 33.5, 38.2, 44.7]

# --- Door and window sizes --------------------------------------------------
const CELL_DOOR_WIDTH: float = 1.5
const CELL_DOOR_HEIGHT: float = 2.66
const ROOM_DOOR_WIDTH: float = 1.42
const ROOM_DOOR_HEIGHT: float = 2.62
const WINDOW_WIDTH: float = 2.2
const WINDOW_HEIGHT: float = 1.6
const CELL_WINDOW_CENTER_Y: float = 3.0

# --- Grand staircase, gallery and catwalk -----------------------------------
const STAIR_FLIGHT1_X0: float = 5.0
const STAIR_FLIGHT1_X1: float = 9.2
const STAIR_LANDING_X1: float = 11.9
const STAIR_FLIGHT2_X1: float = 7.7
const STAIR_SOUTH_EDGE_Z: float = 7.6
const STAIR_FLIGHT2_SOUTH_Z: float = 10.6
const STAIR_STEP_COUNT: int = 15
const STAIR_STEP_RISE: float = 0.16
const STAIR_STEP_RUN: float = 0.28
const STAIR_HALF_HEIGHT: float = 2.4
const STAIR_OPENING_X0: float = 7.7
const STAIR_OPENING_X1: float = 12.3
const CATWALK_CENTER_X: float = 16.6
const CATWALK_WIDTH: float = 2.2
const CATWALK_DECK_Y: float = 6.7
const CATWALK_STAIR_X0: float = 15.5
const CATWALK_STAIR_X1: float = 17.7
const CATWALK_STAIR_NORTH_Z: float = 10.5
const CATWALK_STAIR_SOUTH_Z: float = 8.4
const CATWALK_STEP_COUNT: int = 10

# --- Field tents inside the atrium ------------------------------------------
const TENT_LENGTH: float = 5.5
const TENT_WIDTH: float = 7.0
const TENT_HEIGHT: float = 3.2

# --- Lighting policy --------------------------------------------------------
const FIXTURE_DROP: float = 0.04
const ROOM_LIGHT_ENERGY: float = 2.4
const ROOM_LIGHT_RANGE: float = 14.0

@export var build_on_ready: bool = true
@export var build_collision: bool = true

var _generated_root: Node3D
var _flicker_lamp: OmniLight3D
var _flicker_base_energy: float = 2.4
var _flicker_clock: float = 0.0
var _flicker_remaining: float = 0.0
var _next_flicker_at: float = 8.0
var _flicker_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _lightning_light: OmniLight3D
var _lightning_clock: float = 0.0
var _next_lightning_at: float = 6.0
var _lightning_steps: Array[float] = []
var _lightning_step_clock: float = 0.0


func _ready() -> void:
	_flicker_rng.seed = 240617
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
		_flicker_lamp.light_energy = _flicker_rng.randf_range(0.35, 1.15)
		if _flicker_remaining <= 0.0:
			_flicker_lamp.light_energy = _flicker_base_energy
		return
	_flicker_clock += delta
	if _flicker_clock >= _next_flicker_at:
		_flicker_clock = 0.0
		_next_flicker_at = _flicker_rng.randf_range(5.0, 13.0)
		_flicker_remaining = _flicker_rng.randf_range(0.16, 0.42)


func _update_lightning(delta: float) -> void:
	if _lightning_light == null:
		return
	if not _lightning_steps.is_empty():
		_lightning_step_clock -= delta
		if _lightning_step_clock <= 0.0:
			_lightning_light.light_energy = _lightning_steps.pop_front()
			_lightning_step_clock = 0.075
		return
	_lightning_clock += delta
	if _lightning_clock >= _next_lightning_at:
		_lightning_clock = 0.0
		_next_lightning_at = _flicker_rng.randf_range(7.0, 16.0)
		_lightning_steps = [3.6, 0.2, 2.5, 0.1, 1.5, 0.0]
		_lightning_step_clock = 0.0


func build_level() -> void:
	var previous: Node = get_node_or_null("GeneratedAsylum")
	if previous != null:
		remove_child(previous)
		previous.free()
	_generated_root = Node3D.new()
	_generated_root.name = "GeneratedAsylum"
	add_child(_generated_root)
	_flicker_lamp = null
	_lightning_light = null

	_build_csg_shell()
	_build_floor_surfaces()
	_build_architecture_trim()
	_build_grand_staircase_and_galleries()
	_build_doorways_and_windows()
	_build_engineering_networks()
	_build_room_dressing()
	_build_wear_and_decals()
	_build_graffiti()
	_build_lighting()
	_build_courtyard()
	_build_micro_details()


# --------------------------------------------------------------------------- #
# Placement helpers: every prop reaches the world through one of these so its
# Y coordinate equals the support surface by construction (asserted below).
# --------------------------------------------------------------------------- #


func place_on_floor(node: Node3D, x: float, z: float, floor_y: float, yaw: float = 0.0) -> void:
	node.position = Vector3(x, floor_y, z)
	node.rotation.y = yaw
	assert(absf(node.position.y - floor_y) < 0.0001, "prop must sit on its floor")


func place_on_surface(
	node: Node3D, x: float, z: float, surface_y: float, yaw: float = 0.0, y_offset: float = 0.0
) -> void:
	node.position = Vector3(x, surface_y + y_offset, z)
	node.rotation.y = yaw
	assert(absf(node.position.y - surface_y - y_offset) < 0.0001, "prop must rest on its support")


func attach_to_ceiling(node: Node3D, x: float, z: float, ceiling_y: float) -> void:
	node.position = Vector3(x, ceiling_y - FIXTURE_DROP, z)
	assert(absf(node.position.y - (ceiling_y - FIXTURE_DROP)) < 0.0001, "fixture flush to ceiling")


func attach_to_wall(node: Node3D, wall_point: Vector3, wall_normal: Vector3) -> void:
	var normal: Vector3 = wall_normal.normalized()
	node.position = wall_point + normal * 0.015
	node.rotation.y = atan2(normal.x, normal.z)


func _face_crt_toward(monitor: Node3D, target: Vector3) -> void:
	var direction: Vector3 = target - monitor.position
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return
	monitor.rotation.y = atan2(direction.x, direction.z)


func _new_omni(
	position: Vector3,
	energy: float,
	range_value: float,
	shadows: bool,
	color: Color = Color(1.0, 0.96, 0.90)
) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.position = position
	light.light_color = color
	light.light_energy = energy
	light.omni_range = range_value
	light.omni_attenuation = 1.42
	light.shadow_enabled = shadows
	light.light_indirect_energy = 0.22
	return light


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


func _build_csg_shell() -> void:
	var shell: CSGCombiner3D = CSGCombiner3D.new()
	shell.name = "CSG_StJude_84x44_HermeticTwoStoreyShell"
	shell.use_collision = build_collision
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var concrete: Material = Materials.cracked_concrete()
	var plaster: Material = Materials.hospital_plaster()
	var wainscot: Material = Materials.hospital_wainscot()
	var floor_core: Material = Materials.matte_linoleum()
	var yard_core: Material = Materials.wet_yard_concrete()

	# ---------------------------- ALL UNIONS --------------------------------
	# Ground slabs (building west wing, east wing, night yard).
	_add_csg_box(shell, Vector3(23.4, 0.5, 27.4), Vector3(11.7, -0.25, 0.0), floor_core)
	_add_csg_box(shell, Vector3(25.6, 0.5, 36.0), Vector3(36.2, -0.25, 0.0), floor_core)
	_add_csg_box(shell, Vector3(YARD_LENGTH, 0.5, 44.0), Vector3(-17.5, -0.25, 0.0), yard_core)

	# Full-height exterior walls (wainscot bands added at both storey levels).
	_add_wall_with_wainscot(
		shell, Vector3(EXTERIOR_WALL, 9.6, 27.4), Vector3(0.35, 4.8, 0.0), plaster, wainscot
	)
	_add_wall_with_wainscot(
		shell, Vector3(23.4, 9.6, EXTERIOR_WALL), Vector3(11.7, 4.8, 13.35), plaster, wainscot
	)
	_add_wall_with_wainscot(
		shell, Vector3(23.4, 9.6, EXTERIOR_WALL), Vector3(11.7, 4.8, -13.35), plaster, wainscot
	)
	_add_wall_with_wainscot(
		shell, Vector3(EXTERIOR_WALL, 9.6, 27.4), Vector3(23.05, 4.8, 0.0), plaster, wainscot
	)
	_add_wall_with_wainscot(
		shell, Vector3(EXTERIOR_WALL, 9.6, 4.3), Vector3(23.05, 4.8, 15.85), plaster, wainscot
	)
	_add_wall_with_wainscot(
		shell, Vector3(EXTERIOR_WALL, 9.6, 4.3), Vector3(23.05, 4.8, -15.85), plaster, wainscot
	)
	_add_wall_with_wainscot(
		shell, Vector3(25.6, 9.6, EXTERIOR_WALL), Vector3(36.2, 4.8, 17.65), plaster, wainscot
	)
	_add_wall_with_wainscot(
		shell, Vector3(25.6, 9.6, EXTERIOR_WALL), Vector3(36.2, 4.8, -17.65), plaster, wainscot
	)
	_add_wall_with_wainscot(
		shell, Vector3(EXTERIOR_WALL, 9.6, 36.0), Vector3(48.65, 4.8, 0.0), plaster, wainscot
	)

	# Upper floor slab over the east wing plus the four gallery ring strips.
	_add_csg_box(shell, Vector3(26.3, 0.4, 36.0), Vector3(35.85, 4.6, 0.0), concrete)
	_add_csg_box(shell, Vector3(2.5, 0.4, 21.0), Vector3(1.95, 4.6, 0.0), concrete)
	_add_csg_box(shell, Vector3(22.0, 0.4, 2.5), Vector3(11.7, 4.6, 11.75), concrete)
	_add_csg_box(shell, Vector3(22.0, 0.4, 2.5), Vector3(11.7, 4.6, -11.75), concrete)
	_add_csg_box(shell, Vector3(2.5, 0.4, 21.0), Vector3(21.45, 4.6, 0.0), concrete)

	# Roof slabs seal the whole complex: no holes to the empty sky.
	_add_csg_box(shell, Vector3(23.4, 0.4, 27.4), Vector3(11.7, 9.4, 0.0), concrete)
	_add_csg_box(shell, Vector3(25.6, 0.4, 36.0), Vector3(36.2, 9.4, 0.0), concrete)

	# Ground floor interior partitions (wing B).
	_add_wall_with_wainscot(
		shell,
		Vector3(24.9, 4.4, PARTITION_WALL),
		Vector3(35.85, 2.2, CELL_PARTITION_Z),
		plaster,
		wainscot
	)
	_add_wall_with_wainscot(
		shell,
		Vector3(22.35, 4.4, PARTITION_WALL),
		Vector3(37.125, 2.2, CORRIDOR_N_SOUTH_WALL_Z),
		plaster,
		wainscot
	)
	_add_wall_with_wainscot(
		shell,
		Vector3(24.9, 4.4, PARTITION_WALL),
		Vector3(35.85, 2.2, -CELL_PARTITION_Z),
		plaster,
		wainscot
	)
	_add_wall_with_wainscot(
		shell,
		Vector3(22.35, 4.4, PARTITION_WALL),
		Vector3(37.125, 2.2, -CORRIDOR_N_SOUTH_WALL_Z),
		plaster,
		wainscot
	)
	_add_wall_with_wainscot(
		shell, Vector3(22.525, 4.4, PARTITION_WALL), Vector3(37.0375, 2.2, 0.0), plaster, wainscot
	)
	for wall_x: float in MIDDLE_NORTH_WALL_X:
		_add_wall_with_wainscot(
			shell,
			Vector3(PARTITION_WALL, 4.4, 7.075),
			Vector3(wall_x, 2.2, 3.7125),
			plaster,
			wainscot
		)
	for wall_x: float in MIDDLE_SOUTH_WALL_X:
		_add_wall_with_wainscot(
			shell,
			Vector3(PARTITION_WALL, 4.4, 7.075),
			Vector3(wall_x, 2.2, -3.7125),
			plaster,
			wainscot
		)

	# Upper floor interior partitions (wing C).
	_add_wall_with_wainscot(
		shell, Vector3(24.9, 4.4, PARTITION_WALL), Vector3(35.85, 7.0, 2.375), plaster, wainscot
	)
	_add_wall_with_wainscot(
		shell, Vector3(24.9, 4.4, PARTITION_WALL), Vector3(35.85, 7.0, -2.375), plaster, wainscot
	)
	_add_wall_with_wainscot(
		shell, Vector3(18.075, 4.4, PARTITION_WALL), Vector3(39.2625, 7.0, 10.5), plaster, wainscot
	)
	for wall_x: float in [30.4, 35.6, 40.8]:
		_add_wall_with_wainscot(
			shell,
			Vector3(PARTITION_WALL, 4.4, 7.95),
			Vector3(wall_x, 7.0, 6.525),
			plaster,
			wainscot
		)
	for wall_x: float in [30.4, 40.8]:
		_add_wall_with_wainscot(
			shell, Vector3(PARTITION_WALL, 4.4, 6.8), Vector3(wall_x, 7.0, 13.9), plaster, wainscot
		)
	for wall_x: float in [29.4, 38.0]:
		_add_wall_with_wainscot(
			shell,
			Vector3(PARTITION_WALL, 4.4, 14.75),
			Vector3(wall_x, 7.0, -9.925),
			plaster,
			wainscot
		)

	# Perimeter fence: 6.5 m brick-concrete walls around the whole 84 x 44 m lot.
	var brick: Material = Materials.exposed_brick()
	_add_csg_box(shell, Vector3(0.5, 6.5, 44.4), Vector3(-35.0, 3.25, 0.0), brick)
	_add_csg_box(shell, Vector3(84.4, 6.5, 0.5), Vector3(7.0, 3.25, 22.0), brick)
	_add_csg_box(shell, Vector3(84.4, 6.5, 0.5), Vector3(7.0, 3.25, -22.0), brick)
	_add_csg_box(shell, Vector3(0.5, 6.5, 4.4), Vector3(49.0, 3.25, 20.0), brick)
	_add_csg_box(shell, Vector3(0.5, 6.5, 4.4), Vector3(49.0, 3.25, -20.0), brick)
	_add_csg_box(shell, Vector3(0.5, 6.5, 8.3), Vector3(0.0, 3.25, 17.85), brick)
	_add_csg_box(shell, Vector3(0.5, 6.5, 8.3), Vector3(0.0, 3.25, -17.85), brick)

	# -------------------------- ALL SUBTRACTIONS ----------------------------
	# Massive double courtyard gates in the atrium west wall (welded shut later).
	_add_csg_box(
		shell,
		Vector3(0.9, 4.7, 7.2),
		Vector3(0.35, 2.35, 0.0),
		concrete,
		CSGShape3D.OPERATION_SUBTRACTION
	)
	# Escape window at the end of the upper gallery corridor.
	_add_csg_box(
		shell,
		Vector3(0.9, 2.5, 3.2),
		Vector3(0.35, 6.05, 0.0),
		concrete,
		CSGShape3D.OPERATION_SUBTRACTION
	)
	# Atrium ground opening into the east wing passage.
	_add_csg_box(
		shell,
		Vector3(0.9, 3.5, 7.0),
		Vector3(23.05, 1.75, 0.0),
		concrete,
		CSGShape3D.OPERATION_SUBTRACTION
	)
	# Two gallery-level archways through the atrium east wall.
	for gallery_door_z: float in [7.0, -7.0]:
		_add_csg_box(
			shell,
			Vector3(0.9, 2.5, 4.0),
			Vector3(23.05, 6.05, gallery_door_z),
			concrete,
			CSGShape3D.OPERATION_SUBTRACTION
		)
	# Stair opening cut out of the north gallery strip (>= 2.8 m over every step).
	_add_csg_box(
		shell,
		Vector3(4.6, 0.9, 2.5),
		Vector3(10.0, 4.6, 11.75),
		concrete,
		CSGShape3D.OPERATION_SUBTRACTION
	)
	# Rain leak through the roof above the HV breach zone.
	_add_csg_box(
		shell,
		Vector3(1.3, 1.0, 1.3),
		Vector3(26.5, 9.4, 5.5),
		concrete,
		CSGShape3D.OPERATION_SUBTRACTION
	)
	# Twelve open cell gates (all doors were thrown wide during the riot).
	for cell_x: float in CELL_CENTERS:
		_add_csg_box(
			shell,
			Vector3(1.7, 2.8, 0.9),
			Vector3(cell_x, 1.4, CELL_PARTITION_Z),
			concrete,
			CSGShape3D.OPERATION_SUBTRACTION
		)
		_add_csg_box(
			shell,
			Vector3(1.7, 2.8, 0.9),
			Vector3(cell_x, 1.4, -CELL_PARTITION_Z),
			concrete,
			CSGShape3D.OPERATION_SUBTRACTION
		)
		# Barred cell windows in the exterior walls.
		_add_csg_box(
			shell,
			Vector3(2.5, 1.9, 1.0),
			Vector3(cell_x, CELL_WINDOW_CENTER_Y, 17.65),
			concrete,
			CSGShape3D.OPERATION_SUBTRACTION
		)
		_add_csg_box(
			shell,
			Vector3(2.5, 1.9, 1.0),
			Vector3(cell_x, CELL_WINDOW_CENTER_Y, -17.65),
			concrete,
			CSGShape3D.OPERATION_SUBTRACTION
		)
	# Ground floor room doors off both corridors.
	for door_x: float in ROOM_DOOR_NORTH_X:
		_add_csg_box(
			shell,
			Vector3(1.7, 2.8, 0.9),
			Vector3(door_x, 1.4, CORRIDOR_N_SOUTH_WALL_Z),
			concrete,
			CSGShape3D.OPERATION_SUBTRACTION
		)
	for door_x: float in ROOM_DOOR_SOUTH_X:
		_add_csg_box(
			shell,
			Vector3(1.7, 2.8, 0.9),
			Vector3(door_x, 1.4, -CORRIDOR_N_SOUTH_WALL_Z),
			concrete,
			CSGShape3D.OPERATION_SUBTRACTION
		)
	# Canteen serving hatch through the kitchen partition.
	_add_csg_box(
		shell,
		Vector3(0.9, 1.1, 1.1),
		Vector3(35.5, 1.7, -3.71),
		concrete,
		CSGShape3D.OPERATION_SUBTRACTION
	)
	# Upper corridor room doors.
	for door_x: float in [26.0, 33.0, 38.2, 44.0]:
		_add_csg_box(
			shell,
			Vector3(1.7, 2.8, 0.9),
			Vector3(door_x, 6.2, 2.375),
			concrete,
			CSGShape3D.OPERATION_SUBTRACTION
		)
	for door_x: float in [26.0, 33.5, 43.0]:
		_add_csg_box(
			shell,
			Vector3(1.7, 2.8, 0.9),
			Vector3(door_x, 6.2, -2.375),
			concrete,
			CSGShape3D.OPERATION_SUBTRACTION
		)
	# Sealed lab reached through the pharmacy, archive behind Dr. Rizor.
	_add_csg_box(
		shell,
		Vector3(1.5, 2.7, 0.9),
		Vector3(33.0, 6.2, 10.5),
		concrete,
		CSGShape3D.OPERATION_SUBTRACTION
	)
	_add_csg_box(
		shell,
		Vector3(1.5, 2.7, 0.9),
		Vector3(44.0, 6.2, 10.5),
		concrete,
		CSGShape3D.OPERATION_SUBTRACTION
	)
	# Atrium ground and upper windows (north and south walls).
	for window_x: float in [5.0, 17.0]:
		_add_csg_box(
			shell,
			Vector3(2.5, 1.9, 1.0),
			Vector3(window_x, 3.0, 13.35),
			concrete,
			CSGShape3D.OPERATION_SUBTRACTION
		)
		_add_csg_box(
			shell,
			Vector3(2.5, 1.9, 1.0),
			Vector3(window_x, 3.0, -13.35),
			concrete,
			CSGShape3D.OPERATION_SUBTRACTION
		)
	for window_x: float in [5.0, 11.0, 17.0]:
		_add_csg_box(
			shell,
			Vector3(2.5, 1.9, 1.0),
			Vector3(window_x, 7.0, 13.35),
			concrete,
			CSGShape3D.OPERATION_SUBTRACTION
		)
		_add_csg_box(
			shell,
			Vector3(2.5, 1.9, 1.0),
			Vector3(window_x, 7.0, -13.35),
			concrete,
			CSGShape3D.OPERATION_SUBTRACTION
		)
	# Upper wing windows: rear rooms face north, records and wards face south.
	for window_x: float in [26.0, 33.0, 38.0, 44.0]:
		_add_csg_box(
			shell,
			Vector3(2.4, 1.8, 1.0),
			Vector3(window_x, 7.0, 17.65),
			concrete,
			CSGShape3D.OPERATION_SUBTRACTION
		)
	for window_x: float in [26.0, 33.5, 43.0]:
		_add_csg_box(
			shell,
			Vector3(2.4, 1.8, 1.0),
			Vector3(window_x, 7.0, -17.65),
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


func _add_wall_with_wainscot(
	parent: CSGCombiner3D,
	size: Vector3,
	position: Vector3,
	wall_material: Material,
	wainscot_material: Material
) -> void:
	_add_csg_box(parent, size, position, wall_material)
	# Faded hospital paint band at ground level and again at the upper storey.
	for floor_y: float in [0.0, UPPER_FLOOR_Y]:
		var lower_height: float = minf(WAINSCOT_HEIGHT, size.y)
		var band_position: Vector3 = Vector3(position.x, floor_y + lower_height * 0.5, position.z)
		if (
			band_position.y - lower_height * 0.5 >= position.y - size.y * 0.5 - 0.01
			and (band_position.y + lower_height * 0.5 <= position.y + size.y * 0.5 + 0.01)
		):
			_add_csg_box(
				parent,
				Vector3(size.x + 0.02, lower_height, size.z + 0.02),
				band_position,
				wainscot_material
			)


func _build_floor_surfaces() -> void:
	var tile_material: StandardMaterial3D = Materials.matte_linoleum()
	tile_material.vertex_color_use_as_albedo = true
	# Atrium hall.
	_add_mesh(
		_generated_root,
		PropFactory.make_tile_grid(Vector2(22.0, 26.0), 0.84, 701),
		tile_material,
		Vector3(ATRIUM_CENTER_X, GROUND_Y + 0.012, 0.0),
		"AtriumPolishedTileField"
	)
	# East wing ground floor (both corridors, cells and service rooms).
	_add_mesh(
		_generated_root,
		PropFactory.make_tile_grid(Vector2(24.9, 34.6), 0.84, 709),
		tile_material,
		Vector3(EAST_CENTER_X, GROUND_Y + 0.012, 0.0),
		"EastWingGroundTileField"
	)
	# Night yard paving.
	var yard_material: StandardMaterial3D = Materials.matte_linoleum()
	yard_material.vertex_color_use_as_albedo = true
	_add_mesh(
		_generated_root,
		PropFactory.make_tile_grid(Vector2(YARD_LENGTH, 44.0), 1.16, 811),
		yard_material,
		Vector3(-17.5, GROUND_Y + 0.014, 0.0),
		"RainWashedYardPaving"
	)
	# Upper wing floor.
	_add_mesh(
		_generated_root,
		PropFactory.make_tile_grid(Vector2(24.9, 34.6), 0.84, 821),
		tile_material,
		Vector3(EAST_CENTER_X, UPPER_FLOOR_Y + 0.012, 0.0),
		"UpperWingTileField"
	)
	# Gallery ring strips (north strip split around the stair opening).
	_add_mesh(
		_generated_root,
		PropFactory.make_tile_grid(Vector2(2.5, 21.0), 0.84, 831),
		tile_material,
		Vector3(1.95, UPPER_FLOOR_Y + 0.012, 0.0),
		"GalleryWestStripTile"
	)
	_add_mesh(
		_generated_root,
		PropFactory.make_tile_grid(Vector2(7.0, 2.5), 0.84, 833),
		tile_material,
		Vector3(4.2, UPPER_FLOOR_Y + 0.012, 11.75),
		"GalleryNorthStripTileWestOfStair"
	)
	_add_mesh(
		_generated_root,
		PropFactory.make_tile_grid(Vector2(10.4, 2.5), 0.84, 837),
		tile_material,
		Vector3(17.5, UPPER_FLOOR_Y + 0.012, 11.75),
		"GalleryNorthStripTileEastOfStair"
	)
	_add_mesh(
		_generated_root,
		PropFactory.make_tile_grid(Vector2(22.0, 2.5), 0.84, 839),
		tile_material,
		Vector3(11.7, UPPER_FLOOR_Y + 0.012, -11.75),
		"GallerySouthStripTile"
	)
	_add_mesh(
		_generated_root,
		PropFactory.make_tile_grid(Vector2(2.5, 21.0), 0.84, 841),
		tile_material,
		Vector3(21.45, UPPER_FLOOR_Y + 0.012, 0.0),
		"GalleryEastStripTile"
	)
	# Recessed thresholds at every open cell gate.
	for cell_x: float in CELL_CENTERS:
		for wall_sign: float in [1.0, -1.0]:
			PropFactory.box_piece(
				_generated_root,
				Vector3(CELL_DOOR_WIDTH + 0.14, 0.035, 0.38),
				Vector3(cell_x, GROUND_Y + 0.038, wall_sign * CELL_PARTITION_Z),
				Materials.rusted_metal(),
				Vector3.ZERO,
				false,
				"RecessedCellGateThreshold"
			)
	# Corridor floor drains.
	for drain_x: float in [26.0, 33.0, 40.0, 46.0]:
		for drain_z: float in [9.8, -9.8]:
			var drain: Node3D = PropFactory.make_vent_grille(0.82, 0.12)
			drain.name = "CorridorFloorDrainGrille"
			place_on_floor(drain, drain_x, drain_z, GROUND_Y + 0.025)
			drain.rotation.x = PI * 0.5
			_generated_root.add_child(drain)


func _build_architecture_trim() -> void:
	var paint: Material = Materials.chipped_paint()
	var stone: Material = Materials.exposed_plaster()
	var rust: Material = Materials.rusted_metal()
	var beam: Material = Materials.cracked_concrete()

	# Skirting and crown moulding along both ground corridors.
	for side_sign: float in [1.0, -1.0]:
		var face_z: float = side_sign * (11.95 - 0.02)
		PropFactory.box_piece(
			_generated_root,
			Vector3(24.9, 0.17, 0.16),
			Vector3(EAST_CENTER_X, GROUND_Y + 0.14, face_z),
			paint,
			Vector3.ZERO,
			false,
			"CellHallSkirtingBoard"
		)
		PropFactory.box_piece(
			_generated_root,
			Vector3(24.9, 0.045, 0.12),
			Vector3(EAST_CENTER_X, UPPER_CEILING_Y - 0.54, face_z),
			rust,
			Vector3.ZERO,
			false,
			"CrownMouldingShadowReveal"
		)
		var corridor_face_z: float = side_sign * (7.6 - 0.02)
		PropFactory.box_piece(
			_generated_root,
			Vector3(22.35, 0.17, 0.16),
			Vector3(37.125, GROUND_Y + 0.14, corridor_face_z),
			paint,
			Vector3.ZERO,
			false,
			"CorridorServiceSkirtingBoard"
		)
	# Window sills, lintels and reveal pilasters for the twelve cell windows.
	for cell_x: float in CELL_CENTERS:
		for side_sign: float in [1.0, -1.0]:
			var wall_face_z: float = side_sign * (EAST_INTERIOR_Z_HALF - 0.02)
			PropFactory.box_piece(
				_generated_root,
				Vector3(WINDOW_WIDTH + 0.30, 0.13, 0.30),
				Vector3(cell_x, CELL_WINDOW_CENTER_Y - WINDOW_HEIGHT * 0.5 - 0.12, wall_face_z),
				stone,
				Vector3.ZERO,
				false,
				"HeavyCellWindowSill"
			)
			PropFactory.box_piece(
				_generated_root,
				Vector3(WINDOW_WIDTH + 0.30, 0.11, 0.30),
				Vector3(cell_x, CELL_WINDOW_CENTER_Y + WINDOW_HEIGHT * 0.5 + 0.12, wall_face_z),
				stone,
				Vector3.ZERO,
				false,
				"WornCellWindowLintel"
			)
			for jamb_sign: float in [-1.0, 1.0]:
				PropFactory.box_piece(
					_generated_root,
					Vector3(0.12, WINDOW_HEIGHT + 0.24, 0.26),
					Vector3(
						cell_x + jamb_sign * (WINDOW_WIDTH * 0.5 + 0.10),
						CELL_WINDOW_CENTER_Y,
						wall_face_z
					),
					paint,
					Vector3.ZERO,
					false,
					"RustedWindowRevealPilaster"
				)
	# Exposed ceiling cross beams and vents in the east wing.
	for beam_x: float in [25.0, 29.5, 34.0, 38.5, 43.0, 47.5]:
		PropFactory.box_piece(
			_generated_root,
			Vector3(0.30, 0.34, 34.2),
			Vector3(beam_x, UPPER_CEILING_Y - 0.20, 0.0),
			beam,
			Vector3.ZERO,
			false,
			"ExposedGroundCeilingCrossBeam"
		)
		PropFactory.box_piece(
			_generated_root,
			Vector3(0.30, 0.34, 34.2),
			Vector3(beam_x, ROOF_UNDER_Y - 0.20, 0.0),
			beam,
			Vector3.ZERO,
			false,
			"ExposedUpperCeilingCrossBeam"
		)
	for vent_x: float in [27.0, 35.0, 43.0]:
		for vent_z: float in [9.8, -9.8]:
			var vent: Node3D = PropFactory.make_ventilation_box()
			place_on_floor(vent, vent_x, vent_z, UPPER_CEILING_Y - 0.30)
			_generated_root.add_child(vent)
	# Massive concrete lintel over the courtyard gates.
	PropFactory.box_piece(
		_generated_root,
		Vector3(0.5, 0.55, 8.4),
		Vector3(0.5, 4.95, 0.0),
		beam,
		Vector3.ZERO,
		true,
		"GateReinforcedConcreteLintel"
	)


func _build_grand_staircase_and_galleries() -> void:
	var stair_root: Node3D = Node3D.new()
	stair_root.name = "GrandTwoFlightIntakeStaircase"
	var concrete: Material = Materials.cracked_concrete()
	var nosing: Material = Materials.rusted_metal()
	var steel: Material = Materials.brushed_steel()

	# Flight 1: ground -> half landing, rising east along the north wall.
	var tread_root: Node3D = Node3D.new()
	tread_root.name = "CastTreadsRisersAndSteelNosings"
	stair_root.add_child(tread_root)
	for step_index: int in range(STAIR_STEP_COUNT):
		var top_y: float = float(step_index + 1) * STAIR_STEP_RISE
		var step_center_x: float = STAIR_FLIGHT1_X0 + (float(step_index) + 0.5) * STAIR_STEP_RUN
		var step_front_x: float = STAIR_FLIGHT1_X0 + float(step_index + 1) * STAIR_STEP_RUN
		var step_center_z: float = (STAIR_SOUTH_EDGE_Z + VOID_Z_HALF) * 0.5
		var step_depth: float = VOID_Z_HALF - STAIR_SOUTH_EDGE_Z
		PropFactory.box_piece(
			tread_root,
			Vector3(STAIR_STEP_RUN + 0.035, 0.13, step_depth),
			Vector3(step_center_x, top_y - 0.065, step_center_z),
			concrete,
			Vector3.ZERO,
			false,
			"GrandStairTread_Flight1"
		)
		PropFactory.box_piece(
			tread_root,
			Vector3(0.075, STAIR_STEP_RISE, step_depth - 0.04),
			Vector3(step_front_x - 0.018, top_y - STAIR_STEP_RISE * 0.5, step_center_z),
			concrete,
			Vector3.ZERO,
			false,
			"ChippedStairRiser_Flight1"
		)
		PropFactory.box_piece(
			tread_root,
			Vector3(0.035, 0.022, step_depth - 0.08),
			Vector3(step_front_x - 0.045, top_y - 0.008, step_center_z),
			nosing,
			Vector3.ZERO,
			false,
			"WornSteelNosing_Flight1"
		)
	# Flight 2: half landing -> gallery, rising west over the stair opening.
	for step_index: int in range(STAIR_STEP_COUNT):
		var top_y: float = STAIR_HALF_HEIGHT + float(step_index + 1) * STAIR_STEP_RISE
		var step_center_x: float = STAIR_LANDING_X1 - (float(step_index) + 0.5) * STAIR_STEP_RUN
		var step_front_x: float = STAIR_LANDING_X1 - float(step_index + 1) * STAIR_STEP_RUN
		var step_center_z: float = (STAIR_FLIGHT2_SOUTH_Z + ATRIUM_Z_HALF) * 0.5
		var step_depth: float = ATRIUM_Z_HALF - STAIR_FLIGHT2_SOUTH_Z
		PropFactory.box_piece(
			tread_root,
			Vector3(STAIR_STEP_RUN + 0.035, 0.13, step_depth),
			Vector3(step_center_x, top_y - 0.065, step_center_z),
			concrete,
			Vector3.ZERO,
			false,
			"GrandStairTread_Flight2"
		)
		PropFactory.box_piece(
			tread_root,
			Vector3(0.075, STAIR_STEP_RISE, step_depth - 0.04),
			Vector3(step_front_x + 0.018, top_y - STAIR_STEP_RISE * 0.5, step_center_z),
			concrete,
			Vector3.ZERO,
			false,
			"ChippedStairRiser_Flight2"
		)
		PropFactory.box_piece(
			tread_root,
			Vector3(0.035, 0.022, step_depth - 0.08),
			Vector3(step_front_x + 0.045, top_y - 0.008, step_center_z),
			nosing,
			Vector3.ZERO,
			false,
			"WornSteelNosing_Flight2"
		)
	PropFactory.combine_mesh_children(tread_root)

	# Wide mid landing.
	var landing_size: Vector3 = Vector3(2.7, 0.3, 5.4)
	var landing_center: Vector3 = Vector3(10.55, STAIR_HALF_HEIGHT - 0.15, 10.3)
	PropFactory.box_piece(
		stair_root,
		landing_size,
		landing_center,
		concrete,
		Vector3.ZERO,
		true,
		"WideCastConcreteMidLanding"
	)
	var landing_body: StaticBody3D = StaticBody3D.new()
	landing_body.name = "MidLandingCollision"
	_add_collision_shape(landing_body, landing_size, landing_center, Vector3.ZERO)
	_generated_root.add_child(landing_body)

	# Continuous slope collisions keep CharacterBody3D climbing smoothly.
	var flight1_body: StaticBody3D = StaticBody3D.new()
	flight1_body.name = "Flight1AndLandingRampCollision"
	var flight1_shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	var half_step_depth: float = (VOID_Z_HALF - STAIR_SOUTH_EDGE_Z) * 0.5
	var step_mid_z: float = (STAIR_SOUTH_EDGE_Z + VOID_Z_HALF) * 0.5
	flight1_shape.points = PackedVector3Array(
		[
			Vector3(STAIR_FLIGHT1_X0, 0.0, step_mid_z - half_step_depth),
			Vector3(STAIR_FLIGHT1_X0, 0.0, step_mid_z + half_step_depth),
			Vector3(STAIR_LANDING_X1, 0.0, step_mid_z - half_step_depth),
			Vector3(STAIR_LANDING_X1, 0.0, step_mid_z + half_step_depth),
			Vector3(STAIR_FLIGHT1_X1, STAIR_HALF_HEIGHT, step_mid_z - half_step_depth),
			Vector3(STAIR_FLIGHT1_X1, STAIR_HALF_HEIGHT, step_mid_z + half_step_depth),
			Vector3(STAIR_LANDING_X1, STAIR_HALF_HEIGHT, step_mid_z - half_step_depth),
			Vector3(STAIR_LANDING_X1, STAIR_HALF_HEIGHT, step_mid_z + half_step_depth)
		]
	)
	var flight1_collision: CollisionShape3D = CollisionShape3D.new()
	flight1_collision.shape = flight1_shape
	flight1_body.add_child(flight1_collision)
	_generated_root.add_child(flight1_body)

	var flight2_body: StaticBody3D = StaticBody3D.new()
	flight2_body.name = "Flight2RampCollision"
	var flight2_shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	var flight2_depth: float = (ATRIUM_Z_HALF - STAIR_FLIGHT2_SOUTH_Z) * 0.5
	var flight2_mid_z: float = (STAIR_FLIGHT2_SOUTH_Z + ATRIUM_Z_HALF) * 0.5
	flight2_shape.points = PackedVector3Array(
		[
			Vector3(STAIR_FLIGHT2_X1, STAIR_HALF_HEIGHT, flight2_mid_z - flight2_depth),
			Vector3(STAIR_FLIGHT2_X1, STAIR_HALF_HEIGHT, flight2_mid_z + flight2_depth),
			Vector3(STAIR_LANDING_X1, STAIR_HALF_HEIGHT, flight2_mid_z - flight2_depth),
			Vector3(STAIR_LANDING_X1, STAIR_HALF_HEIGHT, flight2_mid_z + flight2_depth),
			Vector3(STAIR_FLIGHT2_X1, UPPER_FLOOR_Y, flight2_mid_z - flight2_depth),
			Vector3(STAIR_FLIGHT2_X1, UPPER_FLOOR_Y, flight2_mid_z + flight2_depth)
		]
	)
	var flight2_collision: CollisionShape3D = CollisionShape3D.new()
	flight2_collision.shape = flight2_shape
	flight2_body.add_child(flight2_collision)
	_generated_root.add_child(flight2_body)

	# Steel balustrades along both flights and the landing.
	var rails: Node3D = Node3D.new()
	rails.name = "BrushedSteelGrandStairBalustrade"
	for side_sign: float in [1.0, -1.0]:
		var rail_points: PackedVector3Array = PackedVector3Array()
		var mid_points: PackedVector3Array = PackedVector3Array()
		for point_index: int in range(6):
			var fraction: float = float(point_index) / 5.0
			var rail_x: float = lerpf(STAIR_FLIGHT1_X0, STAIR_FLIGHT1_X1, fraction)
			var rail_y: float = lerpf(0.0, STAIR_HALF_HEIGHT, fraction)
			var rail_z: float = step_mid_z + side_sign * (half_step_depth + 0.10)
			rail_points.append(Vector3(rail_x, rail_y + 0.96, rail_z))
			mid_points.append(Vector3(rail_x, rail_y + 0.50, rail_z))
		var upper_flight1: Node3D = PropFactory.make_pipe_run(rail_points, 0.046, steel)
		upper_flight1.name = "Flight1Handrail"
		rails.add_child(upper_flight1)
		var lower_flight1: Node3D = PropFactory.make_pipe_run(mid_points, 0.030, steel)
		lower_flight1.name = "Flight1MidRail"
		rails.add_child(lower_flight1)
		var rail2_points: PackedVector3Array = PackedVector3Array()
		for point_index: int in range(6):
			var fraction: float = float(point_index) / 5.0
			var rail_x: float = lerpf(STAIR_LANDING_X1, STAIR_FLIGHT2_X1, fraction)
			var rail_y: float = lerpf(STAIR_HALF_HEIGHT, UPPER_FLOOR_Y, fraction)
			var rail_z: float = flight2_mid_z + side_sign * (flight2_depth + 0.10)
			rail2_points.append(Vector3(rail_x, rail_y + 0.96, rail_z))
		var upper_flight2: Node3D = PropFactory.make_pipe_run(rail2_points, 0.046, steel)
		upper_flight2.name = "Flight2Handrail"
		rails.add_child(upper_flight2)
		for post_index: int in range(5):
			var fraction: float = float(post_index) / 4.0
			var post_x: float = lerpf(STAIR_FLIGHT1_X0, STAIR_FLIGHT1_X1, fraction)
			var post_y: float = lerpf(0.0, STAIR_HALF_HEIGHT, fraction)
			var post_z: float = step_mid_z + side_sign * (half_step_depth + 0.10)
			var post: Node3D = PropFactory.make_pipe_run(
				PackedVector3Array(
					[Vector3(post_x, post_y + 0.10, post_z), Vector3(post_x, post_y + 0.96, post_z)]
				),
				0.021,
				steel
			)
			post.name = "GrandStairBaluster"
			rails.add_child(post)
	# Landing guard rails.
	for side_sign: float in [1.0, -1.0]:
		var edge_z: float = 13.0 if side_sign > 0.0 else STAIR_SOUTH_EDGE_Z
		for edge_segment: Array in [
			[
				Vector3(STAIR_FLIGHT1_X1, STAIR_HALF_HEIGHT + 0.50, edge_z),
				Vector3(STAIR_LANDING_X1, STAIR_HALF_HEIGHT + 0.50, edge_z)
			],
			[
				Vector3(STAIR_FLIGHT1_X1, STAIR_HALF_HEIGHT + 1.00, edge_z),
				Vector3(STAIR_LANDING_X1, STAIR_HALF_HEIGHT + 1.00, edge_z)
			]
		]:
			var segment: Node3D = PropFactory.make_pipe_run(
				PackedVector3Array([edge_segment[0], edge_segment[1]]), 0.040, steel
			)
			segment.name = "LandingEdgeGuardRail"
			rails.add_child(segment)
		for post_x: float in [
			STAIR_FLIGHT1_X1 + 0.1,
			(STAIR_FLIGHT1_X1 + STAIR_LANDING_X1) * 0.5,
			STAIR_LANDING_X1 - 0.1
		]:
			var post: Node3D = PropFactory.make_pipe_run(
				PackedVector3Array(
					[
						Vector3(post_x, STAIR_HALF_HEIGHT, edge_z),
						Vector3(post_x, STAIR_HALF_HEIGHT + 1.02, edge_z)
					]
				),
				0.024,
				steel
			)
			post.name = "LandingGuardPost"
			rails.add_child(post)
	_generated_root.add_child(rails)

	# Void-edge gallery railings (stair mouth and catwalk stair stay open).
	_build_gallery_railings(steel)

	# Suspended metal catwalk across the atrium void.
	var catwalk: Node3D = PropFactory.make_catwalk(21.0, CATWALK_WIDTH, 1.45)
	catwalk.name = "SuspendedAtriumCatwalk"
	place_on_floor(catwalk, CATWALK_CENTER_X, 0.0, CATWALK_DECK_Y, PI * 0.5)
	_generated_root.add_child(catwalk)
	var catwalk_body: StaticBody3D = StaticBody3D.new()
	catwalk_body.name = "CatwalkDeckCollision"
	_add_collision_shape(
		catwalk_body,
		Vector3(CATWALK_WIDTH, 0.3, 21.0),
		Vector3(CATWALK_CENTER_X, CATWALK_DECK_Y - 0.15, 0.0),
		Vector3.ZERO
	)
	_generated_root.add_child(catwalk_body)

	# Steep industrial stair from the north gallery strip up onto the catwalk.
	var catwalk_stair_root: Node3D = Node3D.new()
	catwalk_stair_root.name = "CatwalkAccessStair"
	var catwalk_step_run: float = (
		(CATWALK_STAIR_NORTH_Z - CATWALK_STAIR_SOUTH_Z) / float(CATWALK_STEP_COUNT)
	)
	var catwalk_step_rise: float = (CATWALK_DECK_Y - UPPER_FLOOR_Y) / float(CATWALK_STEP_COUNT)
	var catwalk_stair_center_x: float = (CATWALK_STAIR_X0 + CATWALK_STAIR_X1) * 0.5
	for step_index: int in range(CATWALK_STEP_COUNT):
		var top_y: float = UPPER_FLOOR_Y + float(step_index + 1) * catwalk_step_rise
		var step_center_z: float = (
			CATWALK_STAIR_NORTH_Z - (float(step_index) + 0.5) * catwalk_step_run
		)
		PropFactory.box_piece(
			catwalk_stair_root,
			Vector3(CATWALK_STAIR_X1 - CATWALK_STAIR_X0, 0.12, catwalk_step_run + 0.03),
			Vector3(catwalk_stair_center_x, top_y - 0.06, step_center_z),
			concrete,
			Vector3.ZERO,
			false,
			"CatwalkStairTread"
		)
		PropFactory.box_piece(
			catwalk_stair_root,
			Vector3(CATWALK_STAIR_X1 - CATWALK_STAIR_X0 - 0.06, catwalk_step_rise, 0.07),
			Vector3(
				catwalk_stair_center_x,
				top_y - catwalk_step_rise * 0.5,
				step_center_z + catwalk_step_run * 0.5
			),
			nosing,
			Vector3.ZERO,
			false,
			"CatwalkStairRiser"
		)
	_generated_root.add_child(catwalk_stair_root)
	var catwalk_stair_body: StaticBody3D = StaticBody3D.new()
	catwalk_stair_body.name = "CatwalkStairRampCollision"
	var catwalk_stair_shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	catwalk_stair_shape.points = PackedVector3Array(
		[
			Vector3(CATWALK_STAIR_X0, UPPER_FLOOR_Y, CATWALK_STAIR_NORTH_Z),
			Vector3(CATWALK_STAIR_X1, UPPER_FLOOR_Y, CATWALK_STAIR_NORTH_Z),
			Vector3(CATWALK_STAIR_X0, UPPER_FLOOR_Y, CATWALK_STAIR_SOUTH_Z),
			Vector3(CATWALK_STAIR_X1, UPPER_FLOOR_Y, CATWALK_STAIR_SOUTH_Z),
			Vector3(CATWALK_STAIR_X0, CATWALK_DECK_Y, CATWALK_STAIR_SOUTH_Z),
			Vector3(CATWALK_STAIR_X1, CATWALK_DECK_Y, CATWALK_STAIR_SOUTH_Z)
		]
	)
	var catwalk_stair_collision: CollisionShape3D = CollisionShape3D.new()
	catwalk_stair_collision.shape = catwalk_stair_shape
	catwalk_stair_body.add_child(catwalk_stair_collision)
	_generated_root.add_child(catwalk_stair_body)


func _build_gallery_railings(steel: Material) -> void:
	var rail_segments: Array = [
		[Vector3(VOID_X_MIN, 0.0, VOID_Z_HALF), Vector3(STAIR_OPENING_X0, 0.0, VOID_Z_HALF)],
		[Vector3(STAIR_OPENING_X1, 0.0, VOID_Z_HALF), Vector3(CATWALK_STAIR_X0, 0.0, VOID_Z_HALF)],
		[Vector3(CATWALK_STAIR_X1, 0.0, VOID_Z_HALF), Vector3(VOID_X_MAX, 0.0, VOID_Z_HALF)],
		[Vector3(VOID_X_MIN, 0.0, -VOID_Z_HALF), Vector3(VOID_X_MAX, 0.0, -VOID_Z_HALF)],
		[Vector3(VOID_X_MIN, 0.0, -VOID_Z_HALF), Vector3(VOID_X_MIN, 0.0, VOID_Z_HALF)],
		[Vector3(VOID_X_MAX, 0.0, -VOID_Z_HALF), Vector3(VOID_X_MAX, 0.0, VOID_Z_HALF)]
	]
	for segment_data: Array in rail_segments:
		var start: Vector3 = segment_data[0]
		var end: Vector3 = segment_data[1]
		for rail_height: float in [0.52, 1.04]:
			var rail: Node3D = PropFactory.make_pipe_run(
				PackedVector3Array(
					[
						Vector3(start.x, UPPER_FLOOR_Y + rail_height, start.z),
						Vector3(end.x, UPPER_FLOOR_Y + rail_height, end.z)
					]
				),
				0.040 if rail_height > 0.8 else 0.028,
				steel
			)
			rail.name = "GalleryVoidEdgeHandrail"
			_generated_root.add_child(rail)
		var segment_length: float = Vector2(end.x - start.x, end.z - start.z).length()
		var post_count: int = maxi(2, int(segment_length / 2.4))
		for post_index: int in range(post_count + 1):
			var t: float = float(post_index) / float(post_count)
			var post_x: float = lerpf(start.x, end.x, t)
			var post_z: float = lerpf(start.z, end.z, t)
			var post: Node3D = PropFactory.make_pipe_run(
				PackedVector3Array(
					[
						Vector3(post_x, UPPER_FLOOR_Y, post_z),
						Vector3(post_x, UPPER_FLOOR_Y + 1.06, post_z)
					]
				),
				0.023,
				steel
			)
			post.name = "GalleryGuardPost"
			_generated_root.add_child(post)


func _build_doorways_and_windows() -> void:
	# All twelve cell gates stand thrown wide open after the accident.
	for cell_index: int in range(CELL_CENTERS.size()):
		var cell_x: float = CELL_CENTERS[cell_index]
		for side_sign: float in [1.0, -1.0]:
			var open_angle: float = 1.42 if side_sign > 0.0 else -1.42
			var cell_gate: Node3D = PropFactory.make_cell_door(
				CELL_DOOR_WIDTH, CELL_DOOR_HEIGHT, open_angle
			)
			place_on_floor(cell_gate, cell_x, side_sign * CELL_PARTITION_Z, GROUND_Y, 0.0)
			_generated_root.add_child(cell_gate)
			var cell_number: int = cell_index + 1 + (0 if side_sign > 0.0 else 6)
			_add_sign_panel(
				"CELL %02d" % [cell_number],
				Vector3(cell_x, GROUND_Y + 3.0, side_sign * (11.95 - 0.05)),
				PI if side_sign > 0.0 else 0.0,
				1.30,
				0.30,
				Materials.dark_steel(),
				Color(0.78, 0.80, 0.70, 0.98),
				0.0030,
				22
			)
	# Room doors off both corridors.
	var ground_room_names: Array[String] = [
		"SURGERY / OPERATING", "E.C.T. TREATMENT", "MORGUE / PATHOLOGY", "BOILER & GENERATOR"
	]
	for door_index: int in range(ROOM_DOOR_NORTH_X.size()):
		var door_x: float = ROOM_DOOR_NORTH_X[door_index]
		var north_door: Node3D = PropFactory.make_door_assembly(
			ROOM_DOOR_WIDTH, ROOM_DOOR_HEIGHT, PARTITION_WALL, -1.18
		)
		place_on_floor(north_door, door_x, CORRIDOR_N_SOUTH_WALL_Z, GROUND_Y, 0.0)
		_generated_root.add_child(north_door)
		_add_sign_panel(
			ground_room_names[door_index],
			Vector3(door_x, GROUND_Y + 3.0, CORRIDOR_N_SOUTH_WALL_Z + 0.195),
			0.0,
			2.10,
			0.34,
			Materials.dark_steel(),
			Color(0.80, 0.82, 0.72, 1.0),
			0.0031,
			21
		)
	var south_room_names: Array[String] = [
		"LAUNDRY", "KITCHEN", "MESS HALL / CANTEEN", "SUPPLY STORE"
	]
	for door_index: int in range(ROOM_DOOR_SOUTH_X.size()):
		var door_x: float = ROOM_DOOR_SOUTH_X[door_index]
		var south_door: Node3D = PropFactory.make_door_assembly(
			ROOM_DOOR_WIDTH, ROOM_DOOR_HEIGHT, PARTITION_WALL, 1.18
		)
		place_on_floor(south_door, door_x, -CORRIDOR_N_SOUTH_WALL_Z, GROUND_Y, 0.0)
		_generated_root.add_child(south_door)
		_add_sign_panel(
			south_room_names[door_index],
			Vector3(door_x, GROUND_Y + 3.0, -CORRIDOR_N_SOUTH_WALL_Z - 0.195),
			PI,
			1.90,
			0.34,
			Materials.dark_steel(),
			Color(0.80, 0.82, 0.72, 1.0),
			0.0031,
			21
		)
	# Upper corridor doors.
	var upper_north_names: Array[String] = [
		"HV SWITCH ROOM", "DR. RIZOR", "DR. CHEN", "PHARMACY BATCH #409-B"
	]
	var upper_north_x: Array[float] = [26.0, 33.0, 38.2, 44.0]
	for door_index: int in range(upper_north_x.size()):
		var door_x: float = upper_north_x[door_index]
		var upper_door: Node3D = PropFactory.make_door_assembly(
			ROOM_DOOR_WIDTH, ROOM_DOOR_HEIGHT, PARTITION_WALL, -1.18
		)
		place_on_floor(upper_door, door_x, 2.375, UPPER_FLOOR_Y, 0.0)
		_generated_root.add_child(upper_door)
		_add_sign_panel(
			upper_north_names[door_index],
			Vector3(door_x, UPPER_FLOOR_Y + 3.0, 2.375 - 0.21),
			PI,
			2.30,
			0.34,
			Materials.dark_steel(),
			Color(0.80, 0.82, 0.72, 1.0),
			0.0031,
			21
		)
	var upper_south_names: Array[String] = ["SEALED RECORDS", "WARD A / OBSERVATION", "WARD B"]
	var upper_south_x: Array[float] = [26.0, 33.5, 43.0]
	for door_index: int in range(upper_south_x.size()):
		var door_x: float = upper_south_x[door_index]
		var upper_door: Node3D = PropFactory.make_door_assembly(
			ROOM_DOOR_WIDTH, ROOM_DOOR_HEIGHT, PARTITION_WALL, 1.18
		)
		place_on_floor(upper_door, door_x, -2.375, UPPER_FLOOR_Y, 0.0)
		_generated_root.add_child(upper_door)
		_add_sign_panel(
			upper_south_names[door_index],
			Vector3(door_x, UPPER_FLOOR_Y + 3.0, -2.375 + 0.21),
			0.0,
			2.20,
			0.34,
			Materials.dark_steel(),
			Color(0.80, 0.82, 0.72, 1.0),
			0.0031,
			21
		)
	# Barred grilles in all twelve cell windows.
	for cell_x: float in CELL_CENTERS:
		for side_sign: float in [1.0, -1.0]:
			var grille: Node3D = PropFactory.make_window_grille(WINDOW_WIDTH, WINDOW_HEIGHT - 0.12)
			grille.position = Vector3(
				cell_x, CELL_WINDOW_CENTER_Y, side_sign * (EAST_INTERIOR_Z_HALF - 0.20)
			)
			grille.rotation.y = 0.0 if side_sign < 0.0 else PI
			_generated_root.add_child(grille)
	# Atrium windows.
	for window_x: float in [5.0, 17.0]:
		for side_sign: float in [1.0, -1.0]:
			var grille: Node3D = PropFactory.make_window_grille(WINDOW_WIDTH, WINDOW_HEIGHT - 0.12)
			grille.position = Vector3(window_x, 3.0, side_sign * (ATRIUM_Z_HALF - 0.20))
			grille.rotation.y = 0.0 if side_sign < 0.0 else PI
			_generated_root.add_child(grille)
	for window_x: float in [5.0, 11.0, 17.0]:
		for side_sign: float in [1.0, -1.0]:
			var grille: Node3D = PropFactory.make_window_grille(WINDOW_WIDTH, WINDOW_HEIGHT - 0.12)
			grille.position = Vector3(window_x, 7.0, side_sign * (ATRIUM_Z_HALF - 0.20))
			grille.rotation.y = 0.0 if side_sign < 0.0 else PI
			_generated_root.add_child(grille)
	# Upper wing exterior windows.
	for window_x: float in [26.0, 33.0, 38.0, 44.0]:
		var grille: Node3D = PropFactory.make_window_grille(WINDOW_WIDTH, WINDOW_HEIGHT - 0.12)
		grille.position = Vector3(window_x, 7.0, EAST_INTERIOR_Z_HALF - 0.20)
		grille.rotation.y = PI
		_generated_root.add_child(grille)
	for window_x: float in [26.0, 33.5, 43.0]:
		var grille: Node3D = PropFactory.make_window_grille(WINDOW_WIDTH, WINDOW_HEIGHT - 0.12)
		grille.position = Vector3(window_x, 7.0, -EAST_INTERIOR_Z_HALF + 0.20)
		grille.rotation.y = 0.0
		_generated_root.add_child(grille)

	_build_welded_courtyard_gates()
	_build_escape_window()


func _build_welded_courtyard_gates() -> void:
	var gates: Node3D = PropFactory.make_welded_gate(7.2, 4.6)
	gates.name = "WeldedDoubleCourtyardGates_FacingTheYard"
	place_on_floor(gates, 0.35, 0.0, GROUND_Y, PI * 0.5)
	_generated_root.add_child(gates)
	_add_sign_panel(
		"COURTYARD GATES — SEALED BY ORDER",
		Vector3(0.9, 5.35, 0.0),
		PI * 0.5,
		5.6,
		0.52,
		Materials.warning_paint(),
		Color(0.97, 0.78, 0.45, 1.0),
		0.0034,
		24
	)
	_add_spark_emitter(Vector3(0.62, 1.4, -1.6), Vector3(0.8, 0.5, -0.3))
	_add_spark_emitter(Vector3(0.62, 2.9, 1.2), Vector3(0.8, 0.6, 0.2))


func _build_escape_window() -> void:
	var escape_bars: Node3D = PropFactory.make_escape_bent_bars(3.0, 2.3)
	escape_bars.name = "EscapeWindowBars_BentOutwardOverTheYard"
	escape_bars.position = Vector3(0.35, 6.05, 0.0)
	escape_bars.rotation.y = PI * 0.5
	_generated_root.add_child(escape_bars)
	var canopy: Node3D = PropFactory.make_service_awning(4.0, 2.20)
	canopy.name = "RainBeatenCanopyBelowEscapeWindow"
	canopy.position = Vector3(-1.40, 2.70, 0.0)
	canopy.rotation.y = -PI * 0.5
	_generated_root.add_child(canopy)
	_add_sign_panel(
		"FIRE EXIT — YARD",
		Vector3(0.75, 7.55, 0.0),
		PI * 0.5,
		2.4,
		0.38,
		Materials.emergency_glow(),
		Color(1.0, 0.85, 0.70, 1.0),
		0.0032,
		22
	)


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
	sparks.visibility_aabb = AABB(-1.5, -1.5, -1.5, 3.0, 3.0, 3.0)
	sparks.process_material = process
	sparks.draw_pass_1 = spark_mesh
	_generated_root.add_child(sparks)


func _build_engineering_networks() -> void:
	var rust: Material = Materials.rusted_metal()
	var steel: Material = Materials.brushed_steel()
	var cable: Material = Materials.cable_material()

	# Steam, condensate and cable runs above both ground corridors.
	for corridor_z: float in [9.8, -9.8]:
		var main_points: PackedVector3Array = PackedVector3Array(
			[
				Vector3(EAST_X_MIN + 0.4, UPPER_CEILING_Y - 0.44, corridor_z + 1.4),
				Vector3(32.0, UPPER_CEILING_Y - 0.50, corridor_z + 1.4),
				Vector3(EAST_X_MAX - 0.4, UPPER_CEILING_Y - 0.44, corridor_z + 1.4)
			]
		)
		var main_pipe: Node3D = PropFactory.make_pipe_run(main_points, 0.075, rust, steel, 4.2)
		main_pipe.name = "GroundFloorSteamMain"
		_generated_root.add_child(main_pipe)
		var return_points: PackedVector3Array = PackedVector3Array(
			[
				Vector3(EAST_X_MIN + 0.4, UPPER_CEILING_Y - 0.66, corridor_z + 1.62),
				Vector3(36.0, UPPER_CEILING_Y - 0.72, corridor_z + 1.62),
				Vector3(EAST_X_MAX - 0.4, UPPER_CEILING_Y - 0.66, corridor_z + 1.62)
			]
		)
		var return_pipe: Node3D = PropFactory.make_pipe_run(return_points, 0.041, steel, rust, 5.8)
		return_pipe.name = "CondensateReturnPipe"
		_generated_root.add_child(return_pipe)
		PropFactory.box_piece(
			_generated_root,
			Vector3(24.0, 0.13, 0.23),
			Vector3(EAST_CENTER_X, UPPER_CEILING_Y - 0.84, corridor_z + 1.05),
			Materials.dark_steel(),
			Vector3.ZERO,
			false,
			"PerforatedCableTray"
		)
	# Upper corridor services.
	var upper_points: PackedVector3Array = PackedVector3Array(
		[
			Vector3(EAST_X_MIN + 0.4, ROOF_UNDER_Y - 0.46, 1.4),
			Vector3(34.0, ROOF_UNDER_Y - 0.52, 1.4),
			Vector3(EAST_X_MAX - 0.4, ROOF_UNDER_Y - 0.46, 1.4)
		]
	)
	var upper_pipe: Node3D = PropFactory.make_pipe_run(upper_points, 0.065, rust, steel, 4.6)
	upper_pipe.name = "UpperFloorHeatingMain"
	_generated_root.add_child(upper_pipe)

	# Risers with wheel valves on the ground corridors.
	for riser_x: float in [27.5, 35.5, 43.5]:
		for corridor_z: float in [11.5, -11.5]:
			var riser_points: PackedVector3Array = PackedVector3Array(
				[
					Vector3(riser_x, GROUND_Y + 0.28, corridor_z),
					Vector3(riser_x, GROUND_Y + 2.40, corridor_z),
					Vector3(riser_x + 0.08, UPPER_CEILING_Y - 0.50, corridor_z)
				]
			)
			var riser: Node3D = PropFactory.make_pipe_run(riser_points, 0.050, rust, steel, 3.0)
			riser.name = "CellHallWaterRiser"
			_generated_root.add_child(riser)
			var valve: Node3D = PropFactory.make_valve()
			place_on_floor(valve, riser_x, corridor_z, GROUND_Y + 1.15)
			if corridor_z < 0.0:
				valve.rotation.y = PI
			_generated_root.add_child(valve)

	# Hanging wire bundles (lost power during the breach).
	var wire_index: int = 0
	for wire_position: Array in [
		[8.0, 8.6, -4.0],
		[16.0, 8.6, 5.0],
		[28.0, 4.1, 9.8],
		[38.0, 4.1, -9.8],
		[45.0, 4.1, 9.8],
		[27.0, 8.8, 6.0],
		[44.0, 8.8, 4.0]
	]:
		var start: Vector3 = Vector3(
			float(wire_position[0]), float(wire_position[1]), float(wire_position[2])
		)
		var end: Vector3 = start + Vector3(1.1, -2.6, 0.7)
		var hanging: Node3D = PropFactory.make_hanging_wire(start, end, 0.42, cable)
		hanging.name = "LooseSaggingCeilingWire"
		_generated_root.add_child(hanging)
		wire_index += 1

	# High-voltage breach zone: gas mains along the walls with red valves.
	var gas_points: PackedVector3Array = PackedVector3Array(
		[
			Vector3(24.0, UPPER_FLOOR_Y + 3.60, 16.90),
			Vector3(27.5, UPPER_FLOOR_Y + 3.60, 16.90),
			Vector3(27.5, UPPER_FLOOR_Y + 3.30, 16.20),
			Vector3(30.0, UPPER_FLOOR_Y + 3.30, 16.20)
		]
	)
	var gas_main: Node3D = PropFactory.make_pipe_run(
		gas_points, 0.075, Materials.warning_paint(), Materials.rusted_metal(), 3.6
	)
	gas_main.name = "YellowGasMainThroughHVZone"
	_generated_root.add_child(gas_main)
	for gas_valve_x: float in [25.2, 28.8]:
		var gas_valve: Node3D = PropFactory.make_valve(Materials.emergency_glow())
		place_on_floor(gas_valve, gas_valve_x, 16.85, UPPER_FLOOR_Y + 3.20, PI * 0.5)
		_generated_root.add_child(gas_valve)
	_add_sign_panel(
		"GAS MAIN",
		Vector3(25.6, UPPER_FLOOR_Y + 2.85, 16.93),
		PI,
		1.70,
		0.36,
		Materials.warning_paint(),
		Color(0.96, 0.75, 0.43, 1.0),
		0.0035,
		24
	)
	# Boiler room thick mains with red handwheels.
	var boiler_main: PackedVector3Array = PackedVector3Array(
		[Vector3(43.0, 4.05, 4.6), Vector3(43.0, 4.05, 1.4), Vector3(47.6, 4.05, 1.4)]
	)
	var boiler_pipe: Node3D = PropFactory.make_pipe_run(
		boiler_main, 0.16, Materials.rusted_metal(), steel, 3.4
	)
	boiler_pipe.name = "BoilerHouseHighPressureHeader"
	_generated_root.add_child(boiler_pipe)
	for boiler_valve_position: Array in [[43.0, 3.62, 2.6], [46.4, 3.62, 1.4]]:
		var boiler_valve: Node3D = PropFactory.make_valve(Materials.emergency_glow())
		place_on_floor(
			boiler_valve,
			float(boiler_valve_position[0]),
			float(boiler_valve_position[2]),
			float(boiler_valve_position[1])
		)
		_generated_root.add_child(boiler_valve)
	_add_sign_panel(
		"STEAM MAIN — 12 ATM",
		Vector3(44.8, 3.30, 0.195),
		0.0,
		2.60,
		0.36,
		Materials.warning_paint(),
		Color(0.96, 0.75, 0.43, 1.0),
		0.0033,
		22
	)


func _build_room_dressing() -> void:
	var wood: Material = Materials.old_wood()
	var rubber: Material = Materials.rubber()
	var rust: Material = Materials.rusted_metal()
	var steel: Material = Materials.brushed_steel()

	# Massive square columns carrying the 9.6 m atrium roof.
	for column_position: Array in [
		[ATRIUM_CENTER_X - 7.5, 8.5],
		[ATRIUM_CENTER_X - 7.5, -8.5],
		[ATRIUM_CENTER_X + 7.7, 8.5],
		[ATRIUM_CENTER_X + 7.7, -8.5]
	]:
		PropFactory.box_piece(
			_generated_root,
			Vector3(0.95, 9.6, 0.95),
			Vector3(float(column_position[0]), 4.8, float(column_position[1])),
			Materials.cracked_concrete(),
			Vector3.ZERO,
			true,
			"CrackedConcreteAtriumColumn"
		)
	# Black rubber matting at the tent camp and intake zone.
	var tent_matting: Node3D = PropFactory.make_rubber_matting(7.2, 4.8, true)
	tent_matting.name = "MudGuardTentMatting"
	place_on_floor(tent_matting, 14.4, -7.0, GROUND_Y + 0.018)
	_generated_root.add_child(tent_matting)
	var intake_matting: Node3D = PropFactory.make_rubber_matting(6.0, 4.4, true)
	intake_matting.name = "IntakeDeskMatting"
	place_on_floor(intake_matting, 9.5, 3.2, GROUND_Y + 0.018)
	_generated_root.add_child(intake_matting)

	# Three field army-medical tents standing on the atrium floor.
	var tent_positions: Array = [[7.6, -7.0, 0.0], [14.5, -7.0, PI * 0.5], [15.5, 4.5, PI * 0.5]]
	for tent_data: Array in tent_positions:
		var tent_x: float = float(tent_data[0])
		var tent_z: float = float(tent_data[1])
		var tent_yaw: float = float(tent_data[2])
		var tent: Node3D = PropFactory.make_triage_tent(5.5, 7.0, 3.2)
		tent.name = "FieldArmyMedicalTent_OpenEntrance"
		place_on_floor(tent, tent_x, tent_z, GROUND_Y + 0.01, tent_yaw)
		_generated_root.add_child(tent)
		_build_tent_interior(tent_x, tent_z, tent_yaw)

	# Semicircular reception counter with a broken glass top.
	var reception: Node3D = PropFactory.make_reception_desk_curved(2.6)
	reception.name = "AsylumReceptionDesk_BrokenGlassTop"
	place_on_floor(reception, 6.0, 0.0, GROUND_Y)
	_generated_root.add_child(reception)

	# CRT intake monitors strictly screen-to-player, keyboards, folders, phone.
	_build_intake_desk_cluster()
	# Rotated filing tower and wall clock.
	var tower: Node3D = PropFactory.make_filing_cabinet_tower(
		3, 0.46, 0.62, 1.35, Materials.chipped_paint(), true
	)
	tower.name = "OverturnedIntakeFilingTower"
	tower.position = Vector3(9.6, GROUND_Y + 0.46, 3.4)
	tower.rotation = Vector3(PI * 0.5, 0.0, PI * 0.35)
	_generated_root.add_child(tower)
	_add_wall_clock(Vector3(0.76, GROUND_Y + 3.35, 0.0), PI * 0.5)

	# Emergency exit and transfer signage over the gates.
	_add_sign_panel(
		"ST. JUDE ASYLUM — TRANSFER: MERCER DEPT. OF HEALTH",
		Vector3(6.4, GROUND_Y + 3.8, 0.0),
		PI * 0.5,
		9.6,
		0.95,
		Materials.dark_steel(),
		Color(0.86, 0.89, 0.84, 1.0),
		0.0036,
		128
	)
	for rod_z: float in [-4.2, 4.2]:
		PropFactory.box_piece(
			_generated_root,
			Vector3(0.07, 5.10, 0.07),
			Vector3(6.4, GROUND_Y + 6.35, rod_z),
			steel,
			Vector3.ZERO,
			false,
			"SignSuspensionRod"
		)
	_add_sign_panel(
		"EMERGENCY EXIT",
		Vector3(1.2, GROUND_Y + 4.35, -4.0),
		PI * 0.5,
		2.50,
		0.38,
		Materials.emergency_glow(),
		Color(1.0, 0.86, 0.72, 1.0),
		0.0033,
		19
	)

	# Medical station on the catwalk deck.
	var gurney_a: Node3D = PropFactory.make_gurney()
	gurney_a.name = "AbandonedGurney_Atrium"
	place_on_floor(gurney_a, 12.5, 9.4, GROUND_Y, 0.55)
	_generated_root.add_child(gurney_a)
	var gurney_b: Node3D = PropFactory.make_gurney()
	gurney_b.name = "TippedGurneyUnderStair"
	place_on_floor(gurney_b, 7.0, 9.0, GROUND_Y, 1.35)
	gurney_b.rotation.x = 0.18
	_generated_root.add_child(gurney_b)
	for gurney_position: Array in [[12.5, 8.6, GROUND_Y], [7.0, 8.2, GROUND_Y]]:
		var stretcher_screen: Node3D = PropFactory.make_screen(0.68, 0.62, 1.05)
		stretcher_screen.name = "TriageMonitorScreen"
		place_on_floor(
			stretcher_screen,
			float(gurney_position[0]),
			float(gurney_position[1]),
			float(gurney_position[2]),
			PI
		)
		_generated_root.add_child(stretcher_screen)
	var overhead_spot: OmniLight3D = _new_omni(
		Vector3(11.0, 7.6, 5.0), ROOM_LIGHT_ENERGY, ROOM_LIGHT_RANGE, false
	)
	overhead_spot.light_color = Color(1.0, 0.95, 0.87)
	overhead_spot.omni_range = 12.0
	_generated_root.add_child(overhead_spot)
	var catwalk_screen: Node3D = PropFactory.make_screen(0.72, 0.66, 1.08)
	catwalk_screen.name = "CatwalkVitalsMonitor"
	place_on_floor(catwalk_screen, 16.5, -8.0, CATWALK_DECK_Y + 0.16, 0.0)
	_generated_root.add_child(catwalk_screen)

	# Atrium floor debris and overturned seating.
	var debris_crate: Node3D = PropFactory.make_med_crate(0.62, 0.44, 0.46)
	debris_crate.name = "DroppedFieldMedicineCrate"
	place_on_floor(debris_crate, 18.8, 10.6, GROUND_Y, 0.7)
	_generated_root.add_child(debris_crate)
	var overturned_chair: Node3D = PropFactory.make_chair(true)
	overturned_chair.name = "OverturnedReceptionChair"
	overturned_chair.position = Vector3(4.4, GROUND_Y + 0.24, 2.6)
	overturned_chair.rotation = Vector3(0.0, 0.9, PI * 0.5)
	_generated_root.add_child(overturned_chair)
	for chair_position: Array in [[19.4, -10.8, 1.4], [5.4, -9.6, 3.0], [10.2, -2.0, 5.2]]:
		var chair: Node3D = PropFactory.make_chair()
		chair.name = "AtriumWaitingChair"
		place_on_floor(
			chair,
			float(chair_position[0]),
			float(chair_position[1]),
			GROUND_Y,
			float(chair_position[2])
		)
		_generated_root.add_child(chair)

	# Atrium columns wear emergency lighting and faded notice boards.
	_add_column_emergency_light(9.2, 8.5, -PI * 0.5)
	_add_column_emergency_light(19.4, -8.5, PI * 0.5)
	_add_column_emergency_light(9.2, -8.5, -PI * 0.5)
	_add_column_emergency_light(19.4, 8.5, PI * 0.5)
	var notice_board: Node3D = PropFactory.make_cork_board(1.9, 1.30)
	notice_board.name = "AsylumIntakeNoticeBoard"
	place_on_floor(notice_board, 0.92, 5.8, GROUND_Y + 1.55, PI * 0.5)
	_generated_root.add_child(notice_board)
	_add_wall_decal(Vector3(0.72, GROUND_Y + 1.35, -6.5), Vector2(2.4, 1.8), PI * 0.5, 0, 402)


func _build_tent_interior(tent_x: float, tent_z: float, tent_yaw: float) -> void:
	var cots: Array = [Vector3(-1.6, 0.0, -1.9), Vector3(-1.6, 0.0, 0.0), Vector3(-1.6, 0.0, 1.9)]
	for cot_offset: Vector3 in cots:
		var cot: Node3D = PropFactory.make_cell_bed()
		cot.name = "FieldCotInsideTent"
		place_on_floor(
			cot,
			tent_x + cot_offset.x * cos(tent_yaw) - cot_offset.z * sin(tent_yaw),
			tent_z + cot_offset.x * sin(tent_yaw) + cot_offset.z * cos(tent_yaw),
			GROUND_Y + 0.02,
			tent_yaw
		)
		_generated_root.add_child(cot)
	for iv_offset: Array in [[1.9, -1.4], [1.9, 1.3]]:
		var world_offset: Vector2 = _rotate_offset(
			Vector2(float(iv_offset[0]), float(iv_offset[1])), tent_yaw
		)
		var iv_stand: Node3D = PropFactory.make_iv_stand()
		place_on_floor(iv_stand, tent_x + world_offset.x, tent_z + world_offset.y, GROUND_Y)
		_generated_root.add_child(iv_stand)
		var iv_bottle: Node3D = PropFactory.make_iv_bottle()
		place_on_floor(iv_bottle, tent_x + world_offset.x, tent_z + world_offset.y, GROUND_Y + 1.60)
		_generated_root.add_child(iv_bottle)
	var screen_offset: Vector2 = _rotate_offset(Vector2(2.1, 0.0), tent_yaw)
	var tent_screen: Node3D = PropFactory.make_screen(0.68, 0.62, 1.05)
	tent_screen.name = "TentVitalsMonitor"
	place_on_floor(
		tent_screen, tent_x + screen_offset.x, tent_z + screen_offset.y, GROUND_Y + 0.75, tent_yaw
	)
	_generated_root.add_child(tent_screen)
	var flood_offset: Vector2 = _rotate_offset(Vector2(-2.3, 2.4), tent_yaw)
	var floodlight: Node3D = PropFactory.make_portable_floodlight()
	floodlight.name = "TentFieldFloodlight"
	place_on_floor(floodlight, tent_x + flood_offset.x, tent_z + flood_offset.y, GROUND_Y, tent_yaw)
	_generated_root.add_child(floodlight)
	var crate_offset: Vector2 = _rotate_offset(Vector2(2.2, -2.2), tent_yaw)
	var crate: Node3D = PropFactory.make_med_crate(0.66, 0.48, 0.50)
	crate.name = "TentSupplyCrate"
	place_on_floor(crate, tent_x + crate_offset.x, tent_z + crate_offset.y, GROUND_Y, tent_yaw)
	_generated_root.add_child(crate)


func _rotate_offset(offset: Vector2, yaw: float) -> Vector2:
	return Vector2(
		offset.x * cos(yaw) - offset.y * sin(yaw), offset.x * sin(yaw) + offset.y * cos(yaw)
	)


func _build_intake_desk_cluster() -> void:
	# Three intake stations aimed screen-to-player along the counter arc.
	for crt_data: Array in [[8.9, 2.0, -PI], [8.9, 0.0, -PI], [8.9, -2.0, -PI]]:
		var intake_crt: Node3D = PropFactory.make_crt_monitor()
		intake_crt.name = "IntakeCrtMonitor_ScreenTowardPlayer"
		place_on_floor(
			intake_crt, float(crt_data[0]), float(crt_data[1]), GROUND_Y + 1.10, float(crt_data[2])
		)
		_generated_root.add_child(intake_crt)
		var keyboard: Node3D = PropFactory.make_keyboard()
		keyboard.name = "IntakeKeyboard"
		place_on_floor(
			keyboard,
			float(crt_data[0]) + 0.24,
			float(crt_data[1]),
			GROUND_Y + 1.12,
			float(crt_data[2])
		)
		_generated_root.add_child(keyboard)
		var folder_stack: Node3D = PropFactory.make_folder_stack(3)
		folder_stack.name = "IntakePatientFolders"
		place_on_floor(
			folder_stack,
			float(crt_data[0]) + 0.10,
			float(crt_data[1]) + 0.42,
			GROUND_Y + 1.11,
			float(crt_data[2])
		)
		_generated_root.add_child(folder_stack)
	var desk_phone: Node3D = PropFactory.make_desk_phone()
	desk_phone.name = "ReceptionDeskPhone"
	place_on_floor(desk_phone, 8.9, -2.6, GROUND_Y + 1.11, -PI * 0.5)
	_generated_root.add_child(desk_phone)
	var desk_lamp: Node3D = PropFactory.make_desk_lamp()
	desk_lamp.name = "ReceptionDeskLamp"
	place_on_floor(desk_lamp, 9.1, 2.7, GROUND_Y + 1.11, PI)
	_generated_root.add_child(desk_lamp)


func _build_cell_block_dressing() -> void:
	var rubber: Material = Materials.rubber()
	for cell_index: int in range(CELL_CENTERS.size()):
		var cell_x: float = CELL_CENTERS[cell_index]
		for side_sign: float in [1.0, -1.0]:
			var cell_z: float = side_sign * 14.8
			var cell_yaw: float = 0.0 if side_sign > 0.0 else PI
			var cot: Node3D = PropFactory.make_cell_bed()
			cot.name = "PrisonHospitalCotAndMattress"
			place_on_floor(cot, cell_x - 0.72, cell_z, GROUND_Y + 0.01, cell_yaw)
			_generated_root.add_child(cot)
			var sink: Node3D = PropFactory.make_sink_and_mirror()
			sink.name = "StainlessCellSinkWithFaucet"
			place_on_floor(sink, cell_x + 1.35, cell_z - side_sign * 1.55, GROUND_Y, cell_yaw)
			_generated_root.add_child(sink)
			var toilet: Node3D = PropFactory.make_stainless_toilet()
			toilet.name = "StainlessCellToilet"
			place_on_floor(toilet, cell_x + 1.35, cell_z + side_sign * 1.55, GROUND_Y, cell_yaw)
			_generated_root.add_child(toilet)
			var stool: Node3D = PropFactory.make_stool()
			stool.name = "TinCellStool"
			place_on_floor(stool, cell_x - 1.1, cell_z + side_sign * 1.0, GROUND_Y, cell_yaw)
			_generated_root.add_child(stool)
			var rubber_cell: Node3D = PropFactory.make_rubber_matting(2.4, 1.7, false)
			rubber_cell.name = "AntSuicideCellMattressMat"
			place_on_floor(rubber_cell, cell_x - 0.6, cell_z, GROUND_Y + 0.016, 0.0)
			_generated_root.add_child(rubber_cell)
			if cell_index % 3 == 0:
				var bucket: Node3D = PropFactory.make_utility_bucket()
				bucket.name = "OverturnedCellBucket"
				place_on_floor(bucket, cell_x + 0.35, cell_z + side_sign * 1.3, GROUND_Y, 0.0)
				_generated_root.add_child(bucket)
			if cell_index % 3 == 1:
				var blanket_stack: Node3D = PropFactory.make_blanket_stack()
				blanket_stack.name = "FoldedLinenOnCot"
				place_on_floor(
					blanket_stack, cell_x - 1.3, cell_z - side_sign * 0.5, GROUND_Y + 0.30, cell_yaw
				)
				_generated_root.add_child(blanket_stack)
			if cell_index % 3 == 2:
				var gurney: Node3D = PropFactory.make_gurney()
				gurney.name = "HallwayGurneyBetweenCells"
				place_on_floor(gurney, cell_x, side_sign * 9.8, GROUND_Y, cell_yaw + PI * 0.5)
				_generated_root.add_child(gurney)
			if cell_index == 3 and side_sign > 0.0:
				_add_wall_decal(
					Vector3(cell_x - 0.55, GROUND_Y + 1.55, 17.24), Vector2(2.2, 1.5), PI, 2, 511
				)
			if cell_index == 5 and side_sign < 0.0:
				_add_wall_decal(
					Vector3(cell_x, GROUND_Y + 1.60, -17.24), Vector2(2.6, 1.8), 0.0, 0, 517
				)


func _build_surgery_block() -> void:
	# Operating tables with restraints (room X 26.1-32.2, Z 0.35-7.25).
	for table_x: float in [27.6, 30.2]:
		var operating_table: Node3D = PropFactory.make_operating_table()
		operating_table.name = "ReinforcedOperatingTableWithRestraints"
		place_on_floor(operating_table, table_x, 3.6, GROUND_Y, PI * 0.5)
		_generated_root.add_child(operating_table)
		var lamp: Node3D = PropFactory.make_surgical_lamp()
		lamp.name = "MultiArmShadowlessSurgicalLamp"
		lamp.position = Vector3(table_x, UPPER_CEILING_Y - 0.55, 3.6)
		_generated_root.add_child(lamp)
		var lamp_light: OmniLight3D = _new_omni(
			Vector3(table_x, UPPER_CEILING_Y - 1.15, 3.6), ROOM_LIGHT_ENERGY + 0.6, 9.0, false
		)
		lamp_light.light_color = Color(0.92, 0.98, 0.95)
		_generated_root.add_child(lamp_light)
	# Chrome instrument trolleys with scalpels.
	for trolley_data: Array in [[26.7, 1.5, 0.3], [31.5, 5.9, 2.4]]:
		var trolley: Node3D = PropFactory.make_instrument_trolley()
		trolley.name = "ChromeInstrumentTrolleyWithScalpels"
		place_on_floor(
			trolley,
			float(trolley_data[0]),
			float(trolley_data[1]),
			GROUND_Y,
			float(trolley_data[2])
		)
		_generated_root.add_child(trolley)
	# Oxygen bottles with coiled hoses.
	for bottle_position: Array in [[26.6, 6.3], [31.6, 1.3]]:
		var bottle: Node3D = PropFactory.make_oxygen_cylinder()
		bottle.name = "OxygenBottleWithHose"
		place_on_floor(bottle, float(bottle_position[0]), float(bottle_position[1]), GROUND_Y, 0.0)
		_generated_root.add_child(bottle)
	# Glass cabinet with instruments against the corridor wall.
	var cabinet: Node3D = PropFactory.make_cabinet(1.0, 1.85, 0.5, true)
	cabinet.name = "GlassInstrumentCabinet"
	place_on_floor(cabinet, 31.6, 6.9, GROUND_Y, PI)
	_generated_root.add_child(cabinet)
	# Surgical stool and sterile supplies.
	var stool: Node3D = PropFactory.make_stool()
	stool.name = "SurgicalStool"
	place_on_floor(stool, 29.0, 1.2, GROUND_Y, 1.1)
	_generated_root.add_child(stool)
	var supply_stack: Node3D = PropFactory.make_supply_stack(6, 2)
	supply_stack.name = "SterileSupplyStack"
	place_on_floor(supply_stack, 27.6, 6.7, GROUND_Y, 0.4)
	_generated_root.add_child(supply_stack)
	# Wall-mounted surgical light.
	var wall_lamp: OmniLight3D = _new_omni(
		Vector3(26.4, UPPER_FLOOR_Y + 3.2, 3.6), ROOM_LIGHT_ENERGY, 11.0, false
	)
	wall_lamp.light_color = Color(0.90, 0.97, 0.94)
	_generated_root.add_child(wall_lamp)
	_add_wall_decal(Vector3(26.19, GROUND_Y + 1.7, 3.6), Vector2(3.0, 2.2), PI * 0.5, 3, 601)
	_add_floor_decal(Vector3(29.0, GROUND_Y + 0.02, 5.4), Vector2(2.6, 2.0), 0.7, 0, 607)


func _build_ect_room() -> void:
	# Electric-shock chair bolted to the floor (room X 32.6-35.8, Z 0.35-7.25).
	var chair: Node3D = PropFactory.make_ect_chair()
	chair.name = "StrappedElectroshockChair"
	place_on_floor(chair, 34.2, 4.4, GROUND_Y, 0.0)
	_generated_root.add_child(chair)
	# Generator cabinet with dials and hanging cables.
	var generator: Node3D = PropFactory.make_ect_machine()
	generator.name = "EctGeneratorCabinet_DialsAndCables"
	place_on_floor(generator, 33.1, 6.9, GROUND_Y, PI)
	_generated_root.add_child(generator)
	# Patient couch and wheeled cart.
	var couch: Node3D = PropFactory.make_cell_bed()
	couch.name = "EctObservationCouch"
	place_on_floor(couch, 34.9, 2.1, GROUND_Y, 0.0)
	_generated_root.add_child(couch)
	var cart: Node3D = PropFactory.make_instrument_trolley()
	cart.name = "EctChromeTrolley"
	place_on_floor(cart, 33.0, 2.0, GROUND_Y, 1.9)
	_generated_root.add_child(cart)
	# Ceiling drops with electrode leads.
	for cable_drop: Array in [[34.2, 4.4], [33.1, 6.9]]:
		var drop: Node3D = PropFactory.make_hanging_wire(
			Vector3(float(cable_drop[0]), UPPER_CEILING_Y - 0.25, float(cable_drop[1])),
			Vector3(float(cable_drop[0]) + 0.5, UPPER_CEILING_Y - 1.55, float(cable_drop[1]) + 0.4),
			0.30,
			Materials.cable_material()
		)
		drop.name = "HangingElectrodeCable"
		_generated_root.add_child(drop)
	_add_sign_panel(
		"E.C.T. — AUTHORISED PERSONNEL ONLY",
		Vector3(34.2, GROUND_Y + 3.0, 7.62),
		0.0,
		3.4,
		0.34,
		Materials.dark_steel(),
		Color(0.93, 0.80, 0.62, 1.0),
		0.0033,
		22
	)
	_add_floor_decal(Vector3(34.2, GROUND_Y + 0.02, 3.2), Vector2(2.2, 2.4), 0.0, 1, 701)


func _build_morgue() -> void:
	# Wall of refrigerated body drawers against the east divider (X 36.2-41.4).
	var cooler_wall: Node3D = PropFactory.make_morgue_cooler_wall(4.6, 2.6)
	cooler_wall.name = "RefrigeratedMorgueDrawerWall_SomeOpen"
	cooler_wall.position = Vector3(40.825, GROUND_Y + 0.02, 3.8)
	cooler_wall.rotation.y = -PI * 0.5
	_generated_root.add_child(cooler_wall)
	# Stainless sectioning tables with drains.
	for table_x: float in [37.4, 39.5]:
		var table: Node3D = PropFactory.make_autopsy_table()
		table.name = "StainlessSectioningTableWithDrain"
		place_on_floor(table, table_x, 3.6, GROUND_Y, 0.0)
		_generated_root.add_child(table)
	# Mechanical balance scale.
	var scale: Node3D = PropFactory.make_balance_scale()
	scale.name = "MorgueBalanceScale"
	place_on_floor(scale, 36.6, 6.4, GROUND_Y, 0.6)
	_generated_root.add_child(scale)
	# Shelves of specimen jars against the west divider.
	var jar_shelf: Node3D = PropFactory.make_shelving_unit(1.4, 0.42, 4, true)
	jar_shelf.name = "SpecimenJarShelf"
	place_on_floor(jar_shelf, 36.42, 5.6, GROUND_Y, PI * 0.5)
	_generated_root.add_child(jar_shelf)
	# Gurney and hanging coroner's lamp.
	var gurney: Node3D = PropFactory.make_gurney()
	gurney.name = "MorgueRollingGurney"
	place_on_floor(gurney, 37.4, 6.3, GROUND_Y, 2.2)
	_generated_root.add_child(gurney)
	var lamp_light: OmniLight3D = _new_omni(
		Vector3(38.6, UPPER_CEILING_Y - 1.3, 3.6), ROOM_LIGHT_ENERGY, 10.0, false
	)
	lamp_light.light_color = Color(0.88, 0.96, 0.90)
	_generated_root.add_child(lamp_light)
	PropFactory.box_piece(
		_generated_root,
		Vector3(0.08, 1.6, 0.08),
		Vector3(38.6, UPPER_CEILING_Y - 0.9, 3.6),
		Materials.rusted_metal(),
		Vector3.ZERO,
		false,
		"CoronerLampDrop"
	)
	_add_wall_decal(Vector3(36.19, GROUND_Y + 1.75, 5.2), Vector2(2.6, 2.0), PI * 0.5, 4, 811)
	_add_floor_decal(Vector3(38.6, GROUND_Y + 0.02, 5.6), Vector2(3.0, 2.4), 1.2, 0, 817)


func _build_boiler_and_utilities() -> void:
	# Two giant rusted steam boilers (room X 41.8-48.3, Z 0.35-7.25).
	var boiler_a: Node3D = PropFactory.make_steam_boiler(1.25, 3.9)
	boiler_a.name = "GiantRustedSteamBoilerA"
	place_on_floor(boiler_a, 44.6, 2.0, GROUND_Y, PI * 0.5)
	_generated_root.add_child(boiler_a)
	var boiler_b: Node3D = PropFactory.make_steam_boiler(1.25, 3.9)
	boiler_b.name = "GiantRustedSteamBoilerB"
	place_on_floor(boiler_b, 44.6, 5.2, GROUND_Y, PI * 0.5)
	_generated_root.add_child(boiler_b)
	# Service ladders beside each boiler.
	for ladder_z: float in [2.0, 5.2]:
		var boiler_ladder: Node3D = PropFactory.make_service_ladder(3.7)
		boiler_ladder.name = "BoilerServiceLadder"
		place_on_floor(boiler_ladder, 46.5, ladder_z, GROUND_Y, -PI * 0.5)
		_generated_root.add_child(boiler_ladder)
	# Gauges and red valves on the boiler flanks.
	for gauge_position: Array in [[45.95, 3.4, 2.0], [45.95, 3.4, 5.2]]:
		var gauge: Node3D = PropFactory.make_pressure_gauge()
		gauge.name = "BoilerSteamPressureGauge"
		gauge.position = Vector3(
			float(gauge_position[0]), float(gauge_position[1]), float(gauge_position[2])
		)
		gauge.rotation.y = -PI * 0.5
		_generated_root.add_child(gauge)
	for valve_position: Array in [[45.95, 2.5, 1.4], [45.95, 2.5, 4.6]]:
		var valve: Node3D = PropFactory.make_valve(Materials.emergency_glow())
		valve.name = "BoilerRedHandwheelValve"
		valve.position = Vector3(
			float(valve_position[0]), float(valve_position[1]), float(valve_position[2])
		)
		valve.rotation.y = -PI * 0.5
		_generated_root.add_child(valve)
	# Diesel generator in the far corner.
	var generator: Node3D = PropFactory.make_diesel_generator()
	generator.name = "DieselEmergencyGenerator"
	place_on_floor(generator, 47.0, 6.5, GROUND_Y, PI)
	_generated_root.add_child(generator)
	# Transformer cabinets along the west divider.
	for cabinet_z: float in [2.2, 3.4, 4.6]:
		var cabinet: Node3D = PropFactory.make_transformer_cabinet()
		cabinet.name = "TransformerSwitchCabinet"
		place_on_floor(cabinet, 42.4, cabinet_z, GROUND_Y, -PI * 0.5)
		_generated_root.add_child(cabinet)
	# Electrical panel mounted on the corridor wall.
	var panel: Node3D = PropFactory.make_emergency_electrical_panel()
	panel.name = "MainElectricalDistributionPanel"
	panel.position = Vector3(46.0, GROUND_Y + 1.55, 7.72)
	_generated_root.add_child(panel)
	_add_sign_panel(
		"BOILER & GENERATOR — NO SMOKING",
		Vector3(45.0, GROUND_Y + 3.0, 7.62),
		0.0,
		3.6,
		0.34,
		Materials.warning_paint(),
		Color(0.96, 0.75, 0.43, 1.0),
		0.0033,
		22
	)
	_add_floor_decal(Vector3(44.6, GROUND_Y + 0.02, 8.6), Vector2(3.4, 2.6), 0.4, 2, 901)


func _build_laundry_and_dining() -> void:
	# Industrial laundry along the spine wall (room X 26.1-31.3, Z -7.25--0.18).
	for washer_index: int in range(4):
		var washer: Node3D = PropFactory.make_industrial_washer()
		washer.name = "IndustrialLinenWasher"
		place_on_floor(washer, 26.7 + float(washer_index) * 1.05, -0.625, GROUND_Y, PI)
		_generated_root.add_child(washer)
	for cart_position: Array in [[30.6, -3.0, 0.4], [27.2, -5.6, 2.2]]:
		var cart: Node3D = PropFactory.make_linen_cart()
		cart.name = "OverturnedLinenCart"
		place_on_floor(
			cart,
			float(cart_position[0]),
			float(cart_position[1]),
			GROUND_Y,
			float(cart_position[2])
		)
		_generated_root.add_child(cart)
	var detergent: Node3D = PropFactory.make_supply_stack(5, 2)
	detergent.name = "DetergentSupplyStack"
	place_on_floor(detergent, 27.4, -6.6, GROUND_Y, 0.3)
	_generated_root.add_child(detergent)
	# Canteen: long tables and overturned benches (X 35.7-40.8).
	for table_x: float in [37.3, 39.5]:
		var table: Node3D = PropFactory.make_table(3.6, 0.85)
		table.name = "CanteenLongTable"
		place_on_floor(table, table_x, -3.7, GROUND_Y, PI * 0.5)
		_generated_root.add_child(table)
		var bench: Node3D = PropFactory.make_waiting_bench()
		bench.name = "CanteenBench"
		place_on_floor(bench, table_x - 0.9, -3.7, GROUND_Y, PI * 0.5)
		_generated_root.add_child(bench)
	var flipped_bench: Node3D = PropFactory.make_waiting_bench()
	flipped_bench.name = "OverturnedCanteenBench"
	flipped_bench.position = Vector3(38.4, GROUND_Y + 0.34, -1.3)
	flipped_bench.rotation = Vector3(PI * 0.5, 0.6, 0.0)
	_generated_root.add_child(flipped_bench)
	# Serving hatch with grated pass-through in the kitchen partition.
	var hatch: Node3D = PropFactory.make_serving_hatch(1.1, 1.6)
	hatch.name = "CanteenServingHatchWithGrate"
	hatch.position = Vector3(35.5, GROUND_Y + 1.15, -3.71)
	hatch.rotation.y = PI * 0.5
	_generated_root.add_child(hatch)
	# Stacks of trays and a tipped bucket.
	var tray_stack: Node3D = PropFactory.make_supply_stack(4, 3)
	tray_stack.name = "CafeteriaTrayStack"
	place_on_floor(tray_stack, 39.8, -6.6, GROUND_Y, 0.8)
	_generated_root.add_child(tray_stack)
	var bucket: Node3D = PropFactory.make_utility_bucket()
	bucket.name = "OverturnedMopBucket"
	place_on_floor(bucket, 32.2, -6.6, GROUND_Y, 1.9)
	_generated_root.add_child(bucket)
	_add_sign_panel(
		"MESS HALL",
		Vector3(38.2, GROUND_Y + 3.0, -7.62),
		PI,
		2.10,
		0.34,
		Materials.dark_steel(),
		Color(0.80, 0.82, 0.72, 1.0),
		0.0031,
		21
	)


func _build_upper_wing_rooms() -> void:
	var steel: Material = Materials.brushed_steel()
	var rust: Material = Materials.rusted_metal()

	# --- High-voltage accident zone (X 23.4-30.4, full depth) -------------
	for cabinet_position: Array in [[24.4, 16.4, PI * 0.5], [27.2, 16.4, PI * 0.5]]:
		var cabinet: Node3D = PropFactory.make_open_hv_cabinet()
		cabinet.name = "OpenHighVoltageCabinet_CharredInside"
		place_on_floor(
			cabinet,
			float(cabinet_position[0]),
			float(cabinet_position[1]),
			UPPER_FLOOR_Y,
			float(cabinet_position[2])
		)
		_generated_root.add_child(cabinet)
	# Charred cables spilling from the breached panels.
	var breach_cables: Array = [
		[Vector3(24.4, UPPER_FLOOR_Y + 1.5, 16.0), Vector3(25.3, UPPER_FLOOR_Y + 0.1, 15.0)],
		[Vector3(27.2, UPPER_FLOOR_Y + 1.4, 15.9), Vector3(26.3, UPPER_FLOOR_Y + 0.08, 14.7)]
	]
	for cable_pair: Array in breach_cables:
		var breach_cable: Node3D = PropFactory.make_hanging_wire(
			cable_pair[0], cable_pair[1], 0.38, Materials.charred_material()
		)
		breach_cable.name = "CharredConduitFromHvPanel"
		_generated_root.add_child(breach_cable)
	# Mirror-like leak puddle under the roof breach.
	var puddle: MeshInstance3D = PropFactory.make_liquid_puddle(2.1, 1.7)
	puddle.name = "MirrorLikeRainPuddleUnderRoofLeak"
	puddle.position = Vector3(26.5, UPPER_FLOOR_Y + 0.022, 5.5)
	_generated_root.add_child(puddle)
	# Dripping wire from the hole and a mop bucket beside it.
	var drip_wire: Node3D = PropFactory.make_hanging_wire(
		Vector3(26.5, ROOF_UNDER_Y - 0.1, 5.5), Vector3(26.7, UPPER_FLOOR_Y + 1.4, 5.7), 0.45, steel
	)
	drip_wire.name = "WireDrippingThroughRoofLeak"
	_generated_root.add_child(drip_wire)
	var mop_bucket: Node3D = PropFactory.make_utility_bucket()
	mop_bucket.name = "MopBucketByLeak"
	place_on_floor(mop_bucket, 28.3, 6.6, UPPER_FLOOR_Y, 0.7)
	_generated_root.add_child(mop_bucket)
	var mop: Node3D = PropFactory.make_pipe_run(
		PackedVector3Array(
			[Vector3(28.5, UPPER_FLOOR_Y + 0.05, 6.8), Vector3(28.9, UPPER_FLOOR_Y + 1.35, 7.2)]
		),
		0.022,
		rust
	)
	mop.name = "LeaningMopHandle"
	_generated_root.add_child(mop)
	_add_sign_panel(
		"HIGH VOLTAGE — DANGER",
		Vector3(26.6, UPPER_FLOOR_Y + 3.05, 16.93),
		PI,
		3.4,
		0.40,
		Materials.warning_paint(),
		Color(0.98, 0.80, 0.40, 1.0),
		0.0034,
		24
	)
	_add_floor_decal(Vector3(26.4, UPPER_FLOOR_Y + 0.02, 14.4), Vector2(3.2, 2.8), 0.35, 5, 1001)
	_add_spark_emitter(Vector3(27.0, UPPER_FLOOR_Y + 1.6, 16.2), Vector3(0.3, -1.0, -0.5))

	# --- Dr. Rizor's and Dr. Chen's offices (front row Z 2.55-10.33) ------
	for office_data: Array in [[33.0, 34.3], [38.2, 39.5]]:
		var desk_x: float = float(office_data[0])
		var bookcase_x: float = float(office_data[1])
		var desk_z: float = 3.01
		var desk_yaw: float = PI
		var desk: Node3D = PropFactory.make_desk()
		desk.name = "DoctorOfficeWoodenDesk"
		place_on_floor(desk, desk_x, desk_z, UPPER_FLOOR_Y, desk_yaw)
		_generated_root.add_child(desk)
		var chair: Node3D = PropFactory.make_leather_chair()
		chair.name = "DoctorLeatherChair"
		place_on_floor(chair, desk_x, desk_z + 1.05, UPPER_FLOOR_Y, 0.0)
		_generated_root.add_child(chair)
		var bookcase: Node3D = PropFactory.make_bookcase(2.1, 2.15)
		bookcase.name = "MedicalReferenceBookcase"
		place_on_floor(bookcase, bookcase_x, 10.0, UPPER_FLOOR_Y, 0.0)
		_generated_root.add_child(bookcase)
		var corkboard: Node3D = PropFactory.make_cork_board(1.6, 1.15)
		corkboard.name = "AnatomyCorkboard_BrainSchematics"
		corkboard.position = Vector3(bookcase_x, UPPER_FLOOR_Y + 2.05, 10.30)
		corkboard.rotation.y = PI
		_generated_root.add_child(corkboard)
		var office_crt: Node3D = PropFactory.make_crt_monitor()
		office_crt.name = "OfficeCrtMonitor_ScreenTowardPlayer"
		place_on_floor(office_crt, desk_x - 0.45, desk_z, UPPER_FLOOR_Y + 0.80, desk_yaw)
		_generated_root.add_child(office_crt)
		var office_keyboard: Node3D = PropFactory.make_keyboard()
		office_keyboard.name = "OfficeKeyboard"
		place_on_floor(office_keyboard, desk_x - 0.20, desk_z, UPPER_FLOOR_Y + 0.82, desk_yaw)
		_generated_root.add_child(office_keyboard)
		var office_lamp: Node3D = PropFactory.make_desk_lamp()
		office_lamp.name = "DoctorDeskLamp"
		place_on_floor(office_lamp, desk_x + 0.6, desk_z - 0.2, UPPER_FLOOR_Y + 0.80, desk_yaw)
		_generated_root.add_child(office_lamp)
		var office_phone: Node3D = PropFactory.make_desk_phone()
		office_phone.name = "DoctorDeskPhone"
		place_on_floor(office_phone, desk_x + 0.3, desk_z + 0.3, UPPER_FLOOR_Y + 0.81, desk_yaw)
		_generated_root.add_child(office_phone)
		var folders: Node3D = PropFactory.make_folder_stack(4)
		folders.name = "DoctorCaseFiles"
		place_on_floor(folders, desk_x - 0.7, desk_z - 0.25, UPPER_FLOOR_Y + 0.81, desk_yaw)
		_generated_root.add_child(folders)
		var doctor_name: String = "DR. RIZOR" if desk_x < 36.0 else "DR. CHEN"
		_add_sign_panel(
			doctor_name,
			Vector3(desk_x, UPPER_FLOOR_Y + 0.95, desk_z - 0.26),
			0.0,
			1.10,
			0.16,
			Materials.brushed_steel(),
			Color(0.16, 0.15, 0.13, 1.0),
			0.0028,
			15
		)
	# Filing cabinets against the back partition of each office.
	for office_cabinet_x: float in [31.0, 36.2]:
		var cabinet: Node3D = PropFactory.make_filing_cabinet(3)
		cabinet.name = "OfficeFilingCabinet"
		place_on_floor(cabinet, office_cabinet_x, 9.9, UPPER_FLOOR_Y, 0.0)
		_generated_root.add_child(cabinet)

	# --- Corridor console: CRT facing the corridor, desk at the wall ------
	var corridor_console: Node3D = PropFactory.make_desk()
	corridor_console.name = "UpperCorridorStandingDesk"
	place_on_floor(corridor_console, 31.0, -1.87, UPPER_FLOOR_Y, 0.0)
	_generated_root.add_child(corridor_console)
	var corridor_crt: Node3D = PropFactory.make_crt_monitor()
	corridor_crt.name = "CorridorStatusCrt_FacingPlayer"
	place_on_floor(corridor_crt, 31.0, -1.7, UPPER_FLOOR_Y + 0.80, 0.0)
	_generated_root.add_child(corridor_crt)

	# --- Pharmacy: BATCH #409-B (front room X 40.9-47.9, Z 2.55-10.33) ---
	var shelf_positions: Array = [[42.5, 10.05, 0.0], [45.5, 10.05, 0.0], [47.6, 6.0, PI * 0.5]]
	for shelf_data: Array in shelf_positions:
		var shelf: Node3D = PropFactory.make_shelving_unit(1.6, 0.45, 4, false)
		shelf.name = "PharmacyMetalShelving_BATCH409B"
		place_on_floor(
			shelf, float(shelf_data[0]), float(shelf_data[1]), UPPER_FLOOR_Y, float(shelf_data[2])
		)
		_generated_root.add_child(shelf)
		_build_shelf_medicine(
			float(shelf_data[0]), float(shelf_data[1]), float(shelf_data[2]), 1.6, 4
		)
	var lab_bench: Node3D = PropFactory.make_lab_bench(2.4, 0.9)
	lab_bench.name = "PharmacyCompoundingBench"
	place_on_floor(lab_bench, 44.0, 6.5, UPPER_FLOOR_Y, 0.0)
	_generated_root.add_child(lab_bench)
	var centrifuge: Node3D = PropFactory.make_centrifuge()
	centrifuge.name = "TabletopCentrifuge"
	place_on_floor(centrifuge, 43.4, 6.4, UPPER_FLOOR_Y + 0.92, 0.4)
	_generated_root.add_child(centrifuge)
	var microscope: Node3D = PropFactory.make_lab_microscope()
	microscope.name = "OpticalMicroscope"
	place_on_floor(microscope, 44.4, 6.7, UPPER_FLOOR_Y + 0.92, 2.2)
	_generated_root.add_child(microscope)
	var tubes: Node3D = PropFactory.make_test_tube_rack()
	tubes.name = "TestTubeRack"
	place_on_floor(tubes, 44.9, 6.3, UPPER_FLOOR_Y + 0.92, 1.1)
	_generated_root.add_child(tubes)
	for cabinet_x: float in [41.55, 46.8]:
		var pharmacy_cabinet: Node3D = PropFactory.make_cabinet(1.0, 1.85, 0.5, true)
		pharmacy_cabinet.name = "PharmacyGlassCabinet"
		place_on_floor(pharmacy_cabinet, cabinet_x, 3.2, UPPER_FLOOR_Y, 0.0)
		_generated_root.add_child(pharmacy_cabinet)
	var quarantine_stack: Node3D = PropFactory.make_supply_stack(7, 3)
	quarantine_stack.name = "PharmacyQuarantineSupplyStack"
	place_on_floor(quarantine_stack, 44.6, 3.0, UPPER_FLOOR_Y, 0.5)
	_generated_root.add_child(quarantine_stack)
	_add_sign_panel(
		"PHARMACY — BATCH #409-B",
		Vector3(41.4, UPPER_FLOOR_Y + 3.0, 10.31),
		PI,
		3.8,
		0.40,
		Materials.dark_steel(),
		Color(0.86, 0.89, 0.84, 1.0),
		0.0033,
		24
	)

	# --- Sealed Project ViJuda laboratory (back row Z 10.68-17.3) --------
	var sealed_door: Node3D = PropFactory.make_door_assembly(1.5, 2.7, PARTITION_WALL, -1.1)
	sealed_door.name = "SealedViJudaLaboratoryDoor"
	place_on_floor(sealed_door, 44.0, 10.5, UPPER_FLOOR_Y, 0.0)
	_generated_root.add_child(sealed_door)
	for lab_shelf_data: Array in [
		[41.9, 16.6, PI * 0.5], [45.0, 16.6, PI * 0.5], [47.4, 15.0, PI * 0.5]
	]:
		var lab_shelf: Node3D = PropFactory.make_shelving_unit(1.7, 0.5, 5, false)
		lab_shelf.name = "ViJudaLabShelving_BATCH409B"
		place_on_floor(
			lab_shelf,
			float(lab_shelf_data[0]),
			float(lab_shelf_data[1]),
			UPPER_FLOOR_Y,
			float(lab_shelf_data[2])
		)
		_generated_root.add_child(lab_shelf)
		_build_shelf_medicine(
			float(lab_shelf_data[0]), float(lab_shelf_data[1]), float(lab_shelf_data[2]), 1.7, 5
		)
	var viuda_bench: Node3D = PropFactory.make_lab_bench(2.6, 0.95)
	viuda_bench.name = "ViJudaLabBench"
	place_on_floor(viuda_bench, 44.6, 12.6, UPPER_FLOOR_Y, PI * 0.5)
	_generated_root.add_child(viuda_bench)
	var viuda_centrifuge: Node3D = PropFactory.make_centrifuge()
	viuda_centrifuge.name = "ViJudaCentrifuge"
	place_on_floor(viuda_centrifuge, 44.6, 13.3, UPPER_FLOOR_Y + 0.92, 1.0)
	_generated_root.add_child(viuda_centrifuge)
	var viuda_tubes: Node3D = PropFactory.make_test_tube_rack()
	viuda_tubes.name = "ViJudaTestTubeRack"
	place_on_floor(viuda_tubes, 45.3, 12.2, UPPER_FLOOR_Y + 0.92, 0.5)
	_generated_root.add_child(viuda_tubes)
	var viuda_cabinet: Node3D = PropFactory.make_cabinet(1.0, 1.85, 0.5, true)
	viuda_cabinet.name = "ViJudaSealedSpecimenCabinet"
	place_on_floor(viuda_cabinet, 41.55, 12.4, UPPER_FLOOR_Y, PI * 0.5)
	_generated_root.add_child(viuda_cabinet)
	_add_sign_panel(
		"PROJECT VIJUDA — SEALED / D.O.H. AUTHORIZATION REQUIRED",
		Vector3(44.0, UPPER_FLOOR_Y + 3.05, 10.31),
		PI,
		5.2,
		0.40,
		Materials.warning_paint(),
		Color(0.96, 0.75, 0.43, 1.0),
		0.0034,
		24
	)

	# --- Archive cabinets (back row X 30.6-40.6) --------------------------
	for archive_x: float in [31.4, 33.4, 35.4, 37.4, 39.4]:
		var archive: Node3D = PropFactory.make_archive_shelf(1.05, 2.1, 0.5)
		archive.name = "ArchiveCabinetRow"
		place_on_floor(archive, archive_x, 16.5, UPPER_FLOOR_Y, PI)
		_generated_root.add_child(archive)

	# --- Ward observation rooms (south side) ------------------------------
	for ward_cot_data: Array in [
		[31.6, -13.5, 0.0], [35.4, -13.5, 0.4], [40.5, -13.5, 0.0], [44.5, -13.5, 0.5]
	]:
		var ward_cot: Node3D = PropFactory.make_cell_bed()
		ward_cot.name = "WardObservationCot"
		place_on_floor(
			ward_cot,
			float(ward_cot_data[0]),
			float(ward_cot_data[1]),
			UPPER_FLOOR_Y,
			float(ward_cot_data[2])
		)
		_generated_root.add_child(ward_cot)
	for ward_chair_data: Array in [[32.8, -15.6, 1.2], [39.4, -15.4, 4.0]]:
		var ward_chair: Node3D = PropFactory.make_chair()
		ward_chair.name = "WardAttendantChair"
		place_on_floor(
			ward_chair,
			float(ward_chair_data[0]),
			float(ward_chair_data[1]),
			UPPER_FLOOR_Y,
			float(ward_chair_data[2])
		)
		_generated_root.add_child(ward_chair)
	var records_cabinet: Node3D = PropFactory.make_filing_cabinet_tower(
		4, 0.46, 0.62, 1.35, Materials.chipped_paint(), false
	)
	records_cabinet.name = "SealedRecordsCabinet"
	place_on_floor(records_cabinet, 26.4, -15.8, UPPER_FLOOR_Y, 0.4)
	_generated_root.add_child(records_cabinet)
	_add_sign_panel(
		"PROJECT VIJUDA — SEALED",
		Vector3(26.0, UPPER_FLOOR_Y + 3.0, -2.165),
		0.0,
		3.2,
		0.36,
		Materials.warning_paint(),
		Color(0.96, 0.75, 0.43, 1.0),
		0.0033,
		22
	)

	# --- Escape dressing --------------------------------------------------
	var escape_gurney: Node3D = PropFactory.make_gurney()
	escape_gurney.name = "GurneyBlockingTheEscapePath"
	place_on_floor(escape_gurney, 24.6, 5.6, UPPER_FLOOR_Y, 0.35)
	_generated_root.add_child(escape_gurney)
	var escape_lamp: OmniLight3D = _new_omni(
		Vector3(2.4, UPPER_FLOOR_Y + 3.1, 0.0), ROOM_LIGHT_ENERGY, 12.0, false
	)
	escape_lamp.light_color = Color(1.0, 0.83, 0.70)
	_generated_root.add_child(escape_lamp)
	_add_spark_emitter(Vector3(0.9, UPPER_FLOOR_Y + 1.6, 1.3), Vector3(0.4, -0.9, -0.4))
	_add_sign_panel(
		"ESCAPE — YARD CANOPY",
		Vector3(2.2, UPPER_FLOOR_Y + 3.2, -2.165),
		0.0,
		3.0,
		0.34,
		Materials.emergency_glow(),
		Color(1.0, 0.86, 0.72, 1.0),
		0.0033,
		22
	)


func _build_shelf_medicine(
	shelf_x: float, shelf_z: float, shelf_yaw: float, shelf_height: float, shelf_count: int
) -> void:
	# Items rest on shelves 1..n-1 of make_shelving_unit (top face = y + 0.0175).
	var shelf_step: float = (shelf_height - 0.24) / float(maxi(shelf_count - 1, 1))
	var first_shelf_top: float = 0.12 + shelf_step + 0.018
	for row_index: int in range(3):
		var item_y: float = first_shelf_top + float(row_index) * shelf_step
		var offset: Vector2 = _rotate_offset(Vector2(-0.5 + float(row_index) * 0.5, 0.0), shelf_yaw)
		var bottles: Node3D = PropFactory.make_med_bottle_row(
			4 + (row_index % 2), row_index * 7 + 3
		)
		bottles.name = "PharmacyBottleRow_BATCH409B"
		bottles.position = Vector3(shelf_x + offset.x, UPPER_FLOOR_Y + item_y, shelf_z + offset.y)
		bottles.rotation.y = shelf_yaw
		_generated_root.add_child(bottles)
		var blister: Node3D = PropFactory.make_pill_blister(4)
		blister.name = "SealedPillBlisterPack"
		place_on_floor(
			blister,
			shelf_x + offset.x + 0.18,
			shelf_z + offset.y + 0.1,
			UPPER_FLOOR_Y + item_y + 0.01,
			shelf_yaw
		)
		_generated_root.add_child(blister)


func _build_wear_and_decals() -> void:
	# Wall stains: upper floors peeling, lower bands water-damaged.
	var stains: Array = [
		[Vector3(11.7, GROUND_Y + 1.6, -12.94), Vector2(4.6, 3.0), 0.0, 4],
		[Vector3(18.4, GROUND_Y + 2.4, 12.94), Vector2(3.6, 4.4), PI, 5],
		[Vector3(0.72, GROUND_Y + 2.4, 4.0), Vector2(3.4, 4.0), PI * 0.5, 6],
		[Vector3(22.99, GROUND_Y + 2.0, 4.2), Vector2(3.2, 3.6), -PI * 0.5, 7],
		[Vector3(27.5, GROUND_Y + 2.4, 11.94), Vector2(4.2, 4.2), PI, 8],
		[Vector3(35.0, GROUND_Y + 1.5, 7.62), Vector2(4.6, 2.8), 0.0, 9],
		[Vector3(43.5, GROUND_Y + 2.6, -7.62), Vector2(3.8, 4.6), PI, 10],
		[Vector3(48.14, GROUND_Y + 2.2, 0.0), Vector2(4.0, 4.0), -PI * 0.5, 11],
		[Vector3(24.14, UPPER_FLOOR_Y + 2.0, -2.19), Vector2(3.0, 3.6), 0.0, 12],
		[Vector3(33.0, UPPER_FLOOR_Y + 2.4, 2.56), Vector2(4.4, 4.2), PI, 13],
		[Vector3(41.5, UPPER_FLOOR_Y + 1.8, -2.56), Vector2(3.4, 3.2), 0.0, 14],
		[Vector3(27.2, UPPER_FLOOR_Y + 2.2, 16.93), Vector2(4.0, 4.0), PI, 15]
	]
	for stain: Array in stains:
		_add_wall_decal(stain[0], stain[1], float(stain[2]), 3, int(stain[3]) + 200)

	# Floor decals: blood, spills and water trails.
	var floor_marks: Array = [
		[Vector3(8.0, GROUND_Y + 0.02, 1.5), Vector2(2.8, 2.2), 0.4, 0],
		[Vector3(14.5, GROUND_Y + 0.02, -6.0), Vector2(3.4, 2.6), 1.9, 1],
		[Vector3(17.5, GROUND_Y + 0.02, 7.2), Vector2(2.4, 3.0), 2.7, 2],
		[Vector3(30.0, GROUND_Y + 0.02, 9.8), Vector2(3.6, 2.4), 0.9, 3],
		[Vector3(37.5, GROUND_Y + 0.02, -9.8), Vector2(3.0, 2.6), 2.2, 4],
		[Vector3(45.0, GROUND_Y + 0.02, 9.8), Vector2(2.8, 3.4), 1.2, 5],
		[Vector3(33.5, UPPER_FLOOR_Y + 0.02, -4.4), Vector2(3.2, 2.4), 0.3, 6],
		[Vector3(26.8, UPPER_FLOOR_Y + 0.02, 8.6), Vector2(3.8, 2.8), 2.9, 7],
		[Vector3(44.0, UPPER_FLOOR_Y + 0.02, 4.4), Vector2(2.6, 3.6), 1.6, 8]
	]
	for mark: Array in floor_marks:
		_add_floor_decal(mark[0], mark[1], float(mark[2]), int(mark[3]), int(mark[3]) + 300)

	# Exposed brick chips and damp patches on the atrium walls.
	var brick_chips: Array = [
		[Vector3(5.6, GROUND_Y + 2.9, 12.93), Vector2(2.2, 1.6), PI],
		[Vector3(16.8, UPPER_FLOOR_Y + 2.2, -12.93), Vector2(2.8, 2.0), 0.0],
		[Vector3(0.72, GROUND_Y + 3.1, 8.4), Vector2(2.0, 2.4), PI * 0.5]
	]
	for chip: Array in brick_chips:
		_add_wall_decal(chip[0], chip[1], float(chip[2]), 6, int(chip[0].x * 10.0) + 400)


func _build_graffiti() -> void:
	# Real aerosol paint: spray-noise texture, spatter edge, long drips.
	_add_graffiti_quad("RIOT", Vector3(11.7, GROUND_Y + 1.65, -12.92), 0.0, 6.2, 1.7, 1701, false)
	_add_graffiti_quad(
		"VIJUDA", Vector3(30.6, UPPER_FLOOR_Y + 1.65, 16.93), PI, 5.6, 1.6, 1709, false
	)
	_add_graffiti_quad(
		"409-B", Vector3(46.5, UPPER_FLOOR_Y + 1.60, 2.19), PI, 4.0, 1.4, 1721, false
	)
	_add_graffiti_quad(
		"WAKE UP", Vector3(0.72, GROUND_Y + 1.65, -4.6), PI * 0.5, 5.4, 1.7, 1733, false
	)
	_add_graffiti_quad(
		"NO ESCAPE", Vector3(44.0, UPPER_FLOOR_Y + 1.62, -16.93), 0.0, 6.8, 1.8, 1741, true
	)
	# A couple of smaller tags on interior partition walls.
	_add_graffiti_quad("RIOT", Vector3(35.0, GROUND_Y + 1.55, 7.62), 0.0, 3.2, 1.1, 1753, true)
	_add_graffiti_quad(
		"VIJUDA", Vector3(27.0, UPPER_FLOOR_Y + 1.55, -2.54), 0.0, 3.4, 1.1, 1759, true
	)


func _build_lighting() -> void:
	var fixture_material: Material = Materials.dark_steel()
	var tube_material: Material = Materials.fluorescent_tube()
	var beam_material: Material = Materials.brushed_steel()

	# --- Atrium ground fixtures ---------------------------------------
	for light_x: float in [4.5, 10.5, 16.5, 21.0]:
		for light_z: float in [-9.0, -3.0, 3.0, 9.0]:
			_attach_fixture(
				Vector3(light_x, GROUND_Y + 4.36, light_z),
				0.0,
				false,
				fixture_material,
				tube_material
			)
	# --- Atrium high-key ceiling light and stair landing ----------------
	var atrium_high: OmniLight3D = _new_omni(
		Vector3(11.7, GROUND_Y + 7.6, 0.0), ROOM_LIGHT_ENERGY + 1.6, 22.0, true
	)
	_generated_root.add_child(atrium_high)
	var atrium_housing: MeshInstance3D = _add_mesh(
		_generated_root,
		PropFactory.box_mesh(Vector3(1.4, 0.22, 1.4)),
		fixture_material,
		Vector3(11.7, GROUND_Y + 7.75, 0.0),
		"AtriumHighKeyLampHousing"
	)
	atrium_housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var landing_key: OmniLight3D = _new_omni(
		Vector3(10.5, STAIR_HALF_HEIGHT + 2.4, 10.3), ROOM_LIGHT_ENERGY + 0.5, 16.0, true
	)
	_generated_root.add_child(landing_key)
	_attach_fixture(
		Vector3(10.5, STAIR_HALF_HEIGHT + 2.76, 10.3), 0.0, false, fixture_material, tube_material
	)

	# --- East wing ground corridor grids (every ~6 m, shadowless) ------
	for light_x: float in [24.6, 30.6, 36.6, 42.6, 47.6]:
		for corridor_z: float in [9.8, -9.8]:
			_attach_fixture(
				Vector3(light_x, UPPER_CEILING_Y - 0.04, corridor_z),
				PI * 0.5,
				false,
				fixture_material,
				tube_material
			)
	# --- Room fixtures: surgery, ECT, morgue, boiler, laundry, canteen --
	for room_fixture: Array in [
		[29.2, 13.6, 0.0],
		[34.2, 13.4, 0.0],
		[38.8, 12.4, 0.0],
		[45.0, 9.8, 0.0],
		[28.6, -13.6, 0.0],
		[36.0, -13.6, 0.0],
		[44.6, -13.6, 0.0]
	]:
		_attach_fixture(
			Vector3(float(room_fixture[0]), UPPER_CEILING_Y - 0.04, float(room_fixture[1])),
			float(room_fixture[2]),
			false,
			fixture_material,
			tube_material
		)
	# --- Upper corridor grid ------------------------------------------
	for light_x: float in [25.0, 31.0, 37.0, 43.0, 47.6]:
		for corridor_z: float in [0.0, 1.4, -1.4]:
			_attach_fixture(
				Vector3(light_x, ROOF_UNDER_Y - 0.04, corridor_z),
				PI * 0.5,
				false,
				fixture_material,
				tube_material
			)
	# --- Upper room fixtures ------------------------------------------
	for upper_fixture: Array in [
		[26.8, 10.0],
		[28.6, 14.6],
		[33.0, 14.6],
		[38.2, 14.6],
		[43.4, 6.6],
		[44.6, 13.6],
		[35.6, 14.0],
		[31.6, -6.2],
		[31.6, -13.6],
		[41.5, -13.6]
	]:
		_attach_fixture(
			Vector3(float(upper_fixture[0]), ROOF_UNDER_Y - 0.04, float(upper_fixture[1])),
			0.0,
			false,
			fixture_material,
			tube_material
		)

	# --- Yard floodlights ---------------------------------------------
	for flood_position: Array in [[-6.0, 16.5, PI], [-6.0, -16.5, 0.0], [-30.5, 0.0, -PI * 0.5]]:
		var floodlight: Node3D = PropFactory.make_street_floodlight()
		floodlight.name = "PoleFloodlightOverTheYard"
		place_on_floor(
			floodlight,
			float(flood_position[0]),
			float(flood_position[1]),
			GROUND_Y,
			float(flood_position[2])
		)
		_generated_root.add_child(floodlight)
	var yard_key: OmniLight3D = _new_omni(
		Vector3(-16.0, 6.6, 0.0), ROOM_LIGHT_ENERGY + 1.2, 30.0, true
	)
	yard_key.light_color = Color(0.84, 0.90, 1.0)
	_generated_root.add_child(yard_key)

	# --- Entrance lights and a warm window glow ------------------------
	var entrance_glow: OmniLight3D = _new_omni(
		Vector3(0.9, GROUND_Y + 4.2, 0.0), ROOM_LIGHT_ENERGY, 14.0, false
	)
	entrance_glow.light_color = Color(1.0, 0.86, 0.70)
	_generated_root.add_child(entrance_glow)
	for glow_position: Array in [[26.0, 7.0, 17.3], [44.0, 7.0, 17.3], [33.5, 7.0, -17.3]]:
		var window_glow: OmniLight3D = _new_omni(
			Vector3(float(glow_position[0]), float(glow_position[1]), float(glow_position[2])),
			ROOM_LIGHT_ENERGY * 0.7,
			12.0,
			false
		)
		window_glow.light_color = Color(1.0, 0.78, 0.55)
		_generated_root.add_child(window_glow)

	# --- Emergency lights on the atrium columns ------------------------
	for emergency_position: Array in [[9.2, 8.5], [19.4, 8.5], [9.2, -8.5], [19.4, -8.5]]:
		var column_sign: OmniLight3D = _new_omni(
			Vector3(float(emergency_position[0]), GROUND_Y + 3.4, float(emergency_position[1])),
			ROOM_LIGHT_ENERGY * 0.65,
			9.0,
			false
		)
		column_sign.light_color = Color(1.0, 0.62, 0.50)
		_generated_root.add_child(column_sign)

	# --- Dying ballast: one corridor tube flickers on its own timer -----
	_flicker_lamp = _attach_fixture(
		Vector3(39.6, UPPER_CEILING_Y - 0.04, -9.8),
		PI * 0.5,
		false,
		fixture_material,
		tube_material
	)
	_flicker_lamp.light_color = Color(0.84, 0.94, 0.87)
	_flicker_base_energy = ROOM_LIGHT_ENERGY

	# --- Storm lightning outside the north windows ----------------------
	_lightning_light = _new_omni(Vector3(14.0, 15.0, -34.0), 0.0, 120.0, false)
	_lightning_light.light_color = Color(0.78, 0.85, 1.0)
	_lightning_light.omni_attenuation = 1.15
	_generated_root.add_child(_lightning_light)

	# --- Corridor shadowed keys (only 4 shadowed sources in the level) --
	var corridor_key_north: OmniLight3D = _new_omni(
		Vector3(34.0, UPPER_CEILING_Y - 0.6, 9.8), ROOM_LIGHT_ENERGY + 0.4, 16.0, true
	)
	corridor_key_north.light_color = Color(0.92, 0.97, 1.0)
	_generated_root.add_child(corridor_key_north)
	# --- Hanging wires and ventilation boxes in the upper corridors -----
	for wire_drop: Array in [[28.0, 6.0], [36.0, -6.5], [45.0, 5.4]]:
		var wire: Node3D = PropFactory.make_hanging_wire(
			Vector3(float(wire_drop[0]), ROOF_UNDER_Y - 0.2, float(wire_drop[1])),
			Vector3(float(wire_drop[0]) + 0.6, ROOF_UNDER_Y - 2.4, float(wire_drop[1]) + 0.5),
			0.36,
			Materials.cable_material()
		)
		wire.name = "SeveredCorridorCableDrop"
		_generated_root.add_child(wire)


func _attach_fixture(
	position: Vector3,
	yaw: float,
	shadowed: bool,
	fixture_material: Material,
	tube_material: Material
) -> OmniLight3D:
	var light: OmniLight3D = _new_omni(
		position - Vector3(0.0, 0.22, 0.0), ROOM_LIGHT_ENERGY, ROOM_LIGHT_RANGE, shadowed
	)
	_generated_root.add_child(light)
	var fixture: Node3D = PropFactory.make_ceiling_fixture(1.6, 0.22)
	fixture.name = "FluorescentCeilingFixture"
	fixture.position = position
	fixture.rotation.y = yaw
	fixture.get_node("Housing").material_override = fixture_material
	fixture.get_node("Tube").material_override = tube_material
	_generated_root.add_child(fixture)
	if shadowed:
		var housing: MeshInstance3D = fixture.get_node("Housing")
		housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tube: MeshInstance3D = fixture.get_node("Tube")
		tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return light


func _add_column_emergency_light(x: float, z: float, yaw: float) -> void:
	var fixture: Node3D = PropFactory.make_wall_fixture(0.72, 0.30)
	fixture.name = "ColumnEmergencyWallLight"
	fixture.position = Vector3(x + 0.50, GROUND_Y + 3.4, z)
	fixture.rotation.y = yaw
	_generated_root.add_child(fixture)
	var glow: OmniLight3D = _new_omni(
		Vector3(x + 0.75, GROUND_Y + 3.4, z), ROOM_LIGHT_ENERGY * 0.65, 9.0, false
	)
	glow.light_color = Color(1.0, 0.62, 0.50)
	_generated_root.add_child(glow)


func _build_courtyard() -> void:
	# Corner guard tower overlooking the fenced yard.
	var tower: Node3D = PropFactory.make_guard_tower()
	tower.name = "FencedYardCornerGuardTower"
	place_on_floor(tower, -32.4, 19.4, GROUND_Y, -PI * 0.5)
	_generated_root.add_child(tower)
	# Abandoned ambulance.
	var ambulance: Node3D = PropFactory.make_ambulance_van()
	ambulance.name = "OldAmbulanceAbandonedInYard"
	place_on_floor(ambulance, -26.0, 8.0, GROUND_Y, 0.85)
	_generated_root.add_child(ambulance)
	# Transformer substation.
	var substation: Node3D = PropFactory.make_transformer_substation()
	substation.name = "YardTransformerSubstation"
	place_on_floor(substation, -17.5, -15.5, GROUND_Y, PI * 0.5)
	_generated_root.add_child(substation)
	# Two compacting dumpsters.
	for dumpster_position: Array in [[-8.0, -13.5, 0.35], [-8.0, -17.6, -0.25]]:
		var dumpster: Node3D = PropFactory.make_dumpster()
		dumpster.name = "RustedWasteDumpster"
		place_on_floor(
			dumpster,
			float(dumpster_position[0]),
			float(dumpster_position[1]),
			GROUND_Y,
			float(dumpster_position[2])
		)
		_generated_root.add_child(dumpster)
	# Concrete barricades along the wall.
	for barrier_position: Array in [
		[-33.6, 10.0, PI * 0.5],
		[-33.6, -6.0, PI * 0.5],
		[-22.0, -20.6, 0.0],
		[-12.0, 20.6, 0.0],
		[-30.0, 15.5, 1.1]
	]:
		var barrier: Node3D = PropFactory.make_concrete_barrier()
		barrier.name = "ConcreteBarricade"
		place_on_floor(
			barrier,
			float(barrier_position[0]),
			float(barrier_position[1]),
			GROUND_Y,
			float(barrier_position[2])
		)
		_generated_root.add_child(barrier)
	# Rain puddles on the wet asphalt.
	for puddle_position: Array in [
		[-14.0, 4.0, 4.2, 3.0],
		[-24.5, -3.0, 5.6, 3.4],
		[-7.0, 14.5, 3.4, 2.6],
		[-30.0, 12.5, 3.0, 4.2],
		[-19.0, 17.0, 4.6, 2.4]
	]:
		var puddle: MeshInstance3D = PropFactory.make_liquid_puddle(
			float(puddle_position[2]), float(puddle_position[3])
		)
		puddle.name = "RainPuddleOnYardAsphalt"
		puddle.position = Vector3(
			float(puddle_position[0]), GROUND_Y + 0.024, float(puddle_position[1])
		)
		_generated_root.add_child(puddle)
	# Yard floodlights, a pole light and the barbed wire crown.
	var pole: Node3D = PropFactory.make_pipe_run(
		PackedVector3Array(
			[Vector3(-20.0, GROUND_Y + 0.1, -8.0), Vector3(-20.0, GROUND_Y + 7.4, -8.0)]
		),
		0.085,
		Materials.rusted_metal(),
		Materials.brushed_steel(),
		4.4
	)
	pole.name = "YardFloodlightPole"
	_generated_root.add_child(pole)
	var yard_lamp: OmniLight3D = _new_omni(
		Vector3(-20.0, GROUND_Y + 7.0, -8.0), ROOM_LIGHT_ENERGY + 0.6, 26.0, false
	)
	yard_lamp.light_color = Color(0.88, 0.93, 1.0)
	_generated_root.add_child(yard_lamp)
	_build_barbed_wire_crown()
	_add_yard_signage()


func _build_barbed_wire_crown() -> void:
	var wire_material: Material = Materials.rusted_metal()
	# West fence: three taut strands plus one tilted top wire.
	var west_strands: Array = [
		[Vector3(-34.7, 6.66, -22.0), Vector3(-34.7, 6.66, 22.0), 0.014],
		[Vector3(-34.7, 6.86, -22.0), Vector3(-34.7, 6.86, 22.0), 0.014],
		[Vector3(-34.42, 6.60, -22.0), Vector3(-34.98, 7.04, 22.0), 0.011]
	]
	_add_wire_strand_set(west_strands, wire_material, "WestFenceBarbedStrand")
	# North and south fences run along the X axis.
	var north_strands: Array = [
		[Vector3(-35.2, 6.66, 21.7), Vector3(49.2, 6.66, 21.7), 0.014],
		[Vector3(-35.2, 6.86, 21.7), Vector3(49.2, 6.86, 21.7), 0.014],
		[Vector3(-35.2, 6.60, 21.42), Vector3(49.2, 7.04, 21.98), 0.011]
	]
	_add_wire_strand_set(north_strands, wire_material, "NorthFenceBarbedStrand")
	var south_strands: Array = [
		[Vector3(-35.2, 6.66, -21.7), Vector3(49.2, 6.66, -21.7), 0.014],
		[Vector3(-35.2, 6.86, -21.7), Vector3(49.2, 6.86, -21.7), 0.014],
		[Vector3(-35.2, 7.04, -21.98), Vector3(49.2, 6.60, -21.42), 0.011]
	]
	_add_wire_strand_set(south_strands, wire_material, "SouthFenceBarbedStrand")
	# East fence (only the yard-facing segments exist).
	var east_strands: Array = [
		[Vector3(48.7, 6.66, -22.2), Vector3(48.7, 6.66, 22.2), 0.014],
		[Vector3(48.7, 6.86, -22.2), Vector3(48.7, 6.86, 22.2), 0.014],
		[Vector3(48.98, 6.60, -22.2), Vector3(48.42, 7.04, 22.2), 0.011]
	]
	_add_wire_strand_set(east_strands, wire_material, "EastFenceBarbedStrand")
	# Barbs: short diagonal barbs knotted onto the middle strand.
	for barb_index: int in range(-7, 8):
		var barb_z: float = float(barb_index * 3)
		var zig: float = 0.07 if (barb_index % 2 == 0) else -0.07
		var west_barb: Node3D = PropFactory.make_pipe_run(
			PackedVector3Array(
				[
					Vector3(-34.7 - zig, 6.86 - zig, float(barb_z)),
					Vector3(-34.7 + zig, 6.86 + zig, float(barb_z))
				]
			),
			0.006,
			wire_material
		)
		west_barb.name = "BarbedWireBarb"
		_generated_root.add_child(west_barb)
		var cross_barb: Node3D = PropFactory.make_pipe_run(
			PackedVector3Array(
				[
					Vector3(-34.7, 6.86 - zig, float(barb_z) - zig),
					Vector3(-34.7, 6.86 + zig, float(barb_z) + zig)
				]
			),
			0.006,
			wire_material
		)
		cross_barb.name = "BarbedWireBarb"
		_generated_root.add_child(cross_barb)
	for barb_index: int in range(-11, 16):
		var barb_x: float = float(barb_index * 3)
		var zig: float = 0.07 if (barb_index % 2 == 0) else -0.07
		var north_barb: Node3D = PropFactory.make_pipe_run(
			PackedVector3Array(
				[Vector3(barb_x, 6.86 - zig, 21.7 + zig), Vector3(barb_x, 6.86 + zig, 21.7 - zig)]
			),
			0.006,
			wire_material
		)
		north_barb.name = "BarbedWireBarb"
		_generated_root.add_child(north_barb)
		var south_barb: Node3D = PropFactory.make_pipe_run(
			PackedVector3Array(
				[Vector3(barb_x, 6.86 - zig, -21.7 - zig), Vector3(barb_x, 6.86 + zig, -21.7 + zig)]
			),
			0.006,
			wire_material
		)
		south_barb.name = "BarbedWireBarb"
		_generated_root.add_child(south_barb)


func _add_wire_strand_set(strands: Array, wire_material: Material, node_name: String) -> void:
	for strand: Array in strands:
		var run: Node3D = PropFactory.make_pipe_run(
			PackedVector3Array([strand[0], strand[1]]), float(strand[2]), wire_material
		)
		run.name = node_name
		_generated_root.add_child(run)


func _add_yard_signage() -> void:
	_add_sign_panel(
		"ST. JUDE ASYLUM — TRANSFER: MERCER DEPT. OF HEALTH",
		Vector3(-0.9, GROUND_Y + 5.3, 5.0),
		-PI * 0.5,
		6.4,
		0.62,
		Materials.dark_steel(),
		Color(0.86, 0.89, 0.84, 1.0),
		0.0036,
		128
	)
	_add_sign_panel(
		"QUARANTINE — KEEP OUT",
		Vector3(-0.9, GROUND_Y + 4.4, -5.4),
		-PI * 0.5,
		3.6,
		0.48,
		Materials.warning_paint(),
		Color(0.97, 0.78, 0.45, 1.0),
		0.0035,
		24
	)
	_add_sign_panel(
		"22 OCT 2006",
		Vector3(-1.0, GROUND_Y + 2.6, 10.5),
		-PI * 0.5,
		2.2,
		0.40,
		Materials.dark_steel(),
		Color(0.74, 0.76, 0.70, 1.0),
		0.0034,
		20
	)
	# Small notice on the substation fence.
	_add_sign_panel(
		"DANGER 4000 V",
		Vector3(-17.5, GROUND_Y + 2.2, -13.6),
		0.0,
		2.4,
		0.44,
		Materials.warning_paint(),
		Color(0.97, 0.78, 0.45, 1.0),
		0.0035,
		22
	)


func _build_micro_details() -> void:
	var seeded_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	seeded_rng.seed = 4092006

	# MultiMesh scatter fields: hundreds of micro-debris instances.
	var scatter_specs: Array = [
		# [kind, count, center_x, center_z, area_x, area_z, floor_y]
		["pill", 140, 11.7, 0.0, 22.0, 26.0, GROUND_Y],
		["bottle", 70, 11.7, 0.0, 22.0, 26.0, GROUND_Y],
		["paper", 130, 11.7, 0.0, 22.0, 26.0, GROUND_Y],
		["butt", 90, 11.7, 0.0, 22.0, 26.0, GROUND_Y],
		["paper", 200, 35.85, 0.0, 24.9, 34.6, GROUND_Y],
		["pill", 110, 35.85, 0.0, 24.9, 34.6, GROUND_Y],
		["bandage", 70, 35.85, 0.0, 24.9, 34.6, GROUND_Y],
		["shard", 120, 35.85, 0.0, 24.9, 34.6, GROUND_Y],
		["butt", 80, 35.85, 0.0, 24.9, 34.6, GROUND_Y],
		["shard", 60, 4.2, 11.75, 7.0, 2.5, UPPER_FLOOR_Y],
		["shard", 70, 17.5, 11.75, 10.4, 2.5, UPPER_FLOOR_Y],
		["bottle", 90, 35.85, 0.0, 24.9, 34.6, UPPER_FLOOR_Y],
		["paper", 80, 35.85, 0.0, 24.9, 34.6, UPPER_FLOOR_Y],
		["pill", 90, 35.85, 0.0, 24.9, 34.6, UPPER_FLOOR_Y]
	]
	for spec_index: int in range(scatter_specs.size()):
		var spec: Array = scatter_specs[spec_index]
		var field: MultiMeshInstance3D = PropFactory.make_scatter_field(
			String(spec[0]),
			int(spec[1]),
			4092006 + spec_index * 977,
			Vector2(float(spec[4]), float(spec[5]))
		)
		field.name = "MicroDebrisField_%s_%d" % [String(spec[0]), spec_index]
		place_on_floor(field, float(spec[2]), float(spec[3]), float(spec[6]) + 0.030, 0.0)
		_generated_root.add_child(field)

	# Hanging wire bundles from the atrium and upper ceilings.
	var bundle_specs: Array = [
		[Vector3(7.0, 9.2, -2.0), Vector3(7.6, 6.6, -1.4)],
		[Vector3(17.0, 9.2, 6.0), Vector3(17.7, 7.0, 6.7)],
		[Vector3(13.0, 4.4, -12.0), Vector3(13.6, 2.6, -11.4)],
		[Vector3(30.0, 9.2, -8.0), Vector3(30.7, 7.2, -7.4)],
		[Vector3(42.0, 9.2, 8.0), Vector3(42.6, 7.4, 8.6)]
	]
	for bundle: Array in bundle_specs:
		var wire: Node3D = PropFactory.make_hanging_wire(
			bundle[0], bundle[1], 0.38, Materials.cable_material()
		)
		wire.name = "HangingCeilingWireBundle"
		_generated_root.add_child(wire)

	# A few larger one-off props on the upper floor.
	var upper_gurney: Node3D = PropFactory.make_gurney()
	upper_gurney.name = "UpperCorridorAbandonedGurney"
	place_on_floor(upper_gurney, 36.0, 0.8, UPPER_FLOOR_Y, 1.1)
	_generated_root.add_child(upper_gurney)
	var stacked_chairs: Node3D = PropFactory.make_chair(true)
	stacked_chairs.name = "StackedWaitingChair"
	place_on_floor(stacked_chairs, 24.6, -1.0, UPPER_FLOOR_Y, 2.6)
	_generated_root.add_child(stacked_chairs)
	# Glass shards under the atrium windows.
	var window_shards: Node3D = PropFactory.make_scatter_field(
		"shard", 120, 5150, Vector2(2.6, 2.0)
	)
	window_shards.name = "BrokenWindowGlassShards"
	place_on_floor(window_shards, 17.0, 11.9, GROUND_Y + 0.035, 0.0)
	_generated_root.add_child(window_shards)
	# (Pharmacy quarantine stack is placed with the pharmacy dressing.)


func _add_wall_decal(
	position: Vector3, size: Vector2, yaw: float, kind: int, seed_value: int
) -> void:
	var decal: MeshInstance3D = PropFactory.make_wall_decal(size, kind, seed_value)
	decal.name = "WallDecalKind%d" % [kind]
	decal.position = position
	decal.rotation.y = yaw
	_generated_root.add_child(decal)


func _add_floor_decal(
	position: Vector3, size: Vector2, yaw: float, kind: int, seed_value: int
) -> void:
	var decal: MeshInstance3D = PropFactory.make_floor_decal(size, kind, seed_value)
	decal.name = "FloorDecalKind%d" % [kind]
	decal.position = position
	decal.rotation.y = yaw
	_generated_root.add_child(decal)


func _add_graffiti_quad(
	text: String,
	position: Vector3,
	yaw: float,
	width: float,
	height: float,
	seed_value: int,
	mirror: bool
) -> void:
	var graffiti: MeshInstance3D = PropFactory.make_graffiti_quad(
		text, width, height, seed_value, mirror
	)
	graffiti.name = "AerosolGraffiti_%s" % [text]
	graffiti.position = position
	graffiti.rotation.y = yaw
	_generated_root.add_child(graffiti)


func _add_wall_clock(position: Vector3, yaw: float) -> void:
	var clock_body: MeshInstance3D = _add_mesh(
		_generated_root,
		PropFactory.box_mesh(Vector3(0.07, 0.36, 0.36)),
		Materials.dark_steel(),
		position,
		"RoundWallClockHousing"
	)
	clock_body.rotation.y = yaw
	var face_position: Vector3 = position + Vector3(0.04, 0.0, 0.0).rotated(Vector3.UP, yaw)
	var face: MeshInstance3D = _add_mesh(
		_generated_root,
		PropFactory.box_mesh(Vector3(0.02, 0.30, 0.30)),
		Materials.chipped_paint(),
		face_position,
		"ClockFace"
	)
	face.rotation.y = yaw
	var hour_hand: MeshInstance3D = _add_mesh(
		_generated_root,
		PropFactory.box_mesh(Vector3(0.015, 0.10, 0.018)),
		Materials.dark_steel(),
		face_position + Vector3(0.015, 0.03, 0.0).rotated(Vector3.UP, yaw),
		"ClockHourHand"
	)
	hour_hand.rotation.y = yaw
	var minute_hand: MeshInstance3D = _add_mesh(
		_generated_root,
		PropFactory.box_mesh(Vector3(0.015, 0.018, 0.13)),
		Materials.dark_steel(),
		face_position + Vector3(0.015, 0.0, -0.04).rotated(Vector3.UP, yaw),
		"ClockMinuteHand"
	)
	minute_hand.rotation.y = yaw
	var tick_light: OmniLight3D = _new_omni(position, 0.25, 2.0, false)
	tick_light.light_color = Color(0.7, 0.8, 0.75)
	_generated_root.add_child(tick_light)
