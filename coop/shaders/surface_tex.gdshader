shader_type spatial;
uniform sampler2D albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec3 tint : source_color = vec3(1.0);
uniform float tile = 2.5;
uniform float rough = 0.85;
uniform float wet = 0.0;
uniform sampler2D wain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wain_height = 0.0;
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec3 a = abs(wnrm);
	vec2 uv = a.y > 0.5 ? wpos.xz : (a.x > 0.5 ? wpos.zy : wpos.xy);
	vec3 t = a.y > 0.5 ? vec3(1, 0, 0) : (a.x > 0.5 ? vec3(0, 0, 1) : vec3(1, 0, 0));
	vec3 b = a.y > 0.5 ? vec3(0, 0, 1) : vec3(0, 1, 0);
	vec2 st = vec2(uv.x, a.y > 0.5 ? uv.y : -uv.y) / tile;
	float big = texture(noise, uv * 0.09).r;
	vec3 col = texture(albedo, st).rgb * tint * mix(1.05, 0.78, smoothstep(0.45, 0.75, big));
	float damp = a.y > 0.5 ? 0.0 : smoothstep(0.9, 0.0, wpos.y + (big - 0.5) * 1.2);
	col *= 1.0 - damp * 0.55;
	if (a.y <= 0.5 && wpos.y < wain_height) {
		col = texture(wain, st.yx).rgb * 0.55;
		if (wain_height - wpos.y < 0.07) col *= 0.45;
	}
	float puddle = smoothstep(0.52, 0.62, texture(noise, uv * 0.07 + 0.37).r) * wet * step(0.5, a.y);
	vec3 n = texture(normal_tex, st).rgb * 2.0 - 1.0;
	float flip = a.y > 0.5 ? -1.0 : 1.0;
	vec3 wn = normalize(wnrm * max(n.z, 0.2) + (t * n.x + b * n.y * flip) * (1.0 - puddle));
	NORMAL = normalize(mat3(VIEW_MATRIX) * wn);
	ALBEDO = col * (1.0 - puddle * 0.5);
	ROUGHNESS = mix(rough, 0.07, puddle);
	SPECULAR = 0.3 + puddle * 0.5;
}
