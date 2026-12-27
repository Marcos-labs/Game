shader_type canvas_item;
// Cheap film look (no screen reads): vignette, grain, fear pulse, copy vision.

uniform float danger = 0.0;
uniform float copy_vision = 0.0;

void fragment() {
	vec2 p = UV - 0.5;
	float edge = smoothstep(0.25, 0.8, length(p * vec2(1.0, 1.15)));
	float grain = fract(sin(dot(floor(FRAGCOORD.xy * 0.5) + floor(TIME * 24.0), vec2(12.99, 78.23))) * 43758.55);
	float beat = pow(abs(sin(TIME * (3.0 + danger * 5.0))), 6.0);
	float red = edge * danger * (0.45 + beat * 0.55);
	float scan = copy_vision * (0.10 + 0.12 * step(0.5, fract(FRAGCOORD.y * 0.17)));
	vec3 col = vec3(red * 0.55 + copy_vision * 0.35, 0.0, 0.0) + vec3(grain) * 0.22;
	float alpha = edge * 0.75 + red * 0.3 + grain * 0.025 + scan;
	COLOR = vec4(col, clamp(alpha, 0.0, 0.92));
}
