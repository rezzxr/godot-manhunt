@tool
extends RefCounted

## Shared procedural PBR palette. All texture inputs are generated in memory, so the
## project has no external image dependencies and remains deterministic on import.

static var _material_cache: Dictionary = {}
static var _texture_cache: Dictionary = {}


static func cracked_concrete() -> StandardMaterial3D:
	return _triplanar_finish(
		_pbr_material("cracked_concrete", Color(0.47, 0.49, 0.46, 1.0), 0.88, 0.0, 101, false)
	)


static func dirty_tile() -> StandardMaterial3D:
	return _triplanar_finish(
		_pbr_material("dirty_tile", Color(0.55, 0.59, 0.56, 1.0), 0.88, 0.0, 211, false)
	)


static func chipped_paint() -> StandardMaterial3D:
	return _triplanar_finish(
		_pbr_material("chipped_paint", Color(0.50, 0.56, 0.52, 1.0), 0.88, 0.0, 307, false)
	)


static func exposed_plaster() -> StandardMaterial3D:
	return _triplanar_finish(
		_pbr_material("exposed_plaster", Color(0.38, 0.40, 0.38, 1.0), 0.88, 0.0, 419, false)
	)


static func rusted_metal() -> StandardMaterial3D:
	return _pbr_material("rusted_metal", Color(0.42, 0.28, 0.18, 1.0), 0.80, 0.45, 523, true)


static func brushed_steel() -> StandardMaterial3D:
	return _pbr_material("brushed_steel", Color(0.55, 0.58, 0.60, 1.0), 0.52, 0.72, 601, false)


static func dark_steel() -> StandardMaterial3D:
	return _pbr_material("dark_steel", Color(0.22, 0.24, 0.25, 1.0), 0.62, 0.60, 719, false)


static func old_wood() -> StandardMaterial3D:
	return _pbr_material("old_wood", Color(0.40, 0.31, 0.22, 1.0), 0.86, 0.02, 823, true)


static func worn_vinyl() -> StandardMaterial3D:
	return _pbr_material("worn_vinyl", Color(0.72, 0.70, 0.66, 1.0), 0.72, 0.03, 907, false)


static func rubber() -> StandardMaterial3D:
	return _pbr_material("black_rubber", Color(0.10, 0.11, 0.11, 1.0), 0.86, 0.02, 1009, false)


static func dirty_glass() -> StandardMaterial3D:
	var material: StandardMaterial3D = _pbr_material(
		"dirty_glass", Color(0.30, 0.40, 0.40, 0.26), 0.19, 0.31, 1103, false
	)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.metallic_specular = 0.74
	return material


static func mirror_glass() -> StandardMaterial3D:
	var material: StandardMaterial3D = _pbr_material(
		"aged_mirror", Color(0.42, 0.51, 0.48, 0.78), 0.12, 0.74, 1201, false
	)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func fluorescent_tube() -> StandardMaterial3D:
	if _material_cache.has("fluorescent_tube"):
		return _material_cache["fluorescent_tube"] as StandardMaterial3D
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.resource_name = "CoolWhiteFluorescentPhosphor"
	material.albedo_color = Color(0.76, 0.83, 0.80, 1.0)
	material.roughness = 0.24
	material.metallic = 0.04
	material.emission_enabled = true
	material.emission = Color(0.74, 0.88, 0.83, 1.0)
	material.emission_energy_multiplier = 1.65
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_material_cache["fluorescent_tube"] = material
	return material


static func terminal_glow() -> StandardMaterial3D:
	if _material_cache.has("terminal_glow"):
		return _material_cache["terminal_glow"] as StandardMaterial3D
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.resource_name = "CRT Phosphor Ghost Image"
	material.albedo_color = Color(0.20, 0.42, 0.32, 1.0)
	material.roughness = 0.18
	material.emission_enabled = true
	material.emission = Color(0.16, 0.72, 0.42, 1.0)
	material.emission_energy_multiplier = 0.82
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_material_cache["terminal_glow"] = material
	return material


