extends Control
## Pantalla de inicio: título del juego y los botones principales.
## Cada botón está "conectado" a una función de este script.
## El símbolo % busca un nodo por su nombre único dentro de la escena.

@onready var boton_continuar: Button = %BotonContinuar
@onready var ventana_opciones: Control = %VentanaOpciones
@onready var interruptor_musica: CheckButton = %InterruptorMusica
@onready var interruptor_sonido: CheckButton = %InterruptorSonido


func _ready() -> void:
	%BotonNuevaCarrera.pressed.connect(_al_tocar_nueva_carrera)
	boton_continuar.pressed.connect(_al_tocar_continuar)
	%BotonOpciones.pressed.connect(_al_tocar_opciones)
	%BotonCerrarOpciones.pressed.connect(_al_cerrar_opciones)

	# "Continuar" solo funciona si ya hay una partida guardada.
	boton_continuar.disabled = not Juego.hay_partida_guardada()
	ventana_opciones.visible = false


func _al_tocar_nueva_carrera() -> void:
	get_tree().change_scene_to_file("res://escenas/nueva_carrera.tscn")


func _al_tocar_continuar() -> void:
	if Juego.cargar_partida():
		get_tree().change_scene_to_file("res://escenas/hub_manager.tscn")


func _al_tocar_opciones() -> void:
	interruptor_musica.button_pressed = Juego.musica_activada
	interruptor_sonido.button_pressed = Juego.sonido_activado
	ventana_opciones.visible = true


func _al_cerrar_opciones() -> void:
	Juego.musica_activada = interruptor_musica.button_pressed
	Juego.sonido_activado = interruptor_sonido.button_pressed
	Juego.guardar_opciones()
	ventana_opciones.visible = false
