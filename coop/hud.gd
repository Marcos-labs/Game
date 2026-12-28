extends CanvasLayer

var game
var font: Font
var root: Control
var objective: Label
var status: Label
var prompt: Label
var feed: Label
var banner: Label
var progress: ProgressBar
var stamina: ProgressBar
var team: Label
var tint: ColorRect
var scare: Control
var marker: Label
var end_box: VBoxContainer
var lines: Array = []   # [text, seconds left]

func _ready() -> void:
	layer = 5
	font = load("res://assets/VT323-Regular.ttf")
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 30
	root = Control.new()
	root.theme = theme
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	tint = ColorRect.new()
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint.color = Color(0, 0, 0, 0)
	root.add_child(tint)

	objective = _label(Control.PRESET_TOP_WIDE, 14, 30, Color(1, 0.9, 0.6))
	team = _label(Control.PRESET_TOP_LEFT, 190, 26, Color.WHITE)
	team.offset_left = 16
	team.offset_right = 360
	team.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	feed = _label(Control.PRESET_TOP_WIDE, 60, 28, Color(0.92, 0.92, 0.92))
	banner = _label(Control.PRESET_HCENTER_WIDE, -120, 48, Color(1, 0.35, 0.3))
	status = _label(Control.PRESET_BOTTOM_WIDE, -74, 34, Color(1, 0.8, 0.8))
	prompt = _label(Control.PRESET_HCENTER_WIDE, 50, 32, Color.WHITE)
	var dot := _label(Control.PRESET_HCENTER_WIDE, -18, 28, Color(1, 1, 1, 0.5))
	dot.text = "·"

	progress = _bar(Control.PRESET_CENTER, Vector2(-160, 95), Vector2(320, 16), Color(0.3, 0.9, 0.5))
	stamina = _bar(Control.PRESET_CENTER_BOTTOM, Vector2(-110, -26), Vector2(220, 8), Color(0.9, 0.9, 0.9, 0.7))
	marker = Label.new()
	marker.add_theme_font_override("font", font)
	marker.add_theme_font_size_override("font_size", 30)
	marker.add_theme_constant_override("outline_size", 6)
	marker.add_theme_color_override("font_outline_color", Color.BLACK)
	root.add_child(marker)

func _label(preset: int, top: float, size_px: int, color: Color) -> Label:
	var l := Label.new()
	root.add_child(l)
	l.set_anchors_and_offsets_preset(preset)
	l.offset_top = top
	l.offset_bottom = top + 40
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	return l

func _bar(preset: int, offset: Vector2, size_: Vector2, color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	root.add_child(b)
	b.set_anchors_preset(preset)
	b.offset_left = offset.x
	b.offset_top = offset.y
	b.offset_right = offset.x + size_.x
	b.offset_bottom = offset.y + size_.y
	b.show_percentage = false
	b.max_value = 1.0
	b.step = 0.0
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.55)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", back)
	return b

## A small pointer to whatever matters most right now.
func _point(p: Dictionary) -> void:
	var from: Vector3 = game.me.position
	var spots: Array = []
	var color := Color(1.0, 0.85, 0.4)
	for id in game.players:
		if game.players[id].st == "caged" and id != game.my_id:
			spots.append(game.players[id].pos)
			color = Color(1.0, 0.35, 0.3)
	if spots.is_empty():
		match game.phase:
			0:
				if game.fuses_held > 0:
					spots.append(game.panel_pos)
				for f in game.fuses:
					if not f.taken:
						spots.append(f.pos)
			1: spots = game.lever_pos.duplicate()
			2: spots.append(game.printer_pos)
			3: spots.append(game.exit_pos)
	var cam := get_viewport().get_camera_3d()
	marker.visible = cam != null and not spots.is_empty() and p.st == "free" and not game.cinematic.active
	if not marker.visible:
		return
	spots.sort_custom(func(a, b): return from.distance_squared_to(a) < from.distance_squared_to(b))
	var target: Vector3 = spots[0] + Vector3(0, 1.4, 0)
	var view: Vector2 = root.size
	var local := cam.global_transform.affine_inverse() * target
	var at := Vector2.ZERO
	if local.z < -0.1:
		at = cam.unproject_position(target) * view / get_viewport().get_visible_rect().size
	else:
		at = Vector2(view.x if local.x > 0.0 else 0.0, view.y * 0.5)
	var safe := Vector2(clampf(at.x, 190.0, view.x - 260.0), clampf(at.y, 100.0, view.y - 190.0))
	var arrow := "◆" if safe.is_equal_approx(at) else (">>" if at.x > safe.x else "<<")
	marker.text = "%s %d m" % [arrow, int(from.distance_to(spots[0]))]
	marker.modulate = Color(color, 0.85)
	marker.position = safe - marker.size * 0.5

func say(text: String, seconds := 4.0) -> void:
	lines.append([text, seconds])
	if lines.size() > 4:
		lines.pop_front()

func flash(color: Color) -> void:
	tint.color = Color(color, 0.8)

func jumpscare() -> void:
	flash(Color.BLACK)
	scare = Control.new()
	scare.set_anchors_preset(Control.PRESET_FULL_RECT)
	scare.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(scare)
	var face := TextureRect.new()
	face.texture = load("res://assets/jake.jpeg")
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.modulate = Color(1.0, 0.35, 0.3)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scare.add_child(face)
	face.pivot_offset = root.size / 2.0
	var tw := create_tween()
	tw.tween_property(face, "scale", Vector2.ONE * 1.7, 0.9).set_ease(Tween.EASE_IN)
	tw.tween_property(scare, "modulate:a", 0.0, 0.4)
	tw.tween_callback(scare.queue_free)