static func emergency_glow() -> StandardMaterial3D:
	if _material_cache.has("emergency_glow"):
		return _material_cache["emergency_glow"] as StandardMaterial3D
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.resource_name = "Emergency Exit Glow"
	material.albedo_color = Color(0.62, 0.17, 0.11, 1.0)
	material.roughness = 0.3
	material.emission_enabled = true
	material.emission = Color(1.0, 0.14, 0.08, 1.0)
	material.emission_energy_multiplier = 1.45
	_material_cache["emergency_glow"] = material
	return material


static func damp_floor_material() -> StandardMaterial3D:
	return _pbr_material("damp_floor", Color(0.16, 0.20, 0.20, 1.0), 0.58, 0.18, 1319, false)


static func charred_material() -> StandardMaterial3D:
	return _pbr_material(
		"charred_insulation", Color(0.055, 0.05, 0.048, 1.0), 0.94, 0.05, 1607, false
	)


static func cable_material() -> StandardMaterial3D:
	return _pbr_material("aged_cable", Color(0.045, 0.052, 0.052, 1.0), 0.72, 0.05, 1409, false)


static func warning_paint() -> StandardMaterial3D:
	return _pbr_material(
		"faded_warning_paint", Color(0.62, 0.38, 0.18, 1.0), 0.85, 0.04, 1511, false
	)


static func washed_enamel() -> StandardMaterial3D:
	return _pbr_material(
		"st_jude_washed_enamel_sign_plate", Color(0.70, 0.73, 0.70, 1.0), 0.46, 0.18, 1517, false
	)


static func hospital_plaster() -> StandardMaterial3D:
	return _subtle_hospital_finish(
		"st_jude_peeling_light_gray_plaster", Color(0.66, 0.67, 0.65, 1.0), 0.88, 1811, 0.055
	)


static func hospital_wainscot() -> StandardMaterial3D:
	return _subtle_hospital_finish(
		"st_jude_faded_hospital_paint", Color(0.46, 0.55, 0.51, 1.0), 0.86, 1823, 0.045
	)


static func exposed_brick() -> StandardMaterial3D:
	return _triplanar_finish(
		_pbr_material(
			"st_jude_exposed_brick_in_plaster_chips",
			Color(0.52, 0.36, 0.29, 1.0),
			0.88,
			0.0,
			1847,
			false
		)
	)


static func wet_yard_concrete() -> StandardMaterial3D:
	return _triplanar_finish(
		_pbr_material(
			"rain_washed_yard_concrete", Color(0.38, 0.41, 0.41, 1.0), 0.88, 0.0, 1861, false
		)
	)


static func matte_linoleum() -> StandardMaterial3D:
	var material: StandardMaterial3D = _subtle_hospital_finish(
		"st_jude_matte_linoleum", Color(0.52, 0.55, 0.51, 1.0), 0.86, 1831, 0.055
	)
	material.vertex_color_use_as_albedo = true
	return material


static func ceiling_paint() -> StandardMaterial3D:
	return _subtle_hospital_finish(
		"st_jude_ceiling_paint", Color(0.74, 0.75, 0.72, 1.0), 0.89, 1857, 0.030
	)


static func clinical_wall_tile() -> StandardMaterial3D:
	var material: StandardMaterial3D = _subtle_hospital_finish(
		"st_jude_clinical_wall_tile", Color(0.70, 0.74, 0.72, 1.0), 0.64, 1871, 0.040
	)
	material.uv1_scale = Vector3(2.6, 2.6, 2.6)
	return material


static func wet_floor_sheen() -> StandardMaterial3D:
	return _pbr_material(
		"standing_water_sheen", Color(0.14, 0.19, 0.21, 0.88), 0.30, 0.35, 1889, false
	)


static func _triplanar_finish(material: StandardMaterial3D) -> StandardMaterial3D:
	material.uv1_triplanar = true
	material.roughness = 0.88
	material.roughness_texture = null
	material.metallic = 0.0
	return material


