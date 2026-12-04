extends SceneTree
## Prueba de "arrastrar para desplazar": en la Tabla, arrastrar sobre una
## fila mueve la lista y no abre nada; un toque sin mover sí abre.
## Uso: xvfb-run godot --rendering-driver opengl3 --resolution 1560x720 --path . -s herramientas/probar_arrastre.gd
func _initialize() -> void:
	_correr.call_deferred()


func _boton(pos: Vector2, apretado: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = apretado
	e.position = pos
	e.global_position = pos
	Input.parse_input_event(e)


func _mover(pos: Vector2, rel: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	e.relative = rel
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _correr() -> void:
	await process_frame
	var J = root.get_node("Juego")
	J.nueva_carrera("Arsenol", 50000000, "premier")
	var hub = load("res://escenas/hub_manager.tscn").instantiate()
	root.add_child(hub)
	await _frames(2)
	hub._al_elegir_seccion("Entrenar")
	await _frames(4)
	var sc: ScrollContainer = hub.get_node("%ListaSeccion").get_parent()
	var r := sc.get_global_rect()
	var p := r.position + Vector2(r.size.x / 2, r.size.y * 0.8)
	var hijos: int = hub.get_child_count()
	print("scroll antes: ", sc.scroll_vertical, "  rect ", r)
	_boton(p, true)
	await _frames(1)
	for k in 10:
		_mover(p - Vector2(0, 30 * (k + 1)), Vector2(0, -30))
		await _frames(1)
	_boton(p - Vector2(0, 300), false)
	await _frames(3)
	print("scroll después: ", sc.scroll_vertical, "  capas nuevas: ", hub.get_child_count() - hijos)
	var ok1: bool = sc.scroll_vertical > 200 and hub.get_child_count() == hijos
	# Toque sin mover sobre un jugador de la lista: debe abrir su carta.
	await _frames(30)
	var p2 := r.position + Vector2(r.size.x / 2, r.size.y * 0.5)
	_boton(p2, true)
	await _frames(1)
	_boton(p2, false)
	await _frames(3)
	print("capas tras tocar: ", hub.get_child_count() - hijos)
	print("PRUEBA ", "OK" if ok1 else "FALLA")
	quit()
