@tool
extends RefCounted

## Shared procedural PBR palette. All texture inputs are generated in memory, so the
## project has no external image dependencies and remains deterministic on import.

static var _material_cache: Dictionary = {}
static var _texture_cache: Dictionary = {}


static func cracked_concrete() -> StandardMaterial3D:
	return _pbr_material("cracked_concrete", Color(0.34, 0.37, 0.35, 1.0), 0.94, 0.06, 101, true)


static func dirty_tile() -> StandardMaterial3D:
	return _pbr_material("dirty_tile", Color(0.39, 0.43, 0.40, 1.0), 0.76, 0.12, 211, true)


static func chipped_paint() -> StandardMaterial3D:
	return _pbr_material("chipped_paint", Color(0.39, 0.46, 0.43, 1.0), 0.91, 0.03, 307, true)


static func exposed_plaster() -> StandardMaterial3D:
	return _pbr_material("exposed_plaster", Color(0.25, 0.28, 0.27, 1.0), 0.96, 0.01, 419, true)


static func rusted_metal() -> StandardMaterial3D:
	return _pbr_material("rusted_metal", Color(0.31, 0.20, 0.13, 1.0), 0.78, 0.58, 523, true)


static func brushed_steel() -> StandardMaterial3D:
	return _pbr_material("brushed_steel", Color(0.32, 0.37, 0.36, 1.0), 0.42, 0.82, 601, false)


static func dark_steel() -> StandardMaterial3D:
	return _pbr_material("dark_steel", Color(0.105, 0.13, 0.13, 1.0), 0.56, 0.71, 719, false)


static func old_wood() -> StandardMaterial3D:
	return _pbr_material("old_wood", Color(0.23, 0.17, 0.12, 1.0), 0.87, 0.02, 823, true)


static func worn_vinyl() -> StandardMaterial3D:
	return _pbr_material("worn_vinyl", Color(0.24, 0.29, 0.27, 1.0), 0.61, 0.04, 907, false)


static func rubber() -> StandardMaterial3D:
	return _pbr_material("black_rubber", Color(0.055, 0.065, 0.063, 1.0), 0.83, 0.02, 1009, false)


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
	material.resource_name = "Sick Green Fluorescent Phosphor"
	material.albedo_color = Color(0.68, 0.79, 0.68, 1.0)
	material.roughness = 0.24
	material.metallic = 0.04
	material.emission_enabled = true
	material.emission = Color(0.55, 0.85, 0.70, 1.0)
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
	return _pbr_material("damp_floor", Color(0.10, 0.14, 0.14, 1.0), 0.24, 0.24, 1319, false)


static func cable_material() -> StandardMaterial3D:
	return _pbr_material("aged_cable", Color(0.045, 0.052, 0.052, 1.0), 0.72, 0.05, 1409, false)


static func warning_paint() -> StandardMaterial3D:
	return _pbr_material(
		"faded_warning_paint", Color(0.49, 0.26, 0.12, 1.0), 0.88, 0.04, 1511, false
	)


static func medical_canvas() -> StandardMaterial3D:
	var material: StandardMaterial3D = _pbr_material(
		"stained_triage_canvas", Color(0.35, 0.39, 0.33, 1.0), 0.96, 0.0, 1613, false
	)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func aged_paper() -> StandardMaterial3D:
	var material: StandardMaterial3D = _pbr_material(
		"yellowed_medical_paper", Color(0.53, 0.49, 0.39, 1.0), 0.98, 0.0, 1709, false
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


static func dried_graffiti_pigment() -> StandardMaterial3D:
	if _material_cache.has("dried_graffiti_pigment"):
		return _material_cache["dried_graffiti_pigment"] as StandardMaterial3D
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.resource_name = "DriedOxideGraffitiPigment"
	material.albedo_color = Color(0.43, 0.12, 0.08, 1.0)
	material.roughness = 0.91
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_material_cache["dried_graffiti_pigment"] = material
	return material


static func grime_decal_texture() -> Texture2D:
	if _texture_cache.has("grime_decal"):
		return _texture_cache["grime_decal"] as Texture2D
	var image: Image = Image.create(256, 256, false, Image.FORMAT_RGBA8)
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


static func graffiti_decal_texture() -> Texture2D:
	if _texture_cache.has("graffiti_decal"):
		return _texture_cache["graffiti_decal"] as Texture2D
	var image: Image = Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var stroke_centers: PackedFloat32Array = PackedFloat32Array([31.0, 82.0, 137.0, 197.0, 230.0])
	for y: int in range(256):
		for x: int in range(256):
			var px: float = float(x)
			var py: float = float(y)
			var mark: float = 0.0
			for stroke_index: int in range(stroke_centers.size()):
				var center_x: float = (
					stroke_centers[stroke_index]
					+ sin(py * 0.033 + float(stroke_index) * 2.2) * 11.0
				)
				var width: float = 2.0 + 2.2 * (0.5 + 0.5 * sin(py * 0.09 + float(stroke_index)))
				if (
					absf(px - center_x) < width
					and py > 18.0
					and py < 206.0 - float(stroke_index % 2) * 27.0
				):
					mark = max(mark, 0.82)
				var cross_x: float = 24.0 + float(stroke_index) * 46.0 + (py - 90.0) * 0.28
				if absf(px - cross_x) < 2.3 and py > 66.0 and py < 128.0:
					mark = max(mark, 0.68)
					var drip_x: float = 48.0 + float(stroke_index) * 37.0
				if (
					absf(px - drip_x) < 1.6
					and py > 120.0 + float(stroke_index % 3) * 14.0
					and py < 224.0 - float(stroke_index % 2) * 20.0
				):
					mark = max(mark, 0.73 * (1.0 - float(x % 3) * 0.1))
			var grit: float = 0.78 + 0.22 * sin(px * 1.31 + py * 0.83)
			var alpha: float = mark * grit
			var pigment: Color = Color(0.32, 0.10, 0.075, alpha)
			image.set_pixel(x, y, pigment)
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	_texture_cache["graffiti_decal"] = texture
	return texture


static func flashlight_gobo() -> Texture2D:
	if _texture_cache.has("flashlight_gobo"):
		return _texture_cache["flashlight_gobo"] as Texture2D
	var image: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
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
	material.uv1_scale = Vector3(1.8, 1.8, 1.8)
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
