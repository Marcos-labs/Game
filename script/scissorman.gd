extends Node3D

const IDLE := "Scissorman_Idle"
const WALK := "Scissorman_Walk"
const RUN := "Scissorman_Run"
const ATTACK := "Scissorman_SimplesAttack"

@onready var anim: AnimationPlayer = $model/AnimationPlayer


func _ready() -> void:
	# El GLB importa las animaciones sin bucle.
	for anim_name in [IDLE, WALK, RUN, ATTACK]:
		anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR


func play_idle() -> void:
	anim.play(IDLE, 0.2)


func play_walk() -> void:
	anim.play(WALK, 0.2, 1.55)


func play_run() -> void:
	anim.play(RUN, 0.2, 1.7)


func play_jumpscare() -> void:
	anim.play(ATTACK, 0.1, 1.5)
	await get_tree().create_timer(0.55, false).timeout
	$stab_sound.play()
