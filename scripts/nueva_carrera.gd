extends Control
## Pantalla para fundar tu club: eliges el nombre y empiezas la carrera.

@onready var campo_nombre: LineEdit = %CampoNombre
@onready var boton_empezar: Button = %BotonEmpezar
@onready var aviso: Label = %AvisoSobrescribir


func _ready() -> void:
	boton_empezar.pressed.connect(_al_tocar_empezar)
	%BotonVolver.pressed.connect(_al_tocar_volver)
	campo_nombre.text_changed.connect(_al_cambiar_nombre)
	# Si ya había una partida, avisamos que se va a reemplazar.
	aviso.visible = Juego.hay_partida_guardada()
	_al_cambiar_nombre(campo_nombre.text)


func _al_cambiar_nombre(texto: String) -> void:
	boton_empezar.disabled = texto.strip_edges().is_empty()


func _al_tocar_empezar() -> void:
	Juego.nueva_carrera(campo_nombre.text.strip_edges())
	get_tree().change_scene_to_file("res://escenas/hub_manager.tscn")


func _al_tocar_volver() -> void:
	get_tree().change_scene_to_file("res://escenas/menu_principal.tscn")