static func _subtle_hospital_finish(
	key: String, base_color: Color, roughness: float, seed: int, normal_scale: float
) -> StandardMaterial3D:
	if _material_cache.has(key):
		return _material_cache[key] as StandardMaterial3D
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.resource_name = key
	material.albedo_color = base_color
	material.albedo_texture = _noise_texture(seed, 0.012, false, 256)
	material.roughness = 0.88
	material.roughness_texture = null
	material.uv1_triplanar = true
	material.uv1_scale = Vector3(1.0, 1.0, 1.0)
	material.normal_enabled = true
	material.normal_texture = _noise_texture(seed + 23, 0.025, true, 256)
	material.normal_scale = normal_scale
	material.ao_enabled = true
	material.ao_texture = _noise_texture(seed + 37, 0.018, false, 256)
	material.ao_light_affect = 0.28
	material.detail_enabled = false
	material.metallic = 0.0
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_material_cache[key] = material
	return material


static func medical_canvas() -> StandardMaterial3D:
	var material: StandardMaterial3D = _pbr_material(
		"stained_triage_canvas", Color(0.46, 0.46, 0.38, 1.0), 0.95, 0.0, 1613, false
	)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func aged_paper() -> StandardMaterial3D:
	var material: StandardMaterial3D = _pbr_material(
		"yellowed_medical_paper", Color(0.72, 0.68, 0.55, 1.0), 0.98, 0.0, 1709, false
	)
	material.vertex_color_use_as_albedo = true
	return material


static func chemical_fluid() -> StandardMaterial3D:
	if _material_cache.has("chemical_fluid"):
		return _material_cache["chemical_fluid"] as StandardMaterial3D
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.resource_name = "MurkGreenChemicalFluid"
	material.albedo_color = Color(0.18, 0.48, 0.30, 0.92)
	material.roughness = 0.26
	material.metallic = 0.0
	material.emission_enabled = true
	material.emission = Color(0.10, 0.42, 0.19, 1.0)
	material.emission_energy_multiplier = 0.22
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material_cache["chemical_fluid"] = material
	return material


static func grime_decal_texture() -> Texture2D:
	if _texture_cache.has("grime_decal"):
		return _texture_cache["grime_decal"] as Texture2D
	var image: Image = Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	for y: int in range(256):
		for x: int in range(256):
			var uv: Vector2 = Vector2((float(x) - 127.5) / 127.5, (float(y) - 127.5) / 127.5)
			var radius: float = uv.length()
			var coarse: float = 0.5 + 0.25 * sin(float(x) * 0.071 + sin(float(y) * 0.039) * 3.0)
			var fine: float = 0.5 + 0.25 * sin(float(x) * 0.19 + float(y) * 0.137)
			var edge: float = clamp(
				(1.04 - radius + (coarse - 0.5) * 0.45 + (fine - 0.5) * 0.16) * 3.1, 0.0, 1.0
			)
			var alpha: float = edge * (0.47 + coarse * 0.38)
			image.set_pixel(
				x, y, Color(0.19 + fine * 0.08, 0.16 + coarse * 0.07, 0.12 + fine * 0.04, alpha)
			)
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	_texture_cache["grime_decal"] = texture
	return texture


