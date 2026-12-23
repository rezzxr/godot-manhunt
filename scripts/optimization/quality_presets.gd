class_name QualityPresets
extends RefCounted

## Four hand-tuned presets targeting an i3-9100F / GTX 1650 at 1080p.
## Every value is applied at runtime so the settings menu can switch instantly.

const LOW: int = 0
const MEDIUM: int = 1
const HIGH: int = 2
const ULTRA: int = 3

const NAMES: Array[String] = ["Low", "Medium", "High", "Ultra"]


static func get_preset(index: int) -> Dictionary:
	match clampi(index, LOW, ULTRA):
		LOW:
			return {
				"msaa": Viewport.MSAA_DISABLED,
				"screen_space_aa": Viewport.SCREEN_SPACE_AA_DISABLED,
				"scaling": 0.75,
				"ssao": false,
				"ssil": false,
				"volumetric_fog": false,
				"glow": true,
				"debanding": false,
				"shadow_atlas": 1536,
				"max_shadow_lights": 2,
				"shadow_distance": 22.0,
				"draw_distance": 55.0,
				"light_budget": 14,
				"particles": 0.4,
				"texture_quality": 1,
			}
		MEDIUM:
			return {
				"msaa": Viewport.MSAA_DISABLED,
				"screen_space_aa": Viewport.SCREEN_SPACE_AA_FXAA,
				"scaling": 0.9,
				"ssao": true,
				"ssil": false,
				"volumetric_fog": false,
				"glow": true,
				"debanding": true,
				"shadow_atlas": 2048,
				"max_shadow_lights": 3,
				"shadow_distance": 30.0,
				"draw_distance": 75.0,
				"light_budget": 20,
				"particles": 0.7,
				"texture_quality": 1,
			}
		HIGH:
			return {
				"msaa": Viewport.MSAA_2X,
				"screen_space_aa": Viewport.SCREEN_SPACE_AA_FXAA,
				"scaling": 1.0,
				"ssao": true,
				"ssil": false,
				"volumetric_fog": true,
				"glow": true,
				"debanding": true,
				"shadow_atlas": 4096,
				"max_shadow_lights": 5,
				"shadow_distance": 42.0,
				"draw_distance": 100.0,
				"light_budget": 28,
				"particles": 1.0,
				"texture_quality": 2,
			}
		_:
			return {
				"msaa": Viewport.MSAA_4X,
				"screen_space_aa": Viewport.SCREEN_SPACE_AA_FXAA,
				"scaling": 1.0,
				"ssao": true,
				"ssil": true,
				"volumetric_fog": true,
				"glow": true,
				"debanding": true,
				"shadow_atlas": 4096,
				"max_shadow_lights": 8,
				"shadow_distance": 55.0,
				"draw_distance": 140.0,
				"light_budget": 40,
				"particles": 1.35,
				"texture_quality": 2,
			}


static func apply_to_viewport(viewport: Viewport, index: int) -> void:
	if viewport == null:
		return
	var preset: Dictionary = get_preset(index)
	viewport.msaa_3d = int(preset["msaa"])
	viewport.screen_space_aa = int(preset["screen_space_aa"])
	viewport.use_debanding = bool(preset["debanding"])
	viewport.scaling_3d_scale = float(preset["scaling"])
	RenderingServer.directional_shadow_atlas_set_size(int(preset["shadow_atlas"]), true)


static func apply_to_environment(environment: Environment, index: int) -> void:
	if environment == null:
		return
	var preset: Dictionary = get_preset(index)
	environment.ssao_enabled = bool(preset["ssao"])
	environment.ssil_enabled = bool(preset["ssil"])
	environment.volumetric_fog_enabled = bool(preset["volumetric_fog"])
	environment.glow_enabled = bool(preset["glow"])
	environment.sdfgi_enabled = index >= ULTRA
