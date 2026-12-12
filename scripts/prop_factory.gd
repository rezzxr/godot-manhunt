@tool
extends RefCounted

## All small architectural details and moveable-looking set dressing are composed
## from custom ArrayMesh surfaces. Helpers deliberately share meshes/materials so
## the set stays light enough for a mid-range GPU.

const Materials = preload("res://scripts/procedural_materials.gd")

static var _mesh_cache: Dictionary = {}


static func box_piece(
	parent: Node3D,
	size: Vector3,
	position: Vector3,
	material: Material,
	rotation: Vector3 = Vector3.ZERO,
	cast_shadow: bool = false,
	piece_name: String = "ArrayMeshPiece"
) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = piece_name
	instance.mesh = _box_mesh(size)
	instance.material_override = material
	instance.position = position
	instance.rotation = rotation
	instance.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadow
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	parent.add_child(instance)
	return instance


static func make_tile_grid(area_size: Vector2, tile_size: float, seed: int = 1) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_width: float = area_size.x * 0.5
	var half_depth: float = area_size.y * 0.5
	var column_count: int = int(ceil(area_size.x / tile_size))
	var row_count: int = int(ceil(area_size.y / tile_size))
	var grout_gap: float = 0.026
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed

	for column: int in range(column_count):
		for row: int in range(row_count):
			var x0: float = -half_width + float(column) * tile_size + grout_gap * 0.5
			var z0: float = -half_depth + float(row) * tile_size + grout_gap * 0.5
			var x1: float = min(x0 + tile_size - grout_gap, half_width)
			var z1: float = min(z0 + tile_size - grout_gap, half_depth)
			x0 = max(x0, -half_width)
			z0 = max(z0, -half_depth)
			if x1 <= x0 or z1 <= z0:
				continue
			var tint: float = rng.randf_range(0.78, 1.12)
			var variation: Color = Color(
				tint, tint * rng.randf_range(0.95, 1.06), tint * rng.randf_range(0.91, 1.08), 1.0
			)
			var p0: Vector3 = Vector3(x0, 0.0, z0)
			var p1: Vector3 = Vector3(x0, 0.0, z1)
			var p2: Vector3 = Vector3(x1, 0.0, z1)
			var p3: Vector3 = Vector3(x1, 0.0, z0)
			var uv_scale: Vector2 = Vector2((x1 - x0) / tile_size, (z1 - z0) / tile_size)
			_add_colored_quad(tool, p0, p1, p2, p3, Vector3.UP, variation, uv_scale)
	return tool.commit()


static func make_wall_tile_grid(area_size: Vector2, tile_size: float, seed: int = 1) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_width: float = area_size.x * 0.5
	var half_height: float = area_size.y * 0.5
	var column_count: int = int(ceil(area_size.x / tile_size))
	var row_count: int = int(ceil(area_size.y / tile_size))
	var grout_gap: float = 0.025
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	for column: int in range(column_count):
		for row: int in range(row_count):
			var x0: float = -half_width + float(column) * tile_size + grout_gap * 0.5
			var y0: float = -half_height + float(row) * tile_size + grout_gap * 0.5
			var x1: float = minf(x0 + tile_size - grout_gap, half_width)
			var y1: float = minf(y0 + tile_size - grout_gap, half_height)
			x0 = maxf(x0, -half_width)
			y0 = maxf(y0, -half_height)
			if x1 <= x0 or y1 <= y0:
				continue
			var tint: float = rng.randf_range(0.82, 1.08)
			var variation: Color = Color(
				tint, tint * rng.randf_range(0.97, 1.05), tint * rng.randf_range(0.94, 1.08), 1.0
			)
			var a: Vector3 = Vector3(x0, y0, 0.0)
			var b: Vector3 = Vector3(x0, y1, 0.0)
			var c: Vector3 = Vector3(x1, y1, 0.0)
			var d: Vector3 = Vector3(x1, y0, 0.0)
			var uv_scale: Vector2 = Vector2((x1 - x0) / tile_size, (y1 - y0) / tile_size)
			_add_colored_quad(tool, a, b, c, d, Vector3.FORWARD, variation, uv_scale)
	return tool.commit()


static func make_pipe_run(
	points: PackedVector3Array,
	radius: float,
	material: Material,
	flange_material: Material = null,
	flange_spacing: float = 4.5
) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "FlangedPipeRun"
	_add_tube_mesh(root, points, radius, material, 10, false)
	if flange_material != null and points.size() >= 2:
		for index: int in range(points.size() - 1):
			var segment: Vector3 = points[index + 1] - points[index]
			var segment_length: float = segment.length()
			if segment_length < 0.001:
				continue
			var direction: Vector3 = segment / segment_length
			var flange_count: int = max(1, int(floor(segment_length / max(flange_spacing, 0.5))))
			for flange_index: int in range(flange_count + 1):
				if index > 0 and flange_index == 0:
					continue
				var fraction: float = float(flange_index) / float(flange_count)
				var flange_position: Vector3 = points[index] + direction * segment_length * fraction
				if (
					flange_position.distance_to(points[index + 1]) < 0.18
					and index < points.size() - 2
				):
					continue
				var flange: MeshInstance3D = MeshInstance3D.new()
				flange.name = "RivetedPipeFlange"
				flange.mesh = _cylinder_mesh(radius * 1.55, 0.055, 14)
				flange.material_override = flange_material
				flange.transform = Transform3D(_basis_from_y(direction), flange_position)
				flange.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(flange)
				for bolt_index: int in range(6):
					var angle: float = TAU * float(bolt_index) / 6.0
					var local_radial: Vector3 = Vector3(
						cos(angle) * radius * 1.28, 0.0, sin(angle) * radius * 1.28
					)
					var bolt: MeshInstance3D = MeshInstance3D.new()
					bolt.name = "FlangeBolt"
					bolt.mesh = _cylinder_mesh(0.018, 0.025, 6)
					bolt.material_override = Materials.brushed_steel()
					bolt.transform = Transform3D(
						_basis_from_y(direction),
						flange_position + _basis_from_y(direction) * local_radial
					)
					bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					root.add_child(bolt)
	return root


static func make_hanging_wire(
	start: Vector3, end: Vector3, sag: float, material: Material
) -> Node3D:
	var points: PackedVector3Array = PackedVector3Array()
	for index: int in range(9):
		var fraction: float = float(index) / 8.0
		var point: Vector3 = start.lerp(end, fraction)
		point.y -= sag * 4.0 * fraction * (1.0 - fraction)
		points.append(point)
	return make_pipe_run(points, 0.018, material)


static func combine_mesh_children(parent: Node3D) -> void:
	var mesh_instances: Array[MeshInstance3D] = []
	var surfaces_by_material: Dictionary = {}
	for child: Node in parent.get_children():
		if not child is MeshInstance3D:
			continue
		var mesh_instance: MeshInstance3D = child as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for surface_index: int in range(mesh_instance.mesh.get_surface_count()):
			var surface_material: Material = mesh_instance.material_override
			if surface_material == null:
				surface_material = mesh_instance.mesh.surface_get_material(surface_index)
			var material_key: int = 0
			if surface_material != null:
				material_key = surface_material.get_instance_id()
			var surface_entry: Dictionary
			if surfaces_by_material.has(material_key):
				surface_entry = surfaces_by_material[material_key]
			else:
				var surface_tool: SurfaceTool = SurfaceTool.new()
				surface_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				surface_entry = {"tool": surface_tool, "material": surface_material}
				surfaces_by_material[material_key] = surface_entry
			var target_tool: SurfaceTool = surface_entry["tool"] as SurfaceTool
			target_tool.append_from(mesh_instance.mesh, surface_index, mesh_instance.transform)
		mesh_instances.append(mesh_instance)

	for mesh_instance: MeshInstance3D in mesh_instances:
		parent.remove_child(mesh_instance)
		mesh_instance.free()
	for material_key: Variant in surfaces_by_material:
		var surface_entry: Dictionary = surfaces_by_material[material_key]
		var surface_tool: SurfaceTool = surface_entry["tool"] as SurfaceTool
		var combined_mesh: ArrayMesh = surface_tool.commit()
		if combined_mesh.get_surface_count() == 0:
			continue
		var surface_material: Material = surface_entry["material"] as Material
		if surface_material != null:
			combined_mesh.surface_set_material(0, surface_material)
		var combined_instance: MeshInstance3D = MeshInstance3D.new()
		combined_instance.name = "MaterialBatchedPropSurface"
		combined_instance.mesh = combined_mesh
		combined_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(combined_instance)


static func make_cell_door(width: float, height: float, open_angle: float = 0.0) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "HeavyCellGate_RivetedBarredDoor"
	var steel: Material = Materials.brushed_steel()
	var rust: Material = Materials.rusted_metal()
	var frame_half: float = width * 0.5
	for side: float in [-1.0, 1.0]:
		_add_tube_between(
			root,
			Vector3(side * (frame_half - 0.025), 0.04, 0.0),
			Vector3(side * (frame_half - 0.025), height, 0.0),
			0.060,
			rust
		)
		_add_tube_between(
			root,
			Vector3(side * (frame_half - 0.025), 0.06, 0.07),
			Vector3(side * (frame_half - 0.025), height - 0.02, 0.07),
			0.022,
			steel
		)
	for frame_y: float in [0.045, height - 0.045]:
		_add_tube_between(
			root, Vector3(-frame_half, frame_y, 0.0), Vector3(frame_half, frame_y, 0.0), 0.060, rust
		)
	var pivot: Node3D = Node3D.new()
	pivot.name = "FailedLockDoorLeafPivot"
	pivot.position = Vector3(-frame_half + 0.075, 0.0, 0.045)
	pivot.rotation.y = open_angle
	root.add_child(pivot)
	var leaf_width: float = width - 0.15
	for rail_y: float in [0.12, 0.38, height * 0.5, height - 0.38, height - 0.12]:
		_add_tube_between(
			pivot,
			Vector3(0.0, rail_y, 0.0),
			Vector3(leaf_width, rail_y, 0.0),
			0.045 if rail_y == height * 0.5 else 0.032,
			steel
		)
	var bar_count: int = max(6, int(round(width / 0.19)))
	for bar_index: int in range(bar_count + 1):
		var bar_x: float = leaf_width * float(bar_index) / float(bar_count)
		var bar_radius: float = 0.026 if bar_index % 2 == 0 else 0.020
		_add_tube_between(
			pivot,
			Vector3(bar_x, 0.12, 0.035),
			Vector3(bar_x, height - 0.12, 0.035),
			bar_radius,
			steel
		)
	for brace_sign: float in [-1.0, 1.0]:
		var brace_points: PackedVector3Array = PackedVector3Array(
			[
				Vector3(0.08, height * 0.28, 0.04),
				Vector3(leaf_width * 0.5, height * 0.44, 0.04),
				Vector3(leaf_width - 0.08, height * 0.28, 0.04)
			]
		)
		for point_index: int in range(brace_points.size()):
			var point: Vector3 = brace_points[point_index]
			point.y = height * 0.50 + (point.y - height * 0.50) * brace_sign
			brace_points[point_index] = point
		_add_tube_mesh(pivot, brace_points, 0.018, rust, 7, false)
	for hinge_y: float in [0.28, height * 0.5, height - 0.28]:
		var hinge: MeshInstance3D = MeshInstance3D.new()
		hinge.name = "OversizedCellGateHingeBarrel"
		hinge.mesh = _cylinder_mesh(0.052, 0.18, 12)
		hinge.material_override = rust
		hinge.position = Vector3(-frame_half + 0.075, hinge_y, 0.10)
		root.add_child(hinge)
		for bolt_side: float in [-1.0, 1.0]:
			var bolt: MeshInstance3D = MeshInstance3D.new()
			bolt.name = "CellGateHingeRivet"
			bolt.mesh = _cylinder_mesh(0.027, 0.028, 8)
			bolt.material_override = steel
			bolt.position = Vector3(-frame_half + 0.075, hinge_y + bolt_side * 0.11, 0.13)
			bolt.rotation.x = PI * 0.5
			root.add_child(bolt)
	box_piece(
		pivot,
		Vector3(0.22, 0.34, 0.08),
		Vector3(leaf_width - 0.10, height * 0.56, 0.065),
		rust,
		Vector3.ZERO,
		false,
		"BrokenCellLockHousing"
	)
	_add_tube_between(
		pivot,
		Vector3(leaf_width - 0.14, height * 0.53, 0.11),
		Vector3(leaf_width - 0.07, height * 0.65, 0.15),
		0.022,
		steel
	)
	_add_box_collider(
		pivot,
		Vector3(leaf_width + 0.06, height - 0.06, 0.10),
		Vector3(leaf_width * 0.5, height * 0.5, 0.035),
		"CellGateBlockingCollision"
	)
	combine_mesh_children(pivot)
	combine_mesh_children(root)
	return root


static func make_cell_bed() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "DetentionCot_TornMattressPillow_AndSteelFrame"
	var steel: Material = Materials.brushed_steel()
	var dark: Material = Materials.dark_steel()
	var vinyl: Material = Materials.worn_vinyl()
	var blanket: Material = Materials.old_wood()
	box_piece(
		root,
		Vector3(0.86, 0.16, 1.96),
		Vector3(0.0, 0.62, 0.0),
		vinyl,
		Vector3(0.025, 0.0, -0.012),
		false,
		"OilStainedCellMattress"
	)
	box_piece(
		root,
		Vector3(0.78, 0.045, 1.82),
		Vector3(0.0, 0.515, 0.0),
		dark,
		Vector3.ZERO,
		false,
		"MattressCarrierFrame"
	)
	box_piece(
		root,
		Vector3(0.55, 0.13, 0.39),
		Vector3(-0.06, 0.765, -0.68),
		vinyl,
		Vector3(0.0, 0.0, -0.06),
		false,
		"FlattenedCellPillow"
	)
	box_piece(
		root,
		Vector3(0.80, 0.045, 0.66),
		Vector3(0.055, 0.724, 0.54),
		blanket,
		Vector3(0.035, -0.04, 0.025),
		false,
		"BunchedWoolBlanketAtFoot"
	)
	for side: float in [-0.39, 0.39]:
		_add_tube_between(root, Vector3(side, 0.48, -0.90), Vector3(side, 0.48, 0.90), 0.035, steel)
		for end_z: float in [-0.84, 0.84]:
			_add_tube_between(
				root, Vector3(side, 0.10, end_z), Vector3(side, 0.60, end_z), 0.033, steel
			)
			var foot: MeshInstance3D = MeshInstance3D.new()
			foot.name = "CellCotRubberFoot"
			foot.mesh = _cylinder_mesh(0.050, 0.095, 10)
			foot.material_override = Materials.rubber()
			foot.position = Vector3(side, 0.07, end_z)
			root.add_child(foot)
		for rail_height: float in [0.67, 0.80]:
			_add_tube_between(
				root,
				Vector3(side, rail_height, -0.63),
				Vector3(side, rail_height, 0.63),
				0.020,
				steel
			)
	for end_z: float in [-0.88, 0.88]:
		_add_tube_between(
			root, Vector3(-0.39, 0.50, end_z), Vector3(0.39, 0.50, end_z), 0.030, steel
		)
		for side: float in [-1.0, 1.0]:
			box_piece(
				root,
				Vector3(0.10, 0.14, 0.11),
				Vector3(side * 0.39, 0.55, end_z),
				steel,
				Vector3.ZERO,
				false,
				"CotCornerCasting"
			)
	_add_box_collider(
		root, Vector3(0.93, 0.93, 2.06), Vector3(0.0, 0.46, 0.0), "CellCotBlockingCollision"
	)
	combine_mesh_children(root)
	return root