static func graffiti_decal_texture(
	text_value: String = "NO EXIT", seed: int = 1, mirror_horizontal: bool = false
) -> Texture2D:
	var normalized_text: String = text_value.strip_edges().to_upper()
	if normalized_text.is_empty():
		normalized_text = "NO EXIT"
	var mirror_key: String = "mirror" if mirror_horizontal else "direct"
	var cache_key: String = "spray_graffiti_%s_%d_%s" % [normalized_text, seed, mirror_key]
	if _texture_cache.has(cache_key):
		return _texture_cache[cache_key] as Texture2D

	const TEXTURE_SIZE: int = 512
	var image: Image = Image.create_empty(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color(1.0, 1.0, 1.0, 0.0))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	var text_units: float = 0.0
	for character_index: int in range(normalized_text.length()):
		text_units += 4.0 if normalized_text.substr(character_index, 1) == " " else 6.0
	text_units = maxf(text_units, 1.0)
	var glyph_x_scale: float = minf(10.0, float(TEXTURE_SIZE - 96) / text_units)
	var glyph_y_scale: float = minf(44.0, float(TEXTURE_SIZE - 128) / 7.0)
	var text_width: float = text_units * glyph_x_scale
	var text_left: float = (float(TEXTURE_SIZE) - text_width) * 0.5
	var text_top: float = 64.0
	var cursor_x: float = text_left
	var drip_origins: PackedFloat32Array = PackedFloat32Array()

	for character_index: int in range(normalized_text.length()):
		var character: String = normalized_text.substr(character_index, 1)
		if character == " ":
			cursor_x += glyph_x_scale * 4.0
			continue
		var glyph_rows: PackedStringArray = _graffiti_glyph_rows(character)
		for row_index: int in range(glyph_rows.size()):
			var row_pattern: String = glyph_rows[row_index]
			for column_index: int in range(5):
				if row_pattern.substr(column_index, 1) != "1":
					continue
				var glyph_center: Vector2 = Vector2(
					cursor_x + (float(column_index) + 0.5) * glyph_x_scale,
					text_top + (float(row_index) + 0.5) * glyph_y_scale
				)
				# Two offset Gaussian layers build a dense core with a soft overspray halo.
				_spray_ellipse(
					image,
					glyph_center + Vector2(0.7, -0.4),
					glyph_x_scale * 0.78,
					glyph_y_scale * 0.58,
					0.28
				)
				_spray_ellipse(
					image, glyph_center, glyph_x_scale * 0.48, glyph_y_scale * 0.38, 0.82
				)
				if row_index >= 5 and rng.randf() < 0.22:
					drip_origins.append(glyph_center.x)
		cursor_x += glyph_x_scale * 6.0

	var text_right: float = text_left + text_width
	var glyph_bottom: float = text_top + glyph_y_scale * 7.0
	for speckle_index: int in range(900):
		var speckle_position: Vector2 = Vector2(
			rng.randf_range(text_left - 26.0, text_right + 26.0),
			rng.randf_range(text_top - 24.0, glyph_bottom + 26.0)
		)
		_spray_splat(
			image, speckle_position, rng.randf_range(0.65, 2.8), rng.randf_range(0.035, 0.18)
		)

	var drip_count: int = clampi(int(normalized_text.length() / 3), 2, 5)
	for drip_index: int in range(drip_count):
		var drip_x: float = text_left + rng.randf_range(0.10, 0.90) * text_width
		if not drip_origins.is_empty():
			drip_x = drip_origins[rng.randi_range(0, drip_origins.size() - 1)]
		var drip_start_y: float = glyph_bottom - rng.randf_range(0.0, glyph_y_scale * 1.35)
		var drip_length: float = rng.randf_range(42.0, 152.0)
		var drip_steps: int = maxi(1, int(drip_length / 2.4))
		var drip_radius: float = rng.randf_range(1.5, 3.3)
		for drip_step: int in range(drip_steps):
			var progress: float = float(drip_step) / float(drip_steps)
			var taper: float = 1.0 - progress
			var wobble: float = sin(float(drip_step) * 0.17 + float(drip_index)) * 1.5
			_spray_ellipse(
				image,
				Vector2(drip_x + wobble, drip_start_y + float(drip_step) * 2.4),
				drip_radius * (0.22 + taper * 0.78),
				drip_radius * (0.26 + taper * 0.74),
				0.46 * taper
			)

	# Preserve fine aerosol grain only in the painted region, leaving a transparent edge.
	var grain_min_x: int = maxi(0, floori(text_left - 36.0))
	var grain_max_x: int = mini(511, ceili(text_right + 36.0))
	var grain_min_y: int = maxi(0, floori(text_top - 34.0))
	var grain_max_y: int = mini(511, ceili(glyph_bottom + 176.0))
	for y: int in range(grain_min_y, grain_max_y + 1):
		for x: int in range(grain_min_x, grain_max_x + 1):
			var existing_alpha: float = image.get_pixel(x, y).a
			if existing_alpha < 0.003:
				continue
			var pigment_grain: float = (
				0.82 + 0.18 * sin(float(x) * 0.73 + sin(float(y) * 0.19 + float(seed)) * 4.0)
			)
			image.set_pixel(
				x, y, Color(1.0, 1.0, 1.0, clampf(existing_alpha * pigment_grain, 0.0, 1.0))
			)
	if mirror_horizontal:
		image.flip_x()

	var texture: ImageTexture = ImageTexture.create_from_image(image)
	_texture_cache[cache_key] = texture
	return texture


