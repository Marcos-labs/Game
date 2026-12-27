shader_type spatial;
// World-space concrete / tiles with grime and wet patches: no UVs, one tiny noise texture.
render_mode diffuse_burley;

uniform vec3 base : source_color = vec3(0.4);
uniform float tile = 1.25;
uniform float wet = 0.0;
uniform float grime = 0.5;
uniform sampler2D noise : repeat_enable, filter_linear;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 a = abs(wnrm);
	vec2 uv = a.y > 0.5 ? wpos.xz : (a.x > 0.5 ? wpos.zy : wpos.xy);
	float big = texture(noise, uv * 0.11).r;
	float fine = texture(noise, uv * 0.9).r;
	vec2 g = abs(fract(uv / tile) - 0.5) * tile;
	float seam = smoothstep(0.0, 0.025, tile * 0.5 - max(g.x, g.y));
	vec3 col = base * (0.7 + fine * 0.6) * mix(0.55, 1.0, seam);
	// damp climbing up the walls, stains everywhere
	float low = a.y > 0.5 ? 0.0 : smoothstep(1.1, 0.0, wpos.y + (big - 0.5) * 1.4);
	col = mix(col, col * vec3(0.45, 0.42, 0.33), clamp(low + smoothstep(0.55, 0.75, big), 0.0, 1.0) * grime);
	float puddle = smoothstep(0.52, 0.62, texture(noise, uv * 0.07 + 0.37).r) * wet * step(0.5, a.y);
	ALBEDO = col * (1.0 - puddle * 0.55);
	ROUGHNESS = mix(0.95, 0.08, puddle);
	SPECULAR = 0.2 + puddle * 0.6;
}