func show_end(out: Array, lost: Array) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	end_box = VBoxContainer.new()
	end_box.add_theme_constant_override("separation", 16)
	center.add_child(end_box)
	var title := "NADIE SALIÓ" if out.is_empty() else ("ESCAPASTEIS TODOS" if lost.is_empty() else "ALGUNOS ESCAPARON")
	var text := ""
	if out.is_empty():
		text = "Jake: «Qué bien. Ahora somos muchos.»"
	elif lost.is_empty():
		text = "Apagasteis la impresora. Nadie mira hacia atrás.\nEn el almacén, una luz vuelve a parpadear."
	else:
		text = "Escaparon: %s\nSe quedaron: %s\n\nUna semana después, %s os escribe:\n«Todo bien. ¿Me hacéis un favor?»" % [
			", ".join(out), ", ".join(lost), lost[0]]
	for e in [[title, 60, Color(1, 0.3, 0.3)], [text, 32, Color.WHITE]]:
		var l := Label.new()
		l.text = e[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", e[1])
		l.add_theme_color_override("font_color", e[2])
		end_box.add_child(l)
	var b := Button.new()
	b.text = "Volver a la sala"
	b.custom_minimum_size = Vector2(320, 64)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(game.leave_to_lobby)
	end_box.add_child(b)

func _process(delta: float) -> void:
	for l in lines:
		l[1] -= delta
	lines = lines.filter(func(l): return l[1] > 0.0)
	feed.text = "\n".join(lines.map(func(l): return l[0]))
	feed.visible = end_box == null
	tint.color.a = move_toward(tint.color.a, 0.0, delta * 1.2)
	if end_box:
		for n in [objective, team, banner, status, prompt, progress, stamina, marker]:
			n.visible = false
		return

	var p: Dictionary = game.players.get(game.my_id, {})
	if p.is_empty():
		return
	_point(p)
	match game.phase:
		0: objective.text = "Encontrad 3 fusibles (%d puestos) — están en las esquinas" % game.fuses_in
		1: objective.text = "Bajad las DOS palancas a la vez: ALMACÉN y LABORATORIO"
		2: objective.text = "Apagad la IMPRESORA MADRE (%d%%)" % int(game.printed / game.printer_time * 100.0)
		3: objective.text = "¡HUID por la SALIDA!"

	var rows := PackedStringArray()
	var names := {"free": "vivo", "grabbed": "¡ATRAPADO!", "caged": "enjaulado", "dead": "impreso", "copy": "¡COPIA!", "out": "fuera"}
	for id in game.players:
		var o: Dictionary = game.players[id]
		var extra := " %ds" % int(o.timer) if o.st == "caged" else ""
		rows.append("%s: %s%s" % [o.name, names[o.st], extra])
	team.text = "\n".join(rows)

	var it: Dictionary = game.interaction(game.my_id)
	var key := "" if Touch.active else "[E] "
	prompt.text = key + str(it.label) if not it.is_empty() else ""
	progress.visible = false
	banner.text = ""
	status.text = ""
	stamina.visible = p.st == "free"
	stamina.modulate = Color(1.0, 0.35, 0.3) if game.me.tired else Color.WHITE
	stamina.value = game.me.stamina

	match p.st:
		"grabbed":
			banner.text = "¡FORCEJEA! Pulsa %s sin parar" % ("MANO" if Touch.active else "E")
			progress.visible = true
			progress.value = p.struggle / game.STRUGGLE_NEEDED
		"caged":
			banner.text = "ENJAULADO · %d s" % int(p.timer)
			status.text = "Pide ayuda con %s" % ("GRITAR" if Touch.active else "[G]")
			progress.visible = game.rescue.get(game.my_id, 0.0) > 0.0
			progress.value = game.rescue.get(game.my_id, 0.0) / game.RESCUE_TIME
		"dead":
			status.text = "Fantasma: «buuu» los distrae (%s) · te reimprimen en %d s" % ["GRITAR" if Touch.active else "G", int(p.timer)]
		"copy":
			var k := "USAR" if Touch.active else "[clic]"
			status.text = "ERES UNA COPIA · %s atrapar · %s «buuu» para ayudarles" % [k, "GRITAR" if Touch.active else "G"]
		"out":
			status.text = "Estás fuera. Esperando a los demás..."
		"free":
			if p.item >= 0:
				var item: Dictionary = game.items[p.item]
				var extra := ""
				if item.t == "linterna":
					extra = "  batería %d%%" % int(p.battery)
				elif item.t == "clavadora":
					extra = "  clavos %d" % item.n
				status.text = "%s%s" % [str(item.t).to_upper(), extra]
				if p.get("item2", -1) >= 0:
					status.text += "   ·   bolsillo: %s" % str(game.items[p.item2].t).to_upper()
			if it.get("k", "") == "cage":
				progress.visible = true
				progress.value = game.rescue.get(it.i, 0.0) / game.RESCUE_TIME
			elif it.get("k", "") == "printer":
				progress.visible = true
				progress.value = game.printed / game.printer_time
