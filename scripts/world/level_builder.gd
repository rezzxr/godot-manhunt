class_name LevelBuilder
extends RefCounted

## Converts an ASCII floor plan into sealed, collision-backed architecture with
## themed materials, furniture, practical lights, doors and interactive hardware.
## One character is one 2.5 m module. No CSG, no boolean operations.

const Materials = preload("res://scripts/world/material_library.gd")
const Props = preload("res://scripts/world/prop_factory.gd")
const LightingRig = preload("res://scripts/world/lighting_rig.gd")
const DoorScript = preload("res://scripts/interaction/door.gd")
const HideSpotScript = preload("res://scripts/interaction/hide_spot.gd")
const BreakerPanelScript = preload("res://scripts/interaction/breaker_panel.gd")

const CELL_SIZE: float = 2.5
const WALL_HEIGHT: float = 3.6
const FLOOR_THICKNESS: float = 0.2
const CEILING_THICKNESS: float = 0.14

const SYMBOL_WALL: String = "#"
const SYMBOL_WINDOW: String = "W"
const SYMBOL_FLOOR: String = "."
const SYMBOL_HALL: String = ","
const SYMBOL_DOOR: String = "D"
const SYMBOL_TENT: String = "T"
const SYMBOL_RECEPTION: String = "R"
const SYMBOL_BED: String = "B"
const SYMBOL_SURGERY: String = "S"
const SYMBOL_MORGUE: String = "M"
const SYMBOL_BOILER: String = "K"
const SYMBOL_DESK: String = "C"
const SYMBOL_ARCHIVE: String = "A"
const SYMBOL_GURNEY: String = "G"
const SYMBOL_HIDE: String = "H"
const SYMBOL_PANEL: String = "X"
const SYMBOL_VENT: String = "V"
const SYMBOL_LIGHT: String = "L"
const SYMBOL_SPAWN: String = "P"
const SYMBOL_ANCHOR: String = "O"
const SYMBOL_ELEVATOR: String = "E"
const SYMBOL_INDUSTRIAL: String = "I"
const SYMBOL_BARRIER: String = "N"
const SYMBOL_PUDDLE: String = "~"
const SYMBOL_CATWALK: String = "="

const KNOWN_SYMBOLS: String = "#W.,DTRBSMKCAGHXVLPOEI~N="
const SOLID_SYMBOLS: String = "#W"
const BLOCKING_PROP_SYMBOLS: String = "TRBSMKCAGHXIEVN"

var rows: Array[String] = []
var zone_rows: Array[String] = []
var theme: String = "asylum"
var indoor: bool = true
var level_id: String = "level"
var width: int = 0
var height: int = 0
var origin: Vector3 = Vector3.ZERO
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var root: Node3D
var geometry: Node3D
var props: Node3D
var light_root: Node3D
var gameplay: Node3D
var collision: StaticBody3D
var grid: ElectricityGrid
var doors: Array[Door] = []
var spawn_points: Dictionary = {}
var cells_by_symbol: Dictionary = {}
var extra_blocked: Dictionary = {}

var _materials: Dictionary = {}
var _light_index: int = 0


func setup(
	level_root: Node3D,
	map_rows: Array[String],
	map_zones: Array[String],
	level_theme: String,
	is_indoor: bool,
	level_identifier: String
) -> bool:
	root = level_root
	rows = map_rows
	zone_rows = map_zones
	theme = level_theme
	indoor = is_indoor
	level_id = level_identifier
	if not _validate():
		return false
	width = rows[0].length()
	height = rows.size()
	origin = Vector3(-float(width) * CELL_SIZE * 0.5, 0.0, -float(height) * CELL_SIZE * 0.5)
	rng.seed = hash(level_id)
	_build_materials()
	return true


func build() -> void:
	if root == null:
		return
	_create_roots()
	_collect_cells()
	_build_ground()
	_build_cells()
	_build_boundary_collision()
	_build_details()
	_build_lights()
	_finalize_spawns()


# --- Public queries ---------------------------------------------------------


func cell_center(cell: Vector2i) -> Vector3:
	return (
		origin + Vector3((float(cell.x) + 0.5) * CELL_SIZE, 0.0, (float(cell.y) + 0.5) * CELL_SIZE)
	)


func cell_center_at(cell: Vector2i, height_offset: float) -> Vector3:
	return cell_center(cell) + Vector3(0.0, height_offset, 0.0)


func world_to_cell(world_position: Vector3) -> Vector2i:
	var local: Vector3 = world_position - origin
	return Vector2i(int(floor(local.x / CELL_SIZE)), int(floor(local.z / CELL_SIZE)))


func is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func is_solid(cell: Vector2i) -> bool:
	if not is_inside(cell):
		return true
	return SOLID_SYMBOLS.contains(symbol_at(cell))


func is_walkable(cell: Vector2i) -> bool:
	return is_inside(cell) and not is_solid(cell)


func symbol_at(cell: Vector2i) -> String:
	if not is_inside(cell):
		return "#"
	return rows[cell.y].substr(cell.x, 1)


