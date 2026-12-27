shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0);

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = color;
	ALPHA = pow(facing, 2.5) * (1.0 - UV.y) * 0.09 * smoothstep(0.6, 3.0, length(VERTEX));
}