static func make_stainless_toilet() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "StainlessCellToilet_FlushTankAndPipework"
	var steel: Material = Materials.brushed_steel()
	var dark: Material = Materials.dark_steel()
	var rust: Material = Materials.rusted_metal()
	var bowl_mesh: ArrayMesh
	if _mesh_cache.has("cell_toilet_bowl"):
		bowl_mesh = _mesh_cache["cell_toilet_bowl"] as ArrayMesh
	else:
		bowl_mesh = _basin_mesh(0.68, 0.62, 0.19)
		_mesh_cache["cell_toilet_bowl"] = bowl_mesh
	var bowl: MeshInstance3D = MeshInstance3D.new()
	bowl.name = "DeepDrawnStainlessToiletPan"
	bowl.mesh = bowl_mesh
	bowl.material_override = steel
	bowl.position = Vector3(0.0, 0.39, 0.12)
	root.add_child(bowl)
	var pedestal: MeshInstance3D = MeshInstance3D.new()
	pedestal.name = "StainlessToiletPedestal"
	pedestal.mesh = _cylinder_mesh(0.23, 0.34, 20)
	pedestal.material_override = steel
	pedestal.position = Vector3(0.0, 0.19, 0.05)
	root.add_child(pedestal)
	var seat: MeshInstance3D = MeshInstance3D.new()
	seat.name = "ToiletSeatRim"
	seat.mesh = _torus_mesh(0.255, 0.035, 24, 7)
	seat.material_override = dark
	seat.position = Vector3(0.0, 0.54, 0.12)
	root.add_child(seat)
	var tank: MeshInstance3D = MeshInstance3D.new()
	tank.name = "CompactWallMountedFlushCistern"
	tank.mesh = _box_mesh(Vector3(0.56, 0.64, 0.23))
	tank.material_override = steel
	tank.position = Vector3(0.0, 0.91, -0.39)
	root.add_child(tank)
	_add_tube_between(root, Vector3(0.0, 0.60, -0.36), Vector3(0.0, 0.39, -0.20), 0.036, rust)
	_add_tube_between(root, Vector3(-0.17, 1.08, -0.27), Vector3(0.17, 1.08, -0.27), 0.018, steel)
	var flush_button: MeshInstance3D = MeshInstance3D.new()
	flush_button.name = "CorrodedFlushButton"
	flush_button.mesh = _cylinder_mesh(0.038, 0.034, 10)
	flush_button.material_override = rust
	flush_button.position = Vector3(0.18, 0.95, -0.255)
	flush_button.rotation.x = PI * 0.5
	root.add_child(flush_button)
	_add_tube_between(root, Vector3(-0.22, 0.10, 0.05), Vector3(0.22, 0.10, 0.05), 0.024, dark)
	_add_box_collider(
		root, Vector3(0.70, 1.12, 0.82), Vector3(0.0, 0.54, -0.04), "CellToiletBlockingCollision"
	)
	combine_mesh_children(root)
	return root


static func make_waiting_bench(tipped: bool = false) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "ThreeSeatEmergencyWaitingBench"
	var steel: Material = Materials.rusted_metal()
	var vinyl: Material = Materials.worn_vinyl()
	var length: float = 1.82
	box_piece(
		root,
		Vector3(length, 0.11, 0.46),
		Vector3(0.0, 0.50, 0.0),
		vinyl,
		Vector3.ZERO,
		false,
		"SplitBenchSeatPad"
	)
	box_piece(
		root,
		Vector3(length, 0.56, 0.11),
		Vector3(0.0, 0.82, -0.18),
		vinyl,
		Vector3(-0.06, 0.0, 0.0),
		false,
		"TornBenchBackPad"
	)
	for seat_x: float in [-0.58, 0.0, 0.58]:
		box_piece(
			root,
			Vector3(0.50, 0.07, 0.39),
			Vector3(seat_x, 0.57, 0.0),
			Materials.old_wood(),
			Vector3.ZERO,
			false,
			"CrackedBenchSlat"
		)
	for support_x: float in [-0.77, 0.0, 0.77]:
		for side_z: float in [-0.17, 0.17]:
			_add_tube_between(
				root,
				Vector3(support_x, 0.08, side_z),
				Vector3(support_x, 0.49, side_z),
				0.035,
				steel
			)
		_add_tube_between(
			root, Vector3(support_x, 0.47, -0.17), Vector3(support_x, 1.08, -0.17), 0.034, steel
		)
		_add_tube_between(
			root, Vector3(support_x, 0.08, -0.17), Vector3(support_x, 0.08, 0.17), 0.032, steel
		)
	for arm_x: float in [-length * 0.5, length * 0.5]:
		_add_tube_between(root, Vector3(arm_x, 0.53, 0.0), Vector3(arm_x, 0.89, 0.0), 0.045, steel)
		_add_tube_between(
			root, Vector3(arm_x, 0.89, -0.08), Vector3(arm_x, 0.89, 0.22), 0.045, steel
		)
	_add_box_collider(
		root, Vector3(1.96, 1.10, 0.64), Vector3(0.0, 0.55, 0.0), "BenchBlockingCollision"
	)
	if tipped:
		root.rotation.z = deg_to_rad(82.0)
	combine_mesh_children(root)
	return root


static func make_water_cooler() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "EmergencyWardWaterCoolerWithEmptyBottle"
	var steel: Material = Materials.brushed_steel()
	var dark: Material = Materials.dark_steel()
	box_piece(
		root,
		Vector3(0.56, 0.94, 0.50),
		Vector3(0.0, 0.49, 0.0),
		dark,
		Vector3.ZERO,
		true,
		"CoolerCompressorCabinet"
	)
	box_piece(
		root,
		Vector3(0.50, 0.24, 0.44),
		Vector3(0.0, 0.94, 0.0),
		steel,
		Vector3.ZERO,
		false,
		"CoolerDispensingHead"
	)
	var bottle: MeshInstance3D = MeshInstance3D.new()
	bottle.name = "CloudedPolycarbonateWaterBottle"
	bottle.mesh = _cylinder_mesh(0.285, 0.82, 20)
	bottle.material_override = Materials.dirty_glass()
	bottle.position = Vector3(0.0, 1.55, 0.0)
	root.add_child(bottle)
	var bottle_shoulder: MeshInstance3D = MeshInstance3D.new()
	bottle_shoulder.name = "BottleShoulder"
	var shoulder_mesh: SphereMesh = SphereMesh.new()
	shoulder_mesh.radius = 0.285
	shoulder_mesh.height = 0.34
	bottle_shoulder.mesh = shoulder_mesh
	bottle_shoulder.material_override = Materials.dirty_glass()
	bottle_shoulder.position = Vector3(0.0, 1.98, 0.0)
	root.add_child(bottle_shoulder)
	var bottle_neck: MeshInstance3D = MeshInstance3D.new()
	bottle_neck.name = "BottleNeckAndBlueCap"
	bottle_neck.mesh = _cylinder_mesh(0.105, 0.22, 14)
	bottle_neck.material_override = Materials.dark_steel()
	bottle_neck.position = Vector3(0.0, 2.22, 0.0)
	root.add_child(bottle_neck)
	for tap_x: float in [-0.14, 0.14]:
		var tap: MeshInstance3D = MeshInstance3D.new()
		tap.name = "RedOrBlueCoolerTap"
		tap.mesh = _cylinder_mesh(0.035, 0.11, 9)
		tap.material_override = Materials.warning_paint() if tap_x < 0.0 else steel
		tap.position = Vector3(tap_x, 0.83, 0.285)
		tap.rotation.x = PI * 0.5
		root.add_child(tap)
		_add_tube_between(
			root, Vector3(tap_x, 0.80, 0.27), Vector3(tap_x, 0.68, 0.27), 0.014, steel
		)
	box_piece(
		root,
		Vector3(0.32, 0.045, 0.28),
		Vector3(0.0, 0.60, 0.15),
		steel,
		Vector3.ZERO,
		false,
		"DripTrayWithRaisedLip"
	)
	for grate_index: int in range(5):
		box_piece(
			root,
			Vector3(0.018, 0.015, 0.22),
			Vector3(-0.12 + float(grate_index) * 0.06, 0.628, 0.15),
			dark,
			Vector3.ZERO,
			false,
			"CoolerDripTrayGrate"
		)
	_add_tube_between(
		root,
		Vector3(0.24, 0.10, -0.17),
		Vector3(0.36, 0.03, -0.45),
		0.020,
		Materials.cable_material()
	)
	_add_box_collider(
		root, Vector3(0.68, 1.88, 0.64), Vector3(0.0, 1.02, 0.0), "WaterCoolerBlockingCollision"
	)
	combine_mesh_children(root)
	return root


static func make_iv_stand() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "ChromeIVStand_GlassBagAndHangingLine"
	var steel: Material = Materials.brushed_steel()
	var dark: Material = Materials.dark_steel()
	var bag_glass: Material = Materials.dirty_glass()
	for spoke_index: int in range(4):
		var angle: float = TAU * float(spoke_index) / 4.0
		var end_point: Vector3 = Vector3(cos(angle) * 0.30, 0.11, sin(angle) * 0.30)
		_add_tube_between(root, Vector3(0.0, 0.13, 0.0), end_point, 0.030, steel)
		var caster: MeshInstance3D = MeshInstance3D.new()
		caster.name = "IVStandRubberCaster"
		caster.mesh = _torus_mesh(0.064, 0.024, 12, 6)
		caster.material_override = Materials.rubber()
		caster.position = end_point
		caster.rotation.z = PI * 0.5
		root.add_child(caster)
	_add_tube_between(root, Vector3(0.0, 0.10, 0.0), Vector3(0.0, 1.96, 0.0), 0.036, steel)
	_add_tube_between(root, Vector3(-0.36, 1.91, 0.0), Vector3(0.36, 1.91, 0.0), 0.027, steel)
	for hook_x: float in [-0.34, 0.34]:
		_add_tube_between(
			root, Vector3(hook_x, 1.90, 0.0), Vector3(hook_x, 2.11, 0.0), 0.020, steel
		)
		_add_tube_between(
			root,
			Vector3(hook_x, 2.11, 0.0),
			Vector3(hook_x + signf(hook_x) * 0.10, 2.16, 0.0),
			0.018,
			steel
		)
	box_piece(
		root,
		Vector3(0.28, 0.42, 0.08),
		Vector3(-0.16, 1.62, 0.02),
		bag_glass,
		Vector3(0.0, 0.0, -0.04),
		false,
		"CloudedSalineIVBag"
	)
	box_piece(
		root,
		Vector3(0.22, 0.035, 0.09),
		Vector3(-0.16, 1.84, 0.02),
		dark,
		Vector3.ZERO,
		false,
		"IVBagSealedTop"
	)
	var fluid: MeshInstance3D = MeshInstance3D.new()
	fluid.name = "GreenishResidualIVFluid"
	fluid.mesh = _box_mesh(Vector3(0.20, 0.17, 0.025))
	fluid.material_override = Materials.chemical_fluid()
	fluid.position = Vector3(-0.16, 1.44, 0.068)
	root.add_child(fluid)
	_add_tube_between(
		root,
		Vector3(-0.16, 1.39, 0.05),
		Vector3(-0.16, 1.16, 0.05),
		0.015,
		Materials.cable_material()
	)
	_add_tube_between(
		root, Vector3(-0.16, 1.16, 0.05), Vector3(-0.12, 0.94, 0.10), 0.012, bag_glass
	)
	var drip_chamber: MeshInstance3D = MeshInstance3D.new()
	drip_chamber.name = "GlassIVDripChamber"
	drip_chamber.mesh = _cylinder_mesh(0.035, 0.15, 10)
	drip_chamber.material_override = bag_glass
	drip_chamber.position = Vector3(-0.12, 1.02, 0.10)
	root.add_child(drip_chamber)
	var clamp: MeshInstance3D = MeshInstance3D.new()
	clamp.name = "PlasticFlowRegulator"
	clamp.mesh = _box_mesh(Vector3(0.06, 0.12, 0.035))
	clamp.material_override = Materials.warning_paint()
	clamp.position = Vector3(-0.16, 1.22, 0.08)
	root.add_child(clamp)
	combine_mesh_children(root)
	return root


static func make_triage_tent(
	length: float = 6.0, width: float = 4.5, height: float = 2.8
) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "OpenSidedFieldMedicalCanopy_6x4_5x2_8"
	var steel: Material = Materials.rusted_metal()
	var dark_steel: Material = Materials.dark_steel()
	var canvas: Material = Materials.medical_canvas()
	var half_length: float = maxf(length, 2.0) * 0.5
	var half_width: float = maxf(width, 2.0) * 0.5
	var eave_y: float = maxf(height, 2.2)

	for post_x: float in [-half_length, 0.0, half_length]:
		for side: float in [-1.0, 1.0]:
			var post_z: float = side * half_width
			_add_tube_between(
				root, Vector3(post_x, 0.04, post_z), Vector3(post_x, eave_y, post_z), 0.044, steel
			)
			box_piece(
				root,
				Vector3(0.20, 0.075, 0.20),
				Vector3(post_x, 0.04, post_z),
				dark_steel,
				Vector3.ZERO,
				false,
				"CanopyBoltedFootPlate"
			)

	for side: float in [-1.0, 1.0]:
		var rail_z: float = side * half_width
		_add_tube_between(
			root,
			Vector3(-half_length, eave_y, rail_z),
			Vector3(half_length, eave_y, rail_z),
			0.038,
			steel
		)
	for cross_x: float in [-half_length, 0.0, half_length]:
		_add_tube_between(
			root,
			Vector3(cross_x, eave_y, -half_width),
			Vector3(cross_x, eave_y, half_width),
			0.034,
			steel
		)

	var canvas_tool: SurfaceTool = SurfaceTool.new()
	canvas_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length_segments: int = 18
	var width_segments: int = 12
	for length_index: int in range(length_segments):
		var u0: float = float(length_index) / float(length_segments)
		var u1: float = float(length_index + 1) / float(length_segments)
		for width_index: int in range(width_segments):
			var v0: float = float(width_index) / float(width_segments)
			var v1: float = float(width_index + 1) / float(width_segments)
			var p00: Vector3 = _canopy_point(u0, v0, half_length, half_width, eave_y)
			var p10: Vector3 = _canopy_point(u1, v0, half_length, half_width, eave_y)
			var p11: Vector3 = _canopy_point(u1, v1, half_length, half_width, eave_y)
			var p01: Vector3 = _canopy_point(u0, v1, half_length, half_width, eave_y)
			_add_triangle(
				canvas_tool,
				p00,
				p11,
				p10,
				Vector3.UP,
				Vector2(u0, v0),
				Vector2(u1, v1),
				Vector2(u1, v0)
			)
			_add_triangle(
				canvas_tool,
				p00,
				p01,
				p11,
				Vector3.UP,
				Vector2(u0, v0),
				Vector2(u0, v1),
				Vector2(u1, v1)
			)
	var canvas_mesh: MeshInstance3D = MeshInstance3D.new()
	canvas_mesh.name = "SaggingWeatherStainedCanvasRoof_NoSideCurtains"
	canvas_mesh.mesh = canvas_tool.commit()
	canvas_mesh.material_override = canvas
	canvas_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(canvas_mesh)

	for side: float in [-1.0, 1.0]:
		var hem_z: float = side * half_width
		_add_tube_between(
			root,
			Vector3(-half_length, eave_y, hem_z),
			Vector3(half_length, eave_y, hem_z),
			0.026,
			dark_steel
		)
	for tie_x: float in [-half_length, half_length]:
		for side: float in [-1.0, 1.0]:
			var roof_point: Vector3 = Vector3(tie_x, eave_y - 0.04, side * half_width)
			var ground_point: Vector3 = Vector3(
				tie_x + signf(tie_x) * 0.24, 0.06, side * (half_width + 0.34)
			)
			_add_tube_between(root, roof_point, ground_point, 0.012, dark_steel)
	combine_mesh_children(root)
	return root


static func _canopy_point(
	u: float, v: float, half_length: float, half_width: float, eave_y: float
) -> Vector3:
	var center_sag: float = 0.19 * sin(PI * u) * sin(PI * v)
	var edge_droop: float = 0.035 * sin(PI * u)
	return Vector3(
		lerpf(-half_length, half_length, u),
		eave_y - center_sag - edge_droop,
		lerpf(-half_width, half_width, v)
	)


