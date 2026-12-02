extends Control
## Ficha de un jugador en la cancha de tácticas (o en el banco).
## Se arrastra sobre otra ficha para cambiarlos de lugar, o se toca:
## un toque la elige, tocar otra las cambia, tocarla de nuevo abre su carta.
## Funciona con el dedo (el teléfono convierte el toque en clic).

const ANCHO := 124.0
const ALTO := 112.0
const DORADO := Color(0.961, 0.773, 0.259)

## {tipo: "lugar" o "banco", i (lugar 0-10), id, j (jugador o {}), rol,
##  pen (puntos que pierde fuera de su puesto), energia, lesion, elegida}
var datos: Dictionary = {}
var control  # scripts/pantalla_tacticas.gd
var _presion := Vector2.INF


func _init() -> void:
	custom_minimum_size = Vector2(ANCHO, ALTO)
	size = Vector2(ANCHO, ALTO)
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


func _draw() -> void:
	var fuente := get_theme_default_font()
	var r := Rect2(Vector2.ZERO, size)
	var j: Dictionary = datos.get("j", {})
	var estilo := StyleBoxFlat.new()
	estilo.set_corner_radius_all(14)
	if j.is_empty():
		estilo.bg_color = Color(0, 0, 0, 0.35)
		estilo.border_color = Color(1, 1, 1, 0.5)
		estilo.set_border_width_all(2)
		draw_style_box(estilo, r)
		draw_string(fuente, Vector2(0, 52), str(datos.get("rol", "")), HORIZONTAL_ALIGNMENT_CENTER, size.x, 24, Color(1, 1, 1, 0.8))
		draw_string(fuente, Vector2(0, 80), "Vacío", HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, Color(1, 1, 1, 0.6))
		return
	var media: int = j.media
	var base := Color("#C9A227") if media >= 80 else (Color("#A8B0B8") if media >= 70 else Color("#A0673A"))
	estilo.bg_color = base.darkened(0.6)
	estilo.border_color = DORADO if datos.get("elegida", false) else base
	estilo.set_border_width_all(5 if datos.get("elegida", false) else 2)
	draw_style_box(estilo, r)
	if datos.get("elegida", false):
		var brillo := StyleBoxFlat.new()
		brillo.bg_color = Color(DORADO, 0.18)
		brillo.set_corner_radius_all(14)
		draw_style_box(brillo, r)

	var pen: float = datos.get("pen", 0.0)
	var valor := roundi(media - pen)
	var color_valor := Color.WHITE
	var color_rol := Color(0.75, 0.85, 0.95)
	if datos.tipo == "lugar":
		if pen <= 0.0:
			color_rol = Color(0.18, 0.8, 0.44)
		elif pen <= 3.0:
			color_rol = Color(0.95, 0.77, 0.06)
			color_valor = Color(0.95, 0.77, 0.06)
		else:
			color_rol = Color(0.91, 0.3, 0.24)
			color_valor = Color(0.91, 0.3, 0.24)
	draw_string(fuente, Vector2(10, 42), str(valor), HORIZONTAL_ALIGNMENT_LEFT, -1, 36, color_valor)
	draw_string(fuente, Vector2(0, 30), str(datos.get("rol", j.puesto)), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 10, 20, color_rol)
	if datos.tipo == "lugar" and pen > 0.0:
		draw_string(fuente, Vector2(0, 50), str(j.puesto), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 10, 15, Color(1, 1, 1, 0.55))
	draw_string(fuente, Vector2(4, 74), apellido(str(j.nombre)), HORIZONTAL_ALIGNMENT_CENTER, size.x - 8, 19, Color.WHITE)

	var lesion: int = datos.get("lesion", 0)
	if lesion > 0:
		draw_string(fuente, Vector2(0, 102), "✚ Lesión %d j." % lesion, HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, Color(0.91, 0.3, 0.24))
		return
	var e: float = datos.get("energia", 100.0)
	var barra := Rect2(12, 88, size.x - 24, 12)
	draw_rect(barra, Color(0, 0, 0, 0.5))
	draw_rect(Rect2(barra.position, Vector2(barra.size.x * clampf(e / 100.0, 0.0, 1.0), barra.size.y)), color_energia(e))


func _get_drag_data(_en: Vector2) -> Variant:
	if datos.is_empty() or control == null or datos.get("j", {}).is_empty():
		return null
	var vista = get_script().new()
	vista.datos = datos.duplicate()
	vista.datos["elegida"] = true
	vista.modulate = Color(1, 1, 1, 0.85)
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
