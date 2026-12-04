extends Control
## Ficha de un jugador en la cancha de tácticas (o en el banco).
## Se arrastra sobre otra ficha para cambiarlos de lugar, o se toca:
## un toque la elige, tocar otra las cambia, tocarla de nuevo abre su carta.
## Funciona con el dedo (el teléfono convierte el toque en clic).

const DORADO := Color(0.961, 0.773, 0.259)
const Estilo = preload("res://scripts/estilo.gd")

## {tipo: "lugar" o "banco", i (lugar 0-10), id, j (jugador o {}), rol,
##  pen (puntos que pierde fuera de su puesto), energia, lesion, elegida}
var datos: Dictionary = {}
var control  # scripts/pantalla_tacticas.gd
var _presion := Vector2.INF


## El tamaño lo pone quien la contiene (la cancha o el banco); el dibujo
## se adapta a ese tamaño.
func _init() -> void:
	size = Vector2(80, 80)
	mouse_filter = Control.MOUSE_FILTER_STOP


func configurar(d: Dictionary, c) -> void:
	datos = d
	control = c
	queue_redraw()


static func color_energia(e: float) -> Color:
	if e >= 80.0:
		return Color(0.18, 0.8, 0.44)
	if e >= 60.0:
		return Color(0.95, 0.77, 0.06)
	return Color(0.91, 0.3, 0.24)


static func apellido(nombre: String) -> String:
	var partes := nombre.split(". ", false, 1)
	var a: String = partes[-1] if partes.size() > 1 else nombre
	return a if a.length() <= 11 else a.left(10) + "."


## Escribe el texto centrado, achicando la letra hasta que quepa en el ancho.
func _texto_que_quepa(fuente: Font, texto: String, y: float, tam: int, color: Color) -> void:
	var ancho := size.x - 6.0
	while tam > 9 and fuente.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > ancho:
		tam -= 1
	draw_string(fuente, Vector2(3, y), texto, HORIZONTAL_ALIGNMENT_CENTER, ancho, tam, color)