static func make_medical_privacy_screen() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "ThreePanelPortableTriagePrivacyScreen"
	var steel: Material = Materials.rusted_metal()
	var canvas: Material = Materials.medical_canvas()
	var panel_width: float = 0.88
	var panel_height: float = 1.82
	for panel_index: int in range(3):
		var panel: Node3D = Node3D.new()
		panel.name = "HingedCanvasPrivacyPanel_%02d" % [panel_index + 1]
		panel.position = Vector3((float(panel_index) - 1.0) * 0.82, 0.0, 0.0)
		if panel_index == 0:
			panel.rotation.y = -0.28
		elif panel_index == 2:
			panel.rotation.y = 0.28
		box_piece(
			panel,
			Vector3(panel_width, panel_height - 0.10, 0.045),
			Vector3(0.0, panel_height * 0.5, 0.0),
			canvas,
			Vector3.ZERO,
			false,
			"WornPrivacyCanvasPanel"
		)
		for side: float in [-1.0, 1.0]:
			_add_tube_between(
				panel,
				Vector3(side * (panel_width * 0.5 - 0.025), 0.06, 0.02),
				Vector3(side * (panel_width * 0.5 - 0.025), panel_height - 0.06, 0.02),
				0.023,
				steel
			)
		_add_tube_between(
			panel,
			Vector3(-panel_width * 0.5, panel_height - 0.055, 0.02),
			Vector3(panel_width * 0.5, panel_height - 0.055, 0.02),
			0.023,
			steel
		)
		for foot_x: float in [-0.31, 0.31]:
			_add_tube_between(
				panel, Vector3(foot_x, 0.05, 0.0), Vector3(foot_x, 0.05, 0.23), 0.018, steel
			)
		root.add_child(panel)
	return root


static func make_operating_table() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "WheeledSurgicalTable_WithLeatherRestraints"
	var steel: Material = Materials.brushed_steel()
	var dark: Material = Materials.dark_steel()
	var vinyl: Material = Materials.worn_vinyl()
	box_piece(
		root,
		Vector3(0.78, 0.13, 2.05),
		Vector3(0.0, 1.03, 0.0),
		vinyl,
		Vector3.ZERO,
		true,
		"OperatingTableMattress"
	)
	box_piece(
		root,
		Vector3(0.86, 0.10, 2.12),
		Vector3(0.0, 0.92, 0.0),
		steel,
		Vector3.ZERO,
		false,
		"SurgicalTableRim"
	)
	box_piece(
		root,
		Vector3(0.22, 0.67, 0.28),
		Vector3(0.0, 0.50, 0.0),
		dark,
		Vector3.ZERO,
		false,
		"HydraulicTablePedestal"
	)
	box_piece(
		root,
		Vector3(0.64, 0.075, 0.42),
		Vector3(0.0, 0.12, 0.0),
		steel,
		Vector3.ZERO,
		false,
		"SurgicalTableTBase"
	)
	for side: float in [-0.36, 0.36]:
		_add_tube_between(root, Vector3(side, 0.76, -0.86), Vector3(side, 0.76, 0.86), 0.026, steel)
		for end_z: float in [-0.78, 0.78]:
			_add_tube_between(
				root, Vector3(side, 0.12, end_z), Vector3(side, 0.94, end_z), 0.028, steel
			)
			var caster: MeshInstance3D = MeshInstance3D.new()
			caster.name = "SurgicalTableRubberCaster"
			caster.mesh = _torus_mesh(0.065, 0.022, 12, 6)
			caster.material_override = Materials.rubber()
			caster.position = Vector3(side, 0.09, end_z)
			caster.rotation.z = PI * 0.5
			root.add_child(caster)
	for strap_z: float in [-0.48, 0.05, 0.58]:
		box_piece(
			root,
			Vector3(0.82, 0.032, 0.09),
			Vector3(0.0, 1.12, strap_z),
			dark,
			Vector3.ZERO,
			false,
			"RivetedPatientRestraintStrap"
		)
	box_piece(
		root,
		Vector3(0.52, 0.10, 0.32),
		Vector3(0.0, 1.14, -0.76),
		vinyl,
		Vector3.ZERO,
		false,
		"SurgicalHeadRest"
	)
	_add_box_collider(
		root, Vector3(0.96, 1.28, 2.28), Vector3(0.0, 0.62, 0.0), "OperatingTableBlockingCollision"
	)
	return root


static func make_surgical_lamp() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "CeilingMountedMultiReflectorSurgicalLamp"
	var steel: Material = Materials.brushed_steel()
	var lamp_material: StandardMaterial3D = StandardMaterial3D.new()
	lamp_material.resource_name = "WarmOperatingLampReflector"
	lamp_material.albedo_color = Color(0.90, 0.88, 0.76, 1.0)
	lamp_material.roughness = 0.42
	lamp_material.emission_enabled = true
	lamp_material.emission = Color(0.92, 0.83, 0.61, 1.0)
	lamp_material.emission_energy_multiplier = 1.15
	_add_tube_between(root, Vector3(0.0, 4.36, 0.0), Vector3(0.0, 4.08, 0.0), 0.045, steel)
	_add_tube_between(root, Vector3(0.0, 4.08, 0.0), Vector3(0.46, 3.94, 0.0), 0.034, steel)
	_add_tube_between(root, Vector3(0.46, 3.94, 0.0), Vector3(0.46, 3.66, 0.0), 0.028, steel)
	var reflector: MeshInstance3D = MeshInstance3D.new()
	reflector.name = "CircularSurgicalReflectorRing"
	reflector.mesh = _torus_mesh(0.46, 0.055, 24, 8)
	reflector.material_override = steel
	reflector.position = Vector3(0.46, 3.62, 0.0)
	root.add_child(reflector)
	var lens_material: StandardMaterial3D = lamp_material.duplicate() as StandardMaterial3D
	for lens_index: int in range(8):
		var angle: float = TAU * float(lens_index) / 8.0
		var lens: MeshInstance3D = MeshInstance3D.new()
		lens.name = "OperatingLampReflectorLens"
		lens.mesh = SphereMesh.new()
		lens.scale = Vector3(0.12, 0.035, 0.12)
		lens.material_override = lens_material
		lens.position = Vector3(0.46 + cos(angle) * 0.31, 3.60, sin(angle) * 0.31)
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(lens)
	return root


static func make_oxygen_cylinder() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "MedicalOxygenCylinder_WithRegulatorAndHose"
	var green: StandardMaterial3D = StandardMaterial3D.new()
	green.resource_name = "FadedOxygenCylinderGreen"
	green.albedo_color = Color(0.26, 0.38, 0.30, 1.0)
	green.roughness = 0.78
	var steel: Material = Materials.brushed_steel()
	var dark: Material = Materials.dark_steel()
	var tank: MeshInstance3D = MeshInstance3D.new()
	tank.name = "DentedOxygenBottle"
	tank.mesh = _cylinder_mesh(0.20, 1.30, 18)
	tank.material_override = green
	tank.position = Vector3(0.0, 0.72, 0.0)
	root.add_child(tank)
	box_piece(
		root,
		Vector3(0.49, 0.085, 0.45),
		Vector3(0.0, 0.08, 0.0),
		dark,
		Vector3.ZERO,
		false,
		"OxygenBottleBase"
	)
	_add_tube_between(root, Vector3(0.0, 1.34, 0.0), Vector3(0.0, 1.54, 0.0), 0.055, steel)
	_add_tube_between(root, Vector3(0.0, 1.51, 0.0), Vector3(0.18, 1.55, 0.0), 0.032, steel)
	box_piece(
		root,
		Vector3(0.20, 0.20, 0.11),
		Vector3(0.14, 1.40, 0.02),
		steel,
		Vector3.ZERO,
		false,
		"OxygenPressureRegulator"
	)
	var gauge: MeshInstance3D = MeshInstance3D.new()
	gauge.name = "AnalogOxygenPressureGauge"
	gauge.mesh = _cylinder_mesh(0.095, 0.035, 16)
	gauge.material_override = Materials.chipped_paint()
	gauge.position = Vector3(0.24, 1.49, 0.08)
	gauge.rotation.x = PI * 0.5
	root.add_child(gauge)
	_add_tube_between(root, Vector3(0.23, 1.37, 0.04), Vector3(0.31, 0.91, 0.04), 0.018, dark)
	_add_box_collider(
		root, Vector3(0.58, 1.64, 0.58), Vector3(0.0, 0.82, 0.0), "OxygenCylinderBlockingCollision"
	)
	return root


static func make_instrument_trolley() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "SterileInstrumentTrolley_WithSurgicalTools"
	var steel: Material = Materials.brushed_steel()
	var table: Node3D = make_table(0.90, 0.58, 0.90, steel)
	table.name = "InstrumentCartFrameAndWheels"
	root.add_child(table)
	box_piece(
		root,
		Vector3(0.70, 0.025, 0.42),
		Vector3(0.0, 0.99, 0.0),
		Materials.dark_steel(),
		Vector3.ZERO,
		false,
		"RemovableSurgicalInstrumentTray"
	)
	for tool_index: int in range(5):
		var x_position: float = -0.28 + float(tool_index) * 0.14
		_add_tube_between(
			root, Vector3(x_position, 1.04, -0.16), Vector3(x_position, 1.04, 0.17), 0.012, steel
		)
		var handle: MeshInstance3D = MeshInstance3D.new()
		handle.name = "PolishedSurgicalToolHandle"
		handle.mesh = _cylinder_mesh(0.018, 0.13, 8)
		handle.material_override = Materials.rusted_metal()
		handle.position = Vector3(x_position, 1.055, -0.05)
		handle.rotation.x = PI * 0.5
		root.add_child(handle)
	return root


static func make_ect_chair() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "PaddedECTTreatmentChair_WithLeatherRestraints"
	var steel: Material = Materials.rusted_metal()
	var vinyl: Material = Materials.worn_vinyl()
	var dark: Material = Materials.dark_steel()
	box_piece(
		root,
		Vector3(0.64, 0.16, 0.75),
		Vector3(0.0, 0.76, 0.0),
		vinyl,
		Vector3.ZERO,
		true,
		"ECTChairSeat"
	)
	box_piece(
		root,
		Vector3(0.64, 0.74, 0.18),
		Vector3(0.0, 1.18, -0.30),
		vinyl,
		Vector3(-0.12, 0.0, 0.0),
		true,
		"RecliningPaddedBack"
	)
	box_piece(
		root,
		Vector3(0.38, 0.31, 0.16),
		Vector3(0.0, 1.66, -0.43),
		vinyl,
		Vector3.ZERO,
		false,
		"LeatherHeadCradle"
	)
	box_piece(
		root,
		Vector3(0.58, 0.12, 0.54),
		Vector3(0.0, 0.34, 0.0),
		dark,
		Vector3.ZERO,
		false,
		"ECTChairPedestal"
	)
	box_piece(
		root,
		Vector3(0.80, 0.08, 0.58),
		Vector3(0.0, 0.09, 0.0),
		steel,
		Vector3.ZERO,
		false,
		"ECTChairFloorBase"
	)
	for side: float in [-0.47, 0.47]:
		_add_tube_between(
			root, Vector3(side, 0.10, -0.23), Vector3(side, 0.64, -0.23), 0.035, steel
		)
		_add_tube_between(root, Vector3(side, 0.64, -0.23), Vector3(side, 0.64, 0.28), 0.035, steel)
		box_piece(
			root,
			Vector3(0.18, 0.075, 0.47),
			Vector3(side, 0.66, 0.02),
			vinyl,
			Vector3.ZERO,
			false,
			"ECTChairArmPad"
		)
	for strap_y: float in [0.92, 1.18, 1.43]:
		box_piece(
			root,
			Vector3(0.70, 0.035, 0.08),
			Vector3(0.0, strap_y, -0.20),
			dark,
			Vector3.ZERO,
			false,
			"LeatherECTRestraintStrap"
		)
	_add_tube_between(root, Vector3(-0.28, 0.80, 0.38), Vector3(0.28, 0.80, 0.38), 0.026, steel)
	_add_box_collider(
		root, Vector3(0.98, 1.93, 1.48), Vector3(0.0, 0.96, -0.05), "ECTChairBlockingCollision"
	)
	return root


static func make_ect_machine() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "VintageECTConsole_WithAnalogControlsAndLeadCables"
	var shell: Material = Materials.dark_steel()
	var metal: Material = Materials.brushed_steel()
	var amber: Material = Materials.warning_paint()
	box_piece(
		root,
		Vector3(0.72, 1.13, 0.54),
		Vector3(0.0, 0.89, 0.0),
		shell,
		Vector3.ZERO,
		true,
		"ECTConsoleSteelCabinet"
	)
	box_piece(
		root,
		Vector3(0.54, 0.30, 0.055),
		Vector3(0.0, 1.24, 0.29),
		Materials.chipped_paint(),
		Vector3.ZERO,
		false,
		"AnalogECTDisplayBezel"
	)
	var screen_material: StandardMaterial3D = StandardMaterial3D.new()
	screen_material.resource_name = "FlickeringGreenECTOscilloscope"
	screen_material.albedo_color = Color(0.10, 0.25, 0.19, 1.0)
	screen_material.roughness = 0.32
	screen_material.emission_enabled = true
	screen_material.emission = Color(0.12, 0.72, 0.42, 1.0)
	screen_material.emission_energy_multiplier = 0.72
	box_piece(
		root,
		Vector3(0.44, 0.21, 0.028),
		Vector3(0.0, 1.25, 0.326),
		screen_material,
		Vector3.ZERO,
		false,
		"GreenTraceOscilloscopeScreen"
	)
	for knob_index: int in range(4):
		var knob_x: float = -0.22 + float(knob_index % 2) * 0.44
		var knob_y: float = 0.84 + float(knob_index / 2) * 0.18
		var knob: MeshInstance3D = MeshInstance3D.new()
		knob.name = "AnalogTreatmentIntensityKnob"
		knob.mesh = _cylinder_mesh(0.055, 0.05, 12)
		knob.material_override = amber if knob_index % 2 == 0 else metal
		knob.position = Vector3(knob_x, knob_y, 0.30)
		knob.rotation.x = PI * 0.5
		root.add_child(knob)
	for cable_side: float in [-1.0, 1.0]:
		var lead_points: PackedVector3Array = PackedVector3Array(
			[
				Vector3(cable_side * 0.24, 0.80, 0.30),
				Vector3(cable_side * 0.50, 0.62, 0.42),
				Vector3(cable_side * 0.64, 0.28, 0.40)
			]
		)
		_add_tube_mesh(root, lead_points, 0.018, Materials.cable_material(), 7, false)
	_add_box_collider(
		root, Vector3(0.82, 1.72, 0.68), Vector3(0.0, 0.86, 0.0), "ECTConsoleBlockingCollision"
	)
	return root


