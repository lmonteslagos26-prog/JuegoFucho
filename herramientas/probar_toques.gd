extends SceneTree
## Prueba de los toques de la jugada: el regate solo se agarra desde la ficha
## y deslizar hacia el arco siempre es tiro. Uso: godot --headless --path . -s herramientas/probar_toques.gd
func _initialize() -> void:
	_c.call_deferred()
func _ev(c, pos: Vector2, apretado: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = apretado
	e.position = pos
	c._gui_input(e)
func _prueba(c, d, nombre: String, desde_off: Vector2, mov: Vector2) -> void:
	c.empezar(d.equipo_tuyo, d.equipo_rival, [Color.RED, Color.WHITE], [Color.BLUE, Color.WHITE])
	c.set_process(false)
	# Los movimientos se escriben como si el arco estuviera arriba y se giran
	# al lado de la cancha donde está el arco (derecha o izquierda).
	var p: Vector2 = c._a_pantalla(c.tuyos[c.con_pelota].pos) + c._dir_pantalla(desde_off)
	_ev(c, p, true)
	var agarro: bool = c._arrastrando
	_ev(c, p + c._dir_pantalla(mov), false)
	print(nombre, ": agarra=", agarro, " estado=", c.estado, " radio=", int(c._radio_agarre()))
func _c() -> void:
	await process_frame
	var J = root.get_node("Juego")
	J.nueva_carrera("Arsenol", 50000000, "premier")
	var d: Dictionary = J.preparar_partido()
	var c = load("res://scripts/jugada_clave.gd").new()
	c.size = Vector2(1560, 720)
	c.margen_arriba = 46
	c.margen_abajo = 70
	root.add_child(c)
	await process_frame
	for lado in [true, false]:
		c.arco_derecha = lado
		print("-- arco a la ", "derecha" if lado else "izquierda")
		await _pruebas(c, d)
	quit()


func _pruebas(c, d) -> void:
	_prueba(c, d, "Arrastre desde la ficha hacia atrás (regate)", Vector2(5, 3), Vector2(0, 90))
	_prueba(c, d, "Arrastre a 50 px de la ficha (antes era regate)", Vector2(50, 0), Vector2(0, 90))
	_prueba(c, d, "Desliza hacia arriba desde la ficha (tiro)", Vector2(0, 0), Vector2(10, -150))
	_prueba(c, d, "Desliza hacia arriba cerca de la ficha (tiro)", Vector2(40, 20), Vector2(-20, -160))
