extends StaticBody3D
## Objeto de historia que se usa con la tecla de interactuar.

signal usado(objeto)


func interact() -> void:
	usado.emit(self)
