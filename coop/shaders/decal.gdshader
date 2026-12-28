shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec3 color : source_color = vec3(0.1);
uniform float strength = 0.8;
varying vec2 offset;
void vertex() {
	// every stain samples a different patch of noise
	offset = fract((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz * 0.137);
}
void fragment() {
	float n = texture(noise, UV * 0.8 + offset).r;
	float drip = texture(noise, vec2(UV.x * 3.0 + offset.x, UV.y * 0.25)).r;
	float round_ = 1.0 - smoothstep(0.15, 0.5, length((UV - vec2(0.5, 0.4)) * vec2(1.0, 0.8)) + (0.5 - n) * 0.6);
	float run = step(0.62, drip) * smoothstep(0.35, 0.55, UV.y) * (1.0 - smoothstep(0.6, 1.0, UV.y)) * step(abs(UV.x - 0.5), 0.25);
	ALBEDO = color;
	ROUGHNESS = 0.5;
	ALPHA = clamp(max(round_, run), 0.0, 1.0) * strength;
}
