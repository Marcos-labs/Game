// Viste el cuerpo base: el color de vértice marca camisa (r), pantalón (g) y zapatos (b).
shader_type spatial;

uniform sampler2D piel : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relieve : hint_normal;
uniform sampler2D rugosidad : hint_roughness_g;
uniform vec3 camisa : source_color;
uniform vec3 pantalon : source_color;
uniform vec3 zapatos : source_color;

void vertex() {
	VERTEX += NORMAL * 0.018 * step(0.5, max(COLOR.r, max(COLOR.g, COLOR.b)));
}

void fragment() {
	vec3 base = texture(piel, UV).rgb;
	float trama = 0.85 + 0.3 * fract(sin(dot(floor(UV * 700.0), vec2(12.9898, 78.233))) * 43758.5453);
	ALBEDO = base;
	if (COLOR.r > 0.5) ALBEDO = camisa * trama;
	if (COLOR.g > 0.5) ALBEDO = pantalon * trama;
	if (COLOR.b > 0.5) ALBEDO = zapatos;
	// La tela no hereda los músculos pintados en la piel.
	NORMAL_MAP = max(COLOR.r, max(COLOR.g, COLOR.b)) > 0.5 ? vec3(0.5, 0.5, 1.0) : texture(relieve, UV).rgb;
	ROUGHNESS = max(texture(rugosidad, UV).g, max(COLOR.r, COLOR.g) * 0.9);
}