static func make_shower_stall(
	width: float = 1.35, depth: float = 2.0, height: float = 2.12
) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "TiledInstitutionalShowerCubicle"
	var tile: Material = Materials.dirty_tile()
	var steel: Material = Materials.brushed_steel()
	var half_width: float = width * 0.5
	var half_depth: float = depth * 0.5
	box_piece(
		root,
		Vector3(width, 0.10, depth),
		Vector3(0.0, 0.05, 0.0),
		tile,
		Vector3.ZERO,
		false,
		"RaisedShowerTray"
	)
	box_piece(
		root,
		Vector3(width, height, 0.10),
		Vector3(0.0, height * 0.5, half_depth),
		tile,
		Vector3.ZERO,
		true,
		"RearShowerCubicleWall"
	)
	for side: float in [-1.0, 1.0]:
		box_piece(
			root,
			Vector3(0.10, height, depth),
			Vector3(side * half_width, height * 0.5, 0.0),
			tile,
			Vector3.ZERO,
			true,
			"TiledShowerDivider"
		)
	var curtain_material: StandardMaterial3D = Materials.medical_canvas()
	box_piece(
		root,
		Vector3(width * 0.46, height * 0.86, 0.035),
		Vector3(-width * 0.25, height * 0.48, -half_depth + 0.10),
		curtain_material,
		Vector3(0.0, 0.0, 0.035),
		false,
		"PartiallyDrawnMildewedShowerCurtain"
	)
	_add_tube_between(
		root,
		Vector3(-half_width, height - 0.08, -half_depth + 0.05),
		Vector3(half_width, height - 0.08, -half_depth + 0.05),
		0.020,
		steel
	)
	_add_tube_between(
		root,
		Vector3(0.0, height - 0.08, -half_depth + 0.05),
		Vector3(0.0, height - 0.08, half_depth - 0.12),
		0.018,
		steel
	)
	for tile_y: float in [0.42, 0.84, 1.26, 1.68]:
		_add_tube_between(
			root,
			Vector3(-half_width + 0.06, tile_y, half_depth - 0.052),
			Vector3(half_width - 0.06, tile_y, half_depth - 0.052),
			0.006,
			steel
		)
	for tile_x: float in [-half_width + 0.34, -half_width + 0.68, half_width - 0.34]:
		_add_tube_between(
			root,
			Vector3(tile_x, 0.14, half_depth - 0.052),
			Vector3(tile_x, height - 0.10, half_depth - 0.052),
			0.006,
			steel
		)
	_add_tube_between(
		root,
		Vector3(-half_width + 0.08, height - 0.10, half_depth - 0.04),
		Vector3(-half_width + 0.08, 1.84, half_depth - 0.04),
		0.025,
		steel
	)
	_add_tube_between(
		root,
		Vector3(-half_width + 0.08, 1.84, half_depth - 0.04),
		Vector3(-half_width + 0.31, 1.84, half_depth - 0.04),
		0.025,
		steel
	)
	var shower_head: MeshInstance3D = MeshInstance3D.new()
	shower_head.name = "PerforatedShowerRose"
	shower_head.mesh = _cylinder_mesh(0.12, 0.04, 16)
	shower_head.material_override = steel
	shower_head.position = Vector3(-half_width + 0.31, 1.82, half_depth - 0.04)
	shower_head.rotation.z = PI * 0.5
	root.add_child(shower_head)
	var drain: MeshInstance3D = MeshInstance3D.new()
	drain.name = "ShowerFloorDrain"
	drain.mesh = _cylinder_mesh(0.10, 0.018, 16)
	drain.material_override = Materials.dark_steel()
	drain.position = Vector3(0.0, 0.105, half_depth * 0.32)
	root.add_child(drain)
	_add_box_collider(
		root,
		Vector3(width, height, 0.11),
		Vector3(0.0, height * 0.5, half_depth),
		"ShowerRearWallCollision"
	)
	for side: float in [-1.0, 1.0]:
		_add_box_collider(
			root,
			Vector3(0.11, height, depth),
			Vector3(side * half_width, height * 0.5, 0.0),
			"ShowerDividerCollision"
		)
	return root


static func make_utility_bucket(tipped: bool = false) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "DentedEnamelUtilityBucket"
	var metal: Material = Materials.rusted_metal()
	var shell: MeshInstance3D = MeshInstance3D.new()
	shell.name = "BucketTaperedMetalBody"
	shell.mesh = _cylinder_mesh(0.23, 0.39, 18)
	shell.material_override = Materials.warning_paint()
	shell.position = Vector3(0.0, 0.22, 0.0)
	root.add_child(shell)
	var base: MeshInstance3D = MeshInstance3D.new()
	base.name = "BucketBottomDisk"
	base.mesh = _cylinder_mesh(0.205, 0.035, 18)
	base.material_override = metal
	base.position = Vector3(0.0, 0.035, 0.0)
	root.add_child(base)
	var rim: MeshInstance3D = MeshInstance3D.new()
	rim.name = "RolledBucketRim"
	rim.mesh = _torus_mesh(0.225, 0.027, 18, 6)
	rim.material_override = metal
	rim.position = Vector3(0.0, 0.42, 0.0)
	root.add_child(rim)
	_add_tube_between(root, Vector3(-0.22, 0.42, 0.0), Vector3(-0.22, 0.58, 0.0), 0.018, metal)
	_add_tube_between(root, Vector3(-0.22, 0.58, 0.0), Vector3(0.22, 0.58, 0.0), 0.018, metal)
	_add_tube_between(root, Vector3(0.22, 0.58, 0.0), Vector3(0.22, 0.42, 0.0), 0.018, metal)
	if tipped:
		root.rotation.z = deg_to_rad(84.0)
	combine_mesh_children(root)
	return root


static func make_paper_scatter(count: int, seed: int = 1) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "ScatteredWaterDamagedCaseFilesAndIntakeForms"
	if count <= 0:
		return root

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	var paper_tool: SurfaceTool = SurfaceTool.new()
	paper_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for paper_index: int in range(count):
		var half_width: float = rng.randf_range(0.115, 0.165)
		var half_depth: float = rng.randf_range(0.13, 0.18)
		var center_x: float = rng.randf_range(-0.42, 0.42)
		var center_z: float = rng.randf_range(-0.15, 0.15)
		var paper_yaw: float = rng.randf_range(-PI, PI)
		var paper_y: float = 0.0015 + float(paper_index) * 0.00018
		var folded_corner: float = rng.randf_range(0.001, 0.0035)
		var page_corners: PackedVector3Array = PackedVector3Array(
			[
				Vector3(-half_width, paper_y, -half_depth),
				Vector3(-half_width, paper_y, half_depth),
				Vector3(half_width, paper_y + folded_corner, half_depth),
				Vector3(half_width, paper_y, -half_depth)
			]
		)
		for corner_index: int in range(page_corners.size()):
			page_corners[corner_index] = (
				page_corners[corner_index].rotated(Vector3.UP, paper_yaw)
				+ Vector3(center_x, 0.0, center_z)
			)
		var page_normal: Vector3 = (
			(page_corners[1] - page_corners[0])
			. cross(page_corners[2] - page_corners[0])
			. normalized()
		)
		var paper_tone: float = rng.randf_range(0.78, 1.0)
		var paper_color: Color = Color(
			paper_tone, paper_tone * rng.randf_range(0.88, 0.98), paper_tone * 0.78, 1.0
		)
		_add_colored_quad(
			paper_tool,
			page_corners[0],
			page_corners[1],
			page_corners[2],
			page_corners[3],
			page_normal,
			paper_color,
			Vector2(1.0, 1.0)
		)

		var text_line_count: int = rng.randi_range(2, 4)
		for line_index: int in range(text_line_count):
			var line_z: float = lerpf(
				-half_depth * 0.58,
				half_depth * 0.58,
				float(line_index + 1) / float(text_line_count + 1)
			)
			var line_left: float = rng.randf_range(-half_width * 0.68, -half_width * 0.24)
			var line_right: float = rng.randf_range(half_width * 0.18, half_width * 0.72)
			var line_half_height: float = rng.randf_range(0.0012, 0.0028)
			var line_y: float = paper_y + folded_corner * 0.38 + 0.0008
			var ink: Color = Color(0.18, 0.19, 0.16, rng.randf_range(0.70, 0.96))
			var text_corners: PackedVector3Array = PackedVector3Array(
				[
					Vector3(line_left, line_y, line_z - line_half_height),
					Vector3(line_left, line_y, line_z + line_half_height),
					Vector3(line_right, line_y, line_z + line_half_height),
					Vector3(line_right, line_y, line_z - line_half_height)
				]
			)
			for corner_index: int in range(text_corners.size()):
				text_corners[corner_index] = (
					text_corners[corner_index].rotated(Vector3.UP, paper_yaw)
					+ Vector3(center_x, 0.0, center_z)
				)
			_add_colored_quad(
				paper_tool,
				text_corners[0],
				text_corners[1],
				text_corners[2],
				text_corners[3],
				Vector3.UP,
				ink,
				Vector2(1.0, 1.0)
			)

	var paper_instance: MeshInstance3D = MeshInstance3D.new()
	paper_instance.name = "BatchedYellowedPaperPagesWithPenciledNotes"
	paper_instance.mesh = paper_tool.commit()
	paper_instance.material_override = Materials.aged_paper()
	paper_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(paper_instance)
	return root


static func make_lab_microscope() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "1940sLaboratoryMicroscope_BrassFocusKnobs"
	var dark: Material = Materials.dark_steel()
	var steel: Material = Materials.brushed_steel()
	var brass: Material = Materials.warning_paint()
	box_piece(
		root,
		Vector3(0.54, 0.10, 0.46),
		Vector3(0.0, 0.08, 0.0),
		dark,
		Vector3.ZERO,
		false,
		"CastMicroscopeFoot"
	)
	box_piece(
		root,
		Vector3(0.18, 0.62, 0.15),
		Vector3(0.08, 0.40, -0.08),
		steel,
		Vector3(0.0, 0.0, -0.12),
		false,
		"MicroscopeStandColumn"
	)
	box_piece(
		root,
		Vector3(0.44, 0.055, 0.36),
		Vector3(0.0, 0.30, 0.10),
		steel,
		Vector3.ZERO,
		false,
		"BlackenedSpecimenStage"
	)
	_add_tube_between(root, Vector3(-0.17, 0.34, 0.0), Vector3(0.17, 0.34, 0.0), 0.018, brass)
	_add_tube_between(root, Vector3(0.13, 0.63, -0.11), Vector3(0.13, 0.94, 0.13), 0.075, dark)
	_add_tube_between(root, Vector3(0.13, 0.94, 0.13), Vector3(0.13, 1.04, 0.18), 0.064, steel)
	_add_tube_between(root, Vector3(0.13, 1.02, 0.18), Vector3(0.13, 1.17, 0.22), 0.047, dark)
	for knob_side: float in [-1.0, 1.0]:
		var knob: MeshInstance3D = MeshInstance3D.new()
		knob.name = "CoarseFocusKnob"
		knob.mesh = _cylinder_mesh(0.12, 0.075, 14)
		knob.material_override = brass
		knob.position = Vector3(0.28, 0.52, -0.04)
		knob.rotation.z = PI * 0.5
		knob.scale.x = 0.60 if knob_side < 0.0 else 1.0
		root.add_child(knob)
	var mirror: MeshInstance3D = MeshInstance3D.new()
	mirror.name = "MicroscopeCondenserMirror"
	mirror.mesh = _cylinder_mesh(0.14, 0.028, 16)
	mirror.material_override = steel
	mirror.position = Vector3(0.0, 0.24, 0.12)
	mirror.rotation.x = PI * 0.5
	root.add_child(mirror)
	_add_box_collider(
		root, Vector3(0.62, 1.20, 0.54), Vector3(0.0, 0.58, 0.0), "MicroscopeDeskCollision"
	)
	combine_mesh_children(root)
	return root


static func make_lab_flask() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "CloudedErlenmeyerFlask_WithMurkGreenSample"
	var glass: Material = Materials.dirty_glass()
	var bulb: MeshInstance3D = MeshInstance3D.new()
	bulb.name = "RoundFlaskBody"
	var bulb_mesh: SphereMesh = SphereMesh.new()
	bulb_mesh.radius = 0.25
	bulb_mesh.height = 0.42
	bulb.mesh = bulb_mesh
	bulb.material_override = glass
	bulb.position = Vector3(0.0, 0.22, 0.0)
	root.add_child(bulb)
	var neck: MeshInstance3D = MeshInstance3D.new()
	neck.name = "FlaskLongNeck"
	neck.mesh = _cylinder_mesh(0.075, 0.29, 14)
	neck.material_override = glass
	neck.position = Vector3(0.0, 0.53, 0.0)
	root.add_child(neck)
	var collar: MeshInstance3D = MeshInstance3D.new()
	collar.name = "FlaskGroundRim"
	collar.mesh = _torus_mesh(0.082, 0.018, 16, 6)
	collar.material_override = Materials.brushed_steel()
	collar.position = Vector3(0.0, 0.69, 0.0)
	root.add_child(collar)
	var stopper: MeshInstance3D = MeshInstance3D.new()
	stopper.name = "WaxedCorkStopper"
	stopper.mesh = _cylinder_mesh(0.062, 0.11, 12)
	stopper.material_override = Materials.old_wood()
	stopper.position = Vector3(0.0, 0.74, 0.0)
	root.add_child(stopper)
	var fluid: MeshInstance3D = MeshInstance3D.new()
	fluid.name = "MurkGreenChemicalSample"
	var fluid_mesh: SphereMesh = SphereMesh.new()
	fluid_mesh.radius = 0.18
	fluid_mesh.height = 0.22
	fluid.mesh = fluid_mesh
	fluid.scale = Vector3(1.0, 0.70, 1.0)
	fluid.material_override = Materials.chemical_fluid()
	fluid.position = Vector3(0.0, 0.14, 0.0)
	root.add_child(fluid)
	combine_mesh_children(root)
	return root


