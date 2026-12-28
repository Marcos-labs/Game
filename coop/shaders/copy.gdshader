shader_type spatial;
// A badly printed person: layer lines, a red glow from inside and glitches.

void vertex() {
	float band = step(0.96, fract(sin(floor(VERTEX.y * 9.0) + floor(TIME * 7.0) * 3.7) * 4375.5));
	VERTEX.x += band * 0.06;
}

void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float lines = step(0.55, fract(w.y * 28.0));
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = mix(vec3(0.09, 0.02, 0.02), vec3(0.5, 0.45, 0.42), lines);
	ROUGHNESS = 0.45;
	EMISSION = vec3(1.0, 0.08, 0.03) * (rim * 1.2 + (1.0 - lines) * 0.12);
}
