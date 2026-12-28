shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
void fragment() {
	float r = length(UV);
	float a = atan(UV.y, UV.x);
	float spoke = 1.0 - smoothstep(0.0, 0.012 / max(r, 0.05), abs(fract(a * 4.5) - 0.5) / 4.5);
	float ring = 1.0 - smoothstep(0.0, 0.035, abs(fract(r * 9.0 + sin(a * 9.0) * 0.12) - 0.5));
	ALBEDO = vec3(0.75);
	ALPHA = max(spoke, ring) * (1.0 - smoothstep(0.55, 1.0, r)) * 0.35;
}