func zone_at(cell: Vector2i) -> String:
	if zone_rows.is_empty() or not is_inside(cell):
		return ""
	if cell.y >= zone_rows.size():
		return ""
	var row: String = zone_rows[cell.y]
	if cell.x >= row.length():
		return ""
	return row.substr(cell.x, 1)


func cells_with(symbol: String) -> Array[Vector2i]:
	var matches: Array[Vector2i] = []
	for raw_cell: Variant in cells_by_symbol.get(symbol, []):
		matches.append(raw_cell as Vector2i)
	return matches


func first_cell(symbol: String, fallback: Vector2i = Vector2i(-1, -1)) -> Vector2i:
	var matches: Array[Vector2i] = cells_with(symbol)
	if matches.is_empty():
		return fallback
	return matches[0]


func first_center(symbol: String, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	var cell: Vector2i = first_cell(symbol)
	if cell.x < 0:
		return fallback
	return cell_center(cell)


func get_nav_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y: int in height:
		for x: int in width:
			var cell: Vector2i = Vector2i(x, y)
			if is_solid(cell):
				continue
			if extra_blocked.has(cell):
				continue
			var symbol: String = symbol_at(cell)
			if BLOCKING_PROP_SYMBOLS.contains(symbol):
				continue
			result.append(cell)
	return result


func get_nav_centers() -> Array[Vector3]:
	var centers: Array[Vector3] = []
	for cell: Vector2i in get_nav_cells():
		centers.append(cell_center(cell))
	return centers


func get_surface_name(world_position: Vector3) -> String:
	var cell: Vector2i = world_to_cell(world_position)
	var zone: String = zone_at(cell)
	var symbol: String = symbol_at(cell)
	if symbol == "~" or zone == "y":
		return "water"
	if theme == "city":
		return "asphalt" if zone == "a" else "concrete"
	if zone == "w":
		return "tile"
	if zone == "m":
		return "metal"
	if theme == "lab":
		return "tile"
	return "concrete"


func mark_blocked(cell: Vector2i) -> void:
	extra_blocked[cell] = true


func add_spawn_point(spawn_id: String, world_position: Vector3) -> void:
	spawn_points[spawn_id] = world_position


func get_spawn_point(spawn_id: String) -> Vector3:
	if spawn_points.has(spawn_id):
		return spawn_points[spawn_id] as Vector3
	if spawn_points.has("start"):
		return spawn_points["start"] as Vector3
	return cell_center(Vector2i(width / 2, height / 2))


func get_all_doors() -> Array[Door]:
	return doors


# --- Validation ------------------------------------------------------------


func _validate() -> bool:
	if rows.is_empty():
		GameLog.error("Level %s has an empty map." % level_id)
		return false
	var expected_width: int = rows[0].length()
	if expected_width < 4:
		GameLog.error("Level %s map is too small." % level_id)
		return false
	for row_index: int in rows.size():
		var row: String = rows[row_index]
		if row.length() != expected_width:
			GameLog.error(
				(
					"Level %s row %d has width %d, expected %d"
					% [level_id, row_index, row.length(), expected_width]
				)
			)
			return false
		for column: int in row.length():
			var symbol: String = row.substr(column, 1)
			if not KNOWN_SYMBOLS.contains(symbol):
				GameLog.error(
					(
						"Level %s has unknown symbol '%s' at %d,%d"
						% [level_id, symbol, column, row_index]
					)
				)
				return false
	if not zone_rows.is_empty():
		if zone_rows.size() != rows.size():
			GameLog.warn("Level %s zone map has a different height; ignoring zones." % level_id)
			zone_rows = []
		else:
			for row_index: int in zone_rows.size():
				if zone_rows[row_index].length() != expected_width:
					GameLog.warn(
						"Level %s zone row %d has the wrong width; ignoring zones." % level_id,
						row_index
					)
					zone_rows = []
					break
	return true


# --- Materials -------------------------------------------------------------


func _build_materials() -> void:
	_materials.clear()
	match theme:
		"city":
			_materials["wall_upper"] = Materials.industrial_paint(
				Color(0.26, 0.28, 0.29, 1.0), 4201
			)
			_materials["wall_lower"] = Materials.concrete_block()
			_materials["floor"] = Materials.cracked_concrete()
			_materials["floor_wet"] = Materials.wet_asphalt()
			_materials["ceiling"] = Materials.acoustic_ceiling()
			_materials["trim"] = Materials.dark_steel()
		"lab":
			_materials["wall_upper"] = Materials.lab_wall()
			_materials["wall_lower"] = Materials.chipped_paint()
			_materials["floor"] = Materials.lab_floor()
			_materials["floor_wet"] = Materials.lab_floor()
			_materials["ceiling"] = Materials.acoustic_ceiling()
			_materials["trim"] = Materials.brushed_steel()
		"basement":
			_materials["wall_upper"] = Materials.exposed_brick()
			_materials["wall_lower"] = Materials.concrete_block()
			_materials["floor"] = Materials.cracked_concrete()
			_materials["floor_wet"] = Materials.damp_floor_material()
			_materials["ceiling"] = Materials.ceiling_paint()
			_materials["trim"] = Materials.rusted_metal()
		"finale":
			_materials["wall_upper"] = Materials.industrial_paint(
				Color(0.22, 0.24, 0.25, 1.0), 4317
			)
			_materials["wall_lower"] = Materials.exposed_brick()
			_materials["floor"] = Materials.wet_asphalt()
			_materials["floor_wet"] = Materials.matte_linoleum()
			_materials["ceiling"] = Materials.acoustic_ceiling()
			_materials["trim"] = Materials.dark_steel()
		_:
			_materials["wall_upper"] = Materials.hospital_plaster()
			_materials["wall_lower"] = Materials.hospital_wainscot()
			_materials["floor"] = Materials.matte_linoleum()
			_materials["floor_wet"] = Materials.damp_floor_material()
			_materials["ceiling"] = Materials.ceiling_paint()
			_materials["trim"] = Materials.brushed_steel()
	_materials["wall_variants"] = []
	for variant_index: int in 4:
		var tint: Color = Color(
			1.0 + float(variant_index - 1) * 0.015,
			1.0 + float(variant_index % 2) * 0.01,
			1.0 - float(variant_index - 2) * 0.012,
			1.0
		)
		var base: StandardMaterial3D = (
			(_materials["wall_upper"] as StandardMaterial3D).duplicate(true) as StandardMaterial3D
		)
		base = Materials.material_variation(
			base, "%s_wall_%d" % [theme, variant_index], tint, float(variant_index) * 0.012
		)
		(_materials["wall_variants"] as Array).append(base)
	_materials["steel"] = Materials.brushed_steel()
	_materials["rust"] = Materials.rusted_metal()
	_materials["glass"] = Materials.dirty_glass()
	_materials["puddle"] = Materials.puddle_water()
	_materials["chainlink"] = Materials.chainlink()
	_materials["asphalt"] = Materials.wet_asphalt()
	_materials["dirt"] = Materials.dirt_ground()


func _floor_material(cell: Vector2i) -> Material:
	var zone: String = zone_at(cell)
	match zone:
		"w":
			return Materials.dirty_tile()
		"c":
			return _materials["floor"] as Material
		"m":
			return Materials.damp_floor_material()
		"y":
			return Materials.wet_yard_concrete()
		"a":
			return Materials.wet_asphalt()
		"d":
			return Materials.dirt_ground()
		"g":
			return Materials.cracked_concrete()
		"t":
			return Materials.lab_floor()
		"p":
			return Materials.matte_linoleum()
		"r":
			return Materials.exposed_plaster()
		_:
			pass
	if symbol_at(cell) == "~":
		return _materials["floor_wet"] as Material
	if symbol_at(cell) == "=":
		return Materials.brushed_steel()
	return _materials["floor"] as Material


func _wall_material(cell: Vector2i) -> Material:
	var variants: Array = _materials["wall_variants"]
	if variants.is_empty():
		return _materials["wall_upper"] as Material
	var index: int = absi(cell.x * 7 + cell.y * 13 + hash(level_id)) % variants.size()
	return variants[index] as Material


# --- Construction ----------------------------------------------------------


func _create_roots() -> void:
	geometry = Node3D.new()
	geometry.name = "Architecture"
	root.add_child(geometry)
	collision = StaticBody3D.new()
	collision.name = "LevelCollision"
	collision.collision_layer = 1
	collision.collision_mask = 0
	geometry.add_child(collision)
	props = Node3D.new()
	props.name = "Props"
	root.add_child(props)
	light_root = Node3D.new()
	light_root.name = "Lighting"
	root.add_child(light_root)
	gameplay = Node3D.new()
	gameplay.name = "Gameplay"
	root.add_child(gameplay)
	grid = ElectricityGrid.new()
	grid.name = "ElectricityGrid"
	grid.grid_id = level_id
	gameplay.add_child(grid)


func _collect_cells() -> void:
	cells_by_symbol.clear()
	for y: int in height:
		for x: int in width:
			var cell: Vector2i = Vector2i(x, y)
			var symbol: String = symbol_at(cell)
			var bucket: Array = cells_by_symbol.get(symbol, [])
			bucket.append(cell)
			cells_by_symbol[symbol] = bucket


func _add_box(
	parent: Node3D,
	box_size: Vector3,
	center: Vector3,
	material: Material,
	with_collision: bool,
	box_name: String = "Box",
	box_rotation: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box_size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = box_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = center
	instance.rotation = box_rotation
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(instance)
	if with_collision and collision != null:
		var shape_node: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = box_size
		shape_node.shape = shape
		shape_node.position = center
		shape_node.rotation = box_rotation
		collision.add_child(shape_node)
	return instance


func _build_ground() -> void:
	var span_x: float = float(width) * CELL_SIZE
	var span_z: float = float(height) * CELL_SIZE
	if indoor:
		_add_box(
			geometry,
			Vector3(span_x + 8.0, 0.6, span_z + 8.0),
			origin + Vector3(span_x * 0.5, -0.5, span_z * 0.5),
			Materials.cracked_concrete(),
			false,
			"FoundationSlab"
		)
		return
	var ground_material: Material = _materials["asphalt"] as Material
	if theme == "city" and zone_rows.is_empty():
		ground_material = _materials["dirt"] as Material
	_add_box(
		geometry,
		Vector3(span_x + 26.0, 0.4, span_z + 26.0),
		origin + Vector3(span_x * 0.5, -0.22, span_z * 0.5),
		ground_material,
		true,
		"YardGround"
	)


func _build_cells() -> void:
	for y: int in height:
		for x: int in width:
			var cell: Vector2i = Vector2i(x, y)
			var symbol: String = symbol_at(cell)
			var center: Vector3 = cell_center(cell)
			if symbol != SYMBOL_WALL and symbol != SYMBOL_WINDOW:
				_build_floor_tile(cell, center)
				if indoor:
					_add_box(
						geometry,
						Vector3(CELL_SIZE, CEILING_THICKNESS, CELL_SIZE),
						center + Vector3(0.0, WALL_HEIGHT + CEILING_THICKNESS * 0.5, 0.0),
						_materials["ceiling"] as Material,
						false,
						"CeilingTile"
					)
			if symbol == SYMBOL_WALL:
				_build_wall_cell(cell, center)
			elif symbol == SYMBOL_WINDOW:
				_build_exterior_cell(cell, center)
			if symbol == SYMBOL_DOOR:
				_build_door(cell, center)
			elif symbol == SYMBOL_HIDE:
				_build_hide_spot(cell, center)
			elif symbol == SYMBOL_PANEL:
				_build_breaker(cell, center)
			elif symbol == SYMBOL_SPAWN:
				spawn_points["start"] = center + Vector3(0.0, 0.1, 0.0)
				spawn_points["%s_start" % level_id] = center + Vector3(0.0, 0.1, 0.0)
			elif symbol != SYMBOL_WALL and symbol != SYMBOL_WINDOW and symbol != SYMBOL_FLOOR:
				_place_prop(symbol, cell, center)


func _build_floor_tile(cell: Vector2i, center: Vector3) -> void:
	_add_box(
		geometry,
		Vector3(CELL_SIZE, FLOOR_THICKNESS, CELL_SIZE),
		center + Vector3(0.0, -FLOOR_THICKNESS * 0.5, 0.0),
		_floor_material(cell),
		true,
		"FloorTile"
	)


func _build_wall_cell(cell: Vector2i, center: Vector3) -> void:
	var upper_material: Material = _wall_material(cell)
	_add_box(
		geometry,
		Vector3(CELL_SIZE, 1.15, CELL_SIZE),
		center + Vector3(0.0, 0.575, 0.0),
		_materials["wall_lower"] as Material,
		true,
		"Wainscot"
	)
	_add_box(
		geometry,
		Vector3(CELL_SIZE, WALL_HEIGHT - 1.15, CELL_SIZE),
		center + Vector3(0.0, 1.15 + (WALL_HEIGHT - 1.15) * 0.5, 0.0),
		upper_material,
		true,
		"WallUpper"
	)
	if indoor:
		_add_box(
			geometry,
			Vector3(CELL_SIZE, CEILING_THICKNESS, CELL_SIZE),
			center + Vector3(0.0, WALL_HEIGHT + CEILING_THICKNESS * 0.5, 0.0),
			_materials["ceiling"] as Material,
			false,
			"WallCeilingCap"
		)


func _is_boundary(cell: Vector2i) -> bool:
	return cell.x == 0 or cell.y == 0 or cell.x == width - 1 or cell.y == height - 1


func _build_exterior_cell(cell: Vector2i, center: Vector3) -> void:
	if not _is_boundary(cell):
		_build_wall_cell(cell, center)
		return
	var horizontal_wall: bool = cell.y == 0 or cell.y == height - 1
	var wall_center: Vector3 = center
	if cell.y == 0:
		wall_center.z = origin.z + 0.1
	elif cell.y == height - 1:
		wall_center.z = origin.z + float(height) * CELL_SIZE - 0.1
	if cell.x == 0:
		wall_center.x = origin.x + 0.1
	elif cell.x == width - 1:
		wall_center.x = origin.x + float(width) * CELL_SIZE - 0.1
	var thickness: float = 0.42
	if not indoor:
		_build_fence_segment(center, wall_center, horizontal_wall)
		return
	var wall_width: float = CELL_SIZE
	var window_width: float = 1.7
	var window_height: float = 1.35
	var sill_height: float = 0.95
	var side_width: float = (wall_width - window_width) * 0.5
	var size_x: float = wall_width if horizontal_wall else thickness
	var size_z: float = thickness if horizontal_wall else wall_width
	_add_box(
		geometry,
		Vector3(size_x, sill_height, size_z),
		wall_center + Vector3(0.0, sill_height * 0.5, 0.0),
		_materials["wall_lower"] as Material,
		true,
		"WindowSill"
	)
	_add_box(
		geometry,
		Vector3(size_x, WALL_HEIGHT - sill_height - window_height, size_z),
		wall_center + Vector3(0.0, (WALL_HEIGHT + sill_height + window_height) * 0.5, 0.0),
		_wall_material(cell),
		true,
		"WindowHeader"
	)
	for side: float in [-1.0, 1.0]:
		var offset: Vector3 = (
			Vector3(side * (window_width + side_width) * 0.5, 0.0, 0.0)
			if horizontal_wall
			else Vector3(0.0, 0.0, side * (window_width + side_width) * 0.5)
		)
		_add_box(
			geometry,
			(
				Vector3(side_width, window_height, thickness)
				if horizontal_wall
				else Vector3(thickness, window_height, side_width)
			),
			wall_center + offset + Vector3(0.0, sill_height + window_height * 0.5, 0.0),
			_materials["wall_upper"] as Material,
			true,
			"WindowJamb"
		)
	var glass: MeshInstance3D = MeshInstance3D.new()
	var glass_mesh: BoxMesh = BoxMesh.new()
	glass_mesh.size = (
		Vector3(window_width, window_height, 0.04)
		if horizontal_wall
		else Vector3(0.04, window_height, window_width)
	)
	glass.mesh = glass_mesh
	glass.material_override = _materials["glass"] as Material
	glass.position = wall_center + Vector3(0.0, sill_height + window_height * 0.5, 0.0)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geometry.add_child(glass)
	var window_center: Vector3 = wall_center + Vector3(0.0, sill_height + window_height * 0.5, 0.0)
	var grille: Node3D = Props.make_window_grille(window_width, window_height)
	grille.position = window_center
	if not horizontal_wall:
		grille.rotation.y = PI * 0.5
	props.add_child(grille)


func _build_fence_segment(
	_center: Vector3, boundary_center: Vector3, horizontal_wall: bool
) -> void:
	var fence: Node3D = Props.make_fence_section(CELL_SIZE, 2.9)
	fence.position = boundary_center
	if not horizontal_wall:
		fence.rotation.y = PI * 0.5
	props.add_child(fence)
	var fence_collision: CollisionShape3D = CollisionShape3D.new()
	var fence_shape: BoxShape3D = BoxShape3D.new()
	fence_shape.size = (
		Vector3(CELL_SIZE, 2.9, 0.24) if horizontal_wall else Vector3(0.24, 2.9, CELL_SIZE)
	)
	fence_collision.shape = fence_shape
	fence_collision.position = boundary_center + Vector3(0.0, 1.45, 0.0)
	collision.add_child(fence_collision)
	var barbed_start: Vector3 = boundary_center + Vector3(-CELL_SIZE * 0.5, 2.92, 0.0)
	var barbed_end: Vector3 = boundary_center + Vector3(CELL_SIZE * 0.5, 2.92, 0.0)
	if not horizontal_wall:
		barbed_start = boundary_center + Vector3(0.0, 2.92, -CELL_SIZE * 0.5)
		barbed_end = boundary_center + Vector3(0.0, 2.92, CELL_SIZE * 0.5)
	props.add_child(Props.make_barbed_wire_run(barbed_start, barbed_end))


func _build_boundary_collision() -> void:
	var span_x: float = float(width) * CELL_SIZE
	var span_z: float = float(height) * CELL_SIZE
	var bounds: Array[Dictionary] = [
		{"size": Vector3(span_x + 2.0, 8.0, 0.6), "offset": Vector3(span_x * 0.5, 4.0, -0.3)},
		{
			"size": Vector3(span_x + 2.0, 8.0, 0.6),
			"offset": Vector3(span_x * 0.5, 4.0, span_z + 0.3)
		},
		{"size": Vector3(0.6, 8.0, span_z + 2.0), "offset": Vector3(-0.3, 4.0, span_z * 0.5)},
		{
			"size": Vector3(0.6, 8.0, span_z + 2.0),
			"offset": Vector3(span_x + 0.3, 4.0, span_z * 0.5)
		},
	]
	for entry: Dictionary in bounds:
		var shape_node: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = entry["size"] as Vector3
		shape_node.shape = shape
		shape_node.position = origin + (entry["offset"] as Vector3)
		collision.add_child(shape_node)


func _build_door(cell: Vector2i, center: Vector3) -> void:
	var north_solid: bool = is_solid(cell + Vector2i(0, -1))
	var south_solid: bool = is_solid(cell + Vector2i(0, 1))
	var east_solid: bool = is_solid(cell + Vector2i(1, 0))
	var west_solid: bool = is_solid(cell + Vector2i(-1, 0))
	var plane_yaw: float = 0.0
	if (north_solid or south_solid) and not (east_solid or west_solid):
		plane_yaw = PI * 0.5
	var kind: String = Door.KIND_WOOD
	match theme:
		"city":
			kind = Door.KIND_STEEL
		"lab":
			kind = Door.KIND_STEEL if rng.randf() < 0.5 else Door.KIND_GLASS
		"basement":
			kind = Door.KIND_STEEL
		_:
			kind = Door.KIND_CELL if rng.randf() < 0.4 else Door.KIND_WOOD
	var door: Door = DoorScript.new()
	door.name = "Door_%d_%d" % [cell.x, cell.y]
	door.configure(kind, plane_yaw, "%s_door_%d_%d" % [level_id, cell.x, cell.y])
	gameplay.add_child(door)
	door.position = center
	doors.append(door)


func _open_neighbor_yaw(cell: Vector2i) -> float:
	var neighbors: Array[Vector2i] = [
		Vector2i(0, -1),
		Vector2i(1, 0),
		Vector2i(0, 1),
		Vector2i(-1, 0),
	]
	for neighbor: Vector2i in neighbors:
		var target: Vector2i = cell + neighbor
		if is_walkable(target):
			var delta: Vector3 = cell_center(target) - cell_center(cell)
			return atan2(delta.x, delta.z)
	return 0.0


func _build_hide_spot(cell: Vector2i, center: Vector3) -> void:
	var spot: HideSpot = HideSpotScript.new()
	spot.name = "HideSpot_%d_%d" % [cell.x, cell.y]
	spot.facing_yaw = _open_neighbor_yaw(cell) + PI
	spot.interaction_id = "%s_hide_%d_%d" % [level_id, cell.x, cell.y]
	gameplay.add_child(spot)
	spot.position = center
	spot.rotation.y = spot.facing_yaw + PI


func _build_breaker(cell: Vector2i, center: Vector3) -> void:
	var circuit_id: String = "lighting"
	var label: String = "WING LIGHTING"
	var circuits: Array[String] = ["lighting", "emergency", "service"]
	var index: int = abi(cell.x + cell.y) % circuits.size()
	circuit_id = circuits[index]
	label = circuit_id.replace("_", " ").to_upper()
	var panel: BreakerPanel = BreakerPanelScript.new()
	panel.name = "Breaker_%d_%d" % [cell.x, cell.y]
	panel.configure(grid, circuit_id, label, true)
	panel.interaction_id = "%s_breaker_%s_%d_%d" % [level_id, circuit_id, cell.x, cell.y]
	panel.persist_key = panel.interaction_id
	gameplay.add_child(panel)
	panel.position = center + Vector3(0.0, 0.0, 0.0)
	panel.rotation.y = _open_neighbor_yaw(cell)


func _place_prop(symbol: String, cell: Vector2i, center: Vector3) -> void:
	var piece: Node3D = null
	match symbol:
		SYMBOL_TENT:
			piece = (
				Props.make_triage_tent(6.0, 4.2, 2.8)
				if indoor == false
				else Props.make_medical_privacy_screen()
			)
		SYMBOL_RECEPTION:
			piece = Props.make_reception_desk_curved(2.4)
			piece.rotation.y = _open_neighbor_yaw(cell)
		SYMBOL_BED:
			piece = Props.make_cell_bed()
			piece.rotation.y = _open_neighbor_yaw(cell) + PI
		SYMBOL_SURGERY:
			piece = Props.make_operating_table()
			piece.rotation.y = _open_neighbor_yaw(cell)
			_add_surgical_lamp(center)
		SYMBOL_MORGUE:
			piece = Props.make_morgue_cooler_wall(3.0, 2.3)
			piece.rotation.y = _open_neighbor_yaw(cell)
		SYMBOL_BOILER:
			match theme:
				"city":
					piece = Props.make_dumpster()
				"lab":
					piece = Props.make_med_crate(0.9, 0.6, 0.62)
				_:
					piece = Props.make_steam_boiler(0.9, 3.0)
		SYMBOL_DESK:
			piece = Props.make_desk()
			piece.rotation.y = _open_neighbor_yaw(cell)
			var crt: Node3D = Props.make_crt_monitor()
			props.add_child(crt)
			crt.position = center + Vector3(0.0, 0.76, -0.2)
			crt.rotation.y = piece.rotation.y
			var chair: Node3D = Props.make_chair()
			props.add_child(chair)
			chair.position = center + Vector3(0.0, 0.0, 0.85)
		SYMBOL_ARCHIVE:
			for slot: int in 2:
				var shelf: Node3D = Props.make_archive_shelf(1.15, 2.3, 0.45)
				props.add_child(shelf)
				shelf.position = center + Vector3(-0.6 + float(slot) * 1.2, 0.0, 0.0)
				shelf.rotation.y = _open_neighbor_yaw(cell) + PI * 0.5
			return
		SYMBOL_GURNEY:
			piece = Props.make_gurney()
			piece.rotation.y = _open_neighbor_yaw(cell)
		SYMBOL_VENT:
			piece = Props.make_ventilation_box()
			piece.position = center + Vector3(0.0, 3.1, 0.0)
		SYMBOL_ELEVATOR:
			_build_elevator(center)
			return
		SYMBOL_INDUSTRIAL:
			if theme == "lab":
				piece = Props.make_shelving_unit(2.0, 0.5, 4, true)
			elif theme == "city":
				piece = (
					Props.make_dumpster() if rng.randf() < 0.5 else Props.make_supply_stack(2, 2)
				)
			else:
				piece = Props.make_med_crate(0.9, 0.55, 0.6)
			piece.rotation.y = _open_neighbor_yaw(cell)
		SYMBOL_BARRIER:
			piece = Props.make_concrete_barrier(2.4)
			piece.rotation.y = PI * 0.5 if rng.randf() < 0.5 else 0.0
		SYMBOL_PUDDLE:
			piece = Props.make_liquid_puddle(1.0, 0.8)
			piece.position = center + Vector3(0.0, 0.015, 0.0)
		SYMBOL_LIGHT:
			_add_cell_light(cell, center)
			return
		SYMBOL_ANCHOR:
			return
		_:
			return
	if piece == null:
		return
	props.add_child(piece)
	piece.position = center


func _add_surgical_lamp(center: Vector3) -> void:
	var lamp: Node3D = Props.make_surgical_lamp(3.45)
	props.add_child(lamp)
	lamp.position = center + Vector3(0.0, 0.0, 0.0)
	var light: OmniLight3D = LightingRig.ceiling_light(
		light_root,
		center + Vector3(0.0, 3.2, 0.0),
		2.4,
		4.6,
		Color(0.95, 0.95, 0.9),
		LightFlicker.STYLE_STEADY,
		false
	)
	grid.register_light("lighting", light)


func _build_elevator(_center: Vector3) -> void:
	var frame_material: Material = Materials.brushed_steel()
	_add_box(
		props,
		Vector3(1.9, 2.5, 0.18),
		center + Vector3(0.0, 1.25, 0.0),
		frame_material,
		false,
		"ElevatorDoors"
	)
	_add_box(
		props,
		Vector3(0.04, 2.3, 0.02),
		center + Vector3(0.0, 1.2, -0.1),
		Materials.dark_steel(),
		false,
		"ElevatorSeam"
	)
	var indicator: MeshInstance3D = MeshInstance3D.new()
	var indicator_mesh: BoxMesh = BoxMesh.new()
	indicator_mesh.size = Vector3(0.5, 0.12, 0.03)
	indicator.mesh = indicator_mesh
	indicator.material_override = Materials.terminal_glow()
	indicator.position = center + Vector3(0.0, 2.68, -0.12)
	props.add_child(indicator)
	var light: OmniLight3D = LightingRig.ceiling_light(
		light_root,
		center + Vector3(0.0, 2.7, -0.8),
		0.8,
		3.4,
		Color(0.6, 0.85, 0.75),
		LightFlicker.STYLE_FLICKER,
		false
	)
	grid.register_light("lighting", light)


# --- Lighting --------------------------------------------------------------


func _add_cell_light(cell: Vector2i, center: Vector3) -> void:
	_light_index += 1
	if indoor:
		var flicker: String = LightFlicker.STYLE_STEADY
		match theme:
			"asylum":
				flicker = (
					LightFlicker.STYLE_FLICKER
					if _light_index % 3 == 0
					else LightFlicker.STYLE_STEADY
				)
			"basement":
				flicker = (
					LightFlicker.STYLE_DYING
					if _light_index % 2 == 0
					else LightFlicker.STYLE_FLICKER
				)
			"lab":
				flicker = LightFlicker.STYLE_STEADY
			"city":
				flicker = LightFlicker.STYLE_FLICKER
		var color: Color = Color(0.82, 0.9, 0.85)
		if theme == "lab":
			color = Color(0.76, 0.9, 0.88)
		elif theme == "basement":
			color = Color(0.9, 0.78, 0.6)
		var light: OmniLight3D = LightingRig.ceiling_light(
			light_root,
			cell_center(cell) + Vector3(0.0, WALL_HEIGHT - 0.22, 0.0),
			1.7 if theme != "basement" else 1.3,
			7.2,
			color,
			flicker,
			_light_index % 2 == 0
		)
		grid.register_light("lighting", light)
		if _light_index % 9 == 0:
			var emergency: OmniLight3D = LightingRig.emergency_light(
				light_root, cell_center(cell) + Vector3(0.0, 2.9, 0.0)
			)
			grid.register_light("emergency", emergency)
	else:
		LightingRig.outdoor_lamp_post(
			light_root, center + Vector3(0.0, 0.0, 0.0), _open_neighbor_yaw(cell)
		)


func _build_lights() -> void:
	if indoor:
		return
	var flood_positions: Array[Vector2i] = cells_with(SYMBOL_LIGHT)
	for cell: Vector2i in flood_positions:
		var light: SpotLight3D = LightingRig.spotlight(
			light_root,
			cell_center(cell) + Vector3(0.0, 5.2, 0.0),
			cell_center(cell) + Vector3(2.0, 0.0, 2.0),
			7.5,
			38.0,
			Color(0.86, 0.92, 1.0),
			true
		)
		grid.register_light("lighting", light)


# --- Details and decals ----------------------------------------------------


func _build_details() -> void:
	_build_graffiti()
	_build_floor_clutter()
	_build_wall_damage()
	_build_puddles()


func _build_graffiti() -> void:
	if indoor == false or (theme != "asylum" and theme != "basement"):
		return
	var slogans: Array[String] = ["409-B", "VIJUDA", "NO EXIT", "WE ARE NOT SICK", "TRANSFER"]
	var placed: int = 0
	for y: int in range(1, height - 1):
		for x: int in range(1, width - 1):
			var cell: Vector2i = Vector2i(x, y)
			if symbol_at(cell) != SYMBOL_WALL:
				continue
			if rng.randf() > 0.12:
				continue
			var open_direction: Vector2i = Vector2i.ZERO
			for direction: Vector2i in [
				Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)
			]:
				if is_walkable(cell + direction):
					open_direction = direction
					break
			if open_direction == Vector2i.ZERO:
				continue
			var text: String = slogans[absi(x * 31 + y * 17) % slogans.size()]
			var quad: MeshInstance3D = Props.make_graffiti_quad(
				text, 1.5, 0.62, x * 13 + y * 7, rng.randf() < 0.5
			)
			var offset: Vector3 = Vector3(
				float(open_direction.x) * (CELL_SIZE * 0.5 + 0.01),
				1.55,
				float(open_direction.y) * (CELL_SIZE * 0.5 + 0.01)
			)
			props.add_child(quad)
			quad.position = cell_center(cell) + offset
			if open_direction.x != 0:
				quad.rotation.y = float(open_direction.x) * PI * 0.5
			else:
				quad.rotation.y = 0.0 if open_direction.y < 0 else PI
			placed += 1
			if placed >= 9:
				return


func _build_floor_clutter() -> void:
	for y: int in height:
		for x: int in width:
			var cell: Vector2i = Vector2i(x, y)
			if is_solid(cell):
				continue
			if rng.randf() > 0.075:
				continue
			var clutter: Node3D = Props.make_paper_scatter(3 + absi(x + y) % 4, x * 41 + y * 17)
			props.add_child(clutter)
			clutter.position = (
				cell_center(cell)
				+ Vector3(rng.randf_range(-0.5, 0.5), 0.02, rng.randf_range(-0.5, 0.5))
			)


func _build_wall_damage() -> void:
	if not indoor:
		return
	for y: int in range(1, height - 1):
		for x: int in range(1, width - 1):
			var cell: Vector2i = Vector2i(x, y)
			if is_solid(cell) or rng.randf() > 0.05:
				continue
			var has_wall_neighbour: bool = false
			for direction: Vector2i in [
				Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)
			]:
				if is_solid(cell + direction):
					has_wall_neighbour = true
					break
			if not has_wall_neighbour:
				continue
			var light: OmniLight3D = LightingRig.emergency_light(
				light_root, cell_center(cell) + Vector3(0.0, 2.9, 0.0)
			)
			grid.register_light("emergency", light)