static func _spray_splat(image: Image, center: Vector2, radius: float, opacity: float) -> void:
	_spray_ellipse(image, center, radius, radius, opacity)


static func _spray_ellipse(
	image: Image, center: Vector2, radius_x: float, radius_y: float, opacity: float
) -> void:
	if opacity <= 0.003:
		return
	var sigma_x: float = maxf(radius_x, 0.55)
	var sigma_y: float = maxf(radius_y, 0.55)
	var min_x: int = maxi(0, floori(center.x - sigma_x * 2.75))
	var max_x: int = mini(511, ceili(center.x + sigma_x * 2.75))
	var min_y: int = maxi(0, floori(center.y - sigma_y * 2.75))
	var max_y: int = mini(511, ceili(center.y + sigma_y * 2.75))
	var divisor_x: float = 2.0 * sigma_x * sigma_x
	var divisor_y: float = 2.0 * sigma_y * sigma_y
	for y: int in range(min_y, max_y + 1):
		for x: int in range(min_x, max_x + 1):
			var dx: float = float(x) - center.x
			var dy: float = float(y) - center.y
			var radial_alpha: float = opacity * exp(-(dx * dx / divisor_x + dy * dy / divisor_y))
			if radial_alpha < 0.003:
				continue
			var previous_alpha: float = image.get_pixel(x, y).a
			var layered_alpha: float = 1.0 - (1.0 - previous_alpha) * (1.0 - radial_alpha)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, layered_alpha))


static func _graffiti_glyph_rows(character: String) -> PackedStringArray:
	match character:
		"A":
			return PackedStringArray(
				["01110", "10001", "10001", "11111", "10001", "10001", "10001"]
			)
		"B":
			return PackedStringArray(
				["11110", "10001", "10001", "11110", "10001", "10001", "11110"]
			)
		"C":
			return PackedStringArray(
				["01111", "10000", "10000", "10000", "10000", "10000", "01111"]
			)
		"D":
			return PackedStringArray(
				["11110", "10001", "10001", "10001", "10001", "10001", "11110"]
			)
		"E":
			return PackedStringArray(
				["11111", "10000", "10000", "11110", "10000", "10000", "11111"]
			)
		"F":
			return PackedStringArray(
				["11111", "10000", "10000", "11110", "10000", "10000", "10000"]
			)
		"G":
			return PackedStringArray(
				["01111", "10000", "10000", "10111", "10001", "10001", "01111"]
			)
		"H":
			return PackedStringArray(
				["10001", "10001", "10001", "11111", "10001", "10001", "10001"]
			)
		"I":
			return PackedStringArray(
				["11111", "00100", "00100", "00100", "00100", "00100", "11111"]
			)
		"J":
			return PackedStringArray(
				["00111", "00010", "00010", "00010", "00010", "10010", "01100"]
			)
		"K":
			return PackedStringArray(
				["10001", "10010", "10100", "11000", "10100", "10010", "10001"]
			)
		"L":
			return PackedStringArray(
				["10000", "10000", "10000", "10000", "10000", "10000", "11111"]
			)
		"M":
			return PackedStringArray(
				["10001", "11011", "10101", "10101", "10001", "10001", "10001"]
			)
		"N":
			return PackedStringArray(
				["10001", "11001", "11001", "10101", "10011", "10011", "10001"]
			)
		"O":
			return PackedStringArray(
				["01110", "10001", "10001", "10001", "10001", "10001", "01110"]
			)
		"P":
			return PackedStringArray(
				["11110", "10001", "10001", "11110", "10000", "10000", "10000"]
			)
		"Q":
			return PackedStringArray(
				["01110", "10001", "10001", "10001", "10101", "10010", "01101"]
			)
		"R":
			return PackedStringArray(
				["11110", "10001", "10001", "11110", "10100", "10010", "10001"]
			)
		"S":
			return PackedStringArray(
				["01111", "10000", "10000", "01110", "00001", "00001", "11110"]
			)
		"T":
			return PackedStringArray(
				["11111", "00100", "00100", "00100", "00100", "00100", "00100"]
			)
		"U":
			return PackedStringArray(
				["10001", "10001", "10001", "10001", "10001", "10001", "01110"]
			)
		"V":
			return PackedStringArray(
				["10001", "10001", "10001", "10001", "10001", "01010", "00100"]
			)
		"W":
			return PackedStringArray(
				["10001", "10001", "10001", "10101", "10101", "10101", "01010"]
			)
		"X":
			return PackedStringArray(
				["10001", "10001", "01010", "00100", "01010", "10001", "10001"]
			)
		"Y":
			return PackedStringArray(
				["10001", "10001", "01010", "00100", "00100", "00100", "00100"]
			)
		"Z":
			return PackedStringArray(
				["11111", "00001", "00010", "00100", "01000", "10000", "11111"]
			)
		_:
			return PackedStringArray(
				["11111", "10001", "00010", "00100", "00100", "00000", "00100"]
			)


