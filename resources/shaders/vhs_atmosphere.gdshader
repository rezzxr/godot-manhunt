shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float grain_strength : hint_range(0.0, 0.08) = 0.018;
uniform float vignette_strength : hint_range(0.0, 0.8) = 0.34;
uniform float chromatic_amount : hint_range(0.0, 0.008) = 0.0012;
uniform float scanline_strength : hint_range(0.0, 0.08) = 0.012;

float hash21(vec2 value) {
	return fract(sin(dot(value, vec2(127.1, 311.7))) * 43758.5453123);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - vec2(0.5);
	float radius = length(centered);
	vec2 direction = centered / max(radius, 0.0001);
	vec2 aberration = direction * chromatic_amount * radius * radius;

	vec3 sampled;
	sampled.r = texture(screen_texture, uv + aberration).r;
	sampled.g = texture(screen_texture, uv).g;
	sampled.b = texture(screen_texture, uv - aberration).b;

	float grain = hash21(FRAGCOORD.xy + vec2(TIME * 37.0, TIME * 19.0)) - 0.5;
	float scanline = sin(FRAGCOORD.y * 1.7 + TIME * 2.2) * 0.5 + 0.5;
	float vignette = smoothstep(0.18, 0.78, radius);
	float edge_falloff = 1.0 - vignette * vignette_strength;

	sampled += grain * grain_strength;
	sampled *= 1.0 - scanline * scanline_strength;
	sampled *= edge_falloff;
	COLOR = vec4(sampled, 1.0);
}
