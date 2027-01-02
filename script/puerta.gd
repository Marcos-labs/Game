extends AnimatableBody3D
## Una puerta: se abre y se cierra con USAR. El monstruo la abre de golpe.

signal usada(puerta)

const ANGULO := 100.0

var indice := 0
var abierta := false
var centro := Vector3.ZERO  # mitad del hueco, a ras de suelo
var base := 0.0  # giro cerrada
var _bisagra: Node3D


func montar(bisagra: Node3D) -> void:
	_bisagra = bisagra
	base = bisagra.rotation.y


func interact() -> void:
	usada.emit(self)


# signo: hacia qué lado gira. Abierta no estorba, pero el rayo del jugador la sigue viendo.
func poner(abrir: bool, signo: float, de_golpe := false) -> void:
	if abrir == abierta:
		return
	abierta = abrir
	collision_layer = 2 if abrir else 3
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var giro := base + (deg_to_rad(ANGULO) * signo if abrir else 0.0)
	t.tween_property(_bisagra, "rotation:y", giro, 0.25 if de_golpe else 0.9) \
		.set_trans(Tween.TRANS_BACK if de_golpe else Tween.TRANS_SINE)