static func flashlight_gobo() -> Texture2D:
	if _texture_cache.has("flashlight_gobo"):
		return _texture_cache["flashlight_gobo"] as Texture2D
	var image: Image = Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
	for y: int in range(128):
		for x: int in range(128):
			var uv: Vector2 = Vector2((float(x) - 63.5) / 63.5, (float(y) - 63.5) / 63.5)
			var radius: float = uv.length()
			var edge: float = 1.0 - smoothstep(0.45, 0.99, radius)
			var grain: float = 0.88 + 0.12 * sin(float(x) * 0.33 + sin(float(y) * 0.21) * 2.0)
			var beam: float = clamp(edge * grain, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, beam))
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	_texture_cache["flashlight_gobo"] = texture
	return texture


static func _pbr_material(
	key: String,
	base_color: Color,
	roughness: float,
	metallic: float,
	seed: int,
	height_mapping: bool
) -> StandardMaterial3D:
	if _material_cache.has(key):
		return _material_cache[key] as StandardMaterial3D

	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.resource_name = key
	material.albedo_color = base_color
	material.albedo_texture = _noise_texture(seed, 0.035, false, 256)
	material.roughness = roughness
	material.roughness_texture = _noise_texture(seed + 13, 0.061, false, 256)
	material.metallic = metallic
	material.normal_enabled = true
	material.normal_texture = _noise_texture(seed + 29, 0.079, true, 256)
	material.normal_scale = 0.68 if metallic < 0.5 else 0.38
	material.ao_enabled = true
	material.ao_texture = _noise_texture(seed + 47, 0.022, false, 256)
	material.ao_light_affect = 0.64
	material.detail_enabled = true
	material.detail_albedo = _noise_texture(seed + 61, 0.13, false, 128)
	material.detail_normal = _noise_texture(seed + 73, 0.16, true, 128)
	material.detail_mask = _noise_texture(seed + 89, 0.043, false, 128)
	material.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	material.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
	material.uv1_scale = Vector3(3.0, 3.0, 3.0)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	if height_mapping:
		material.heightmap_enabled = true
		material.heightmap_deep_parallax = true
		material.heightmap_texture = _noise_texture(seed + 103, 0.036, false, 256)
		material.heightmap_scale = 0.065
		material.heightmap_min_layers = 4
		material.heightmap_max_layers = 10
	_material_cache[key] = material
	return material


