extends Control
## Aparece al tocar "Jugar": eliges crear tu club o dirigir uno que ya existe.


func _ready() -> void:
	%BotonCrear.pressed.connect(_ir_a.bind("res://escenas/nueva_carrera.tscn"))
	%BotonExistente.pressed.connect(_ir_a.bind("res://escenas/elegir_club.tscn"))
	%BotonVolver.pressed.connect(_ir_a.bind("res://escenas/menu_principal.tscn"))


func _ir_a(escena: String) -> void:
	get_tree().change_scene_to_file(escena)
