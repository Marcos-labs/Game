extends Camera3D

var sensitivity = 0.2

func _ready() -> void:
	if not get_tree().root.has_node("touch"):  # en móvil no hay ratón que atrapar
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("flashlight"):
		$flashlight.visible = !$flashlight.visible


func _input(event: InputEvent) -> void:
	# Con pantalla táctil la cámara la mueve touch.gd; un ratón "emulado" la movería dos veces.
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		get_parent().rotate_y(deg_to_rad(-event.relative.x * sensitivity))
		rotate_x(deg_to_rad(-event.relative.y * sensitivity))
		rotation.x = clamp(rotation.x, deg_to_rad(-90),deg_to_rad(90))