static func _noise_texture(
	seed: int, frequency: float, normal_map: bool, texture_size: int
) -> NoiseTexture2D:
	var cache_key: String = "%d_%.4f_%s_%d" % [seed, frequency, str(normal_map), texture_size]
	if _texture_cache.has(cache_key):
		return _texture_cache[cache_key] as NoiseTexture2D

	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 5
	noise.fractal_lacunarity = 2.15
	noise.fractal_gain = 0.53
	noise.domain_warp_enabled = true
	noise.domain_warp_amplitude = 9.0
	noise.domain_warp_frequency = frequency * 0.57

	var texture: NoiseTexture2D = NoiseTexture2D.new()
	texture.width = texture_size
	texture.height = texture_size
	texture.seamless = true
	texture.normalize = true
	texture.as_normal_map = normal_map
	texture.bump_strength = 5.4 if normal_map else 1.0
	texture.noise = noise
	_texture_cache[cache_key] = texture
	return texture


# --- Mercer City / Ost Arcues expansion -------------------------------------


static func wet_asphalt() -> StandardMaterial3D:
	var material: StandardMaterial3D = _pbr_material(
		"wet_asphalt", Color(0.105, 0.115, 0.125, 1.0), 0.34, 0.16, 2011, false
	)
	material.uv1_scale = Vector3(4.5, 4.5, 4.5)
	material.roughness = 0.34
	return material


static func dry_asphalt() -> StandardMaterial3D:
	return _pbr_material("dry_asphalt", Color(0.14, 0.145, 0.15, 1.0), 0.92, 0.0, 2027, false)


static func concrete_block() -> StandardMaterial3D:
	return _triplanar_finish(
		_pbr_material("concrete_block", Color(0.42, 0.43, 0.40, 1.0), 0.90, 0.0, 2039, false)
	)


static func exposed_brick_city() -> StandardMaterial3D:
	return exposed_brick()


static func corrugated_metal() -> StandardMaterial3D:
	var material: StandardMaterial3D = _pbr_material(
		"corrugated_metal", Color(0.30, 0.32, 0.33, 1.0), 0.58, 0.55, 2053, true
	)
	material.uv1_scale = Vector3(2.2, 1.0, 2.2)
	material.heightmap_scale = 0.09
	return material


static func rusted_corrugated_metal() -> StandardMaterial3D:
	var material: StandardMaterial3D = _pbr_material(
		"rusted_corrugated", Color(0.33, 0.22, 0.15, 1.0), 0.78, 0.42, 2069, true
	)
	material.uv1_scale = Vector3(2.2, 1.0, 2.2)
	material.heightmap_scale = 0.08
	return material


static func industrial_paint(base_color: Color, seed_value: int) -> StandardMaterial3D:
	var key: String = (
		"industrial_paint_%d_%d" % [seed_value, int(base_color.get_luminance() * 100.0)]
	)
	var material: StandardMaterial3D = _pbr_material(key, base_color, 0.86, 0.05, seed_value, false)
	material.uv1_scale = Vector3(2.6, 2.6, 2.6)
	return material


static func lab_wall() -> StandardMaterial3D:
	return _subtle_hospital_finish("lab_wall", Color(0.44, 0.48, 0.48, 1.0), 0.72, 2081, 0.42)


static func lab_floor() -> StandardMaterial3D:
	var material: StandardMaterial3D = _pbr_material(
		"lab_floor", Color(0.30, 0.35, 0.35, 1.0), 0.55, 0.12, 2099, false
	)
	material.uv1_scale = Vector3(2.4, 2.4, 2.4)
	return material


static func acoustic_ceiling() -> StandardMaterial3D:
	return _triplanar_finish(
		_pbr_material("acoustic_ceiling", Color(0.34, 0.34, 0.31, 1.0), 0.96, 0.0, 2113, false)
	)


static func puddle_water() -> StandardMaterial3D:
	if _material_cache.has("puddle_water"):
		return _material_cache["puddle_water"] as StandardMaterial3D
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.resource_name = "PuddleWater"
	material.albedo_color = Color(0.055, 0.075, 0.085, 0.82)
	material.roughness = 0.045
	material.metallic = 0.35
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = _noise_texture(2129, 0.035, false, 256)
	material.normal_enabled = true
	material.normal_texture = _noise_texture(2131, 0.09, true, 256)
	material.normal_scale = 0.25
	material.uv1_scale = Vector3(1.8, 1.8, 1.8)
	material.rim_enabled = true
	material.rim = 0.28
	_material_cache["puddle_water"] = material
	return material