func _draw() -> void:
	var fuente := get_theme_default_font()
	var r := Rect2(Vector2.ZERO, size)
	var j: Dictionary = datos.get("j", {})
	var estilo := StyleBoxFlat.new()
	var h := size.y
	estilo.set_corner_radius_all(int(minf(size.x, h) * 0.14))
	if j.is_empty():
		estilo.bg_color = Color(0, 0, 0, 0.35)
		estilo.border_color = Color(1, 1, 1, 0.5)
		estilo.set_border_width_all(2)
		draw_style_box(estilo, r)
		draw_string(fuente, Vector2(0, h * 0.45), str(datos.get("rol", "")), HORIZONTAL_ALIGNMENT_CENTER, size.x, int(h * 0.24), Color(1, 1, 1, 0.8))
		draw_string(fuente, Vector2(0, h * 0.75), "Vacío", HORIZONTAL_ALIGNMENT_CENTER, size.x, int(h * 0.18), Color(1, 1, 1, 0.6))
		return
	# Ficha con el estilo de las tarjetas: fondo azul oscuro, borde del color
	# del puesto, la media en el color de su nivel y el puesto en un chip.
	var media: int = j.media
	var col_puesto: Color = Estilo.COLOR_PUESTO[Estilo.grupo_puesto(str(j.puesto))]
	var elegida: bool = datos.get("elegida", false)
	estilo.bg_color = Color(0.075, 0.125, 0.2, 0.96)
	estilo.border_color = DORADO if elegida else Color(col_puesto, 0.9)
	estilo.set_border_width_all(5 if elegida else 2)
	estilo.border_width_top = 5 if elegida else 4
	draw_style_box(estilo, r)
	if elegida:
		var brillo := StyleBoxFlat.new()
		brillo.bg_color = Color(DORADO, 0.2)
		brillo.set_corner_radius_all(int(minf(size.x, h) * 0.14))
		draw_style_box(brillo, r)

	var pen: float = datos.get("pen", 0.0)
	var valor := roundi(media - pen)
	var color_valor := Estilo.color_media(valor)
	var color_rol := col_puesto
	if datos.tipo == "lugar" and pen > 0.0:
		color_rol = Estilo.AMARILLO if pen <= 3.0 else Estilo.ROJO
		color_valor = color_rol
	var negrita := Estilo.negrita()
	var m := maxf(4.0, size.x * 0.08)
	draw_string(negrita, Vector2(m, h * 0.42), str(valor), HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.33), color_valor)
	# Chip del puesto (relleno, letra oscura).
	var rol := str(datos.get("rol", j.puesto))
	var tam_rol := int(h * 0.16)
	var ancho_rol := negrita.get_string_size(rol, HORIZONTAL_ALIGNMENT_LEFT, -1, tam_rol).x + h * 0.1
	var chip := Rect2(size.x - m - ancho_rol, h * 0.1, ancho_rol, h * 0.22)
	var e_chip := StyleBoxFlat.new()
	e_chip.bg_color = color_rol
	e_chip.set_corner_radius_all(int(h * 0.06))
	draw_style_box(e_chip, chip)
	draw_string(negrita, Vector2(chip.position.x, chip.position.y + chip.size.y * 0.78), rol,
		HORIZONTAL_ALIGNMENT_CENTER, chip.size.x, tam_rol, Estilo.OSCURO)
	if datos.tipo == "lugar" and pen > 0.0:
		draw_string(fuente, Vector2(0, h * 0.47), str(j.puesto), HORIZONTAL_ALIGNMENT_RIGHT, size.x - m, int(h * 0.13), Color(1, 1, 1, 0.7))
	_texto_que_quepa(negrita, apellido(str(j.nombre)), h * 0.69, int(h * 0.19), Color.WHITE)

	var lesion: int = datos.get("lesion", 0)
	if lesion > 0:
		_texto_que_quepa(fuente, "Lesión %d j." % lesion, h * 0.9, int(h * 0.15), Color(0.91, 0.3, 0.24))
		return
	var e: float = datos.get("energia", 100.0)
	var barra := Rect2(size.x * 0.1, h * 0.78, size.x * 0.8, maxf(5.0, h * 0.1))
	draw_rect(barra, Color(1, 1, 1, 0.12))
	draw_rect(Rect2(barra.position, Vector2(barra.size.x * clampf(e / 100.0, 0.0, 1.0), barra.size.y)), color_energia(e))


func _get_drag_data(_en: Vector2) -> Variant:
	if datos.is_empty() or control == null or datos.get("j", {}).is_empty():
		return null
	var vista = get_script().new()
	vista.datos = datos.duplicate()
	vista.datos["elegida"] = true
	vista.modulate = Color(1, 1, 1, 0.85)
	vista.size = size
	vista.position = -vista.size / 2.0
	var contenedor := Control.new()
	contenedor.add_child(vista)
	set_drag_preview(contenedor)
	_presion = Vector2.INF
	return {"ficha_tactica": true, "tipo": datos.tipo, "i": datos.get("i", -1), "id": datos.get("id", "")}


func _can_drop_data(_en: Vector2, d: Variant) -> bool:
	return typeof(d) == TYPE_DICTIONARY and d.has("ficha_tactica")


func _drop_data(_en: Vector2, d: Variant) -> void:
	if control:
		control.soltar.call_deferred(d, datos)


func _gui_input(evento: InputEvent) -> void:
	if evento is InputEventMouseButton and evento.button_index == MOUSE_BUTTON_LEFT:
		if evento.pressed:
			_presion = evento.position
		elif _presion != Vector2.INF and evento.position.distance_to(_presion) < 18.0:
			_presion = Vector2.INF
			accept_event()
			if control:
				control.tocar.call_deferred(datos)
