## Calidad visual de la casa. Tres niveles según el equipo:
## 0 web o poca memoria, 1 móvil o gráfica integrada, 2 PC con gráfica dedicada (Forward+).

const POST := """
shader_type canvas_item;
uniform sampler2D pantalla : hint_screen_texture, filter_linear;
uniform float grano = 0.035;
uniform float aberracion = 0.0;

void fragment() {
	vec2 centro = SCREEN_UV - 0.5;
	float borde = dot(centro, centro);
	vec3 c = texture(pantalla, SCREEN_UV).rgb;
	if (aberracion > 0.0) {
		c.r = texture(pantalla, SCREEN_UV + centro * borde * aberracion).r;
		c.b = texture(pantalla, SCREEN_UV - centro * borde * aberracion).b;
	}
	float luz = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(luz), c, 0.88);
	c *= mix(vec3(0.90, 0.97, 1.10), vec3(1.08, 1.0, 0.90), smoothstep(0.05, 0.55, luz));
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.18);
	c *= 1.0 - smoothstep(0.12, 0.62, borde) * 0.65;
	float ruido = fract(sin(dot(FRAGCOORD.xy + fract(TIME) * 61.7, vec2(12.9898, 78.233))) * 43758.5453);
	c += (ruido - 0.5) * grano;
	COLOR = vec4(c, 1.0);
}
"""

# Zonas de lluvia alrededor de la casa (centro, media medida), nunca dentro.
const LLUVIA := [
	[Vector3(-40.0, 10.0, -112.0), Vector3(20.0, 0.5, 6.0)],
	[Vector3(-40.0, 10.0, -145.0), Vector3(20.0, 0.5, 5.0)],
	[Vector3(-60.0, 10.0, -129.0), Vector3(3.0, 0.5, 10.0)],
	[Vector3(-20.0, 10.0, -129.0), Vector3(3.0, 0.5, 10.0)],
]


static func nivel_calidad() -> int:
	var ram: int = OS.get_memory_info().get("physical", -1)
	if OS.has_feature("web") or (ram > 0 and ram < 6 * 1024 * 1024 * 1024):
		return 0
	if RenderingServer.get_current_rendering_method() == "forward_plus" \
			and RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
		return 2
	return 1


static func aplicar(house: Node3D) -> void:
	var nivel := house.get_parent()
	if nivel == null or not nivel.has_node("player"):
		return
	var calidad := nivel_calidad()
	var entornos := nivel.find_children("*", "WorldEnvironment", false, false)
	if not entornos.is_empty():
		_entorno((entornos[0] as WorldEnvironment).environment, calidad)
	if calidad == 2:
		house.get_viewport().msaa_3d = Viewport.MSAA_2X
	_postproceso(nivel, calidad)
	_lluvia(nivel, calidad)
	_relampagos(nivel)


static func _entorno(env: Environment, calidad: int) -> void:
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	if calidad < 2:
		return
	env.ssao_enabled = true
	env.ssao_radius = 0.8
	env.ssao_intensity = 2.5
	env.ssil_enabled = true
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.018
	env.volumetric_fog_albedo = Color(0.55, 0.6, 0.72)
	env.volumetric_fog_length = 40.0


static func _postproceso(nivel: Node, calidad: int) -> void:
	var sombreador := Shader.new()
	sombreador.code = POST
	var material := ShaderMaterial.new()
	material.shader = sombreador
	material.set_shader_parameter("aberracion", 0.02 if calidad == 2 else 0.0)
	var capa := CanvasLayer.new()
	capa.layer = -1  # encima del 3D y debajo de los textos
	var filtro := ColorRect.new()
	filtro.set_anchors_preset(Control.PRESET_FULL_RECT)
	filtro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filtro.material = material
	capa.add_child(filtro)
	nivel.add_child(capa)


static func _lluvia(nivel: Node, calidad: int) -> void:
	var gota := QuadMesh.new()
	gota.size = Vector2(0.012, 0.45)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	material.albedo_color = Color(0.6, 0.7, 0.9, 0.28)
	gota.material = material
	for zona in LLUVIA:
		var lluvia := CPUParticles3D.new()
		lluvia.mesh = gota
		lluvia.amount = [120, 260, 500][calidad]
		lluvia.lifetime = 0.85
		lluvia.preprocess = 1.0
		lluvia.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		lluvia.emission_box_extents = zona[1]
		lluvia.direction = Vector3.DOWN
		lluvia.spread = 2.0
		lluvia.initial_velocity_min = 11.0
		lluvia.initial_velocity_max = 14.0
		lluvia.gravity = Vector3(0, -4, 0)
		lluvia.position = zona[0]
		nivel.add_child(lluvia)


# Doble destello de la luz de luna cada cierto tiempo.
static func _relampagos(nivel: Node) -> void:
	var lunas := nivel.find_children("*", "DirectionalLight3D", false, false)
	if lunas.is_empty():
		return
	var luna: DirectionalLight3D = lunas[0]
	var base := luna.light_energy
	var reloj := Timer.new()
	reloj.one_shot = true
	nivel.add_child(reloj)
	reloj.timeout.connect(func():
		var destello := reloj.create_tween()
		for fuerza in [2.2, 1.4]:
			destello.tween_property(luna, "light_energy", fuerza, 0.05)
			destello.tween_property(luna, "light_energy", base, 0.18)
		reloj.start(randf_range(14.0, 35.0)))
	reloj.start(randf_range(6.0, 12.0))