static func chainlink() -> StandardMaterial3D:
	if _material_cache.has("chainlink"):
		return _material_cache["chainlink"] as StandardMaterial3D
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.resource_name = "ChainlinkFence"
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.albedo_texture = chainlink_texture()
	material.albedo_color = Color(0.32, 0.34, 0.35, 1.0)
	material.roughness = 0.55
	material.metallic = 0.65
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.uv1_scale = Vector3(5.0, 5.0, 1.0)
	_material_cache["chainlink"] = material
	return material


static func chainlink_texture() -> Texture2D:
	if _texture_cache.has("chainlink_texture"):
		return _texture_cache["chainlink_texture"] as Texture2D
	var size: int = 128
	var image: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y: int in size:
		for x: int in size:
			var diagonal_a: int = posmod(x + y, 16)
			var diagonal_b: int = posmod(x - y, 16)
			var lit: bool = diagonal_a < 2 or diagonal_b < 2
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, 1.0) if lit else Color(1.0, 1.0, 1.0, 0.0))
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	_texture_cache["chainlink_texture"] = texture
	return texture


static func cardboard() -> StandardMaterial3D:
	return _pbr_material("cardboard", Color(0.42, 0.33, 0.22, 1.0), 0.94, 0.0, 2143, false)


static func dirt_ground() -> StandardMaterial3D:
	var material: StandardMaterial3D = _pbr_material(
		"dirt_ground", Color(0.20, 0.18, 0.15, 1.0), 0.95, 0.0, 2153, false
	)
	material.uv1_scale = Vector3(5.0, 5.0, 5.0)
	return material


static func gravel_ground() -> StandardMaterial3D:
	var material: StandardMaterial3D = _pbr_material(
		"gravel_ground", Color(0.26, 0.26, 0.25, 1.0), 0.97, 0.0, 2161, false
	)
	material.uv1_scale = Vector3(6.0, 6.0, 6.0)
	return material


static func warning_paint_stripes() -> StandardMaterial3D:
	if _material_cache.has("warning_stripes"):
		return _material_cache["warning_stripes"] as StandardMaterial3D
	var image: Image = Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
	for y: int in 128:
		for x: int in 128:
			var stripe: bool = posmod(x + y, 32) < 16
			image.set_pixel(
				x, y, Color(0.72, 0.55, 0.06, 1.0) if stripe else Color(0.08, 0.08, 0.08, 1.0)
			)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.resource_name = "HazardStripePaint"
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.roughness = 0.8
	material.uv1_scale = Vector3(3.0, 3.0, 3.0)
	_material_cache["warning_stripes"] = material
	return material


static func red_emergency_light_glass() -> StandardMaterial3D:
	if _material_cache.has("red_emergency_glass"):
		return _material_cache["red_emergency_glass"] as StandardMaterial3D
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.resource_name = "EmergencyRotatorGlass"
	material.albedo_color = Color(0.55, 0.09, 0.06, 1.0)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.16, 0.10, 1.0)
	material.emission_energy_multiplier = 3.2
	material.roughness = 0.22
	_material_cache["red_emergency_glass"] = material
	return material


## Returns a colour/roughness variation of an existing material. This is how the
## same concrete surface is reused across rooms without looking copy-pasted.
static func material_variation(
	base: StandardMaterial3D, variant_key: String, tint: Color, rough_delta: float = 0.0
) -> StandardMaterial3D:
	if _material_cache.has(variant_key):
		return _material_cache[variant_key] as StandardMaterial3D
	var variant: StandardMaterial3D = base.duplicate(true) as StandardMaterial3D
	variant.resource_name = variant_key
	variant.albedo_color = Color(
		clampf(base.albedo_color.r * tint.r, 0.0, 1.0),
		clampf(base.albedo_color.g * tint.g, 0.0, 1.0),
		clampf(base.albedo_color.b * tint.b, 0.0, 1.0),
		base.albedo_color.a
	)
	variant.roughness = clampf(base.roughness + rough_delta, 0.03, 1.0)
	_material_cache[variant_key] = variant
	return variant
