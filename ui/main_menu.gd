extends CanvasLayer

@export var control = Node3D



#func _ready() -> void:
	#$controls.visible = false



func _ready() -> void:
	# El botón que abría la casa (ya lo hace "Start Game") abre el multijugador.
	var multi := $house as Button
	multi.text = "Multijugador"
	multi.pressed.disconnect(start_house)
	multi.pressed.connect(func(): get_tree().change_scene_to_file("res://ui/lobby.tscn"))
	_ordenar_botones.call_deferred()
	# Online y controles táctiles: se crean una vez y sobreviven al cambiar de escena.
	for path in ["res://online/coop.gd", "res://mobile/touch.gd", "res://script/chat_voz.gd"]:
		var id: String = path.get_file().get_basename()
		if not get_tree().root.has_node(id):
			var node: Node = load(path).new()
			node.name = id
			get_tree().root.add_child.call_deferred(node)


# Todos los botones en una sola columna.
func _ordenar_botones() -> void:
	var y := 245.0
	for nombre in ["Button", "house", "settings", "control", "credits", "quit"]:
		var boton: Button = get_node(nombre)
		boton.position = Vector2(610.0 - boton.size.x * boton.scale.x / 2.0, y)
		y += 62.0


func open_controls():
	$main_menu.visible = false
	$controls.visible = true
	
	

func close_controls():
	$main_menu.visible = true
	$controls.visible = false




func start_game():
	get_tree().change_scene_to_file("res://scenes/warning.tscn")
	
func start_house():
	get_tree().change_scene_to_file("res://scenes/abandoned_house.tscn")
	
func quit_game():
	get_tree().quit()



func open_settings():
	#$main_menu.visible = false
	$settings2.visible = true

func exit_settings():
	$settings2.visible = false
	
	
	
func open_control():
	$controls.visible = true
	
	
func close_control():
	$controls.visible = false
	
	
	
func show_credit():
	$Credits.visible = true
	
func exit_credit():
	$Credits.visible = false
	
	
	
	
	
	
	
	


# La casa se va leyendo en segundo plano mientras se está en el menú.
func _enter_tree() -> void:
	if OS.has_feature("threads"):
		ResourceLoader.load_threaded_request("res://assets/house/abandoned_house.glb")