func _build_puddles() -> void:
	for y: int in height:
		for x: int in width:
			var cell: Vector2i = Vector2i(x, y)
			if is_solid(cell):
				continue
			var chance: float = 0.16 if not indoor else 0.06
			if rng.randf() > chance:
				continue
			var puddle: MeshInstance3D = Props.make_liquid_puddle(
				rng.randf_range(0.6, 1.15), rng.randf_range(0.5, 1.0)
			)
			props.add_child(puddle)
			puddle.position = (
				cell_center(cell)
				+ Vector3(rng.randf_range(-0.4, 0.4), 0.012, rng.randf_range(-0.4, 0.4))
			)
			puddle.rotation.y = rng.randf_range(0.0, TAU)


# --- Spawns / finalization -------------------------------------------------


func _finalize_spawns() -> void:
	if not spawn_points.has("start"):
		for candidate_symbol: String in [SYMBOL_SPAWN, SYMBOL_ANCHOR, SYMBOL_FLOOR, SYMBOL_HALL]:
			var cell: Vector2i = first_cell(candidate_symbol)
			if cell.x >= 0:
				spawn_points["start"] = cell_center(cell) + Vector3(0.0, 0.1, 0.0)
				break
	if not spawn_points.has("start"):
		spawn_points["start"] = Vector3(0.0, 0.5, 0.0)
	for symbol: String in [SYMBOL_SPAWN, SYMBOL_ANCHOR, SYMBOL_ELEVATOR]:
		var symbol_cells: Array[Vector2i] = cells_with(symbol)
		for index: int in symbol_cells.size():
			var spawn_id: String = (
				"%s_%d" % ["anchor" if symbol != SYMBOL_ELEVATOR else "elevator", index]
			)
			if not spawn_points.has(spawn_id):
				spawn_points[spawn_id] = cell_center(symbol_cells[index]) + Vector3(0.0, 0.1, 0.0)
