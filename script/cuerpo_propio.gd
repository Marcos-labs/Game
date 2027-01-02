extends Node
## Tu personaje en primera persona: se ve al mirar hacia abajo (sin cabeza, para no taparte).

const Personaje = preload("res://script/personaje.gd")

var cuerpo: Node3D


func _ready() -> void:
	var player: CharacterBody3D = get_parent()
	cuerpo = Personaje.crear(Personaje.perfil().personaje)
	player.add_child.call_deferred(cuerpo)
	cuerpo.ready.connect(func():
		cuerpo.esqueleto.set_bone_pose_scale(cuerpo.esqueleto.find_bone("Head"), Vector3.ONE * 0.001))


func _process(delta: float) -> void:
	var player: CharacterBody3D = get_parent()
	var alto: float = player.get_node("CollisionShape3D").shape.height
	var agachado: bool = player.crouching
	cuerpo.position = Vector3(0, -alto / 2.0, 0.45 if agachado else 0.3)
	cuerpo.visible = player.is_physics_processing()  # atrapado o espectador: no se ve
	var v := Vector2(player.velocity.x, player.velocity.z).length()
	cuerpo.mover(v, agachado, not player.is_on_floor(), false, delta)  # sin brazo en alto delante de la cámara
	if Input.is_action_just_pressed("interact"):
		cuerpo.gesto()
