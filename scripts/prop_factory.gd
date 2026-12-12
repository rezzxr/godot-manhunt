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
			Vector3.FORWARD,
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
		max(abs(size.x), 0.001), max(abs(size.y), 0.001), max(abs(size.z), 0.001)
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
		if abs(tangent.dot(reference)) > 0.92:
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
