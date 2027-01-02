extends CanvasLayer

var player_head



func _ready() -> void:
	_selector_de_voces()
	get_tree().process_frame.connect(_ajustes_del_chat, CONNECT_ONE_SHOT)  # el chat se crea justo después
	if get_tree().current_scene.name in ["world", "casa"]:
		player_head = get_tree().current_scene.get_node("player/fp_camera")




func _selector_de_voces() -> void:
	var voces = load("res://script/voces.gd")
	var selector := OptionButton.new()
	selector.add_item("Voces: Español")
	selector.add_item("Voices: English")
	selector.selected = 0 if voces.idioma() == "es" else 1
	selector.position = Vector2(470, 380)
	selector.add_theme_font_size_override("font_size", 28)
	selector.item_selected.connect(func(i): voces.guardar_idioma("es" if i == 0 else "en"))
	add_child(selector)


func _ajustes_del_chat() -> void:
	var voz := get_tree().root.get_node_or_null("chat_voz")
	if voz == null:
		return
	var caja := VBoxContainer.new()
	caja.position = Vector2(470, 440)
	caja.custom_minimum_size.x = 300
	add_child(caja)
	for c in [["Volumen del chat de voz", "volumen", 2.0], ["Sensibilidad del micrófono", "sensibilidad", 1.0]]:
		var t := Label.new()
		t.text = c[0]
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caja.add_child(t)
		var barra := HSlider.new()
		barra.max_value = c[2]
		barra.step = 0.05
		barra.value = voz.get(c[1])
		barra.custom_minimum_size.y = 28
		barra.value_changed.connect(func(v): voz.set(c[1], v); voz.guardar())
		caja.add_child(barra)


func set_visuals(value):
	get_viewport().scaling_3d_scale = value
	


func set_vsync(toggle):
	if !toggle:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		print("v sync disabled")
	elif toggle:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		print("vsync enabled")
	

	
	
func set_master_volume(value): # set the master value
	AudioServer.set_bus_volume_db(0,linear_to_db(value))


func set_sfx_value(value): # set the sfx value
	AudioServer.set_bus_volume_db(1,linear_to_db(value))
	
	
func music_value(value):
	AudioServer.set_bus_volume_db(2,linear_to_db(value))
	
	
func set_sensitivity(value): # set the player head aka fp camera sesitivity
	if player_head !=null:
		player_head.sensitivity = value
	
func set_window(index):
	print("window mode changed")
	if index == 0:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	elif index == 1:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif index == 2:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	else:
		print("kaam hee na kiya bhai")

func set_fps(index):
	if index == 0:
		Engine.max_fps = 30
	elif index == 1:
		Engine.max_fps = 60
	elif index == 2:
		Engine.max_fps = 0