static func make_archive_shelf(width: float, height: float, depth: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "PharmacyAndRecordsShelving_RivetedMetal"
	var steel: Material = Materials.rusted_metal()
	var dark: Material = Materials.dark_steel()
	for x_side: float in [-1.0, 1.0]:
		for z_side: float in [-1.0, 1.0]:
			_add_tube_between(
				root,
				Vector3(x_side * (width * 0.5 - 0.06), 0.06, z_side * (depth * 0.5 - 0.06)),
				Vector3(x_side * (width * 0.5 - 0.06), height, z_side * (depth * 0.5 - 0.06)),
				0.035,
				steel
			)
	box_piece(
		root,
		Vector3(width - 0.10, height - 0.16, 0.045),
		Vector3(0.0, height * 0.5, -depth * 0.5 + 0.03),
		dark,
		Vector3.ZERO,
		false,
		"PerforatedShelfBacking"
	)
	for shelf_index: int in range(4):
		var shelf_y: float = 0.12 + float(shelf_index) * (height - 0.28) / 3.0
		box_piece(
			root,
			Vector3(width, 0.075, depth),
			Vector3(0.0, shelf_y, 0.0),
			steel,
			Vector3.ZERO,
			false,
			"BentMetalShelfDeck"
		)
		_add_tube_between(
			root,
			Vector3(-width * 0.5, shelf_y + 0.065, depth * 0.5),
			Vector3(width * 0.5, shelf_y + 0.065, depth * 0.5),
			0.025,
			dark
		)
		for binder_index: int in range(5):
			var binder_x: float = -width * 0.38 + float(binder_index) * width * 0.19
			var binder_height: float = 0.32 + float((binder_index + shelf_index) % 3) * 0.08
			var binder_material: Material = (
				Materials.old_wood() if binder_index % 2 == 0 else Materials.chipped_paint()
			)
			box_piece(
				root,
				Vector3(0.21, binder_height, 0.34),
				Vector3(binder_x, shelf_y + 0.055 + binder_height * 0.5, 0.0),
				binder_material,
				Vector3(0.0, 0.0, float(binder_index % 2) * 0.025),
				false,
				"WaterDamagedMedicalBinderOrDrugCrate"
			)
			box_piece(
				root,
				Vector3(0.045, 0.045, 0.025),
				Vector3(binder_x, shelf_y + 0.12, depth * 0.18),
				Materials.warning_paint(),
				Vector3.ZERO,
				false,
				"BinderIndexTab"
			)
	_add_box_collider(
		root,
		Vector3(width + 0.10, height, depth + 0.10),
		Vector3(0.0, height * 0.5, 0.0),
		"ArchiveShelfBlockingCollision"
	)
	combine_mesh_children(root)
	return root


static func make_broken_window_frame(width: float, height: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "BrokenUpperWindow_RustedFrameAndJaggedGlass"
	var frame: Material = Materials.rusted_metal()
	var dark: Material = Materials.dark_steel()
	var glass: Material = Materials.dirty_glass()
	box_piece(
		root,
		Vector3(width, 0.13, 0.15),
		Vector3(0.0, height * 0.5, 0.0),
		frame,
		Vector3.ZERO,
		false,
		"BrokenWindowHeadFrame"
	)
	box_piece(
		root,
		Vector3(width, 0.15, 0.18),
		Vector3(0.0, -height * 0.5, 0.04),
		frame,
		Vector3.ZERO,
		false,
		"RainStreakedWindowSill"
	)
	for side: float in [-1.0, 1.0]:
		box_piece(
			root,
			Vector3(0.14, height, 0.15),
			Vector3(side * (width * 0.5 - 0.07), 0.0, 0.0),
			frame,
			Vector3.ZERO,
			false,
			"TwistedWindowJamb"
		)
	# Keep the middle of the opening entirely clear for a player-sized escape route;
	# only the twisted perimeter frame and small glass shards remain.
	_add_triangle_shard(
		root,
		Vector3(-width * 0.42, height * 0.33, 0.12),
		Vector3(-width * 0.20, height * 0.39, 0.12),
		Vector3(-width * 0.34, height * 0.10, 0.12),
		glass
	)
	_add_triangle_shard(
		root,
		Vector3(width * 0.28, -height * 0.04, 0.12),
		Vector3(width * 0.43, height * 0.22, 0.12),
		Vector3(width * 0.18, height * 0.18, 0.12),
		glass
	)
	_add_triangle_shard(
		root,
		Vector3(-width * 0.38, -height * 0.36, 0.12),
		Vector3(-width * 0.16, -height * 0.22, 0.12),
		Vector3(-width * 0.30, -height * 0.46, 0.12),
		glass
	)
	_add_triangle_shard(
		root,
		Vector3(width * 0.12, height * 0.38, 0.12),
		Vector3(width * 0.34, height * 0.43, 0.12),
		Vector3(width * 0.23, height * 0.19, 0.12),
		glass
	)
	for bolt_x: float in [-width * 0.5 + 0.12, width * 0.5 - 0.12]:
		for bolt_y: float in [-height * 0.42, height * 0.42]:
			var bolt: MeshInstance3D = MeshInstance3D.new()
			bolt.name = "BrokenWindowFrameBolt"
			bolt.mesh = _cylinder_mesh(0.027, 0.025, 8)
			bolt.material_override = dark
			bolt.position = Vector3(bolt_x, bolt_y, 0.10)
			bolt.rotation.x = PI * 0.5
			root.add_child(bolt)
	combine_mesh_children(root)
	return root


static func make_service_awning(width: float, depth: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "BentCorrugatedServiceAwning_WithDripEdge"
	var steel: Material = Materials.rusted_metal()
	var dark: Material = Materials.dark_steel()
	var outer_z: float = depth * 0.5
	box_piece(
		root,
		Vector3(width, 0.12, depth),
		Vector3(0.0, -0.08, 0.0),
		steel,
		Vector3(0.075, 0.0, 0.0),
		true,
		"CorrugatedRainCanopy"
	)
	for rib_index: int in range(13):
		var x_position: float = -width * 0.48 + float(rib_index) * width * 0.08
		_add_tube_between(
			root,
			Vector3(x_position, 0.0, -depth * 0.48),
			Vector3(x_position, -0.17, outer_z),
			0.018,
			dark
		)
	for side_x: float in [-1.0, 1.0]:
		var post_x: float = side_x * (width * 0.5 - 0.12)
		_add_tube_between(
			root,
			Vector3(post_x, -0.18, outer_z - 0.08),
			Vector3(post_x, -2.68, outer_z - 0.08),
			0.060,
			steel
		)
		_add_tube_between(
			root,
			Vector3(post_x, -0.16, -depth * 0.42),
			Vector3(post_x, -0.56, outer_z),
			0.042,
			dark
		)
		for post_z: float in [-depth * 0.42, outer_z - 0.08]:
			box_piece(
				root,
				Vector3(0.18, 0.10, 0.18),
				Vector3(post_x, -2.68, post_z),
				dark,
				Vector3.ZERO,
				false,
				"AwningFootPlate"
			)
	_add_tube_between(
		root,
		Vector3(-width * 0.5, -0.17, outer_z),
		Vector3(width * 0.5, -0.17, outer_z),
		0.050,
		steel
	)
	for drip_x: float in [-width * 0.35, -width * 0.12, width * 0.11, width * 0.34]:
		_add_tube_between(
			root,
			Vector3(drip_x, -0.12, outer_z),
			Vector3(drip_x, -0.56, outer_z + 0.01),
			0.012,
			Materials.dirty_glass()
		)
	combine_mesh_children(root)
	return root


static func make_lobby_column(height: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "StJudeFlutedLimestoneLobbyColumn"
	var stone: Material = Materials.exposed_plaster()
	var paint: Material = Materials.chipped_paint()
	var rust: Material = Materials.rusted_metal()
	var shaft_height: float = height - 0.92
	for base_y: float in [0.12, 0.26]:
		var base: MeshInstance3D = MeshInstance3D.new()
		base.name = "ColumnMouldedPlinth"
		base.mesh = _cylinder_mesh(0.54 if base_y < 0.2 else 0.46, 0.16, 20)
		base.material_override = paint if base_y < 0.2 else stone
		base.position = Vector3(0.0, base_y, 0.0)
		root.add_child(base)
	var shaft: MeshInstance3D = MeshInstance3D.new()
	shaft.name = "CrackedColumnShaft"
	shaft.mesh = _cylinder_mesh(0.34, shaft_height, 24)
	shaft.material_override = stone
	shaft.position = Vector3(0.0, 0.43 + shaft_height * 0.5, 0.0)
	root.add_child(shaft)
	for flute_index: int in range(12):
		var angle: float = TAU * float(flute_index) / 12.0
		var radius: float = 0.342
		var start: Vector3 = Vector3(cos(angle) * radius, 0.42, sin(angle) * radius)
		var end: Vector3 = Vector3(cos(angle) * radius, height - 0.48, sin(angle) * radius)
		_add_tube_between(root, start, end, 0.018, rust)
	var capital: MeshInstance3D = MeshInstance3D.new()
	capital.name = "ColumnLeafCapital"
	capital.mesh = _cylinder_mesh(0.48, 0.18, 20)
	capital.material_override = paint
	capital.position = Vector3(0.0, height - 0.34, 0.0)
	root.add_child(capital)
	var abacus: MeshInstance3D = MeshInstance3D.new()
	abacus.name = "ColumnSquareAbacus"
	abacus.mesh = _box_mesh(Vector3(1.12, 0.18, 1.12))
	abacus.material_override = stone
	abacus.position = Vector3(0.0, height - 0.12, 0.0)
	root.add_child(abacus)
	combine_mesh_children(root)
	return root


static func make_emergency_electrical_panel() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "OpenHighVoltageSwitchboard_ExposedBusAndArcingWires"
	var dark: Material = Materials.dark_steel()
	var steel: Material = Materials.brushed_steel()
	var rust: Material = Materials.rusted_metal()
	box_piece(
		root,
		Vector3(0.86, 1.18, 0.24),
		Vector3(0.0, 0.0, 0.0),
		dark,
		Vector3.ZERO,
		false,
		"SwitchboardBackBox"
	)
	box_piece(
		root,
		Vector3(0.70, 1.00, 0.055),
		Vector3(0.0, 0.0, 0.15),
		rust,
		Vector3.ZERO,
		false,
		"InnerCopperBusPlate"
	)
	for cable_x: float in [-0.24, -0.08, 0.08, 0.24]:
		_add_tube_between(
			root,
			Vector3(cable_x, -0.46, 0.21),
			Vector3(cable_x, 0.44, 0.21),
			0.025,
			Materials.cable_material()
		)
		var fuse: MeshInstance3D = MeshInstance3D.new()
		fuse.name = "BrokenCeramicFuse"
		fuse.mesh = _cylinder_mesh(0.042, 0.22, 10)
		fuse.material_override = steel
		fuse.position = Vector3(cable_x, 0.18, 0.24)
		fuse.rotation.z = PI * 0.5
		root.add_child(fuse)
	for wire_index: int in range(5):
		var wire_x: float = -0.29 + float(wire_index) * 0.14
		var wire_points: PackedVector3Array = PackedVector3Array(
			[
				Vector3(wire_x, -0.46, 0.27),
				Vector3(wire_x + 0.06, -0.20, 0.32),
				Vector3(wire_x - 0.07, 0.10, 0.30),
				Vector3(wire_x + 0.09, 0.36, 0.29)
			]
		)
		_add_tube_mesh(root, wire_points, 0.012, Materials.warning_paint(), 6, false)
	var open_door: Node3D = Node3D.new()
	open_door.name = "HingedPanelDoorHangingOpen"
	open_door.position = Vector3(-0.44, 0.0, 0.18)
	open_door.rotation.y = 0.92
	root.add_child(open_door)
	box_piece(
		open_door,
		Vector3(0.78, 1.12, 0.075),
		Vector3(0.39, 0.0, 0.0),
		dark,
		Vector3.ZERO,
		false,
		"BentOpenPanelDoor"
	)
	box_piece(
		open_door,
		Vector3(0.66, 0.12, 0.035),
		Vector3(0.39, 0.0, 0.045),
		rust,
		Vector3.ZERO,
		false,
		"PanelDoorWarningStripe"
	)
	for bolt_x: float in [-0.33, 0.33]:
		for bolt_y: float in [-0.46, 0.46]:
			var bolt: MeshInstance3D = MeshInstance3D.new()
			bolt.name = "SwitchboardCornerFastener"
			bolt.mesh = _cylinder_mesh(0.025, 0.024, 8)
			bolt.material_override = steel
			bolt.position = Vector3(bolt_x, bolt_y, 0.20)
			bolt.rotation.x = PI * 0.5
			root.add_child(bolt)
	combine_mesh_children(open_door)
	combine_mesh_children(root)
	return root


static func make_gurney() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Gurney_StainlessFrame_VinylMattress"
	var steel: Material = Materials.brushed_steel()
	var dark_steel: Material = Materials.dark_steel()
	var vinyl: Material = Materials.worn_vinyl()
	var rubber_material: Material = Materials.rubber()

	box_piece(
		root,
		Vector3(0.78, 0.17, 1.92),
		Vector3(0.0, 0.79, 0.0),
		vinyl,
		Vector3.ZERO,
		true,
		"SplitVinylMattress"
	)
	box_piece(
		root,
		Vector3(0.72, 0.055, 1.72),
		Vector3(0.0, 0.68, 0.0),
		dark_steel,
		Vector3.ZERO,
		false,
		"MattressCarrierPan"
	)
	box_piece(
		root,
		Vector3(0.79, 0.07, 1.94),
		Vector3(0.0, 0.68, 0.0),
		steel,
		Vector3.ZERO,
		false,
		"RaisedMattressLip"
	)
	box_piece(
		root,
		Vector3(0.54, 0.12, 0.32),
		Vector3(0.0, 0.935, -0.62),
		vinyl,
		Vector3.ZERO,
		false,
		"WornPillow"
	)

	for side: float in [-0.34, 0.34]:
		_add_tube_between(root, Vector3(side, 0.62, -0.89), Vector3(side, 0.62, 0.89), 0.032, steel)
		_add_tube_between(
			root, Vector3(side, 0.18, -0.76), Vector3(side, 0.18, 0.76), 0.028, dark_steel
		)
		for end_sign: float in [-1.0, 1.0]:
			var z_position: float = 0.73 * end_sign
			_add_tube_between(
				root, Vector3(side, 0.15, z_position), Vector3(side, 0.65, z_position), 0.032, steel
			)
			_add_tube_between(
				root, Vector3(side, 0.64, z_position), Vector3(side, 0.92, z_position), 0.026, steel
			)
			var wheel: MeshInstance3D = MeshInstance3D.new()
			wheel.name = "BlackTrolleyCaster"
			wheel.mesh = _torus_mesh(0.072, 0.026, 12, 7)
			wheel.material_override = rubber_material
			wheel.position = Vector3(side, 0.105, z_position)
			wheel.rotation.z = PI * 0.5
			wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(wheel)
			_add_tube_between(
				root,
				Vector3(side * 0.62, 0.12, z_position),
				Vector3(side * 0.62, 0.12, z_position + 0.08),
				0.018,
				steel
			)

	for rail_height: float in [0.88, 1.02]:
		for side: float in [-0.40, 0.40]:
			_add_tube_between(
				root,
				Vector3(side, rail_height, -0.59),
				Vector3(side, rail_height, 0.59),
				0.017,
				steel
			)
	for support_z: float in [-0.54, 0.0, 0.54]:
		for side: float in [-0.40, 0.40]:
			_add_tube_between(
				root, Vector3(side, 0.77, support_z), Vector3(side, 1.02, support_z), 0.016, steel
			)
	for cross_z: float in [-0.63, 0.63]:
		_add_tube_between(
			root, Vector3(-0.34, 0.58, cross_z), Vector3(0.34, 0.58, cross_z), 0.027, steel
		)
	_add_box_collider(
		root, Vector3(0.86, 1.06, 1.96), Vector3(0.0, 0.55, 0.0), "GurneyBlockingCollision"
	)
	return root


static func make_crt_monitor() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "CRT_Monitor_2005"
	var plastic: Material = Materials.dark_steel()
	var bezel: Material = Materials.rusted_metal()
	var glass: Material = Materials.dirty_glass()
	box_piece(
		root,
		Vector3(0.47, 0.045, 0.34),
		Vector3(0.0, 0.035, 0.0),
		plastic,
		Vector3.ZERO,
		false,
		"HeavyCRTFoot"
	)
	box_piece(
		root,
		Vector3(0.31, 0.13, 0.23),
		Vector3(0.0, 0.115, -0.015),
		plastic,
		Vector3.ZERO,
		false,
		"CRTNeck"
	)
	box_piece(
		root,
		Vector3(0.64, 0.46, 0.49),
		Vector3(0.0, 0.44, 0.0),
		plastic,
		Vector3.ZERO,
		true,
		"RoundedCRTCase"
	)
	box_piece(
		root,
		Vector3(0.49, 0.34, 0.042),
		Vector3(0.0, 0.455, 0.253),
		bezel,
		Vector3.ZERO,
		false,
		"OxidizedScreenBezel"
	)
	box_piece(
		root,
		Vector3(0.415, 0.257, 0.018),
		Vector3(0.0, 0.465, 0.282),
		glass,
		Vector3.ZERO,
		false,
		"ConvexDirtyScreenGlass"
	)
	box_piece(
		root,
		Vector3(0.355, 0.19, 0.009),
		Vector3(0.0, 0.466, 0.295),
		Materials.terminal_glow(),
		Vector3.ZERO,
		false,
		"GhostlyGreenCRTPhosphor"
	)
	box_piece(
		root,
		Vector3(0.31, 0.015, 0.01),
		Vector3(0.0, 0.41, 0.302),
		Materials.terminal_glow(),
		Vector3.ZERO,
		false,
		"ScreenScanlineOne"
	)
	box_piece(
		root,
		Vector3(0.26, 0.012, 0.01),
		Vector3(-0.035, 0.49, 0.302),
		Materials.terminal_glow(),
		Vector3.ZERO,
		false,
		"ScreenScanlineTwo"
	)
	for vent_index: int in range(6):
		box_piece(
			root,
			Vector3(0.018, 0.012, 0.008),
			Vector3(-0.18 + float(vent_index) * 0.055, 0.205, 0.251),
			plastic,
			Vector3.ZERO,
			false,
			"CaseCoolingSlot"
		)
	for control_index: int in range(2):
		var knob: MeshInstance3D = MeshInstance3D.new()
		knob.name = "CRTControlKnob"
		knob.mesh = _cylinder_mesh(0.025, 0.025, 10)
		knob.material_override = steel_material()
		knob.position = Vector3(0.245, 0.35 - float(control_index) * 0.085, 0.278)
		knob.rotation.x = PI * 0.5
		root.add_child(knob)
	_add_tube_between(
		root,
		Vector3(0.23, 0.08, -0.18),
		Vector3(0.23, 0.04, -0.40),
		0.018,
		Materials.cable_material()
	)
	_add_box_collider(
		root, Vector3(0.66, 0.48, 0.52), Vector3(0.0, 0.44, 0.0), "CRTBlockingCollision"
	)
	return root


static func make_window_grille(width: float, height: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "RustedWindowFrame_And_SpiderWebGlass"
	var frame: Material = Materials.rusted_metal()
	var inner: Material = Materials.dark_steel()
	box_piece(
		root,
		Vector3(width, 0.115, 0.14),
		Vector3(0.0, height * 0.5, 0.0),
		frame,
		Vector3.ZERO,
		false,
		"RustyWindowHead"
	)
	box_piece(
		root,
		Vector3(width, 0.14, 0.19),
		Vector3(0.0, -height * 0.5, 0.02),
		frame,
		Vector3.ZERO,
		false,
		"StoneWindowSillCap"
	)
	for side: float in [-1.0, 1.0]:
		box_piece(
			root,
			Vector3(0.12, height, 0.14),
			Vector3(side * (width * 0.5 - 0.06), 0.0, 0.0),
			frame,
			Vector3.ZERO,
			false,
			"RustyWindowJamb"
		)
		box_piece(
			root,
			Vector3(0.038, height - 0.18, 0.09),
			Vector3(side * (width * 0.5 - 0.16), 0.0, 0.025),
			inner,
			Vector3.ZERO,
			false,
			"InsetMetalGlazingBead"
		)
	for bar_index: int in range(1, 5):
		var fraction: float = float(bar_index) / 5.0
		var x_position: float = lerp(-width * 0.5 + 0.14, width * 0.5 - 0.14, fraction)
		_add_tube_between(
			root,
			Vector3(x_position, -height * 0.43, 0.045),
			Vector3(x_position + sin(float(bar_index) * 1.7) * 0.018, height * 0.43, 0.045),
			0.022,
			frame
		)
	_add_tube_between(
		root, Vector3(-width * 0.43, 0.11, 0.047), Vector3(width * 0.43, 0.11, 0.047), 0.018, frame
	)
	_add_tube_between(
		root,
		Vector3(-width * 0.43, -0.17, 0.047),
		Vector3(width * 0.43, -0.17, 0.047),
		0.015,
		frame
	)

	var glass_material: Material = Materials.dirty_glass()
	box_piece(
		root,
		Vector3(width * 0.32, height * 0.68, 0.018),
		Vector3(-width * 0.29, 0.0, 0.065),
		glass_material,
		Vector3.ZERO,
		false,
		"CloudedWindowPane"
	)
	box_piece(
		root,
		Vector3(width * 0.21, height * 0.48, 0.018),
		Vector3(width * 0.30, 0.09, 0.065),
		glass_material,
		Vector3(0.0, 0.0, 0.035),
		false,
		"RemainingSmokyGlass"
	)
	_add_triangle_shard(
		root,
		Vector3(-0.02, 0.27, 0.08),
		Vector3(0.26, 0.10, 0.08),
		Vector3(0.08, -0.05, 0.08),
		glass_material
	)
	_add_triangle_shard(
		root,
		Vector3(0.08, -0.28, 0.08),
		Vector3(0.31, -0.16, 0.08),
		Vector3(0.21, -0.42, 0.08),
		glass_material
	)
	_add_triangle_shard(
		root,
		Vector3(-0.36, -0.22, 0.08),
		Vector3(-0.19, -0.09, 0.08),
		Vector3(-0.28, -0.40, 0.08),
		glass_material
	)
	return root


static func make_door_assembly(
	width: float = 1.42, height: float = 2.62, wall_depth: float = 0.42, open_angle: float = 1.18
) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "OpenDoor_HeavyTimberAndHinges"
	var frame: Material = Materials.chipped_paint()
	var wood: Material = Materials.old_wood()
	var metal: Material = Materials.rusted_metal()
	box_piece(
		root,
		Vector3(0.14, height + 0.13, wall_depth + 0.20),
		Vector3(-width * 0.5 - 0.075, 0.0, 0.0),
		frame,
		Vector3.ZERO,
		false,
		"LeftDoorCasing"
	)
	box_piece(
		root,
		Vector3(0.14, height + 0.13, wall_depth + 0.20),
		Vector3(width * 0.5 + 0.075, 0.0, 0.0),
		frame,
		Vector3.ZERO,
		false,
		"RightDoorCasing"
	)
	box_piece(
		root,
		Vector3(width + 0.30, 0.18, wall_depth + 0.20),
		Vector3(0.0, height * 0.5 + 0.055, 0.0),
		frame,
		Vector3.ZERO,
		false,
		"LintelCasing"
	)
	box_piece(
		root,
		Vector3(width + 0.05, 0.035, wall_depth + 0.24),
		Vector3(0.0, -height * 0.5 + 0.025, 0.0),
		metal,
		Vector3.ZERO,
		false,
		"ScuffedThreshold"
	)

	var leaf: Node3D = Node3D.new()
	leaf.name = "HalfOpenDoorLeaf"
	leaf.position = Vector3(-width * 0.5 + 0.06, 0.0, 0.025)
	leaf.rotation.y = open_angle
	root.add_child(leaf)
	var leaf_width: float = width - 0.15
	box_piece(
		leaf,
		Vector3(leaf_width, height - 0.12, 0.075),
		Vector3(leaf_width * 0.5, 0.0, 0.0),
		wood,
		Vector3.ZERO,
		true,
		"PaintSwollenDoorSlab"
	)
	for side: float in [0.10, leaf_width - 0.10]:
		box_piece(
			leaf,
			Vector3(0.055, height - 0.19, 0.02),
			Vector3(side, 0.0, 0.052),
			frame,
			Vector3.ZERO,
			false,
			"RaisedDoorStile"
		)
	for panel_y: float in [-0.55, 0.48]:
		box_piece(
			leaf,
			Vector3(leaf_width - 0.32, 0.62, 0.026),
			Vector3(leaf_width * 0.5, panel_y, 0.052),
			wood,
			Vector3.ZERO,
			false,
			"InsetDoorPanel"
		)
	for hinge_y: float in [-0.83, 0.0, 0.83]:
		box_piece(
			root,
			Vector3(0.075, 0.17, 0.055),
			Vector3(-width * 0.5 + 0.085, hinge_y, wall_depth * 0.5 + 0.06),
			metal,
			Vector3.ZERO,
			false,
			"LeafHingePlate"
		)
		var hinge_pin: MeshInstance3D = MeshInstance3D.new()
		hinge_pin.name = "DoorHingeBarrel"
		hinge_pin.mesh = _cylinder_mesh(0.025, 0.16, 10)
		hinge_pin.material_override = metal
		hinge_pin.position = Vector3(-width * 0.5 + 0.085, hinge_y, wall_depth * 0.5 + 0.085)
		root.add_child(hinge_pin)
	var handle: MeshInstance3D = MeshInstance3D.new()
	handle.name = "OxidizedDoorHandle"
	handle.mesh = _cylinder_mesh(0.032, 0.035, 10)
	handle.material_override = metal
	handle.position = Vector3(width * 0.28, -0.03, 0.075)
	handle.rotation.x = PI * 0.5
	leaf.add_child(handle)
	_add_tube_between(
		leaf,
		Vector3(width * 0.28, -0.03, 0.09),
		Vector3(width * 0.28 + 0.13, -0.03, 0.09),
		0.018,
		metal
	)
	return root


static func make_sink_and_mirror() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "PorcelainBasin_CorrodedTaps_CrackedMirror"
	var porcelain: Material = Materials.dirty_tile()
	var steel: Material = Materials.brushed_steel()
	var rust: Material = Materials.rusted_metal()
	var dark: Material = Materials.dark_steel()
	var basin: MeshInstance3D = MeshInstance3D.new()
	basin.name = "DeepPorcelainBasin"
	basin.mesh = _basin_mesh(0.78, 0.54, 0.21)
	basin.material_override = porcelain
	basin.position = Vector3(0.0, 0.88, 0.0)
	basin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(basin)
	box_piece(
		root,
		Vector3(0.84, 0.065, 0.62),
		Vector3(0.0, 0.89, -0.005),
		steel,
		Vector3.ZERO,
		false,
		"SinkMountingRim"
	)
	for side: float in [-0.31, 0.31]:
		_add_tube_between(root, Vector3(side, 0.0, -0.18), Vector3(side, 0.83, -0.18), 0.027, steel)
		_add_tube_between(root, Vector3(side, 0.0, 0.18), Vector3(side, 0.83, 0.18), 0.027, steel)
		_add_tube_between(root, Vector3(side, 0.83, -0.18), Vector3(side, 0.83, 0.18), 0.027, steel)
		box_piece(
			root,
			Vector3(0.15, 0.10, 0.11),
			Vector3(side * 0.62, 1.0, 0.04),
			rust,
			Vector3.ZERO,
			false,
			"CrossHandleValve"
		)
		_add_tube_between(
			root, Vector3(side * 0.62, 1.03, 0.04), Vector3(side * 0.62, 1.08, 0.04), 0.012, steel
		)
	var faucet_points: PackedVector3Array = PackedVector3Array(
		[
			Vector3(-0.12, 1.04, -0.21),
			Vector3(-0.12, 1.20, -0.21),
			Vector3(-0.12, 1.26, -0.12),
			Vector3(-0.12, 1.25, 0.01),
			Vector3(-0.12, 1.16, 0.07)
		]
	)
	_add_tube_mesh(root, faucet_points, 0.025, steel, 9, false)
	var drain: MeshInstance3D = MeshInstance3D.new()
	drain.name = "DarkBrassDrain"
	drain.mesh = _cylinder_mesh(0.045, 0.016, 14)
	drain.material_override = rust
	drain.position = Vector3(0.0, 0.745, 0.045)
	root.add_child(drain)
	_add_tube_between(root, Vector3(0.0, 0.74, 0.045), Vector3(0.0, 0.48, 0.045), 0.035, dark)
	_add_tube_between(root, Vector3(0.0, 0.48, 0.045), Vector3(0.0, 0.20, 0.045), 0.029, rust)
	_add_tube_between(root, Vector3(0.0, 0.20, 0.045), Vector3(0.0, 0.12, 0.18), 0.029, rust)

	box_piece(
		root,
		Vector3(0.86, 0.73, 0.035),
		Vector3(0.0, 1.66, -0.30),
		dark,
		Vector3.ZERO,
		false,
		"MirrorBacking"
	)
	box_piece(
		root,
		Vector3(0.80, 0.67, 0.018),
		Vector3(0.0, 1.66, -0.274),
		Materials.mirror_glass(),
		Vector3.ZERO,
		false,
		"PittedMirrorGlass"
	)
	var crack_points: PackedVector3Array = PackedVector3Array(
		[
			Vector3(0.24, 1.96, -0.257),
			Vector3(0.12, 1.82, -0.257),
			Vector3(0.20, 1.69, -0.257),
			Vector3(0.04, 1.56, -0.257),
			Vector3(0.11, 1.42, -0.257)
		]
	)
	_add_tube_mesh(root, crack_points, 0.006, rust, 5, false)
	_add_tube_between(root, Vector3(0.20, 1.69, -0.257), Vector3(0.33, 1.60, -0.257), 0.005, rust)
	_add_box_collider(
		root, Vector3(0.92, 1.12, 0.72), Vector3(0.0, 0.55, 0.0), "SinkBlockingCollision"
	)
	return root


static func make_cabinet(
	width: float = 0.92, height: float = 1.82, depth: float = 0.48, door_open: bool = true
) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "WardStorage_Cabinet_WithHingesAndVentSlots"
	var shell: Material = Materials.dark_steel()
	var painted: Material = Materials.chipped_paint()
	var rust: Material = Materials.rusted_metal()
	box_piece(
		root,
		Vector3(width, height, depth),
		Vector3(0.0, height * 0.5, 0.0),
		shell,
		Vector3.ZERO,
		true,
		"CabinetOuterShell"
	)
	box_piece(
		root,
		Vector3(width - 0.12, height - 0.13, 0.035),
		Vector3(0.0, height * 0.5, depth * 0.5 + 0.023),
		painted,
		Vector3.ZERO,
		false,
		"CabinetBackInset"
	)
	box_piece(
		root,
		Vector3(width - 0.07, 0.055, depth + 0.08),
		Vector3(0.0, height + 0.015, 0.0),
		rust,
		Vector3.ZERO,
		false,
		"CabinetTopReturn"
	)
	box_piece(
		root,
		Vector3(width - 0.06, 0.055, depth + 0.08),
		Vector3(0.0, 0.035, 0.0),
		rust,
		Vector3.ZERO,
		false,
		"CabinetKickPlate"
	)
	for shelf_y: float in [height * 0.34, height * 0.66]:
		box_piece(
			root,
			Vector3(width - 0.14, 0.035, depth - 0.08),
			Vector3(0.0, shelf_y, 0.0),
			rust,
			Vector3.ZERO,
			false,
			"InternalShelfLip"
		)

	var door: Node3D = Node3D.new()
	door.name = "AjarCabinetDoor"
	door.position = Vector3(-width * 0.49, height * 0.5, depth * 0.5 + 0.04)
	door.rotation.y = -0.32 if door_open else 0.0
	root.add_child(door)
	box_piece(
		door,
		Vector3(width * 0.48, height - 0.13, 0.055),
		Vector3(width * 0.24, 0.0, 0.0),
		painted,
		Vector3.ZERO,
		false,
		"CabinetDoorLeaf"
	)
	for rail_y: float in [-height * 0.43, height * 0.43]:
		box_piece(
			door,
			Vector3(width * 0.42, 0.035, 0.027),
			Vector3(width * 0.24, rail_y, 0.038),
			rust,
			Vector3.ZERO,
			false,
			"DoorStampedRib"
		)
	for hinge_y: float in [-height * 0.36, 0.0, height * 0.36]:
		box_piece(
			root,
			Vector3(0.045, 0.14, 0.04),
			Vector3(-width * 0.45, height * 0.5 + hinge_y, depth * 0.5 + 0.05),
			rust,
			Vector3.ZERO,
			false,
			"CabinetHinge"
		)
	_add_tube_between(
		door, Vector3(width * 0.39, 0.02, 0.055), Vector3(width * 0.39, 0.17, 0.055), 0.015, rust
	)
	for vent_index: int in range(5):
		box_piece(
			root,
			Vector3(0.30, 0.014, 0.012),
			Vector3(0.0, height - 0.24 - float(vent_index) * 0.055, depth * 0.5 + 0.035),
			shell,
			Vector3.ZERO,
			false,
			"CabinetVentSlot"
		)
	_add_box_collider(
		root,
		Vector3(width, height, depth),
		Vector3(0.0, height * 0.5, 0.0),
		"CabinetBlockingCollision"
	)
	return root


static func make_table(
	width: float = 1.45, depth: float = 0.82, height: float = 0.78, material: Material = null
) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "InstitutionalSteelTable"
	var top_material: Material = Materials.old_wood() if material == null else material
	var metal: Material = Materials.rusted_metal()
	box_piece(
		root,
		Vector3(width, 0.105, depth),
		Vector3(0.0, height, 0.0),
		top_material,
		Vector3.ZERO,
		true,
		"ScuffedTabletop"
	)
	box_piece(
		root,
		Vector3(width + 0.04, 0.035, depth + 0.035),
		Vector3(0.0, height - 0.075, 0.0),
		metal,
		Vector3.ZERO,
		false,
		"TableEdgeBand"
	)
	for x_side: float in [-1.0, 1.0]:
		for z_side: float in [-1.0, 1.0]:
			_add_tube_between(
				root,
				Vector3(x_side * (width * 0.43), 0.08, z_side * (depth * 0.39)),
				Vector3(x_side * (width * 0.43), height - 0.09, z_side * (depth * 0.39)),
				0.029,
				metal
			)
			box_piece(
				root,
				Vector3(0.11, 0.04, 0.12),
				Vector3(x_side * width * 0.43, 0.055, z_side * depth * 0.39),
				Materials.dark_steel(),
				Vector3.ZERO,
				false,
				"RubberFoot"
			)
	_add_tube_between(
		root, Vector3(-width * 0.43, 0.31, 0.0), Vector3(width * 0.43, 0.31, 0.0), 0.022, metal
	)
	_add_tube_between(
		root, Vector3(0.0, 0.31, -depth * 0.39), Vector3(0.0, 0.31, depth * 0.39), 0.022, metal
	)
	box_piece(
		root,
		Vector3(width * 0.48, 0.19, 0.035),
		Vector3(0.0, height - 0.20, -depth * 0.40),
		metal,
		Vector3.ZERO,
		false,
		"DrawerApron"
	)
	for drawer_x: float in [-width * 0.23, 0.0, width * 0.23]:
		box_piece(
			root,
			Vector3(width * 0.20, 0.12, 0.025),
			Vector3(drawer_x, height - 0.19, -depth * 0.423),
			Materials.chipped_paint(),
			Vector3.ZERO,
			false,
			"DrawerFront"
		)
		_add_tube_between(
			root,
			Vector3(drawer_x - 0.035, height - 0.19, -depth * 0.448),
			Vector3(drawer_x + 0.035, height - 0.19, -depth * 0.448),
			0.012,
			metal
		)
	_add_box_collider(
		root,
		Vector3(width + 0.08, height + 0.13, depth + 0.08),
		Vector3(0.0, (height + 0.13) * 0.5, 0.0),
		"TableBlockingCollision"
	)
	return root


static func make_desk() -> Node3D:
	var root: Node3D = make_table(1.72, 0.86, 0.82, Materials.old_wood())
	root.name = "ReceptionDesk_HeavyDrawers"
	box_piece(
		root,
		Vector3(1.47, 0.68, 0.07),
		Vector3(0.0, 0.40, -0.32),
		Materials.chipped_paint(),
		Vector3.ZERO,
		true,
		"DeskPrivacyPanel"
	)
	box_piece(
		root,
		Vector3(1.79, 0.045, 0.88),
		Vector3(0.0, 0.89, 0.0),
		Materials.old_wood(),
		Vector3.ZERO,
		false,
		"RaisedDeskCounter"
	)
	for drawer_x: float in [-0.48, 0.0, 0.48]:
		box_piece(
			root,
			Vector3(0.39, 0.19, 0.045),
			Vector3(drawer_x, 0.55, 0.39),
			Materials.dark_steel(),
			Vector3.ZERO,
			false,
			"DeskDrawerFace"
		)
		box_piece(
			root,
			Vector3(0.09, 0.025, 0.018),
			Vector3(drawer_x, 0.55, 0.42),
			Materials.brushed_steel(),
			Vector3.ZERO,
			false,
			"DrawerPull"
		)
	return root


static func make_chair(tipped: bool = false) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "BentWaitingRoomChair"
	var steel: Material = Materials.rusted_metal()
	var vinyl: Material = Materials.worn_vinyl()
	box_piece(
		root,
		Vector3(0.48, 0.12, 0.46),
		Vector3(0.0, 0.52, 0.0),
		vinyl,
		Vector3.ZERO,
		true,
		"SplitVinylSeat"
	)
	box_piece(
		root,
		Vector3(0.48, 0.55, 0.12),
		Vector3(0.0, 0.86, -0.18),
		vinyl,
		Vector3(-0.10, 0.0, 0.0),
		false,
		"BackrestWithTornSeam"
	)
	for side: float in [-0.21, 0.21]:
		_add_tube_between(root, Vector3(side, 0.04, 0.18), Vector3(side, 0.49, 0.18), 0.024, steel)
		_add_tube_between(root, Vector3(side, 0.49, 0.18), Vector3(side, 0.49, -0.16), 0.024, steel)
		_add_tube_between(
			root, Vector3(side, 0.49, -0.16), Vector3(side, 1.16, -0.16), 0.024, steel
		)
		_add_tube_between(root, Vector3(side, 0.08, -0.18), Vector3(side, 0.08, 0.18), 0.021, steel)
	_add_tube_between(root, Vector3(-0.21, 0.45, -0.15), Vector3(0.21, 0.45, -0.15), 0.023, steel)
	_add_tube_between(root, Vector3(-0.21, 1.13, -0.16), Vector3(0.21, 1.13, -0.16), 0.025, steel)
	_add_box_collider(
		root, Vector3(0.55, 1.08, 0.56), Vector3(0.0, 0.56, -0.02), "ChairBlockingCollision"
	)
	if tipped:
		root.rotation.z = deg_to_rad(67.0)
		root.position.y = 0.33
	return root


static func make_wall_clock() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "StoppedHospitalWallClock"
	var rim: MeshInstance3D = MeshInstance3D.new()
	rim.name = "OxidizedClockBezel"
	rim.mesh = _torus_mesh(0.34, 0.045, 28, 8)
	rim.material_override = Materials.rusted_metal()
	rim.rotation.x = PI * 0.5
	root.add_child(rim)
	var face: MeshInstance3D = MeshInstance3D.new()
	face.name = "YellowedClockFace"
	face.mesh = _cylinder_mesh(0.33, 0.045, 32)
	face.material_override = Materials.chipped_paint()
	face.rotation.x = PI * 0.5
	root.add_child(face)
	for tick_index: int in range(12):
		var angle: float = TAU * float(tick_index) / 12.0
		var tick: MeshInstance3D = MeshInstance3D.new()
		tick.name = "ClockHourMarker"
		tick.mesh = _box_mesh(Vector3(0.025, 0.085, 0.012))
		tick.material_override = Materials.dark_steel()
		tick.position = Vector3(cos(angle) * 0.255, sin(angle) * 0.255, 0.036)
		tick.rotation.z = angle - PI * 0.5
		root.add_child(tick)
	_add_tube_between(
		root, Vector3(0.0, 0.0, 0.057), Vector3(-0.12, 0.16, 0.057), 0.012, Materials.dark_steel()
	)
	_add_tube_between(
		root, Vector3(0.0, 0.0, 0.061), Vector3(0.18, -0.05, 0.061), 0.008, Materials.dark_steel()
	)
	return root


static func make_vent_grille(width: float = 0.72, height: float = 0.42) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "VentilationGrille_WithDustPackedSlats"
	box_piece(
		root,
		Vector3(width, height, 0.08),
		Vector3.ZERO,
		Materials.dark_steel(),
		Vector3.ZERO,
		false,
		"VentPlenum"
	)
	for side: float in [-1.0, 1.0]:
		box_piece(
			root,
			Vector3(0.055, height + 0.09, 0.10),
			Vector3(side * (width * 0.5 + 0.035), 0.0, 0.025),
			Materials.rusted_metal(),
			Vector3.ZERO,
			false,
			"VentOuterFrame"
		)
	for slat: int in range(6):
		var y_position: float = -height * 0.40 + float(slat) * height * 0.16
		box_piece(
			root,
			Vector3(width - 0.09, 0.025, 0.12),
			Vector3(0.0, y_position, 0.07),
			Materials.rusted_metal(),
			Vector3(-0.08, 0.0, 0.0),
			false,
			"TiltedVentSlat"
		)
	for screw_x: float in [-width * 0.5 - 0.035, width * 0.5 + 0.035]:
		for screw_y: float in [-height * 0.42, height * 0.42]:
			var screw: MeshInstance3D = MeshInstance3D.new()
			screw.name = "VentScrew"
			screw.mesh = _cylinder_mesh(0.018, 0.018, 8)
			screw.material_override = Materials.brushed_steel()
			screw.position = Vector3(screw_x, screw_y, 0.085)
			screw.rotation.x = PI * 0.5
			root.add_child(screw)
	return root


static func make_valve() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "WheelValve_WithStemAndGland"
	var steel: Material = Materials.brushed_steel()
	var rust: Material = Materials.rusted_metal()
	_add_tube_between(root, Vector3(0.0, -0.21, 0.0), Vector3(0.0, 0.21, 0.0), 0.070, rust)
	box_piece(
		root,
		Vector3(0.19, 0.16, 0.19),
		Vector3(0.0, 0.0, 0.0),
		rust,
		Vector3.ZERO,
		false,
		"ValveBodyCasting"
	)
	_add_tube_between(root, Vector3(0.0, 0.10, 0.0), Vector3(0.0, 0.32, 0.0), 0.025, steel)
	var handwheel: MeshInstance3D = MeshInstance3D.new()
	handwheel.name = "LargeOxidizedValveWheel"
	handwheel.mesh = _torus_mesh(0.16, 0.022, 18, 7)
	handwheel.material_override = rust
	handwheel.position = Vector3(0.0, 0.34, 0.0)
	handwheel.rotation.x = PI * 0.5
	root.add_child(handwheel)
	_add_tube_between(root, Vector3(-0.16, 0.34, 0.04), Vector3(0.16, 0.34, 0.04), 0.014, steel)
	_add_tube_between(root, Vector3(0.0, 0.18, 0.04), Vector3(0.0, 0.50, 0.04), 0.014, steel)
	_add_tube_between(root, Vector3(-0.12, 0.22, 0.04), Vector3(0.12, 0.46, 0.04), 0.012, steel)
	_add_tube_between(root, Vector3(0.12, 0.22, 0.04), Vector3(-0.12, 0.46, 0.04), 0.012, steel)
	return root


static func make_switch_panel() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "IndustrialSwitchboard_WithToggleLevers"
	box_piece(
		root,
		Vector3(0.48, 0.62, 0.14),
		Vector3.ZERO,
		Materials.dark_steel(),
		Vector3.ZERO,
		false,
		"SwitchboardEnclosure"
	)
	box_piece(
		root,
		Vector3(0.35, 0.46, 0.035),
		Vector3(0.0, 0.0, 0.09),
		Materials.rusted_metal(),
		Vector3.ZERO,
		false,
		"SwitchboardFacePlate"
	)
	for switch_index: int in range(3):
		var y_position: float = 0.14 - float(switch_index) * 0.14
		box_piece(
			root,
			Vector3(0.20, 0.065, 0.025),
			Vector3(0.0, y_position, 0.118),
			Materials.chipped_paint(),
			Vector3.ZERO,
			false,
			"CeramicSwitchLabel"
		)
		_add_tube_between(
			root,
			Vector3(0.0, y_position - 0.02, 0.13),
			Vector3(0.025, y_position + 0.03, 0.20),
			0.014,
			Materials.brushed_steel()
		)
		var toggle: MeshInstance3D = MeshInstance3D.new()
		toggle.name = "BlackBakelliteSwitchKnob"
		toggle.mesh = _cylinder_mesh(0.033, 0.045, 8)
		toggle.material_override = Materials.rubber()
		toggle.position = Vector3(0.027, y_position + 0.04, 0.20)
		toggle.rotation.x = PI * 0.5
		root.add_child(toggle)
	return root


static func make_fluorescent_fixture() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "DoubleFluorescentFixture"
	box_piece(
		root,
		Vector3(1.95, 0.10, 0.55),
		Vector3(0.0, 0.0, 0.0),
		Materials.dark_steel(),
		Vector3.ZERO,
		false,
		"FixtureSteelPan"
	)
	box_piece(
		root,
		Vector3(1.76, 0.045, 0.40),
		Vector3(0.0, -0.057, 0.0),
		Materials.dirty_glass(),
		Vector3.ZERO,
		false,
		"DustyDiffuser"
	)
	for side: float in [-0.14, 0.14]:
		_add_tube_between(
			root,
			Vector3(-0.78, -0.10, side),
			Vector3(0.78, -0.10, side),
			0.038,
			Materials.fluorescent_tube()
		)
		for x_end: float in [-0.83, 0.83]:
			box_piece(
				root,
				Vector3(0.075, 0.035, 0.085),
				Vector3(x_end, -0.10, side),
				Materials.rusted_metal(),
				Vector3.ZERO,
				false,
				"TubeSocket"
			)
	for mount_x: float in [-0.75, 0.75]:
		_add_tube_between(
			root,
			Vector3(mount_x, 0.07, 0.0),
			Vector3(mount_x, 0.28, 0.0),
			0.022,
			Materials.rusted_metal()
		)
	return root


static func make_fence_section(width: float = 2.0, height: float = 2.8) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "WetChainLinkFenceBay"
	var steel: Material = Materials.rusted_metal()
	for y_position: float in [0.12, height - 0.12]:
		_add_tube_between(
			root,
			Vector3(-width * 0.5, y_position, 0.0),
			Vector3(width * 0.5, y_position, 0.0),
			0.045,
			steel
		)
	for x_position: float in [-width * 0.5, width * 0.5]:
		_add_tube_between(
			root, Vector3(x_position, 0.0, 0.0), Vector3(x_position, height, 0.0), 0.055, steel
		)
	var spacing: float = 0.20
	var post_count: int = int(floor(width / spacing))
	for post_index: int in range(post_count + 1):
		var x_position: float = -width * 0.5 + float(post_index) * width / float(post_count)
		_add_tube_between(
			root,
			Vector3(x_position, 0.15, -0.01),
			Vector3(x_position + 0.14, height - 0.15, -0.01),
			0.008,
			steel
		)
		_add_tube_between(
			root,
			Vector3(x_position, height - 0.15, -0.01),
			Vector3(x_position - 0.14, 0.15, -0.01),
			0.008,
			steel
		)
	return root


static func make_wall_peel_mesh(width: float, height: float, seed: int = 1) -> ArrayMesh:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	var vertices: PackedVector3Array = PackedVector3Array()
	var vertex_count: int = 14
	for index: int in range(vertex_count):
		var angle: float = TAU * float(index) / float(vertex_count)
		var radius_variation: float = rng.randf_range(0.72, 1.12)
		vertices.append(
			Vector3(
				cos(angle) * width * 0.5 * radius_variation,
				sin(angle) * height * 0.5 * radius_variation,
				0.0
			)
		)
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center: Vector3 = Vector3.ZERO
	for index: int in range(vertex_count):
		var next_index: int = (index + 1) % vertex_count
		_add_triangle(
			tool,
			center,
			vertices[index],
			vertices[next_index],
			Vector3.BACK,
			Vector2(0.5, 0.5),
			Vector2(0.5 + vertices[index].x / width, 0.5 + vertices[index].y / height),
			Vector2(0.5 + vertices[next_index].x / width, 0.5 + vertices[next_index].y / height)
		)
	return tool.commit()


static func make_corridor_arch(
	width: float, spring_height: float, rise: float, x_position: float, material: Material
) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "RibbedAsylumVaultArch"
	var points: PackedVector3Array = PackedVector3Array()
	for index: int in range(25):
		var angle: float = PI - PI * float(index) / 24.0
		var z_position: float = cos(angle) * width * 0.5
		var y_position: float = spring_height + sin(angle) * rise
		points.append(Vector3(x_position, y_position, z_position))
	_add_tube_mesh(root, points, 0.12, material, 12, false)
	var inner_points: PackedVector3Array = PackedVector3Array()
	for point: Vector3 in points:
		inner_points.append(point + Vector3(0.0, -0.17, 0.0))
	_add_tube_mesh(root, inner_points, 0.045, Materials.rusted_metal(), 8, false)
	box_piece(
		root,
		Vector3(0.34, 0.36, 0.34),
		Vector3(x_position, spring_height + rise, 0.0),
		material,
		Vector3.ZERO,
		false,
		"VaultKeystone"
	)
	return root


static func make_ventilation_box() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "OverheadVentilationTrunk"
	box_piece(
		root,
		Vector3(1.28, 0.35, 0.74),
		Vector3.ZERO,
		Materials.rusted_metal(),
		Vector3.ZERO,
		false,
		"StampedVentilationDuct"
	)
	box_piece(
		root,
		Vector3(0.82, 0.025, 0.48),
		Vector3(0.0, -0.20, 0.0),
		Materials.dark_steel(),
		Vector3.ZERO,
		false,
		"DuctAccessCover"
	)
	for rib_index: int in range(5):
		box_piece(
			root,
			Vector3(0.04, 0.39, 0.80),
			Vector3(-0.49 + float(rib_index) * 0.245, 0.0, 0.0),
			Materials.dark_steel(),
			Vector3.ZERO,
			false,
			"DuctPressedSeam"
		)
	for bolt_x: float in [-0.55, 0.55]:
		for bolt_z: float in [-0.30, 0.30]:
			var bolt: MeshInstance3D = MeshInstance3D.new()
			bolt.name = "DuctRivet"
			bolt.mesh = _cylinder_mesh(0.022, 0.02, 8)
			bolt.material_override = Materials.brushed_steel()
			bolt.position = Vector3(bolt_x, 0.19, bolt_z)
			root.add_child(bolt)
	return root


static func _add_box_collider(
	parent: Node3D, size: Vector3, position: Vector3, collider_name: String
) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = collider_name
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.position = position
	body.add_child(collision)
	parent.add_child(body)


static func _box_mesh(size: Vector3) -> ArrayMesh:
	var safe_size: Vector3 = Vector3(
		max(absf(size.x), 0.001), max(absf(size.y), 0.001), max(absf(size.z), 0.001)
	)
	var key: String = "box_%.3f_%.3f_%.3f" % [safe_size.x, safe_size.y, safe_size.z]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var hx: float = safe_size.x * 0.5
	var hy: float = safe_size.y * 0.5
	var hz: float = safe_size.z * 0.5
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_quad(
		tool,
		Vector3(-hx, -hy, -hz),
		Vector3(-hx, hy, -hz),
		Vector3(hx, hy, -hz),
		Vector3(hx, -hy, -hz),
		Vector3(0.0, 0.0, -1.0)
	)
	_add_quad(
		tool,
		Vector3(hx, -hy, hz),
		Vector3(hx, hy, hz),
		Vector3(-hx, hy, hz),
		Vector3(-hx, -hy, hz),
		Vector3(0.0, 0.0, 1.0)
	)
	_add_quad(
		tool,
		Vector3(-hx, -hy, hz),
		Vector3(-hx, hy, hz),
		Vector3(-hx, hy, -hz),
		Vector3(-hx, -hy, -hz),
		Vector3(-1.0, 0.0, 0.0)
	)
	_add_quad(
		tool,
		Vector3(hx, -hy, -hz),
		Vector3(hx, hy, -hz),
		Vector3(hx, hy, hz),
		Vector3(hx, -hy, hz),
		Vector3(1.0, 0.0, 0.0)
	)
	_add_quad(
		tool,
		Vector3(-hx, hy, -hz),
		Vector3(-hx, hy, hz),
		Vector3(hx, hy, hz),
		Vector3(hx, hy, -hz),
		Vector3(0.0, 1.0, 0.0)
	)
	_add_quad(
		tool,
		Vector3(-hx, -hy, hz),
		Vector3(-hx, -hy, -hz),
		Vector3(hx, -hy, -hz),
		Vector3(hx, -hy, hz),
		Vector3(0.0, -1.0, 0.0)
	)
	var mesh: ArrayMesh = tool.commit()
	_mesh_cache[key] = mesh
	return mesh


static func _cylinder_mesh(radius: float, height: float, sides: int) -> ArrayMesh:
	var safe_radius: float = max(radius, 0.001)
	var safe_height: float = max(height, 0.001)
	var segment_count: int = max(sides, 3)
	var key: String = "cyl_%.3f_%.3f_%d" % [safe_radius, safe_height, segment_count]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y_bottom: float = -safe_height * 0.5
	var y_top: float = safe_height * 0.5
	for index: int in range(segment_count):
		var angle0: float = TAU * float(index) / float(segment_count)
		var angle1: float = TAU * float(index + 1) / float(segment_count)
		var radial0: Vector3 = Vector3(cos(angle0), 0.0, sin(angle0))
		var radial1: Vector3 = Vector3(cos(angle1), 0.0, sin(angle1))
		var bottom0: Vector3 = radial0 * safe_radius + Vector3(0.0, y_bottom, 0.0)
		var top0: Vector3 = radial0 * safe_radius + Vector3(0.0, y_top, 0.0)
		var bottom1: Vector3 = radial1 * safe_radius + Vector3(0.0, y_bottom, 0.0)
		var top1: Vector3 = radial1 * safe_radius + Vector3(0.0, y_top, 0.0)
		_add_triangle(
			tool,
			bottom0,
			top0,
			top1,
			radial0,
			Vector2(0.0, 0.0),
			Vector2(0.0, 1.0),
			Vector2(1.0, 1.0)
		)
		_add_triangle(
			tool,
			bottom0,
			top1,
			bottom1,
			radial1,
			Vector2(0.0, 0.0),
			Vector2(1.0, 1.0),
			Vector2(1.0, 0.0)
		)
		_add_triangle(
			tool,
			Vector3(0.0, y_top, 0.0),
			top1,
			top0,
			Vector3.UP,
			Vector2(0.5, 0.5),
			Vector2(0.5 + radial1.x * 0.5, 0.5 + radial1.z * 0.5),
			Vector2(0.5 + radial0.x * 0.5, 0.5 + radial0.z * 0.5)
		)
		_add_triangle(
			tool,
			Vector3(0.0, y_bottom, 0.0),
			bottom0,
			bottom1,
			Vector3.DOWN,
			Vector2(0.5, 0.5),
			Vector2(0.5 + radial0.x * 0.5, 0.5 + radial0.z * 0.5),
			Vector2(0.5 + radial1.x * 0.5, 0.5 + radial1.z * 0.5)
		)
	var mesh: ArrayMesh = tool.commit()
	_mesh_cache[key] = mesh
	return mesh


static func _torus_mesh(
	major_radius: float, minor_radius: float, major_segments: int, minor_segments: int
) -> ArrayMesh:
	var safe_major: float = max(major_radius, 0.001)
	var safe_minor: float = max(minor_radius, 0.001)
	var key: String = (
		"torus_%.3f_%.3f_%d_%d" % [safe_major, safe_minor, major_segments, minor_segments]
	)
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for major_index: int in range(major_segments):
		for minor_index: int in range(minor_segments):
			var u0: float = TAU * float(major_index) / float(major_segments)
			var u1: float = TAU * float(major_index + 1) / float(major_segments)
			var v0: float = TAU * float(minor_index) / float(minor_segments)
			var v1: float = TAU * float(minor_index + 1) / float(minor_segments)
			var p00: Vector3 = _torus_point(safe_major, safe_minor, u0, v0)
			var p10: Vector3 = _torus_point(safe_major, safe_minor, u1, v0)
			var p11: Vector3 = _torus_point(safe_major, safe_minor, u1, v1)
			var p01: Vector3 = _torus_point(safe_major, safe_minor, u0, v1)
			var n00: Vector3 = _torus_normal(u0, v0)
			var n10: Vector3 = _torus_normal(u1, v0)
			var n11: Vector3 = _torus_normal(u1, v1)
			var n01: Vector3 = _torus_normal(u0, v1)
			_add_triangle_normals(
				tool,
				p00,
				p11,
				p10,
				n00,
				n11,
				n10,
				Vector2(float(major_index), float(minor_index)),
				Vector2(float(major_index + 1), float(minor_index + 1)),
				Vector2(float(major_index + 1), float(minor_index))
			)
			_add_triangle_normals(
				tool,
				p00,
				p01,
				p11,
				n00,
				n01,
				n11,
				Vector2(float(major_index), float(minor_index)),
				Vector2(float(major_index), float(minor_index + 1)),
				Vector2(float(major_index + 1), float(minor_index + 1))
			)
	var mesh: ArrayMesh = tool.commit()
	_mesh_cache[key] = mesh
	return mesh


static func _basin_mesh(width: float, depth: float, bowl_height: float) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring_count: int = 8
	var segment_count: int = 28
	for ring_index: int in range(ring_count):
		var t0: float = float(ring_index) / float(ring_count)
		var t1: float = float(ring_index + 1) / float(ring_count)
		var radius0: float = 0.50 - t0 * 0.30
		var radius1: float = 0.50 - t1 * 0.30
		var y0: float = 0.0 - t0 * bowl_height
		var y1: float = 0.0 - t1 * bowl_height
		for side_index: int in range(segment_count):
			var angle0: float = TAU * float(side_index) / float(segment_count)
			var angle1: float = TAU * float(side_index + 1) / float(segment_count)
			var p00: Vector3 = Vector3(
				cos(angle0) * radius0 * width, y0, sin(angle0) * radius0 * depth
			)
			var p01: Vector3 = Vector3(
				cos(angle1) * radius0 * width, y0, sin(angle1) * radius0 * depth
			)
			var p10: Vector3 = Vector3(
				cos(angle0) * radius1 * width, y1, sin(angle0) * radius1 * depth
			)
			var p11: Vector3 = Vector3(
				cos(angle1) * radius1 * width, y1, sin(angle1) * radius1 * depth
			)
			var normal0: Vector3 = Vector3(cos(angle0), 0.60, sin(angle0)).normalized()
			var normal1: Vector3 = Vector3(cos(angle1), 0.60, sin(angle1)).normalized()
			_add_triangle_normals(
				tool,
				p00,
				p10,
				p11,
				normal0,
				normal0,
				normal1,
				Vector2(float(side_index), t0),
				Vector2(float(side_index), t1),
				Vector2(float(side_index + 1), t1)
			)
			_add_triangle_normals(
				tool,
				p00,
				p11,
				p01,
				normal0,
				normal1,
				normal1,
				Vector2(float(side_index), t0),
				Vector2(float(side_index + 1), t1),
				Vector2(float(side_index + 1), t0)
			)
	return tool.commit()


static func _torus_point(major_radius: float, minor_radius: float, u: float, v: float) -> Vector3:
	var normal: Vector3 = _torus_normal(u, v)
	return Vector3(cos(u) * major_radius, 0.0, sin(u) * major_radius) + normal * minor_radius


static func _torus_normal(u: float, v: float) -> Vector3:
	return Vector3(cos(u) * cos(v), sin(v), sin(u) * cos(v)).normalized()


static func _basis_from_y(direction: Vector3) -> Basis:
	if direction.length_squared() < 0.000001:
		return Basis.IDENTITY
	return Basis(Quaternion(Vector3.UP, direction.normalized()))


static func _add_tube_between(
	parent: Node3D, start: Vector3, end: Vector3, radius: float, material: Material
) -> void:
	var segment: Vector3 = end - start
	var length: float = segment.length()
	if length < 0.001:
		return
	var rod: MeshInstance3D = MeshInstance3D.new()
	rod.name = "SurfaceToolStraightMetalTube"
	rod.mesh = _cylinder_mesh(radius, length, 9)
	rod.material_override = material
	rod.transform = Transform3D(_basis_from_y(segment), (start + end) * 0.5)
	rod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(rod)


static func _add_tube_mesh(
	parent: Node3D,
	points: PackedVector3Array,
	radius: float,
	material: Material,
	radial_segments: int,
	cast_shadow: bool
) -> void:
	if points.size() < 2:
		return
	var mesh: ArrayMesh = _tube_mesh(points, radius, radial_segments)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "SurfaceToolBentTube"
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadow
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	parent.add_child(instance)


static func _tube_mesh(
	points: PackedVector3Array, radius: float, radial_segments: int
) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segment_count: int = max(radial_segments, 3)
	var ring_points: Array[PackedVector3Array] = []
	var ring_normals: Array[PackedVector3Array] = []
	for point_index: int in range(points.size()):
		var previous: Vector3 = points[max(point_index - 1, 0)]
		var next: Vector3 = points[min(point_index + 1, points.size() - 1)]
		var tangent: Vector3 = (next - previous).normalized()
		if tangent.length_squared() < 0.000001:
			tangent = Vector3.FORWARD
		var reference: Vector3 = Vector3.UP
		if absf(tangent.dot(reference)) > 0.92:
			reference = Vector3.RIGHT
		var side: Vector3 = tangent.cross(reference).normalized()
		var binormal: Vector3 = side.cross(tangent).normalized()
		var current_ring: PackedVector3Array = PackedVector3Array()
		var current_normals: PackedVector3Array = PackedVector3Array()
		for ring_index: int in range(segment_count):
			var angle: float = TAU * float(ring_index) / float(segment_count)
			var normal: Vector3 = (side * cos(angle) + binormal * sin(angle)).normalized()
			current_ring.append(points[point_index] + normal * radius)
			current_normals.append(normal)
		ring_points.append(current_ring)
		ring_normals.append(current_normals)
	for point_index: int in range(points.size() - 1):
		for ring_index: int in range(segment_count):
			var next_ring_index: int = (ring_index + 1) % segment_count
			var p00: Vector3 = ring_points[point_index][ring_index]
			var p01: Vector3 = ring_points[point_index][next_ring_index]
			var p10: Vector3 = ring_points[point_index + 1][ring_index]
			var p11: Vector3 = ring_points[point_index + 1][next_ring_index]
			var n00: Vector3 = ring_normals[point_index][ring_index]
			var n01: Vector3 = ring_normals[point_index][next_ring_index]
			var n10: Vector3 = ring_normals[point_index + 1][ring_index]
			var n11: Vector3 = ring_normals[point_index + 1][next_ring_index]
			_add_triangle_normals(
				tool,
				p00,
				p10,
				p11,
				n00,
				n10,
				n11,
				Vector2(float(ring_index), float(point_index)),
				Vector2(float(ring_index), float(point_index + 1)),
				Vector2(float(ring_index + 1), float(point_index + 1))
			)
			_add_triangle_normals(
				tool,
				p00,
				p11,
				p01,
				n00,
				n11,
				n01,
				Vector2(float(ring_index), float(point_index)),
				Vector2(float(ring_index + 1), float(point_index + 1)),
				Vector2(float(ring_index + 1), float(point_index))
			)
	var mesh: ArrayMesh = tool.commit()
	return mesh


static func _add_triangle_shard(
	parent: Node3D, a: Vector3, b: Vector3, c: Vector3, material: Material
) -> void:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normal: Vector3 = (b - a).cross(c - a).normalized()
	_add_triangle(tool, a, b, c, normal, Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "BrokenWindowGlassShard"
	instance.mesh = tool.commit()
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


static func _add_quad(
	tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3
) -> void:
	_add_triangle(tool, a, b, c, normal, Vector2(0.0, 0.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0))
	_add_triangle(tool, a, c, d, normal, Vector2(0.0, 0.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0))


static func _add_colored_quad(
	tool: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	normal: Vector3,
	color: Color,
	uv_scale: Vector2
) -> void:
	_add_colored_triangle(
		tool, a, b, c, normal, color, Vector2.ZERO, Vector2(0.0, uv_scale.y), uv_scale
	)
	_add_colored_triangle(
		tool, a, c, d, normal, color, Vector2.ZERO, uv_scale, Vector2(uv_scale.x, 0.0)
	)


static func _add_colored_triangle(
	tool: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	normal: Vector3,
	color: Color,
	uv_a: Vector2,
	uv_b: Vector2,
	uv_c: Vector2
) -> void:
	tool.set_color(color)
	tool.set_normal(normal)
	tool.set_uv(uv_a)
	tool.add_vertex(a)
	tool.set_color(color)
	tool.set_normal(normal)
	tool.set_uv(uv_b)
	tool.add_vertex(b)
	tool.set_color(color)
	tool.set_normal(normal)
	tool.set_uv(uv_c)
	tool.add_vertex(c)


static func _add_triangle(
	tool: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	normal: Vector3,
	uv_a: Vector2 = Vector2.ZERO,
	uv_b: Vector2 = Vector2.RIGHT,
	uv_c: Vector2 = Vector2.DOWN
) -> void:
	tool.set_normal(normal)
	tool.set_uv(uv_a)
	tool.add_vertex(a)
	tool.set_normal(normal)
	tool.set_uv(uv_b)
	tool.add_vertex(b)
	tool.set_normal(normal)
	tool.set_uv(uv_c)
	tool.add_vertex(c)


static func _add_triangle_normals(
	tool: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	normal_a: Vector3,
	normal_b: Vector3,
	normal_c: Vector3,
	uv_a: Vector2,
	uv_b: Vector2,
	uv_c: Vector2
) -> void:
	tool.set_normal(normal_a)
	tool.set_uv(uv_a)
	tool.add_vertex(a)
	tool.set_normal(normal_b)
	tool.set_uv(uv_b)
	tool.add_vertex(b)
	tool.set_normal(normal_c)
	tool.set_uv(uv_c)
	tool.add_vertex(c)


static func steel_material() -> Material:
	return Materials.brushed_steel()
