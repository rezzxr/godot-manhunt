@tool
extends RefCounted

## All small architectural details and moveable-looking set dressing are composed
## from custom ArrayMesh surfaces. Helpers deliberately share meshes/materials so
## the set stays light enough for a mid-range GPU.

const Materials = preload("res://scripts/world/material_library.gd")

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


static func make_surgical_lamp(mount_height: float = 4.36) -> Node3D:
	# Ceiling-mounted multi-reflector lamp: `mount_height` is the ceiling height
	# above the root (which stands on the floor), so the same prop fits the 3.6 m
	# wards and the taller basement without leaving the arm floating.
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
	var top_y: float = maxf(mount_height, 2.6)
	var hub_y: float = top_y - 0.28
	var elbow_y: float = top_y - 0.42
	var head_y: float = top_y - 0.74
	_add_tube_between(root, Vector3(0.0, top_y, 0.0), Vector3(0.0, hub_y, 0.0), 0.045, steel)
	_add_tube_between(root, Vector3(0.0, hub_y, 0.0), Vector3(0.46, elbow_y, 0.0), 0.034, steel)
	_add_tube_between(
		root, Vector3(0.46, elbow_y, 0.0), Vector3(0.46, head_y + 0.04, 0.0), 0.028, steel
	)
	var reflector: MeshInstance3D = MeshInstance3D.new()
	reflector.name = "CircularSurgicalReflectorRing"
	reflector.mesh = _torus_mesh(0.46, 0.055, 24, 8)
	reflector.material_override = steel
	reflector.position = Vector3(0.46, head_y, 0.0)
	root.add_child(reflector)
	var lens_material: StandardMaterial3D = lamp_material.duplicate() as StandardMaterial3D
	for lens_index: int in range(8):
		var angle: float = TAU * float(lens_index) / 8.0
		var lens: MeshInstance3D = MeshInstance3D.new()
		lens.name = "OperatingLampReflectorLens"
		lens.mesh = SphereMesh.new()
		lens.scale = Vector3(0.12, 0.035, 0.12)
		lens.material_override = lens_material
		lens.position = Vector3(0.46 + cos(angle) * 0.31, head_y - 0.02, sin(angle) * 0.31)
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
	# Root sits on the threshold (y = 0): the casing, leaf and hinges all grow
	# upward from the floor so the assembly can be dropped straight onto a slab.
	var root: Node3D = Node3D.new()
	root.name = "OpenDoor_HeavyTimberAndHinges"
	var frame: Material = Materials.chipped_paint()
	var wood: Material = Materials.old_wood()
	var metal: Material = Materials.rusted_metal()
	for side: float in [-1.0, 1.0]:
		box_piece(
			root,
			Vector3(0.14, height + 0.13, wall_depth + 0.20),
			Vector3(side * (width * 0.5 + 0.075), (height + 0.13) * 0.5, 0.0),
			frame,
			Vector3.ZERO,
			false,
			"DoorCasing"
		)
	box_piece(
		root,
		Vector3(width + 0.30, 0.18, wall_depth + 0.20),
		Vector3(0.0, height + 0.14, 0.0),
		frame,
		Vector3.ZERO,
		false,
		"LintelCasing"
	)
	box_piece(
		root,
		Vector3(width + 0.05, 0.035, wall_depth + 0.24),
		Vector3(0.0, 0.02, 0.0),
		metal,
		Vector3.ZERO,
		false,
		"ScuffedThreshold"
	)

	var leaf: Node3D = Node3D.new()
	leaf.name = "HalfOpenDoorLeaf"
	leaf.position = Vector3(-width * 0.5 + 0.06, 0.03, 0.025)
	leaf.rotation.y = open_angle
	root.add_child(leaf)
	var leaf_width: float = width - 0.15
	var leaf_height: float = height - 0.08
	box_piece(
		leaf,
		Vector3(leaf_width, leaf_height, 0.075),
		Vector3(leaf_width * 0.5, leaf_height * 0.5, 0.0),
		wood,
		Vector3.ZERO,
		true,
		"PaintSwollenDoorSlab"
	)
	for side: float in [0.10, leaf_width - 0.10]:
		box_piece(
			leaf,
			Vector3(0.055, leaf_height - 0.07, 0.02),
			Vector3(side, leaf_height * 0.5, 0.052),
			frame,
			Vector3.ZERO,
			false,
			"RaisedDoorStile"
		)
	for panel_y: float in [leaf_height * 0.30, leaf_height * 0.72]:
		box_piece(
			leaf,
			Vector3(leaf_width - 0.32, 0.62, 0.026),
			Vector3(leaf_width * 0.5, panel_y, 0.052),
			wood,
			Vector3.ZERO,
			false,
			"InsetDoorPanel"
		)
	for hinge_y: float in [0.85, 1.30, 1.95]:
		if hinge_y > height - 0.25:
			continue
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
	handle.position = Vector3(width * 0.28, 1.02, 0.075)
	handle.rotation.x = PI * 0.5
	leaf.add_child(handle)
	_add_tube_between(
		leaf,
		Vector3(width * 0.28, 1.02, 0.09),
		Vector3(width * 0.28 + 0.13, 1.02, 0.09),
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


static func make_valve(wheel_material: Material = null) -> Node3D:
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
	handwheel.material_override = rust if wheel_material == null else wheel_material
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
	var normalized_direction: Vector3 = direction.normalized()
	if absf(normalized_direction.dot(Vector3.UP)) > 0.999:
		return Basis.IDENTITY if normalized_direction.y > 0.0 else Basis(Vector3.RIGHT, PI)
	return Basis.looking_at(direction.normalized(), Vector3.UP) * Basis(Vector3.RIGHT, -PI * 0.5)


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


static func _color_mat(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.resource_name = "FlatColourPiece_%s" % color.to_html(false)
	material.albedo_color = color
	material.roughness = 0.86
	material.metallic = 0.0
	material.uv1_scale = Vector3(3.0, 3.0, 3.0)
	return material


static func steel_material() -> Material:
	return Materials.brushed_steel()


static func make_stool() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "WeldedCellStool_FourLegs"
	var steel: Material = Materials.rusted_metal()
	box_piece(
		root,
		Vector3(0.36, 0.05, 0.36),
		Vector3(0.0, 0.46, 0.0),
		Materials.worn_vinyl(),
		Vector3.ZERO,
		false,
		"RoundStoolSeatPad"
	)
	for side_x: float in [-0.14, 0.14]:
		for side_z: float in [-0.14, 0.14]:
			_add_tube_between(
				root,
				Vector3(side_x, 0.03, side_z),
				Vector3(side_x * 0.86, 0.44, side_z * 0.86),
				0.020,
				steel
			)
	_add_tube_between(root, Vector3(-0.13, 0.16, -0.13), Vector3(0.13, 0.16, -0.13), 0.014, steel)
	_add_tube_between(root, Vector3(-0.13, 0.16, 0.13), Vector3(0.13, 0.16, 0.13), 0.014, steel)
	_add_box_collider(
		root, Vector3(0.42, 0.52, 0.42), Vector3(0.0, 0.26, 0.0), "StoolBlockingCollision"
	)
	combine_mesh_children(root)
	return root


static func make_portable_floodlight() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "TripodPortableWorkFloodlight"
	var steel: Material = Materials.rusted_metal()
	var dark: Material = Materials.dark_steel()
	for leg_index: int in range(3):
		var angle: float = TAU * float(leg_index) / 3.0
		_add_tube_between(
			root,
			Vector3(0.0, 0.72, 0.0),
			Vector3(cos(angle) * 0.42, 0.04, sin(angle) * 0.42),
			0.022,
			steel
		)
	_add_tube_between(root, Vector3(0.0, 0.60, 0.0), Vector3(0.0, 1.46, 0.0), 0.026, steel)
	box_piece(
		root,
		Vector3(0.44, 0.34, 0.16),
		Vector3(0.0, 1.56, 0.0),
		dark,
		Vector3(-0.32, 0.0, 0.0),
		false,
		"FloodlightHousing"
	)
	var lens: StandardMaterial3D = StandardMaterial3D.new()
	lens.resource_name = "WorkFloodlightLens"
	lens.albedo_color = Color(0.92, 0.90, 0.78, 1.0)
	lens.emission_enabled = true
	lens.emission = Color(1.0, 0.94, 0.76, 1.0)
	lens.emission_energy_multiplier = 1.4
	box_piece(
		root,
		Vector3(0.38, 0.27, 0.03),
		Vector3(0.0, 1.51, 0.10),
		lens,
		Vector3(-0.32, 0.0, 0.0),
		false,
		"HarshWorkLightLens"
	)
	_add_tube_between(
		root, Vector3(0.0, 1.40, 0.0), Vector3(0.16, 1.28, 0.22), 0.012, Materials.cable_material()
	)
	combine_mesh_children(root)
	return root


static func make_med_crate(
	width: float = 0.86, height: float = 0.52, depth: float = 0.58
) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "FieldMedicalSupplyCrate_Stencilled"
	var body: Material = Materials.chipped_paint()
	var dark: Material = Materials.dark_steel()
	box_piece(
		root,
		Vector3(width, height, depth),
		Vector3(0.0, height * 0.5, 0.0),
		body,
		Vector3.ZERO,
		true,
		"StencilledMedicineCrateBody"
	)
	box_piece(
		root,
		Vector3(width + 0.03, 0.05, depth + 0.03),
		Vector3(0.0, height + 0.02, 0.0),
		dark,
		Vector3.ZERO,
		false,
		"CrateReinforcedLid"
	)
	for corner_x: float in [-1.0, 1.0]:
		for corner_z: float in [-1.0, 1.0]:
			box_piece(
				root,
				Vector3(0.07, height, 0.07),
				Vector3(
					corner_x * (width * 0.5 - 0.03), height * 0.5, corner_z * (depth * 0.5 - 0.03)
				),
				dark,
				Vector3.ZERO,
				false,
				"CrateCornerBracket"
			)
	box_piece(
		root,
		Vector3(width * 0.52, 0.13, 0.012),
		Vector3(0.0, height * 0.58, depth * 0.5 + 0.008),
		Materials.warning_paint(),
		Vector3.ZERO,
		false,
		"CrateStencilledLabelPlate"
	)
	combine_mesh_children(root)
	return root


static func make_leather_chair() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "CrackedLeatherSwivelOfficeChair"
	var leather: StandardMaterial3D = StandardMaterial3D.new()
	leather.resource_name = "AgedBrownOfficeLeather"
	leather.albedo_color = Color(0.16, 0.11, 0.08, 1.0)
	leather.roughness = 0.68
	var steel: Material = Materials.dark_steel()
	box_piece(
		root,
		Vector3(0.54, 0.13, 0.52),
		Vector3(0.0, 0.50, 0.0),
		leather,
		Vector3.ZERO,
		true,
		"LeatherSeatCushion"
	)
	box_piece(
		root,
		Vector3(0.52, 0.64, 0.14),
		Vector3(0.0, 0.92, -0.24),
		leather,
		Vector3(-0.14, 0.0, 0.0),
		true,
		"LeatherSeatBack"
	)
	_add_tube_between(root, Vector3(0.0, 0.12, 0.0), Vector3(0.0, 0.44, 0.0), 0.045, steel)
	for arm_side: float in [-1.0, 1.0]:
		_add_tube_between(
			root,
			Vector3(arm_side * 0.27, 0.52, -0.10),
			Vector3(arm_side * 0.27, 0.74, -0.06),
			0.020,
			steel
		)
		box_piece(
			root,
			Vector3(0.09, 0.05, 0.30),
			Vector3(arm_side * 0.27, 0.76, 0.02),
			leather,
			Vector3.ZERO,
			false,
			"ChairArmRestPad"
		)
	for base_index: int in range(5):
		var angle: float = TAU * float(base_index) / 5.0
		var foot_point: Vector3 = Vector3(cos(angle) * 0.30, 0.07, sin(angle) * 0.30)
		_add_tube_between(root, Vector3(0.0, 0.12, 0.0), foot_point, 0.024, steel)
		var caster: MeshInstance3D = MeshInstance3D.new()
		caster.name = "OfficeChairCaster"
		caster.mesh = _torus_mesh(0.045, 0.018, 10, 6)
		caster.material_override = Materials.rubber()
		caster.position = foot_point
		caster.rotation.z = PI * 0.5
		root.add_child(caster)
	_add_box_collider(
		root, Vector3(0.66, 1.30, 0.66), Vector3(0.0, 0.64, -0.06), "OfficeChairCollision"
	)
	combine_mesh_children(root)
	return root


static func make_bookcase(width: float = 1.30, height: float = 2.05, depth: float = 0.42) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "OakMedicalReferenceBookcase"
	var wood: Material = Materials.old_wood()
	var dark: Material = Materials.dark_steel()
	box_piece(
		root,
		Vector3(width, height, 0.04),
		Vector3(0.0, height * 0.5, -depth * 0.5),
		wood,
		Vector3.ZERO,
		false,
		"BookcaseBackPanel"
	)
	for side_x: float in [-1.0, 1.0]:
		box_piece(
			root,
			Vector3(0.05, height, depth),
			Vector3(side_x * (width * 0.5 - 0.025), height * 0.5, 0.0),
			wood,
			Vector3.ZERO,
			false,
			"BookcaseSideGable"
		)
	for shelf_index: int in range(5):
		var shelf_y: float = 0.10 + float(shelf_index) * (height - 0.24) / 4.0
		box_piece(
			root,
			Vector3(width - 0.10, 0.035, depth - 0.04),
			Vector3(0.0, shelf_y, 0.0),
			wood,
			Vector3.ZERO,
			false,
			"BookcaseShelf"
		)
		var book_count: int = 7
		for book_index: int in range(book_count):
			var book_height: float = 0.24 + float((book_index + shelf_index) % 4) * 0.035
			var book_material: Material = (
				Materials.chipped_paint()
				if (book_index + shelf_index) % 3 == 0
				else Materials.old_wood()
			)
			box_piece(
				root,
				Vector3(0.05, book_height, depth * 0.68),
				Vector3(
					-width * 0.40 + float(book_index) * 0.115,
					shelf_y + 0.018 + book_height * 0.5,
					0.02
				),
				book_material,
				Vector3(0.0, 0.0, float(book_index % 3 - 1) * 0.03),
				false,
				"WaterSwollenReferenceVolume"
			)
	box_piece(
		root,
		Vector3(width + 0.04, 0.06, depth + 0.03),
		Vector3(0.0, height + 0.02, 0.0),
		dark,
		Vector3.ZERO,
		false,
		"BookcaseTopCornice"
	)
	_add_box_collider(
		root,
		Vector3(width, height, depth),
		Vector3(0.0, height * 0.5, 0.0),
		"BookcaseBlockingCollision"
	)
	combine_mesh_children(root)
	return root


static func make_cork_board(width: float = 1.60, height: float = 1.10) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "CorkNoticeBoard_BrainSchematicsAndDossiers"
	var wood: Material = Materials.old_wood()
	var cork: StandardMaterial3D = StandardMaterial3D.new()
	cork.resource_name = "PinnedCorkBoardSurface"
	cork.albedo_color = Color(0.52, 0.40, 0.26, 1.0)
	cork.roughness = 0.96
	box_piece(
		root,
		Vector3(width, height, 0.05),
		Vector3(0.0, 0.0, 0.0),
		wood,
		Vector3.ZERO,
		false,
		"CorkBoardWoodenFrame"
	)
	box_piece(
		root,
		Vector3(width - 0.14, height - 0.14, 0.03),
		Vector3(0.0, 0.0, 0.035),
		cork,
		Vector3.ZERO,
		false,
		"CorkInsertSheet"
	)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4412
	for note_index: int in range(9):
		var note_width: float = rng.randf_range(0.20, 0.34)
		var note_height: float = rng.randf_range(0.24, 0.36)
		var note_x: float = rng.randf_range(-width * 0.36, width * 0.36)
		var note_y: float = rng.randf_range(-height * 0.34, height * 0.34)
		box_piece(
			root,
			Vector3(note_width, note_height, 0.006),
			Vector3(note_x, note_y, 0.056),
			Materials.aged_paper(),
			Vector3(0.0, 0.0, rng.randf_range(-0.16, 0.16)),
			false,
			"PinnedCaseNoteOrCortexDiagram"
		)
		var pin: MeshInstance3D = MeshInstance3D.new()
		pin.name = "ColoredMapPin"
		pin.mesh = _cylinder_mesh(0.014, 0.012, 8)
		pin.material_override = (
			Materials.warning_paint() if note_index % 2 == 0 else Materials.emergency_glow()
		)
		pin.position = Vector3(note_x, note_y + note_height * 0.36, 0.062)
		pin.rotation.x = PI * 0.5
		root.add_child(pin)
	return root


static func make_desk_lamp() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "AdjustableGooseneckDeskLamp"
	var dark: Material = Materials.dark_steel()
	var shade: MeshInstance3D = MeshInstance3D.new()
	shade.name = "FlutedLampShade"
	shade.mesh = _cylinder_mesh(0.14, 0.17, 16)
	shade.material_override = Materials.chipped_paint()
	shade.position = Vector3(0.0, 0.56, 0.10)
	shade.rotation.x = 0.72
	root.add_child(shade)
	var bulb: MeshInstance3D = MeshInstance3D.new()
	bulb.name = "WarmDeskLampBulb"
	var bulb_mesh: SphereMesh = SphereMesh.new()
	bulb_mesh.radius = 0.055
	bulb_mesh.height = 0.08
	bulb.mesh = bulb_mesh
	var bulb_material: StandardMaterial3D = StandardMaterial3D.new()
	bulb_material.resource_name = "DeskLampGlow"
	bulb_material.albedo_color = Color(1.0, 0.88, 0.62, 1.0)
	bulb_material.emission_enabled = true
	bulb_material.emission = Color(1.0, 0.82, 0.52, 1.0)
	bulb_material.emission_energy_multiplier = 2.2
	bulb.material_override = bulb_material
	bulb.position = Vector3(0.0, 0.50, 0.16)
	root.add_child(bulb)
	_add_tube_between(root, Vector3(0.0, 0.04, 0.0), Vector3(0.0, 0.34, 0.02), 0.020, dark)
	_add_tube_between(root, Vector3(0.0, 0.34, 0.02), Vector3(0.0, 0.50, 0.12), 0.016, dark)
	var base: MeshInstance3D = MeshInstance3D.new()
	base.name = "LampHeavyBase"
	base.mesh = _cylinder_mesh(0.13, 0.04, 16)
	base.material_override = dark
	base.position = Vector3(0.0, 0.02, 0.0)
	root.add_child(base)
	return root


static func make_centrifuge() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "BenchtopLaboratoryCentrifuge"
	var shell: Material = Materials.chipped_paint()
	var dark: Material = Materials.dark_steel()
	box_piece(
		root,
		Vector3(0.44, 0.30, 0.44),
		Vector3(0.0, 0.15, 0.0),
		shell,
		Vector3.ZERO,
		true,
		"CentrifugeCastHousing"
	)
	var lid: MeshInstance3D = MeshInstance3D.new()
	lid.name = "RoundHingedCentrifugeLid"
	lid.mesh = _cylinder_mesh(0.19, 0.07, 20)
	lid.material_override = dark
	lid.position = Vector3(0.0, 0.33, 0.0)
	root.add_child(lid)
	box_piece(
		root,
		Vector3(0.30, 0.10, 0.03),
		Vector3(0.0, 0.20, 0.23),
		dark,
		Vector3.ZERO,
		false,
		"CentrifugeControlFascia"
	)
	for knob_index: int in range(2):
		var knob: MeshInstance3D = MeshInstance3D.new()
		knob.name = "CentrifugeTimerKnob"
		knob.mesh = _cylinder_mesh(0.030, 0.03, 10)
		knob.material_override = Materials.brushed_steel()
		knob.position = Vector3(-0.08 + float(knob_index) * 0.16, 0.20, 0.25)
		knob.rotation.x = PI * 0.5
		root.add_child(knob)
	combine_mesh_children(root)
	return root


static func make_test_tube_rack() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "WoodenTestTubeRack_RowOfSamples"
	var wood: Material = Materials.old_wood()
	var glass: Material = Materials.dirty_glass()
	box_piece(
		root,
		Vector3(0.44, 0.03, 0.14),
		Vector3(0.0, 0.24, 0.0),
		wood,
		Vector3.ZERO,
		false,
		"RackTopRail"
	)
	box_piece(
		root,
		Vector3(0.44, 0.03, 0.14),
		Vector3(0.0, 0.02, 0.0),
		wood,
		Vector3.ZERO,
		false,
		"RackBottomTray"
	)
	for side_x: float in [-1.0, 1.0]:
		box_piece(
			root,
			Vector3(0.03, 0.25, 0.14),
			Vector3(side_x * 0.205, 0.13, 0.0),
			wood,
			Vector3.ZERO,
			false,
			"RackEndUpright"
		)
	for tube_index: int in range(8):
		var tube_x: float = -0.175 + float(tube_index) * 0.05
		var tube: MeshInstance3D = MeshInstance3D.new()
		tube.name = "GlassSampleTube"
		tube.mesh = _cylinder_mesh(0.016, 0.20, 10)
		tube.material_override = glass
		tube.position = Vector3(tube_x, 0.13, 0.0)
		root.add_child(tube)
		var fluid: MeshInstance3D = MeshInstance3D.new()
		fluid.name = "ResidualSampleFluid"
		fluid.mesh = _cylinder_mesh(0.013, 0.07, 8)
		fluid.material_override = Materials.chemical_fluid()
		fluid.position = Vector3(tube_x, 0.075, 0.0)
		root.add_child(fluid)
	return root


static func make_morgue_cooler_wall(width: float = 3.20, height: float = 2.30) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "MorgueRefrigeratorWall_PulledOutDrawers"
	var steel: Material = Materials.brushed_steel()
	var dark: Material = Materials.dark_steel()
	var rust: Material = Materials.rusted_metal()
	box_piece(
		root,
		Vector3(width, height, 0.60),
		Vector3(0.0, height * 0.5, -0.30),
		dark,
		Vector3.ZERO,
		true,
		"CoolerWallInsulatedCabinet"
	)
	var column_count: int = 3
	var row_count: int = 3
	var cell_width: float = (width - 0.16) / float(column_count)
	var cell_height: float = (height - 0.16) / float(row_count)
	for row_index: int in range(row_count):
		for column_index: int in range(column_count):
			var drawer_x: float = -width * 0.5 + 0.08 + (float(column_index) + 0.5) * cell_width
			var drawer_y: float = 0.08 + (float(row_index) + 0.5) * cell_height
			var pulled_out: bool = (
				(row_index == 1 and column_index == 2) or (row_index == 2 and column_index == 0)
			)
			var drawer_depth: float = 0.54
			var drawer_z: float = 0.0
			if pulled_out:
				drawer_z = 0.46
			box_piece(
				root,
				Vector3(cell_width - 0.05, cell_height - 0.05, drawer_depth),
				Vector3(drawer_x, drawer_y, drawer_z),
				steel,
				Vector3.ZERO,
				false,
				"StainlessRemovableCorpseTray"
			)
			if pulled_out:
				box_piece(
					root,
					Vector3(cell_width - 0.14, cell_height - 0.14, 0.05),
					Vector3(drawer_x, drawer_y, drawer_z - 0.24),
					Materials.rubber(),
					Vector3.ZERO,
					false,
					"DarkEmptyDrawerCavity"
				)
			_add_tube_between(
				root,
				Vector3(drawer_x - cell_width * 0.30, drawer_y, drawer_z + 0.28),
				Vector3(drawer_x + cell_width * 0.30, drawer_y, drawer_z + 0.28),
				0.020,
				rust
			)
			box_piece(
				root,
				Vector3(0.16, 0.06, 0.012),
				Vector3(drawer_x, drawer_y + cell_height * 0.30, drawer_z + 0.30),
				dark,
				Vector3.ZERO,
				false,
				"CoolerTrayIdentitySlot"
			)
	_add_box_collider(
		root,
		Vector3(width, height, 0.70),
		Vector3(0.0, height * 0.5, -0.26),
		"MorgueCoolerCollision"
	)
	combine_mesh_children(root)
	return root


static func make_autopsy_table() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "StainlessAutopsyTable_WithCenterDrain"
	var steel: Material = Materials.brushed_steel()
	var dark: Material = Materials.dark_steel()
	box_piece(
		root,
		Vector3(0.94, 0.10, 2.10),
		Vector3(0.0, 0.92, 0.0),
		steel,
		Vector3.ZERO,
		true,
		"AutopsyTableDeck"
	)
	for edge_x: float in [-1.0, 1.0]:
		box_piece(
			root,
			Vector3(0.05, 0.09, 2.10),
			Vector3(edge_x * 0.45, 1.01, 0.0),
			steel,
			Vector3.ZERO,
			false,
			"TableRaisedWeldedRim"
		)
	for edge_z: float in [-1.0, 1.0]:
		box_piece(
			root,
			Vector3(0.94, 0.09, 0.05),
			Vector3(0.0, 1.01, edge_z * 1.03),
			steel,
			Vector3.ZERO,
			false,
			"TableEndWeldedRim"
		)
	var drain: MeshInstance3D = MeshInstance3D.new()
	drain.name = "AutopsyTableCenterDrain"
	drain.mesh = _cylinder_mesh(0.07, 0.02, 14)
	drain.material_override = dark
	drain.position = Vector3(0.0, 0.975, 0.0)
	root.add_child(drain)
	for side_x: float in [-1.0, 1.0]:
		for side_z: float in [-1.0, 1.0]:
			_add_tube_between(
				root,
				Vector3(side_x * 0.40, 0.87, side_z * 0.94),
				Vector3(side_x * 0.40, 0.05, side_z * 0.94),
				0.032,
				dark
			)
	box_piece(
		root,
		Vector3(0.70, 0.04, 1.60),
		Vector3(0.0, 0.34, 0.0),
		steel,
		Vector3.ZERO,
		false,
		"LowerInstrumentShelf"
	)
	_add_tube_between(root, Vector3(0.0, 0.87, 1.02), Vector3(0.0, 0.55, 1.16), 0.026, steel)
	_add_box_collider(
		root, Vector3(1.06, 1.14, 2.24), Vector3(0.0, 0.56, 0.0), "AutopsyTableCollision"
	)
	return root


static func make_balance_scale() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "BeamBalanceScale_WithBrassPans"
	var steel: Material = Materials.brushed_steel()
	var brass: Material = Materials.warning_paint()
	box_piece(
		root,
		Vector3(0.34, 0.06, 0.24),
		Vector3(0.0, 0.03, 0.0),
		steel,
		Vector3.ZERO,
		false,
		"ScaleCastBase"
	)
	_add_tube_between(root, Vector3(0.0, 0.06, 0.0), Vector3(0.0, 0.52, 0.0), 0.024, steel)
	_add_tube_between(root, Vector3(-0.30, 0.54, 0.0), Vector3(0.30, 0.54, 0.0), 0.016, brass)
	for side: float in [-1.0, 1.0]:
		_add_tube_between(
			root, Vector3(side * 0.28, 0.54, 0.0), Vector3(side * 0.28, 0.44, 0.0), 0.008, steel
		)
		var pan: MeshInstance3D = MeshInstance3D.new()
		pan.name = "ScaleWeighingPan"
		pan.mesh = _cylinder_mesh(0.11, 0.02, 18)
		pan.material_override = brass
		pan.position = Vector3(side * 0.28, 0.42, 0.0)
		root.add_child(pan)
	var pointer: MeshInstance3D = MeshInstance3D.new()
	pointer.name = "ScalePointerNeedle"
	pointer.mesh = _box_mesh(Vector3(0.01, 0.12, 0.01))
	pointer.material_override = Materials.dark_steel()
	pointer.position = Vector3(0.0, 0.62, 0.0)
	root.add_child(pointer)
	combine_mesh_children(root)
	return root


static func make_steam_boiler(radius: float = 1.05, height: float = 3.30) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "IndustrialSteamBoiler_RivetedShell"
	var shell_material: Material = Materials.rusted_metal()
	var band_material: Material = Materials.dark_steel()
	var body: MeshInstance3D = MeshInstance3D.new()
	body.name = "BoilerCylindricalPressureShell"
	body.mesh = _cylinder_mesh(radius, height, 26)
	body.material_override = shell_material
	body.position = Vector3(0.0, height * 0.5 + 0.30, 0.0)
	root.add_child(body)
	var dome: MeshInstance3D = MeshInstance3D.new()
	dome.name = "BoilerTopDome"
	var dome_mesh: SphereMesh = SphereMesh.new()
	dome_mesh.radius = radius * 0.96
	dome_mesh.height = radius * 1.10
	dome.mesh = dome_mesh
	dome.material_override = shell_material
	dome.position = Vector3(0.0, height + 0.30, 0.0)
	root.add_child(dome)
	for band_y: float in [0.85, 1.75, 2.65]:
		var band: MeshInstance3D = MeshInstance3D.new()
		band.name = "BoilerHoopBand"
		band.mesh = _torus_mesh(radius + 0.02, 0.045, 26, 6)
		band.material_override = band_material
		band.position = Vector3(0.0, band_y + 0.30, 0.0)
		band.rotation.x = PI * 0.5
		root.add_child(band)
	box_piece(
		root,
		Vector3(radius * 1.30, 1.10, 0.24),
		Vector3(0.0, 0.85, radius * 0.96),
		band_material,
		Vector3.ZERO,
		false,
		"BoilerFireboxDoorAssembly"
	)
	var fire_door: MeshInstance3D = MeshInstance3D.new()
	fire_door.name = "BoilerHingedFireDoor"
	fire_door.mesh = _cylinder_mesh(0.34, 0.06, 16)
	fire_door.material_override = Materials.dark_steel()
	fire_door.position = Vector3(0.0, 0.85, radius * 1.06)
	fire_door.rotation.x = PI * 0.5
	root.add_child(fire_door)
	for gauge_index: int in range(2):
		var gauge: MeshInstance3D = MeshInstance3D.new()
		gauge.name = "BoilerSteamPressureGauge"
		gauge.mesh = _cylinder_mesh(0.13, 0.05, 16)
		gauge.material_override = Materials.chipped_paint()
		gauge.position = Vector3(
			-radius * 0.45 + float(gauge_index) * radius * 0.9, height * 0.82, radius * 1.02
		)
		gauge.rotation.x = PI * 0.5
		root.add_child(gauge)
	_add_tube_between(
		root,
		Vector3(radius * 0.6, height + 0.55, 0.0),
		Vector3(radius * 0.6, height + 1.35, 0.0),
		0.14,
		shell_material
	)
	for rivet_ring: int in range(3):
		for rivet_index: int in range(10):
			var angle: float = TAU * float(rivet_index) / 10.0
			var rivet: MeshInstance3D = MeshInstance3D.new()
			rivet.name = "BoilerRowRivet"
			rivet.mesh = _cylinder_mesh(0.030, 0.030, 6)
			rivet.material_override = band_material
			rivet.position = Vector3(
				cos(angle) * (radius + 0.03),
				0.70 + float(rivet_ring) * 0.95,
				sin(angle) * (radius + 0.03)
			)
			rivet.rotation = Vector3(0.0, -angle, 0.0)
			root.add_child(rivet)
	_add_box_collider(
		root,
		Vector3(radius * 2.3, height + 0.9, radius * 2.3),
		Vector3(0.0, (height + 0.9) * 0.5, 0.0),
		"SteamBoilerBlockingCollision"
	)
	combine_mesh_children(root)
	return root


static func make_service_ladder(height: float = 3.60) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "FixedSteelServiceLadder"
	var steel: Material = Materials.rusted_metal()
	for side: float in [-0.24, 0.24]:
		_add_tube_between(root, Vector3(side, 0.0, 0.0), Vector3(side, height, 0.0), 0.026, steel)
	var rung_count: int = maxi(4, int(height / 0.32))
	for rung_index: int in range(rung_count + 1):
		var rung_y: float = 0.16 + float(rung_index) * (height - 0.30) / float(rung_count)
		_add_tube_between(
			root, Vector3(-0.24, rung_y, 0.0), Vector3(0.24, rung_y, 0.0), 0.017, steel
		)
	return root


static func make_diesel_generator() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "EmergencyDieselGenerator_Set"
	var block: Material = Materials.chipped_paint()
	var dark: Material = Materials.dark_steel()
	var steel: Material = Materials.brushed_steel()
	box_piece(
		root,
		Vector3(1.95, 0.14, 1.05),
		Vector3(0.0, 0.10, 0.0),
		dark,
		Vector3.ZERO,
		true,
		"GeneratorSkidFrame"
	)
	box_piece(
		root,
		Vector3(1.55, 0.92, 0.86),
		Vector3(-0.14, 0.63, 0.0),
		block,
		Vector3.ZERO,
		true,
		"DieselEngineBlock"
	)
	box_piece(
		root,
		Vector3(0.42, 1.16, 0.94),
		Vector3(0.86, 0.75, 0.0),
		dark,
		Vector3.ZERO,
		false,
		"RadiatorHeatExchanger"
	)
	for fin_index: int in range(7):
		box_piece(
			root,
			Vector3(0.03, 1.02, 0.88),
			Vector3(1.06, 0.75, -0.36 + float(fin_index) * 0.12),
			steel,
			Vector3.ZERO,
			false,
			"RadiatorCoolingFin"
		)
	box_piece(
		root,
		Vector3(0.90, 0.34, 0.60),
		Vector3(-0.30, 1.26, 0.0),
		steel,
		Vector3.ZERO,
		false,
		"DieselFuelTankOnTop"
	)
	_add_tube_between(root, Vector3(-0.60, 1.10, 0.30), Vector3(-0.60, 2.35, 0.30), 0.07, steel)
	_add_tube_between(root, Vector3(-0.60, 2.35, 0.30), Vector3(-0.20, 2.45, 0.30), 0.07, steel)
	box_piece(
		root,
		Vector3(0.52, 0.34, 0.06),
		Vector3(-0.14, 0.72, 0.46),
		dark,
		Vector3.ZERO,
		false,
		"GeneratorControlPanelBox"
	)
	combine_mesh_children(root)
	return root


static func make_transformer_cabinet(height: float = 2.05) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "TransformerSwitchCabinet_LouvredDoors"
	var shell: Material = Materials.dark_steel()
	var stripe: Material = Materials.warning_paint()
	box_piece(
		root,
		Vector3(1.10, height, 0.72),
		Vector3(0.0, height * 0.5, 0.0),
		shell,
		Vector3.ZERO,
		true,
		"TransformerCabinetEnclosure"
	)
	for door_side: float in [-1.0, 1.0]:
		box_piece(
			root,
			Vector3(0.50, height - 0.24, 0.05),
			Vector3(door_side * 0.27, height * 0.5, 0.385),
			shell,
			Vector3(0.0, door_side * 0.06, 0.0),
			false,
			"TransformerCabinetDoorLeaf"
		)
		for vent_index: int in range(6):
			box_piece(
				root,
				Vector3(0.34, 0.035, 0.02),
				Vector3(door_side * 0.27, height * 0.30 + float(vent_index) * 0.075, 0.415),
				stripe if vent_index == 0 else shell,
				Vector3.ZERO,
				false,
				"TransformerDoorLouvre"
			)
	box_piece(
		root,
		Vector3(1.12, 0.10, 0.74),
		Vector3(0.0, height + 0.05, 0.0),
		Materials.rusted_metal(),
		Vector3.ZERO,
		false,
		"TransformerCabinetRainLip"
	)
	for cable_index: int in range(3):
		_add_tube_between(
			root,
			Vector3(-0.34 + float(cable_index) * 0.34, 0.0, 0.30),
			Vector3(-0.34 + float(cable_index) * 0.34, 0.28, 0.44),
			0.045,
			Materials.cable_material()
		)
	_add_box_collider(
		root,
		Vector3(1.16, height + 0.1, 0.80),
		Vector3(0.0, (height + 0.1) * 0.5, 0.0),
		"TransformerCabinetCollision"
	)
	combine_mesh_children(root)
	return root


static func make_industrial_washer() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "IndustrialFrontLoaderLaundryDrum"
	var shell: Material = Materials.chipped_paint()
	var steel: Material = Materials.brushed_steel()
	var dark: Material = Materials.dark_steel()
	box_piece(
		root,
		Vector3(0.94, 1.30, 0.86),
		Vector3(0.0, 0.70, 0.0),
		shell,
		Vector3.ZERO,
		true,
		"WasherStampedCabinet"
	)
	var door_ring: MeshInstance3D = MeshInstance3D.new()
	door_ring.name = "WasherChromeDoorRing"
	door_ring.mesh = _torus_mesh(0.30, 0.045, 22, 7)
	door_ring.material_override = steel
	door_ring.position = Vector3(0.0, 0.72, 0.44)
	root.add_child(door_ring)
	var window: MeshInstance3D = MeshInstance3D.new()
	window.name = "WasherThickGlassPorthole"
	window.mesh = _cylinder_mesh(0.27, 0.05, 22)
	window.material_override = Materials.dirty_glass()
	window.position = Vector3(0.0, 0.72, 0.43)
	window.rotation.x = PI * 0.5
	root.add_child(window)
	var drum_dark: MeshInstance3D = MeshInstance3D.new()
	drum_dark.name = "WasherDarkDrumInterior"
	drum_dark.mesh = _cylinder_mesh(0.24, 0.04, 20)
	drum_dark.material_override = dark
	drum_dark.position = Vector3(0.0, 0.72, 0.41)
	drum_dark.rotation.x = PI * 0.5
	root.add_child(drum_dark)
	box_piece(
		root,
		Vector3(0.74, 0.16, 0.05),
		Vector3(0.0, 1.26, 0.44),
		dark,
		Vector3.ZERO,
		false,
		"WasherControlConsole"
	)
	for button_index: int in range(4):
		var button: MeshInstance3D = MeshInstance3D.new()
		button.name = "WasherProgramButton"
		button.mesh = _cylinder_mesh(0.028, 0.025, 8)
		button.material_override = (Materials.emergency_glow() if button_index == 3 else steel)
		button.position = Vector3(-0.24 + float(button_index) * 0.16, 1.26, 0.47)
		button.rotation.x = PI * 0.5
		root.add_child(button)
	_add_tube_between(
		root,
		Vector3(0.40, 0.10, -0.36),
		Vector3(0.40, 0.55, -0.52),
		0.035,
		Materials.rusted_metal()
	)
	combine_mesh_children(root)
	return root


static func make_linen_cart() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "LaundryTrolley_OverflowingWithSheets"
	var steel: Material = Materials.rusted_metal()
	var canvas: Material = Materials.medical_canvas()
	for corner_x: float in [-1.0, 1.0]:
		for corner_z: float in [-1.0, 1.0]:
			_add_tube_between(
				root,
				Vector3(corner_x * 0.38, 0.22, corner_z * 0.28),
				Vector3(corner_x * 0.38, 1.02, corner_z * 0.28),
				0.022,
				steel
			)
			var wheel: MeshInstance3D = MeshInstance3D.new()
			wheel.name = "TrolleyCasterWheel"
			wheel.mesh = _torus_mesh(0.055, 0.020, 10, 6)
			wheel.material_override = Materials.rubber()
			wheel.position = Vector3(corner_x * 0.38, 0.07, corner_z * 0.28)
			wheel.rotation.z = PI * 0.5
			root.add_child(wheel)
	box_piece(
		root,
		Vector3(0.82, 0.05, 0.62),
		Vector3(0.0, 0.24, 0.0),
		steel,
		Vector3.ZERO,
		false,
		"TrolleyMeshDeck"
	)
	box_piece(
		root,
		Vector3(0.80, 0.55, 0.60),
		Vector3(0.0, 0.54, 0.0),
		canvas,
		Vector3.ZERO,
		false,
		"TrolleyCanvasSack"
	)
	for sheet_index: int in range(4):
		box_piece(
			root,
			Vector3(0.52 - float(sheet_index) * 0.05, 0.10, 0.40 - float(sheet_index) * 0.04),
			Vector3(0.03 * float(sheet_index % 2), 0.86 + float(sheet_index) * 0.08, -0.02),
			canvas,
			Vector3(0.02, float(sheet_index) * 0.4, 0.03),
			false,
			"BalledUpHospitalLinen"
		)
	combine_mesh_children(root)
	return root


static func make_serving_hatch(width: float = 1.30, height: float = 1.05) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "CanteenServingHatch_WithSecurityGrille"
	var steel: Material = Materials.brushed_steel()
	var rust: Material = Materials.rusted_metal()
	box_piece(
		root,
		Vector3(width + 0.18, 0.10, 0.34),
		Vector3(0.0, -height * 0.5 - 0.05, 0.0),
		steel,
		Vector3.ZERO,
		false,
		"ServingHatchCounterLedge"
	)
	box_piece(
		root,
		Vector3(width + 0.18, 0.12, 0.30),
		Vector3(0.0, height * 0.5 + 0.06, 0.0),
		steel,
		Vector3.ZERO,
		false,
		"ServingHatchHeadTrim"
	)
	for side: float in [-1.0, 1.0]:
		box_piece(
			root,
			Vector3(0.10, height + 0.12, 0.30),
			Vector3(side * (width * 0.5 + 0.05), 0.0, 0.0),
			steel,
			Vector3.ZERO,
			false,
			"ServingHatchJamb"
		)
	for bar_index: int in range(8):
		var bar_x: float = -width * 0.44 + float(bar_index) * width * 0.126
		_add_tube_between(
			root,
			Vector3(bar_x, -height * 0.46, 0.12),
			Vector3(bar_x, height * 0.46, 0.12),
			0.016,
			rust
		)
	_add_tube_between(
		root, Vector3(-width * 0.46, 0.0, 0.12), Vector3(width * 0.46, 0.0, 0.12), 0.014, rust
	)
	return root


static func make_reception_desk_curved(radius: float = 2.60) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "SemicircularAdmissionsReceptionDesk_BrokenScreen"
	var wood: Material = Materials.old_wood()
	var steel: Material = Materials.dark_steel()
	var glass: Material = Materials.dirty_glass()
	var segment_count: int = 16
	var counter_height: float = 1.08
	var arc_start: float = PI * 0.5
	var arc_end: float = PI * 1.5
	for segment_index: int in range(segment_count):
		var angle_a: float = lerpf(arc_start, arc_end, float(segment_index) / float(segment_count))
		var angle_b: float = lerpf(
			arc_start, arc_end, float(segment_index + 1) / float(segment_count)
		)
		var angle_mid: float = (angle_a + angle_b) * 0.5
		var segment_width: float = radius * absf(angle_b - angle_a) * 1.06
		var mid_point: Vector3 = Vector3(cos(angle_mid) * radius, 0.0, sin(angle_mid) * radius)
		var yaw: float = -angle_mid
		box_piece(
			root,
			Vector3(segment_width, counter_height, 0.62),
			Vector3(mid_point.x, counter_height * 0.5, mid_point.z),
			wood,
			Vector3(0.0, yaw, 0.0),
			true,
			"CurvedReceptionCounterBay"
		)
		box_piece(
			root,
			Vector3(segment_width + 0.04, 0.07, 0.74),
			Vector3(mid_point.x, counter_height + 0.035, mid_point.z),
			steel,
			Vector3(0.0, yaw, 0.0),
			false,
			"CountertopStoneEdgeSegment"
		)
		# Upright security glazing only survives on alternating bays; the rest shatter.
		if segment_index % 3 != 1:
			var glass_height: float = 0.62 if segment_index % 3 == 0 else 0.34
			var glass_point: Vector3 = Vector3(
				cos(angle_mid) * (radius + 0.02),
				counter_height + 0.07 + glass_height * 0.5,
				sin(angle_mid) * (radius + 0.02)
			)
			box_piece(
				root,
				Vector3(segment_width * 0.94, glass_height, 0.03),
				glass_point,
				glass,
				Vector3(0.0, yaw, 0.0),
				false,
				"RemainingCurvedSecurityGlassPanel"
			)
		else:
			for shard_index: int in range(2):
				var shard_t: float = 0.30 + float(shard_index) * 0.40
				var shard_angle: float = lerpf(angle_a, angle_b, shard_t)
				_add_triangle_shard(
					root,
					Vector3(
						cos(shard_angle) * (radius + 0.02),
						counter_height + 0.10,
						sin(shard_angle) * (radius + 0.02)
					),
					Vector3(
						cos(shard_angle) * (radius + 0.02) + 0.10,
						counter_height + 0.42,
						sin(shard_angle) * (radius + 0.02) + 0.05
					),
					Vector3(
						cos(shard_angle) * (radius + 0.02) - 0.07,
						counter_height + 0.30,
						sin(shard_angle) * (radius + 0.02) - 0.09
					),
					glass
				)
	_add_box_collider(
		root,
		Vector3(radius * 2.0, counter_height + 0.1, radius * 1.1),
		Vector3(-radius * 0.45, (counter_height + 0.1) * 0.5, 0.0),
		"ReceptionDeskBlockingCollision"
	)
	combine_mesh_children(root)
	return root


static func make_welded_gate(opening_width: float = 7.0, opening_height: float = 4.6) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "MassiveDoubleCourtyardGates_WeldedShutWithIBeams"
	var steel: Material = Materials.brushed_steel()
	var rust: Material = Materials.rusted_metal()
	var dark: Material = Materials.dark_steel()
	var leaf_width: float = opening_width * 0.5 - 0.05
	for leaf_side: float in [-1.0, 1.0]:
		var leaf: Node3D = Node3D.new()
		leaf.name = "WeldedGateLeaf"
		leaf.position = Vector3(leaf_side * (opening_width * 0.5 - leaf_width * 0.5), 0.0, 0.0)
		root.add_child(leaf)
		box_piece(
			leaf,
			Vector3(leaf_width, opening_height, 0.10),
			Vector3(0.0, opening_height * 0.5, 0.0),
			rust,
			Vector3.ZERO,
			true,
			"GateSolidSteelLeaf"
		)
		for bar_index: int in range(5):
			var bar_x: float = -leaf_width * 0.40 + float(bar_index) * leaf_width * 0.20
			box_piece(
				leaf,
				Vector3(0.10, opening_height - 0.24, 0.07),
				Vector3(bar_x, opening_height * 0.5, 0.09),
				steel,
				Vector3.ZERO,
				false,
				"GateVerticalReinforcingRib"
			)
		for brace_y: float in [opening_height * 0.22, opening_height * 0.78]:
			box_piece(
				leaf,
				Vector3(leaf_width - 0.16, 0.14, 0.08),
				Vector3(0.0, brace_y, 0.09),
				steel,
				Vector3.ZERO,
				false,
				"GateHorizontalBrace"
			)
	# Three full-width I-beams are welded across both leaves after the riot lockdown.
	for beam_y: float in [opening_height * 0.24, opening_height * 0.55, opening_height * 0.84]:
		box_piece(
			root,
			Vector3(opening_width + 0.5, 0.26, 0.16),
			Vector3(0.0, beam_y, 0.16),
			steel,
			Vector3.ZERO,
			false,
			"WeldedSteelIBeamAcrossBothLeaves"
		)
		box_piece(
			root,
			Vector3(opening_width + 0.5, 0.07, 0.34),
			Vector3(0.0, beam_y + 0.16, 0.16),
			dark,
			Vector3.ZERO,
			false,
			"IBeamTopFlange"
		)
		box_piece(
			root,
			Vector3(opening_width + 0.5, 0.07, 0.34),
			Vector3(0.0, beam_y - 0.16, 0.16),
			dark,
			Vector3.ZERO,
			false,
			"IBeamBottomFlange"
		)
	for post_side: float in [-1.0, 1.0]:
		box_piece(
			root,
			Vector3(0.34, opening_height + 0.4, 0.34),
			Vector3(post_side * (opening_width * 0.5 + 0.16), (opening_height + 0.4) * 0.5, 0.0),
			dark,
			Vector3.ZERO,
			false,
			"GateReinforcedHingePost"
		)
	_add_box_collider(
		root,
		Vector3(opening_width, opening_height, 0.5),
		Vector3(0.0, opening_height * 0.5, 0.1),
		"WeldedGateBlockingCollision"
	)
	combine_mesh_children(root)
	return root


static func make_escape_bent_bars(width: float = 3.0, height: float = 2.3) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "EscapeWindowBars_BentOutwardIntoTheNight"
	var steel: Material = Materials.rusted_metal()
	var bar_count: int = 7
	for bar_index: int in range(bar_count + 1):
		var bar_x: float = -width * 0.44 + float(bar_index) * width * 0.88 / float(bar_count)
		# Lower half stays anchored; the upper half was wrenched outward (+Z).
		_add_tube_between(
			root, Vector3(bar_x, -height * 0.46, 0.0), Vector3(bar_x, 0.0, 0.0), 0.024, steel
		)
		_add_tube_between(
			root, Vector3(bar_x, 0.0, 0.0), Vector3(bar_x + 0.04, height * 0.50, 0.72), 0.024, steel
		)
	_add_tube_between(
		root,
		Vector3(-width * 0.46, -height * 0.30, 0.0),
		Vector3(width * 0.46, -height * 0.30, 0.0),
		0.018,
		steel
	)
	_add_tube_between(
		root, Vector3(-width * 0.46, 0.0, 0.0), Vector3(width * 0.46, 0.0, 0.0), 0.018, steel
	)
	for shard_index: int in range(4):
		var shard_x: float = -width * 0.34 + float(shard_index) * width * 0.22
		_add_triangle_shard(
			root,
			Vector3(shard_x, -height * 0.40, 0.05),
			Vector3(shard_x + 0.34, -height * 0.30, 0.05),
			Vector3(shard_x + 0.16, -height * 0.10, 0.08),
			Materials.dirty_glass()
		)
	return root


static func make_ambulance_van() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Abandoned1990sAmbulanceVan_RotInRain"
	var body_paint: StandardMaterial3D = StandardMaterial3D.new()
	body_paint.resource_name = "FadedAmbulanceWhitePaint"
	body_paint.albedo_color = Color(0.72, 0.74, 0.71, 1.0)
	body_paint.roughness = 0.62
	var stripe: StandardMaterial3D = StandardMaterial3D.new()
	stripe.resource_name = "FadedAmbulanceRedStripe"
	stripe.albedo_color = Color(0.52, 0.16, 0.13, 1.0)
	stripe.roughness = 0.72
	var dark: Material = Materials.dark_steel()
	var glass: Material = Materials.dirty_glass()
	# Chassis and box body (van faces +X).
	box_piece(
		root,
		Vector3(5.40, 0.34, 2.10),
		Vector3(0.0, 0.62, 0.0),
		dark,
		Vector3.ZERO,
		true,
		"AmbulanceChassisRail"
	)
	box_piece(
		root,
		Vector3(3.30, 2.05, 2.16),
		Vector3(-0.95, 1.80, 0.0),
		body_paint,
		Vector3.ZERO,
		true,
		"AmbulanceBoxPatientCompartment"
	)
	box_piece(
		root,
		Vector3(1.85, 1.35, 2.02),
		Vector3(1.55, 1.45, 0.0),
		body_paint,
		Vector3.ZERO,
		true,
		"AmbulanceDriverCab"
	)
	box_piece(
		root,
		Vector3(1.30, 0.75, 1.98),
		Vector3(2.65, 1.10, 0.0),
		body_paint,
		Vector3(-0.16, 0.0, 0.0),
		true,
		"AmbulanceSlopedNose"
	)
	box_piece(
		root,
		Vector3(1.34, 0.07, 2.19),
		Vector3(-0.95, 1.30, 0.0),
		stripe,
		Vector3.ZERO,
		false,
		"FadedRedIdentificationStripe"
	)
	box_piece(
		root,
		Vector3(1.20, 0.85, 0.05),
		Vector3(1.62, 1.78, 1.02),
		glass,
		Vector3.ZERO,
		false,
		"CrackedCabSideWindow"
	)
	box_piece(
		root,
		Vector3(1.05, 0.60, 0.06),
		Vector3(2.62, 1.62, 0.0),
		glass,
		Vector3(-0.16, 0.0, 0.0),
		false,
		"DirtyWindshield"
	)
	box_piece(
		root,
		Vector3(0.06, 1.55, 1.05),
		Vector3(0.72, 1.75, 0.55),
		body_paint,
		Vector3(0.0, 0.55, 0.0),
		false,
		"RearDoorFlungOpen"
	)
	# Roof light bar and beacon.
	box_piece(
		root,
		Vector3(0.80, 0.16, 1.60),
		Vector3(1.55, 2.22, 0.0),
		dark,
		Vector3.ZERO,
		false,
		"EmergencyLightBarBase"
	)
	for beacon_side: float in [-1.0, 1.0]:
		var beacon: MeshInstance3D = MeshInstance3D.new()
		beacon.name = "DulledEmergencyBeaconLens"
		beacon.mesh = _box_mesh(Vector3(0.34, 0.14, 0.52))
		var beacon_material: StandardMaterial3D = StandardMaterial3D.new()
		beacon_material.resource_name = "BeaconRedPlastic"
		beacon_material.albedo_color = Color(0.55, 0.12, 0.10, 1.0)
		beacon_material.roughness = 0.35
		beacon.material_override = beacon_material
		beacon.position = Vector3(1.55, 2.36, beacon_side * 0.42)
		root.add_child(beacon)
	# Wheels.
	for axle_x: float in [-1.65, 1.95]:
		for wheel_side: float in [-1.0, 1.0]:
			var wheel: MeshInstance3D = MeshInstance3D.new()
			wheel.name = "DeflatedAmbulanceWheel"
			wheel.mesh = _torus_mesh(0.44, 0.17, 18, 8)
			wheel.material_override = Materials.rubber()
			wheel.position = Vector3(axle_x, 0.46, wheel_side * 1.06)
			wheel.rotation.y = PI * 0.5
			root.add_child(wheel)
			var hub: MeshInstance3D = MeshInstance3D.new()
			hub.name = "RustedWheelHub"
			hub.mesh = _cylinder_mesh(0.20, 0.10, 12)
			hub.material_override = Materials.rusted_metal()
			hub.position = Vector3(axle_x, 0.46, wheel_side * 1.06)
			hub.rotation.x = PI * 0.5
			root.add_child(hub)
	_add_box_collider(
		root, Vector3(5.60, 2.50, 2.30), Vector3(0.20, 1.30, 0.0), "AmbulanceBlockingCollision"
	)
	combine_mesh_children(root)
	return root


static func make_guard_tower(height: float = 6.50) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "CornerWatchtower_LadderAndFloodLamp"
	var steel: Material = Materials.rusted_metal()
	var dark: Material = Materials.dark_steel()
	var wood: Material = Materials.old_wood()
	var cabin_y: float = height
	for leg_x: float in [-1.0, 1.0]:
		for leg_z: float in [-1.0, 1.0]:
			_add_tube_between(
				root,
				Vector3(leg_x * 1.15, 0.05, leg_z * 1.15),
				Vector3(leg_x * 0.85, cabin_y - 0.4, leg_z * 0.85),
				0.09,
				steel
			)
	for brace_t: float in [0.30, 0.62]:
		var brace_y: float = cabin_y * brace_t
		var brace_span: float = lerpf(1.15, 0.85, brace_t)
		_add_tube_between(
			root,
			Vector3(-brace_span, brace_y, -brace_span),
			Vector3(brace_span, brace_y, -brace_span),
			0.045,
			steel
		)
		_add_tube_between(
			root,
			Vector3(-brace_span, brace_y, brace_span),
			Vector3(brace_span, brace_y, brace_span),
			0.045,
			steel
		)
		_add_tube_between(
			root,
			Vector3(-brace_span, brace_y, -brace_span),
			Vector3(-brace_span, brace_y, brace_span),
			0.045,
			steel
		)
		_add_tube_between(
			root,
			Vector3(brace_span, brace_y, -brace_span),
			Vector3(brace_span, brace_y, brace_span),
			0.045,
			steel
		)
	box_piece(
		root,
		Vector3(2.60, 0.16, 2.60),
		Vector3(0.0, cabin_y - 0.32, 0.0),
		wood,
		Vector3.ZERO,
		true,
		"WatchtowerDeckPlanks"
	)
	for wall_side: float in [-1.0, 1.0]:
		box_piece(
			root,
			Vector3(2.50, 1.55, 0.10),
			Vector3(0.0, cabin_y + 0.45, wall_side * 1.22),
			wood,
			Vector3.ZERO,
			false,
			"WatchtowerWindBreakWall"
		)
		box_piece(
			root,
			Vector3(0.10, 1.55, 2.50),
			Vector3(wall_side * 1.22, cabin_y + 0.45, 0.0),
			wood,
			Vector3.ZERO,
			false,
			"WatchtowerSideWall"
		)
	box_piece(
		root,
		Vector3(3.10, 0.18, 3.10),
		Vector3(0.0, cabin_y + 1.36, 0.0),
		dark,
		Vector3.ZERO,
		false,
		"WatchtowerRainRoof"
	)
	for rail_index: int in range(2):
		var rail_y: float = cabin_y - 0.05 - float(rail_index) * 0.42
		for wall_side: float in [-1.0, 1.0]:
			_add_tube_between(
				root,
				Vector3(-1.24, rail_y, wall_side * 1.24),
				Vector3(1.24, rail_y, wall_side * 1.24),
				0.030,
				steel
			)
	var ladder: Node3D = make_service_ladder(cabin_y - 0.30)
	ladder.position = Vector3(0.0, 0.0, 1.30)
	root.add_child(ladder)
	# Mounted flood lamp head aimed down into the yard.
	box_piece(
		root,
		Vector3(0.50, 0.30, 0.28),
		Vector3(1.35, cabin_y + 1.05, 1.35),
		dark,
		Vector3(0.45, -0.78, 0.0),
		false,
		"WatchtowerFloodLampHousing"
	)
	combine_mesh_children(root)
	return root


static func make_transformer_substation() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "YardTransformerSubstation_OnConcretePad"
	var concrete: Material = Materials.cracked_concrete()
	var steel: Material = Materials.dark_steel()
	var radiator: Material = Materials.rusted_metal()
	box_piece(
		root,
		Vector3(4.40, 0.34, 3.40),
		Vector3(0.0, 0.17, 0.0),
		concrete,
		Vector3.ZERO,
		true,
		"SubstationConcretePlinth"
	)
	box_piece(
		root,
		Vector3(2.60, 1.95, 1.90),
		Vector3(0.0, 1.30, 0.0),
		steel,
		Vector3.ZERO,
		true,
		"OilFilledTransformerTank"
	)
	for fin_index: int in range(9):
		box_piece(
			root,
			Vector3(0.07, 1.60, 0.30),
			Vector3(-1.36 - 0.05, 1.30, -0.72 + float(fin_index) * 0.18),
			radiator,
			Vector3.ZERO,
			false,
			"TransformerCoolingFin"
		)
		box_piece(
			root,
			Vector3(0.07, 1.60, 0.30),
			Vector3(1.36 + 0.05, 1.30, -0.72 + float(fin_index) * 0.18),
			radiator,
			Vector3.ZERO,
			false,
			"TransformerCoolingFin"
		)
	for bushing_index: int in range(3):
		var bushing_x: float = -0.80 + float(bushing_index) * 0.80
		var bushing: MeshInstance3D = MeshInstance3D.new()
		bushing.name = "PorcelainHighVoltageBushing"
		bushing.mesh = _cylinder_mesh(0.12, 0.75, 12)
		bushing.material_override = Materials.chipped_paint()
		bushing.position = Vector3(bushing_x, 2.65, 0.0)
		root.add_child(bushing)
		_add_tube_between(
			root,
			Vector3(bushing_x, 3.00, 0.0),
			Vector3(bushing_x - 1.8, 3.60, -1.4),
			0.030,
			radiator
		)
	box_piece(
		root,
		Vector3(0.55, 0.75, 0.06),
		Vector3(0.85, 1.55, 0.98),
		Materials.warning_paint(),
		Vector3.ZERO,
		false,
		"HighVoltageWarningPlate"
	)
	# Perimeter protection bars around the pad.
	for guard_x: float in [-2.0, 2.0]:
		_add_tube_between(
			root, Vector3(guard_x, 0.34, -1.55), Vector3(guard_x, 1.30, -1.55), 0.04, radiator
		)
		_add_tube_between(
			root, Vector3(guard_x, 0.34, 1.55), Vector3(guard_x, 1.30, 1.55), 0.04, radiator
		)
		_add_tube_between(
			root, Vector3(guard_x, 1.30, -1.55), Vector3(guard_x, 1.30, 1.55), 0.04, radiator
		)
	combine_mesh_children(root)
	return root


static func make_dumpster() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "TippedWasteSkip_DentedSteel"
	var body: Material = Materials.chipped_paint()
	var dark: Material = Materials.dark_steel()
	box_piece(
		root,
		Vector3(1.95, 1.15, 1.30),
		Vector3(0.0, 0.72, 0.0),
		body,
		Vector3.ZERO,
		true,
		"SkipTaperedBody"
	)
	box_piece(
		root,
		Vector3(2.02, 0.12, 1.36),
		Vector3(0.0, 1.34, 0.0),
		dark,
		Vector3(0.0, 0.0, 0.05),
		false,
		"PartOpenSkipLid"
	)
	for side: float in [-1.0, 1.0]:
		box_piece(
			root,
			Vector3(1.90, 0.10, 0.10),
			Vector3(0.0, 0.45, side * 0.66),
			dark,
			Vector3.ZERO,
			false,
			"SkipSideRib"
		)
	for wheel_x: float in [-0.72, 0.72]:
		for wheel_z: float in [-0.50, 0.50]:
			var wheel: MeshInstance3D = MeshInstance3D.new()
			wheel.name = "SkipCastoredWheel"
			wheel.mesh = _cylinder_mesh(0.11, 0.09, 10)
			wheel.material_override = Materials.rubber()
			wheel.position = Vector3(wheel_x, 0.11, wheel_z)
			wheel.rotation.x = PI * 0.5
			root.add_child(wheel)
	_add_box_collider(
		root, Vector3(2.05, 1.45, 1.40), Vector3(0.0, 0.72, 0.0), "DumpsterBlockingCollision"
	)
	combine_mesh_children(root)
	return root


static func make_concrete_barrier(length: float = 2.40) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "JerseyConcreteBarricade_Scuffed"
	var concrete: Material = Materials.cracked_concrete()
	box_piece(
		root,
		Vector3(length, 0.34, 0.78),
		Vector3(0.0, 0.17, 0.0),
		concrete,
		Vector3.ZERO,
		true,
		"BarrierWideFoot"
	)
	box_piece(
		root,
		Vector3(length, 0.62, 0.44),
		Vector3(0.0, 0.62, 0.0),
		concrete,
		Vector3.ZERO,
		true,
		"BarrierSlopedBody"
	)
	box_piece(
		root,
		Vector3(length, 0.22, 0.30),
		Vector3(0.0, 1.03, 0.0),
		concrete,
		Vector3.ZERO,
		false,
		"BarrierCrown"
	)
	combine_mesh_children(root)
	return root


static func make_street_floodlight(pole_height: float = 7.20) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "YardFloodlightPole_SodiumHead"
	var steel: Material = Materials.rusted_metal()
	var dark: Material = Materials.dark_steel()
	var base: MeshInstance3D = MeshInstance3D.new()
	base.name = "FloodPoleConcreteBase"
	base.mesh = _cylinder_mesh(0.34, 0.42, 14)
	base.material_override = Materials.cracked_concrete()
	base.position = Vector3(0.0, 0.21, 0.0)
	root.add_child(base)
	_add_tube_between(root, Vector3(0.0, 0.40, 0.0), Vector3(0.0, pole_height, 0.0), 0.10, steel)
	_add_tube_between(
		root, Vector3(0.0, pole_height, 0.0), Vector3(1.15, pole_height + 0.35, 0.0), 0.075, steel
	)
	box_piece(
		root,
		Vector3(0.78, 0.26, 0.46),
		Vector3(1.30, pole_height + 0.30, 0.0),
		dark,
		Vector3(0.0, 0.0, -0.30),
		false,
		"FloodlightRectangularHead"
	)
	var lens: StandardMaterial3D = StandardMaterial3D.new()
	lens.resource_name = "SodiumFloodLens"
	lens.albedo_color = Color(0.95, 0.86, 0.62, 1.0)
	lens.emission_enabled = true
	lens.emission = Color(1.0, 0.84, 0.55, 1.0)
	lens.emission_energy_multiplier = 1.8
	box_piece(
		root,
		Vector3(0.70, 0.05, 0.40),
		Vector3(1.36, pole_height + 0.16, 0.0),
		lens,
		Vector3(0.0, 0.0, -0.30),
		false,
		"FloodlightEmittingLensFace"
	)
	combine_mesh_children(root)
	return root


static func make_barbed_wire_run(start: Vector3, end: Vector3, coil_radius: float = 0.16) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "BarbedWireCoilRun"
	var wire: Material = Materials.rusted_metal()
	var axis: Vector3 = end - start
	var length: float = axis.length()
	if length < 0.05:
		return root
	var direction: Vector3 = axis / length
	var side: Vector3 = direction.cross(Vector3.UP)
	if side.length_squared() < 0.0001:
		side = Vector3.RIGHT
	side = side.normalized()
	var helix_points: PackedVector3Array = PackedVector3Array()
	var coil_count: int = maxi(3, int(length / 0.34))
	var sample_count: int = coil_count * 8
	for sample_index: int in range(sample_count + 1):
		var t: float = float(sample_index) / float(sample_count)
		var angle: float = TAU * float(coil_count) * t
		var center: Vector3 = start + direction * (length * t)
		helix_points.append(
			center + Vector3.UP * (cos(angle) * coil_radius) + side * (sin(angle) * coil_radius)
		)
	_add_tube_mesh(root, helix_points, 0.014, wire, 5, false)
	_add_tube_mesh(
		root,
		PackedVector3Array([start + Vector3.UP * coil_radius, end + Vector3.UP * coil_radius]),
		0.012,
		wire,
		5,
		false
	)
	return root


static func make_catwalk(
	length: float = 21.0, width: float = 2.20, hanger_height: float = 2.50
) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "SuspendedSteelCatwalk_OverTheAtriumVoid"
	var steel: Material = Materials.rusted_metal()
	var dark: Material = Materials.dark_steel()
	# Deck runs along local X with its walkable top at local Y = 0.
	box_piece(
		root,
		Vector3(length, 0.14, width),
		Vector3(0.0, -0.07, 0.0),
		dark,
		Vector3.ZERO,
		true,
		"CatwalkSteelGratingDeck"
	)
	var slat_count: int = int(length / 0.55)
	for slat_index: int in range(slat_count + 1):
		var slat_x: float = -length * 0.5 + float(slat_index) * length / float(slat_count)
		box_piece(
			root,
			Vector3(0.06, 0.05, width - 0.10),
			Vector3(slat_x, -0.14, 0.0),
			steel,
			Vector3.ZERO,
			false,
			"CatwalkTransverseGratingBar"
		)
	for side: float in [-1.0, 1.0]:
		for rail_height: float in [0.52, 1.02]:
			_add_tube_between(
				root,
				Vector3(-length * 0.5, rail_height, side * (width * 0.5 - 0.03)),
				Vector3(length * 0.5, rail_height, side * (width * 0.5 - 0.03)),
				0.030 if rail_height > 0.8 else 0.022,
				steel
			)
		var post_count: int = int(length / 2.6)
		for post_index: int in range(post_count + 1):
			var post_x: float = -length * 0.5 + float(post_index) * length / float(post_count)
			_add_tube_between(
				root,
				Vector3(post_x, -0.10, side * (width * 0.5 - 0.03)),
				Vector3(post_x, 1.06, side * (width * 0.5 - 0.03)),
				0.026,
				steel
			)
	# Suspension rods rise from the rail heads to the roof slab above.
	for hanger_x: float in [-length * 0.44, length * 0.44]:
		for side: float in [-1.0, 1.0]:
			_add_tube_between(
				root,
				Vector3(hanger_x, 1.02, side * (width * 0.5 - 0.03)),
				Vector3(hanger_x, 1.02 + hanger_height, side * (width * 0.5 - 0.03)),
				0.034,
				steel
			)
			box_piece(
				root,
				Vector3(0.20, 0.05, 0.20),
				Vector3(hanger_x, 1.02 + hanger_height, side * (width * 0.5 - 0.03)),
				dark,
				Vector3.ZERO,
				false,
				"CatwalkCeilingAnchorPlate"
			)
	combine_mesh_children(root)
	return root


static func make_scatter_field(
	kind: String, count: int, seed_value: int, area: Vector2
) -> MultiMeshInstance3D:
	var root: MultiMeshInstance3D = MultiMeshInstance3D.new()
	root.name = "MultiMicroDetail_%s_x%d" % [kind, count]
	root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if count <= 0:
		return root
	var mesh: ArrayMesh
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	match kind:
		"pill":
			mesh = _scatter_mesh_cache_entry("scatter_pill", _cylinder_mesh(0.014, 0.052, 8))
			material.resource_name = "LoosePsychotropicTablets"
			material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
			material.roughness = 0.55
		"bottle":
			mesh = _scatter_mesh_cache_entry("scatter_bottle", _cylinder_mesh(0.024, 0.085, 10))
			material.resource_name = "SpilledPillBottles"
			material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
			material.roughness = 0.38
		"paper":
			mesh = _scatter_mesh_cache_entry("scatter_paper", _box_mesh(Vector3(0.21, 0.004, 0.29)))
			material.resource_name = "WindScatteredChartPages"
			material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
			material.roughness = 0.97
		"shard":
			mesh = _scatter_mesh_cache_entry("scatter_shard", _box_mesh(Vector3(0.07, 0.005, 0.10)))
			material.resource_name = "AmpouleAndWindowGlassShards"
			material.albedo_color = Color(0.62, 0.76, 0.74, 1.0)
			material.roughness = 0.12
			material.metallic = 0.10
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.albedo_color = Color(0.62, 0.76, 0.74, 0.72)
		"butt":
			mesh = _scatter_mesh_cache_entry("scatter_butt", _cylinder_mesh(0.008, 0.078, 6))
			material.resource_name = "DiscardedCigaretteButts"
			material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
			material.roughness = 0.92
		"bandage":
			mesh = _scatter_mesh_cache_entry(
				"scatter_bandage", _box_mesh(Vector3(0.17, 0.014, 0.08))
			)
			material.resource_name = "UnrolledBandageStrips"
			material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
			material.roughness = 0.95
		"jar":
			mesh = _scatter_mesh_cache_entry("scatter_jar", _cylinder_mesh(0.048, 0.12, 12))
			material.resource_name = "SpecimenJarGlass"
			material.albedo_color = Color(0.70, 0.66, 0.48, 1.0)
			material.roughness = 0.20
		_:
			mesh = _scatter_mesh_cache_entry("scatter_pill", _cylinder_mesh(0.014, 0.052, 8))
			material.resource_name = "GenericLooseDebris"
			material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = count
	material.vertex_color_use_as_albedo = true
	root.material_override = material
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var tint_palette: Array[Color] = [
		Color(0.94, 0.93, 0.88),
		Color(0.86, 0.62, 0.55),
		Color(0.62, 0.74, 0.86),
		Color(0.92, 0.84, 0.58),
		Color(0.72, 0.84, 0.66),
	]
	var base_y: float = 0.010
	for instance_index: int in range(count):
		var x_position: float = rng.randf_range(-area.x * 0.5, area.x * 0.5)
		var z_position: float = rng.randf_range(-area.y * 0.5, area.y * 0.5)
		var yaw: float = rng.randf_range(-PI, PI)
		var lie_flat: bool = kind != "bottle" and kind != "jar"
		var pitch: float = PI * 0.5 if lie_flat else 0.0
		var scale_value: float = rng.randf_range(0.75, 1.35)
		var transform: Transform3D = Transform3D()
		transform.basis = Basis.from_euler(Vector3(pitch, yaw, rng.randf_range(-0.3, 0.3)))
		transform.basis = transform.basis.scaled(Vector3.ONE * scale_value)
		transform.origin = Vector3(x_position, base_y, z_position)
		multimesh.set_instance_transform(instance_index, transform)
		var tint: Color = tint_palette[instance_index % tint_palette.size()]
		tint = tint.lerp(Color(1.0, 1.0, 1.0), rng.randf_range(0.0, 0.45))
		multimesh.set_instance_color(instance_index, tint)
	root.multimesh = multimesh
	return root


static func _scatter_mesh_cache_entry(key: String, mesh: ArrayMesh) -> ArrayMesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	_mesh_cache[key] = mesh
	return mesh


static func box_mesh(size: Vector3) -> ArrayMesh:
	return _box_mesh(size)


static func make_screen(width: float, height: float, stand_height: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "VitalsMonitorOnStand"
	var dark: Material = Materials.dark_steel()
	var glow: Material = Materials.terminal_glow()
	box_piece(
		root,
		Vector3(width, height, 0.09),
		Vector3(0.0, stand_height + height * 0.5, 0.0),
		dark,
		Vector3.ZERO,
		false,
		"MonitorShell"
	)
	box_piece(
		root,
		Vector3(width - 0.10, height - 0.10, 0.03),
		Vector3(0.0, stand_height + height * 0.5, -0.05),
		glow,
		Vector3.ZERO,
		false,
		"LuminousReadoutScreen"
	)
	box_piece(
		root,
		Vector3(0.07, stand_height, 0.07),
		Vector3(0.0, stand_height * 0.5, 0.0),
		dark,
		Vector3.ZERO,
		true,
		"MonitorStandPost"
	)
	box_piece(
		root,
		Vector3(0.46, 0.05, 0.36),
		Vector3(0.0, 0.025, 0.0),
		dark,
		Vector3.ZERO,
		false,
		"MonitorStandBase"
	)
	combine_mesh_children(root)
	return root


static func make_keyboard() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "MechanicalIntakeKeyboard"
	var case_material: Material = Materials.dark_steel()
	var key_material: Material = Materials.chipped_paint()
	box_piece(
		root,
		Vector3(0.44, 0.035, 0.16),
		Vector3(0.0, 0.018, 0.0),
		case_material,
		Vector3.ZERO,
		false,
		"KeyboardCase"
	)
	for key_row: int in range(4):
		for key_column: int in range(12):
			box_piece(
				root,
				Vector3(0.027, 0.016, 0.027),
				Vector3(
					-0.196 + float(key_column) * 0.0355, 0.042, -0.052 + float(key_row) * 0.0345
				),
				key_material,
				Vector3.ZERO,
				false,
				"Keycap"
			)
	combine_mesh_children(root)
	return root


static func make_folder_stack(count: int) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "StackOfPatientTransferFolders"
	var paper: Material = Materials.aged_paper()
	var tab_colors: Array[Color] = [
		Color(0.72, 0.66, 0.52), Color(0.58, 0.66, 0.60), Color(0.70, 0.56, 0.50)
	]
	for folder_index: int in range(maxi(count, 1)):
		var offset: float = float(folder_index) * 0.019
		box_piece(
			root,
			Vector3(0.30, 0.016, 0.23),
			Vector3(
				sin(float(folder_index) * 2.1) * 0.02,
				0.008 + offset,
				cos(float(folder_index) * 1.7) * 0.02
			),
			paper,
			Vector3(0.0, sin(float(folder_index) * 1.3) * 0.16, 0.0),
			false,
			"ManilaTransferFolder"
		)
		box_piece(
			root,
			Vector3(0.09, 0.006, 0.05),
			Vector3(0.10, 0.019 + offset, -0.07),
			_color_mat(tab_colors[folder_index % tab_colors.size()]),
			Vector3.ZERO,
			false,
			"FolderIndexTab"
		)
	combine_mesh_children(root)
	return root


static func make_desk_phone() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "MoldedPlasticDeskTelephone"
	var shell: Material = Materials.dark_steel()
	box_piece(
		root,
		Vector3(0.24, 0.07, 0.19),
		Vector3(0.0, 0.035, 0.0),
		shell,
		Vector3.ZERO,
		false,
		"PhoneBase"
	)
	box_piece(
		root,
		Vector3(0.25, 0.05, 0.075),
		Vector3(0.0, 0.095, -0.045),
		shell,
		Vector3.ZERO,
		false,
		"PhoneHandset"
	)
	for key_index: int in range(12):
		box_piece(
			root,
			Vector3(0.022, 0.012, 0.022),
			Vector3(
				-0.055 + float(key_index % 3) * 0.055, 0.074, 0.005 + float(key_index / 3) * 0.032
			),
			Materials.chipped_paint(),
			Vector3.ZERO,
			false,
			"RotaryPadKey"
		)
	combine_mesh_children(root)
	return root


static func make_shelving_unit(height: float, depth: float, shelves: int, bottles: bool) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "GreyMetalShelvingUnit"
	var steel: Material = Materials.dark_steel()
	var shelf_material: Material = Materials.brushed_steel()
	var width: float = 1.6
	for post_offset: float in [-width * 0.5 + 0.05, width * 0.5 - 0.05]:
		for side_offset: float in [-depth * 0.5 + 0.05, depth * 0.5 - 0.05]:
			box_piece(
				root,
				Vector3(0.05, height, 0.05),
				Vector3(post_offset, height * 0.5, side_offset),
				steel,
				Vector3.ZERO,
				true,
				"ShelfUprightPost"
			)
	for shelf_index: int in range(maxi(shelves, 1)):
		var shelf_y: float = (
			0.12
			+ (
				float(shelf_index)
				* ((height - 0.24) / float(maxi(shelves - 1, 1)) if shelves > 1 else 0.0)
			)
		)
		box_piece(
			root,
			Vector3(width, 0.035, depth),
			Vector3(0.0, shelf_y, 0.0),
			shelf_material,
			Vector3.ZERO,
			false,
			"SteelShelfPanel"
		)
		if bottles and shelf_index < shelves - 1:
			for bottle_index: int in range(6):
				var bottle_x: float = -width * 0.5 + 0.22 + float(bottle_index) * 0.24
				box_piece(
					root,
					Vector3(0.07, 0.16, 0.07),
					Vector3(bottle_x, shelf_y + 0.10, -depth * 0.15),
					Materials.dirty_glass(),
					Vector3.ZERO,
					false,
					"ShelfMedicineBottle"
				)
	combine_mesh_children(root)
	return root


static func make_filing_cabinet(drawers: int) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "SteelFourDrawerFilingCabinet"
	var body: Material = Materials.chipped_paint()
	var pull: Material = Materials.dark_steel()
	var width: float = 0.46
	var depth: float = 0.62
	var height: float = 1.32
	box_piece(
		root,
		Vector3(width, height, depth),
		Vector3(0.0, height * 0.5, 0.0),
		body,
		Vector3.ZERO,
		true,
		"FilingCabinetCarcass"
	)
	var drawer_count: int = maxi(drawers, 1)
	for drawer_index: int in range(drawer_count):
		var drawer_y: float = 0.18 + float(drawer_index) * ((height - 0.30) / float(drawer_count))
		box_piece(
			root,
			Vector3(width - 0.05, 0.26, 0.03),
			Vector3(0.0, drawer_y, -depth * 0.5 - 0.012),
			body,
			Vector3.ZERO,
			false,
			"FilingDrawerFront"
		)
		box_piece(
			root,
			Vector3(0.16, 0.03, 0.03),
			Vector3(0.0, drawer_y, -depth * 0.5 - 0.035),
			pull,
			Vector3.ZERO,
			false,
			"DrawerPullHandle"
		)
	combine_mesh_children(root)
	return root


static func make_filing_cabinet_tower(
	drawers: int, width: float, depth: float, height: float, body_material: Material, tilted: bool
) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "TallFilingCabinetTower"
	var pull: Material = Materials.dark_steel()
	box_piece(
		root,
		Vector3(width, height, depth),
		Vector3(0.0, height * 0.5, 0.0),
		body_material,
		Vector3.ZERO,
		true,
		"TowerCarcass"
	)
	var drawer_count: int = maxi(drawers, 1)
	for drawer_index: int in range(drawer_count):
		var drawer_y: float = 0.14 + float(drawer_index) * ((height - 0.26) / float(drawer_count))
		box_piece(
			root,
			Vector3(width - 0.04, (height - 0.26) / float(drawer_count) - 0.03, 0.03),
			Vector3(0.0, drawer_y, -depth * 0.5 - 0.014),
			body_material,
			Vector3.ZERO,
			false,
			"TowerDrawerFront"
		)
		box_piece(
			root,
			Vector3(width * 0.45, 0.025, 0.03),
			Vector3(0.0, drawer_y, -depth * 0.5 - 0.036),
			pull,
			Vector3.ZERO,
			false,
			"TowerDrawerPull"
		)
	if tilted:
		root.rotation.z = PI * 0.5
	combine_mesh_children(root)
	return root


static func make_wall_decal(size: Vector2, kind: int, seed_value: int) -> MeshInstance3D:
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = size
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = Materials.grime_decal_texture()
	material.uv1_scale = Vector3(1.0, 1.0, 1.0)
	material.roughness = 1.0
	var palette: Array[Color] = [
		Color(0.24, 0.27, 0.25, 0.55),
		Color(0.31, 0.24, 0.19, 0.50),
		Color(0.42, 0.13, 0.11, 0.62),
		Color(0.22, 0.30, 0.27, 0.48),
		Color(0.16, 0.17, 0.18, 0.58),
		Color(0.45, 0.33, 0.24, 0.46),
		Color(0.36, 0.18, 0.14, 0.54)
	]
	material.albedo_color = palette[kind % palette.size()]
	material.uv1_scale = Vector3(
		1.0 + float(seed_value % 3) * 0.37, 1.0 + float(seed_value % 5) * 0.21, 1.0
	)
	material.uv1_offset = Vector3(float(seed_value % 7) * 0.13, float(seed_value % 11) * 0.09, 0.0)
	mesh.material = material
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "WallGrimeDecalKind%d" % [kind % palette.size()]
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


static func make_floor_decal(size: Vector2, kind: int, seed_value: int) -> MeshInstance3D:
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = size
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = Materials.grime_decal_texture()
	material.roughness = 0.9
	var palette: Array[Color] = [
		Color(0.34, 0.07, 0.06, 0.66),
		Color(0.44, 0.40, 0.30, 0.50),
		Color(0.16, 0.18, 0.20, 0.55),
		Color(0.52, 0.47, 0.36, 0.44),
		Color(0.25, 0.32, 0.30, 0.50),
		Color(0.40, 0.16, 0.12, 0.60),
		Color(0.30, 0.27, 0.22, 0.52),
		Color(0.46, 0.42, 0.34, 0.42),
		Color(0.20, 0.24, 0.26, 0.54)
	]
	material.albedo_color = palette[kind % palette.size()]
	material.uv1_scale = Vector3(
		1.0 + float(seed_value % 4) * 0.29, 1.0 + float(seed_value % 3) * 0.41, 1.0
	)
	material.uv1_offset = Vector3(float(seed_value % 5) * 0.17, float(seed_value % 13) * 0.07, 0.0)
	mesh.material = material
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "FloorSpillDecalKind%d" % [kind % palette.size()]
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


static func make_graffiti_quad(
	text: String, width: float, height: float, seed_value: int, mirror: bool
) -> MeshInstance3D:
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = Vector2(width, height)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = Materials.graffiti_decal_texture(text, seed_value, mirror)
	material.roughness = 0.92
	material.metallic = 0.0
	mesh.material = material
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "AerosolSprayStencil_%s" % [text]
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


static func make_liquid_puddle(radius_x: float, radius_z: float) -> MeshInstance3D:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring_count: int = 14
	var segment_count: int = 22
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(radius_x * 1000.0 + radius_z * 77.0) + 17
	var jitter: Array[float] = []
	for index: int in range(segment_count + 1):
		jitter.append(rng.randf_range(0.80, 1.12))
	var center: Vector3 = Vector3(0.0, 0.0, 0.0)
	for ring: int in range(ring_count):
		var inner: float = float(ring) / float(ring_count)
		var outer: float = float(ring + 1) / float(ring_count)
		for segment: int in range(segment_count):
			var angle_a: float = TAU * float(segment) / float(segment_count)
			var angle_b: float = TAU * float(segment + 1) / float(segment_count)
			var wobble_a: float = jitter[segment]
			var wobble_b: float = jitter[segment + 1]
			var inner_point: Vector3 = Vector3(
				cos(angle_a) * radius_x * inner * wobble_a,
				0.0,
				sin(angle_a) * radius_z * inner * wobble_a
			)
			var outer_point_a: Vector3 = Vector3(
				cos(angle_a) * radius_x * outer * wobble_a,
				0.0,
				sin(angle_a) * radius_z * outer * wobble_a
			)
			var outer_point_b: Vector3 = Vector3(
				cos(angle_b) * radius_x * outer * wobble_b,
				0.0,
				sin(angle_b) * radius_z * outer * wobble_b
			)
			if ring == 0:
				_add_triangle(tool, center, outer_point_a, outer_point_b, Vector3.UP)
			else:
				_add_quad(
					tool,
					inner_point,
					Vector3(
						cos(angle_b) * radius_x * inner * wobble_b,
						0.0,
						sin(angle_b) * radius_z * inner * wobble_b
					),
					outer_point_b,
					outer_point_a,
					Vector3.UP
				)
	var mesh: ArrayMesh = tool.commit()
	var material: StandardMaterial3D = Materials.mirror_glass()
	material.albedo_color = Color(0.11, 0.14, 0.16, 0.90)
	material.metallic = 0.55
	material.roughness = 0.28
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, material)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "MirrorBlackRainPuddle"
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


static func make_ceiling_fixture(length: float, depth: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "FlushFluorescentCeilingFixture"
	var housing: MeshInstance3D = MeshInstance3D.new()
	housing.name = "Housing"
	housing.mesh = _box_mesh(Vector3(length, 0.11, depth))
	housing.material_override = Materials.dark_steel()
	housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	housing.position = Vector3(0.0, -0.055, 0.0)
	root.add_child(housing)
	var tube: MeshInstance3D = MeshInstance3D.new()
	tube.name = "Tube"
	tube.mesh = _box_mesh(Vector3(length - 0.16, 0.05, depth - 0.10))
	tube.material_override = Materials.fluorescent_tube()
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tube.position = Vector3(0.0, -0.115, 0.0)
	root.add_child(tube)
	return root


static func make_wall_fixture(width: float, height: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "EmergencyWallLightFixture"
	var housing: MeshInstance3D = MeshInstance3D.new()
	housing.name = "Housing"
	housing.mesh = _box_mesh(Vector3(width, height, 0.10))
	housing.material_override = Materials.dark_steel()
	housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	housing.position = Vector3(0.0, 0.0, 0.05)
	root.add_child(housing)
	var lens: MeshInstance3D = MeshInstance3D.new()
	lens.name = "Tube"
	lens.mesh = _box_mesh(Vector3(width - 0.10, height - 0.08, 0.03))
	lens.material_override = Materials.emergency_glow()
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lens.position = Vector3(0.0, 0.0, 0.115)
	root.add_child(lens)
	return root


static func make_iv_bottle() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "HangingIntravenousSalineBottle"
	var glass: Material = Materials.dirty_glass()
	var body: MeshInstance3D = MeshInstance3D.new()
	body.name = "SalineBottleBody"
	body.mesh = _cylinder_mesh(0.055, 0.17, 12)
	body.material_override = glass
	body.position = Vector3(0.0, 0.0, 0.0)
	root.add_child(body)
	var fluid: MeshInstance3D = MeshInstance3D.new()
	fluid.name = "SalineFluid"
	fluid.mesh = _cylinder_mesh(0.046, 0.10, 12)
	var fluid_material: Material = Materials.chemical_fluid()
	fluid.material_override = fluid_material
	fluid.position = Vector3(0.0, -0.02, 0.0)
	root.add_child(fluid)
	var hook: MeshInstance3D = MeshInstance3D.new()
	hook.name = "BottleHanger"
	hook.mesh = _box_mesh(Vector3(0.02, 0.12, 0.02))
	hook.material_override = Materials.brushed_steel()
	hook.position = Vector3(0.0, 0.14, 0.0)
	root.add_child(hook)
	return root


static func make_pressure_gauge() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "BrassSteamPressureGauge"
	var case: MeshInstance3D = MeshInstance3D.new()
	case.name = "GaugeCase"
	case.mesh = _cylinder_mesh(0.11, 0.06, 16)
	case.material_override = Materials.dark_steel()
	case.rotation.x = PI * 0.5
	root.add_child(case)
	var dial: MeshInstance3D = MeshInstance3D.new()
	dial.name = "GaugeDial"
	dial.mesh = _cylinder_mesh(0.095, 0.012, 16)
	dial.material_override = Materials.chipped_paint()
	dial.rotation.x = PI * 0.5
	dial.position = Vector3(0.0, 0.0, -0.032)
	root.add_child(dial)
	var needle: MeshInstance3D = MeshInstance3D.new()
	needle.name = "GaugeNeedle"
	needle.mesh = _box_mesh(Vector3(0.014, 0.07, 0.008))
	needle.material_override = Materials.dark_steel()
	needle.position = Vector3(0.0, 0.02, -0.042)
	needle.rotation.z = 0.9
	root.add_child(needle)
	var stem: MeshInstance3D = MeshInstance3D.new()
	stem.name = "GaugeStem"
	stem.mesh = _cylinder_mesh(0.022, 0.10, 8)
	stem.material_override = Materials.brushed_steel()
	stem.position = Vector3(0.0, -0.15, 0.0)
	root.add_child(stem)
	return root


static func make_supply_stack(columns: int, rows: int) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "StackedFieldSupplyCartons"
	var crate_material: Material = Materials.old_wood()
	var band_material: Material = Materials.rusted_metal()
	var col_count: int = maxi(columns, 1)
	var row_count: int = maxi(rows, 1)
	for column: int in range(col_count):
		for row: int in range(row_count):
			var box_size: Vector3 = Vector3(0.42, 0.30, 0.34)
			box_piece(
				root,
				box_size,
				Vector3(
					float(column) * 0.45 - float(col_count) * 0.225,
					0.15 + float(row) * 0.31,
					sin(float(column + row)) * 0.03
				),
				crate_material,
				Vector3(0.0, sin(float(column * 3 + row)) * 0.10, 0.0),
				true,
				"SupplyCarton"
			)
			box_piece(
				root,
				Vector3(0.43, 0.03, 0.35),
				Vector3(
					float(column) * 0.45 - float(col_count) * 0.225,
					0.15 + float(row) * 0.31,
					sin(float(column + row)) * 0.03
				),
				band_material,
				Vector3.ZERO,
				false,
				"CartonStrappingBand"
			)
	combine_mesh_children(root)
	return root


static func make_open_hv_cabinet() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "OpenHighVoltageSwitchCabinet"
	var shell: Material = Materials.dark_steel()
	var inside: Material = Materials.charred_material()
	var copper: Material = Materials.rusted_metal()
	var width: float = 1.15
	var height: float = 1.95
	var depth: float = 0.55
	box_piece(
		root,
		Vector3(width, height, depth),
		Vector3(0.0, height * 0.5, 0.0),
		shell,
		Vector3.ZERO,
		true,
		"HvCabinetCarcass"
	)
	box_piece(
		root,
		Vector3(width - 0.14, height - 0.20, 0.05),
		Vector3(0.0, height * 0.5, -depth * 0.5 - 0.02),
		inside,
		Vector3.ZERO,
		false,
		"CharredCabinetInterior"
	)
	box_piece(
		root,
		Vector3(width - 0.10, height - 0.16, 0.04),
		Vector3(-width * 0.5 - 0.24, height * 0.5, -depth * 0.5 - 0.30),
		shell,
		Vector3(0.0, 0.85, 0.0),
		false,
		"CabinetDoorBlownOpen"
	)
	for busbar_index: int in range(3):
		box_piece(
			root,
			Vector3(0.05, height - 0.5, 0.05),
			Vector3(-0.30 + float(busbar_index) * 0.30, height * 0.52, -depth * 0.5 + 0.10),
			copper,
			Vector3.ZERO,
			false,
			"CopperBusbar"
		)
	for breaker_index: int in range(4):
		box_piece(
			root,
			Vector3(0.16, 0.22, 0.12),
			Vector3(-0.36 + float(breaker_index) * 0.24, height - 0.42, -depth * 0.5 + 0.06),
			Materials.chipped_paint(),
			Vector3(0.0, 0.0, sin(float(breaker_index)) * 0.35),
			false,
			"SnappedBreakerSwitch"
		)
	combine_mesh_children(root)
	return root


static func make_lab_bench(length: float, depth: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "ChemicalResistantLaboratoryBench"
	var top: Material = Materials.dark_steel()
	var frame: Material = Materials.brushed_steel()
	box_piece(
		root,
		Vector3(length, 0.06, depth),
		Vector3(0.0, 0.88, 0.0),
		top,
		Vector3.ZERO,
		true,
		"LabBenchWorktop"
	)
	for leg_offset_x: float in [-length * 0.5 + 0.12, length * 0.5 - 0.12]:
		for leg_offset_z: float in [-depth * 0.5 + 0.10, depth * 0.5 - 0.10]:
			box_piece(
				root,
				Vector3(0.06, 0.85, 0.06),
				Vector3(leg_offset_x, 0.425, leg_offset_z),
				frame,
				Vector3.ZERO,
				true,
				"LabBenchLeg"
			)
	box_piece(
		root,
		Vector3(length - 0.2, 0.04, depth - 0.2),
		Vector3(0.0, 0.30, 0.0),
		frame,
		Vector3.ZERO,
		false,
		"LabBenchLowerShelf"
	)
	box_piece(
		root,
		Vector3(length - 0.3, 0.5, 0.04),
		Vector3(0.0, 0.60, depth * 0.5 - 0.04),
		Materials.chipped_paint(),
		Vector3.ZERO,
		false,
		"LabBenchBacksplash"
	)
	combine_mesh_children(root)
	return root


static func make_pill_blister(count: int) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "SealedPillBlisterPack"
	var foil: Material = Materials.brushed_steel()
	var pill_material: Material = Materials.chipped_paint()
	box_piece(
		root,
		Vector3(0.13, 0.012, 0.08),
		Vector3(0.0, 0.006, 0.0),
		foil,
		Vector3.ZERO,
		false,
		"BlisterFoilBacking"
	)
	for pill_index: int in range(maxi(count, 1)):
		var pill: MeshInstance3D = MeshInstance3D.new()
		pill.name = "BlisterPillBubble"
		pill.mesh = _cylinder_mesh(0.016, 0.014, 10)
		pill.material_override = pill_material
		pill.position = Vector3(
			-0.045 + float(pill_index % 3) * 0.045, 0.014, -0.018 + float(pill_index / 3) * 0.036
		)
		root.add_child(pill)
	combine_mesh_children(root)
	return root


static func make_med_bottle_row(count: int, seed_value: int) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "RowOfPharmacyMedicineBottles"
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var glass: Material = Materials.dirty_glass()
	var cap_palette: Array[Material] = [
		Materials.chipped_paint(), Materials.warning_paint(), Materials.dark_steel()
	]
	for bottle_index: int in range(maxi(count, 1)):
		var bottle_height: float = rng.randf_range(0.12, 0.20)
		var bottle: MeshInstance3D = MeshInstance3D.new()
		bottle.name = "MedicineBottle"
		bottle.mesh = _cylinder_mesh(0.032, bottle_height, 10)
		bottle.material_override = glass
		bottle.position = Vector3(
			float(bottle_index) * 0.085 - float(count) * 0.042,
			bottle_height * 0.5,
			rng.randf_range(-0.02, 0.02)
		)
		root.add_child(bottle)
		var cap: MeshInstance3D = MeshInstance3D.new()
		cap.name = "BottleCap"
		cap.mesh = _cylinder_mesh(0.030, 0.022, 10)
		cap.material_override = cap_palette[bottle_index % cap_palette.size()]
		cap.position = bottle.position + Vector3(0.0, bottle_height * 0.5 + 0.011, 0.0)
		root.add_child(cap)
	combine_mesh_children(root)
	return root


static func make_blanket_stack() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "FoldedWoolBlanketStack"
	var blanket_palette: Array[Material] = [
		Materials.medical_canvas(), Materials.hospital_wainscot(), Materials.medical_canvas()
	]
	for fold_index: int in range(4):
		box_piece(
			root,
			Vector3(0.62 - float(fold_index) * 0.03, 0.075, 0.44 - float(fold_index) * 0.02),
			Vector3(
				sin(float(fold_index) * 1.4) * 0.02,
				0.038 + float(fold_index) * 0.075,
				cos(float(fold_index) * 1.1) * 0.02
			),
			blanket_palette[fold_index % blanket_palette.size()],
			Vector3(0.0, sin(float(fold_index)) * 0.05, 0.0),
			false,
			"FoldedBlanket"
		)
	combine_mesh_children(root)
	return root


static func make_rubber_matting(width: float, length: float, studs: bool) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "StuddedBlackRubberSafetyMatting"
	var rubber: Material = Materials.rubber()
	box_piece(
		root,
		Vector3(width, 0.03, length),
		Vector3(0.0, 0.015, 0.0),
		rubber,
		Vector3.ZERO,
		false,
		"RubberMatBody"
	)
	if studs:
		var stud_step: float = 0.42
		var stud_columns: int = int(width / stud_step)
		var stud_rows: int = int(length / stud_step)
		for column: int in range(stud_columns):
			for row: int in range(stud_rows):
				box_piece(
					root,
					Vector3(0.10, 0.014, 0.10),
					Vector3(
						-width * 0.5 + 0.24 + float(column) * stud_step,
						0.037,
						-length * 0.5 + 0.24 + float(row) * stud_step
					),
					rubber,
					Vector3.ZERO,
					false,
					"RaisedGripStud"
				)
	combine_mesh_children(root)
	return root


static func make_pyramid_tent(
	length: float = 3.8,
	width: float = 2.8,
	height: float = 2.2,
	flap_open: bool = true,
	seed_value: int = 1
) -> Node3D:
	# Military A-frame canvas tent: a triangular prism with a ridge pole, closed
	# gables, a ground cloth and one laced entrance flap folded back on its poles.
	var root: Node3D = Node3D.new()
	root.name = "ClosedPyramidCanvasTent"
	var canvas: Material = Materials.medical_canvas()
	var steel: Material = Materials.rusted_metal()
	var dark: Material = Materials.dark_steel()
	var half_length: float = maxf(length, 2.0) * 0.5
	var half_width: float = maxf(width, 1.6) * 0.5
	var ridge_y: float = maxf(height, 1.7)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value

	var cloth: SurfaceTool = SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length_segments: int = 8
	for face_side: float in [-1.0, 1.0]:
		for segment: int in range(length_segments):
			var t0: float = float(segment) / float(length_segments)
			var t1: float = float(segment + 1) / float(length_segments)
			var x0: float = lerpf(-half_length, half_length, t0)
			var x1: float = lerpf(-half_length, half_length, t1)
			var sag0: float = 0.035 * sin(PI * t0)
			var sag1: float = 0.035 * sin(PI * t1)
			var ridge0: Vector3 = Vector3(x0, ridge_y - sag0, 0.0)
			var ridge1: Vector3 = Vector3(x1, ridge_y - sag1, 0.0)
			var eave0: Vector3 = Vector3(x0, 0.02, face_side * half_width)
			var eave1: Vector3 = Vector3(x1, 0.02, face_side * half_width)
			var normal: Vector3 = Vector3(0.0, 1.0, face_side * 0.55).normalized()
			if face_side > 0.0:
				_add_triangle(
					cloth,
					ridge0,
					eave1,
					ridge1,
					normal,
					Vector2(t0, 0.0),
					Vector2(t1, 1.0),
					Vector2(t1, 0.0)
				)
				_add_triangle(
					cloth,
					ridge0,
					eave0,
					eave1,
					normal,
					Vector2(t0, 0.0),
					Vector2(t0, 1.0),
					Vector2(t1, 1.0)
				)
			else:
				_add_triangle(
					cloth,
					ridge0,
					ridge1,
					eave1,
					normal,
					Vector2(t0, 0.0),
					Vector2(t1, 0.0),
					Vector2(t1, 1.0)
				)
				_add_triangle(
					cloth,
					ridge0,
					eave1,
					eave0,
					normal,
					Vector2(t0, 0.0),
					Vector2(t1, 1.0),
					Vector2(t0, 1.0)
				)
	var cloth_mesh: MeshInstance3D = MeshInstance3D.new()
	cloth_mesh.name = "TentCanvasSlopes"
	cloth_mesh.mesh = cloth.commit()
	cloth_mesh.material_override = canvas
	cloth_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cloth_mesh)

	for gable_side: float in [-1.0, 1.0]:
		var gable_x: float = gable_side * half_length
		var gable: SurfaceTool = SurfaceTool.new()
		gable.begin(Mesh.PRIMITIVE_TRIANGLES)
		var apex: Vector3 = Vector3(gable_x, ridge_y - 0.01, 0.0)
		var left: Vector3 = Vector3(gable_x, 0.02, -half_width)
		var right: Vector3 = Vector3(gable_x, 0.02, half_width)
		if gable_side > 0.0:
			_add_triangle(
				gable,
				apex,
				right,
				left,
				Vector3.RIGHT,
				Vector2(0.5, 1.0),
				Vector2(1.0, 0.0),
				Vector2(0.0, 0.0)
			)
		else:
			_add_triangle(
				gable,
				apex,
				left,
				right,
				Vector3.LEFT,
				Vector2(0.5, 1.0),
				Vector2(0.0, 0.0),
				Vector2(1.0, 0.0)
			)
		var gable_mesh: MeshInstance3D = MeshInstance3D.new()
		gable_mesh.name = "TentCanvasGable"
		gable_mesh.mesh = gable.commit()
		gable_mesh.material_override = canvas
		gable_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(gable_mesh)

	# Ridge pole, eave rails, corner stakes and guy ropes.
	_add_tube_between(
		root,
		Vector3(-half_length - 0.10, ridge_y, 0.0),
		Vector3(half_length + 0.10, ridge_y, 0.0),
		0.030,
		steel
	)
	for face_side: float in [-1.0, 1.0]:
		_add_tube_between(
			root,
			Vector3(-half_length - 0.06, 0.04, face_side * half_width),
			Vector3(half_length + 0.06, 0.04, face_side * half_width),
			0.022,
			steel
		)
		for end_side: float in [-1.0, 1.0]:
			var stake_x: float = end_side * (half_length + 0.10)
			_add_tube_between(
				root,
				Vector3(stake_x, 0.0, face_side * (half_width + 0.46)),
				Vector3(end_side * half_length, ridge_y - 0.16, face_side * half_width * 0.55),
				0.010,
				dark
			)
			box_piece(
				root,
				Vector3(0.07, 0.32, 0.07),
				Vector3(stake_x, 0.16, face_side * (half_width + 0.46)),
				dark,
				Vector3.ZERO,
				false,
				"TentGuyStake"
			)
	for corner_side: float in [-1.0, 1.0]:
		_add_tube_between(
			root,
			Vector3(corner_side * (half_length - 0.08), 0.0, -half_width - 0.04),
			Vector3(corner_side * (half_length - 0.08), ridge_y + 0.06, 0.0),
			0.024,
			steel
		)
	# Ground cloth keeps the interior floor from reading as bare concrete.
	box_piece(
		root,
		Vector3(length - 0.16, 0.014, width - 0.16),
		Vector3(0.0, 0.007, 0.0),
		canvas,
		Vector3.ZERO,
		false,
		"TentGroundSheet"
	)
	# Entrance flap, folded back along the east gable so the entrance reads open.
	var flap_angle: float = 2.10 if flap_open else 0.0
	for flap_side: float in [-1.0, 1.0]:
		var flap: Node3D = Node3D.new()
		flap.name = "TentEntranceFlap"
		flap.position = Vector3(half_length + 0.015, 0.0, 0.0)
		flap.rotation.y = flap_side * flap_angle
		root.add_child(flap)
		var flap_tool: SurfaceTool = SurfaceTool.new()
		flap_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var flap_points: PackedVector3Array = PackedVector3Array(
			[
				Vector3(0.0, ridge_y - 0.05, 0.0),
				Vector3(0.0, 0.03, flap_side * half_width),
				Vector3(0.0, 0.06, flap_side * half_width * 0.06)
			]
		)
		_add_triangle(
			flap_tool,
			flap_points[0],
			flap_points[1],
			flap_points[2],
			Vector3.RIGHT,
			Vector2(0.5, 1.0),
			Vector2(1.0, 0.0),
			Vector2(0.0, 0.0)
		)
		var flap_mesh: MeshInstance3D = MeshInstance3D.new()
		flap_mesh.name = "FoldedBackFlapCanvas"
		flap_mesh.mesh = flap_tool.commit()
		flap_mesh.material_override = canvas
		flap_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flap.add_child(flap_mesh)
		_add_tube_between(
			flap,
			Vector3(0.0, 0.03, flap_side * half_width),
			Vector3(0.0, ridge_y - 0.04, 0.0),
			0.016,
			steel
		)
	# Guy rope stakes in front of the door.
	for rope_index: int in range(2):
		var rope_z: float = -0.8 + float(rope_index) * 1.6
		var rope_start: Vector3 = Vector3(half_length, ridge_y - 0.4, rope_z * 0.5)
		var rope_end: Vector3 = Vector3(half_length + 1.05, 0.05, rope_z * 1.5)
		_add_tube_between(root, rope_start, rope_end, 0.009, dark)
		box_piece(
			root,
			Vector3(0.06, 0.26, 0.06),
			Vector3(rope_end.x, 0.13, rope_end.z),
			dark,
			Vector3(0.0, rng.randf_range(0.0, 0.4), 0.0),
			false,
			"TentRopeStake"
		)
	_add_box_collider(
		root,
		Vector3(length - 0.2, ridge_y, width - 0.2),
		Vector3(0.0, ridge_y * 0.5, 0.0),
		"TentBodyBlockingCollision"
	)
	combine_mesh_children(root)
	return root


static func make_counter_segment(
	length: float = 4.0, depth: float = 0.74, height: float = 1.10
) -> Node3D:
	# Straight reception counter unit with a real work surface at `height`, a
	# front modesty panel and open knee space behind, so desks stack into a
	# P-shaped run with an open passage left free.
	var root: Node3D = Node3D.new()
	root.name = "ReceptionCounterSegment"
	var laminate: Material = Materials.chipped_paint()
	var wood: Material = Materials.old_wood()
	var metal: Material = Materials.brushed_steel()
	box_piece(
		root,
		Vector3(length, 0.06, depth),
		Vector3(0.0, height - 0.03, 0.0),
		laminate,
		Vector3.ZERO,
		true,
		"CounterWorkTop"
	)
	box_piece(
		root,
		Vector3(length, height - 0.16, 0.055),
		Vector3(0.0, (height - 0.16) * 0.5, depth * 0.5 - 0.03),
		wood,
		Vector3.ZERO,
		true,
		"CounterFrontPanel"
	)
	box_piece(
		root,
		Vector3(length, 0.10, depth * 0.86),
		Vector3(0.0, 0.05, 0.0),
		Materials.dark_steel(),
		Vector3.ZERO,
		false,
		"CounterKickPlate"
	)
	for side: float in [-1.0, 1.0]:
		box_piece(
			root,
			Vector3(0.055, height - 0.10, depth),
			Vector3(side * (length * 0.5 - 0.028), (height - 0.10) * 0.5, 0.0),
			wood,
			Vector3.ZERO,
			false,
			"CounterEndPanel"
		)
	box_piece(
		root,
		Vector3(length - 0.10, 0.04, 0.30),
		Vector3(0.0, height - 0.10, -depth * 0.28),
		metal,
		Vector3.ZERO,
		false,
		"CounterCableTray"
	)
	_add_box_collider(
		root,
		Vector3(length, height, depth),
		Vector3(0.0, height * 0.5, 0.0),
		"CounterBlockingCollision"
	)
	combine_mesh_children(root)
	return root


static func make_crutch() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "DiscardedAluminiumCrutch"
	var steel: Material = Materials.brushed_steel()
	var pad: Material = Materials.worn_vinyl()
	var rubber: Material = Materials.rubber()
	for side: float in [-0.09, 0.09]:
		_add_tube_between(root, Vector3(side, 0.05, 0.0), Vector3(side, 1.24, 0.0), 0.018, steel)
		_add_tube_between(
			root, Vector3(side, 1.24, 0.0), Vector3(side * 0.35, 1.44, 0.0), 0.016, steel
		)
	box_piece(
		root,
		Vector3(0.26, 0.07, 0.10),
		Vector3(0.0, 1.46, 0.0),
		pad,
		Vector3.ZERO,
		false,
		"CrutchArmpitPad"
	)
	box_piece(
		root,
		Vector3(0.22, 0.045, 0.05),
		Vector3(0.0, 0.98, 0.0),
		pad,
		Vector3.ZERO,
		false,
		"CrutchHandGrip"
	)
	_add_tube_between(root, Vector3(-0.09, 0.05, 0.0), Vector3(0.0, 0.28, 0.0), 0.016, steel)
	_add_tube_between(root, Vector3(0.09, 0.05, 0.0), Vector3(0.0, 0.28, 0.0), 0.016, steel)
	var tip: MeshInstance3D = MeshInstance3D.new()
	tip.name = "CrutchRubberTip"
	tip.mesh = _cylinder_mesh(0.035, 0.06, 10)
	tip.material_override = rubber
	tip.position = Vector3(0.0, 0.03, 0.0)
	root.add_child(tip)
	combine_mesh_children(root)
	return root


static func make_radiator(length: float = 1.20) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "CastIronRadiatorUnderWindow"
	var iron: Material = Materials.chipped_paint()
	var steel: Material = Materials.brushed_steel()
	var fins: int = maxi(4, int(length / 0.12))
	for fin_index: int in range(fins):
		var fin_x: float = (
			-length * 0.5 + 0.08 + float(fin_index) * (length - 0.16) / float(fins - 1)
		)
		box_piece(
			root,
			Vector3(0.045, 0.52, 0.14),
			Vector3(fin_x, 0.44, 0.0),
			iron,
			Vector3.ZERO,
			false,
			"RadiatorFin"
		)
	for rail_y: float in [0.22, 0.66]:
		_add_tube_between(
			root,
			Vector3(-length * 0.5, rail_y, 0.0),
			Vector3(length * 0.5, rail_y, 0.0),
			0.030,
			iron
		)
	for side: float in [-1.0, 1.0]:
		_add_tube_between(
			root,
			Vector3(side * length * 0.5, 0.70, -0.10),
			Vector3(side * length * 0.5, 0.05, -0.10),
			0.022,
			steel
		)
		_add_tube_between(
			root,
			Vector3(side * length * 0.5, 0.30, -0.10),
			Vector3(side * length * 0.5, 0.30, -0.28),
			0.020,
			steel
		)
	combine_mesh_children(root)
	return root
