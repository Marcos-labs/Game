shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
void vertex() {
	float gust = sin(TIME * 1.7 + MODEL_MATRIX[3].x + MODEL_MATRIX[3].z);
	VERTEX.x += gust * 0.05 * (1.0 - UV.y);
}
void fragment() {
	ALBEDO = mix(vec3(0.12, 0.17, 0.07), vec3(0.015, 0.025, 0.01), UV.y);
}
