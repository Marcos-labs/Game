extends Node
## Graphics level and screen shape.
## Auto = light on phones and browsers, full on desktop. Changeable in the menu.

const CFG := "user://graphics.cfg"
const MODES := ["auto", "low", "high"]
const LABELS := {"auto": "Auto", "low": "Low", "high": "High"}

var mode := "auto"
var _fps_t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := ConfigFile.new()
	if cfg.load(CFG) == OK:
		mode = cfg.get_value("graphics", "mode", "auto")
	get_tree().node_added.connect(_on_node_added)
	get_tree().scene_changed.connect(_on_scene_changed)
	_apply_global()

## Dynamic resolution: a weak phone trades a few pixels for smooth frames.
func _process(delta: float) -> void:
	_fps_t += delta
	if _fps_t < 2.0 or not is_low():
		return
	_fps_t = 0.0
	var fps := Engine.get_frames_per_second()
	var scale_ := get_tree().root.scaling_3d_scale
	if fps < 40.0:
		get_tree().root.scaling_3d_scale = maxf(scale_ - 0.1, 0.5)
	elif fps > 55.0 and scale_ < 0.8:
		get_tree().root.scaling_3d_scale = minf(scale_ + 0.05, 0.8)

func is_low() -> bool:
	if mode == "auto":
		return OS.has_feature("mobile") or OS.has_feature("web") or Touch.active
	return mode == "low"

func cycle() -> String:
	mode = MODES[(MODES.find(mode) + 1) % MODES.size()]
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "mode", mode)
	cfg.save(CFG)
	_apply_global()
	return LABELS[mode]

func _apply_global() -> void:
	# 60 fps is plenty and keeps phones from heating up and throttling
	Engine.max_fps = 60 if is_low() else 0
	get_tree().root.scaling_3d_scale = 0.8 if is_low() else 1.0

func _on_node_added(node: Node) -> void:
	if not is_low():
		return
	if node is Light3D:
		node.set_deferred("shadow_enabled", false)
	elif node is SubViewportContainer:
		_cheap_blur.call_deferred(node)

## The CRT blur reads 100 texture samples per pixel. 24 samples with a wider
## step look almost the same and are about four times cheaper.
func _cheap_blur(node: SubViewportContainer) -> void:
	var m := node.material as ShaderMaterial
	if m and m.shader and m.shader.resource_path.ends_with("post_process_blur.gdshader"):
		m.set_shader_parameter("blur_samples", 12.0)
		m.set_shader_parameter("blur_scale", Vector2.ONE)
		m.set_shader_parameter("blur_brightness", 1.8)

## The co-op screens adapt to any phone shape. The story keeps its 16:9 frame,
## because its computer screen and menus are laid out for it.
func _on_scene_changed() -> void:
	var scene := get_tree().current_scene
	if not scene:
		return
	var coop := scene.scene_file_path.begins_with("res://coop/")
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND if coop else Window.CONTENT_SCALE_ASPECT_KEEP

## Browsers only allow full screen from a user gesture.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not event.pressed and Touch.active and OS.has_feature("web"):
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
		set_process_input(false)
