extends Control
## FESTEJO DE GOL: encima de la cancha, un "¡GOL!" grande que rebota, el
## nombre del goleador y papelitos de los colores del club que caen. Abajo,
## un botón con una cámara de video: si lo tocas, ves la repetición (si no,
## el partido sigue solo en unos segundos). Avisa con "repeticion".

signal repeticion

const Estilo = preload("res://scripts/estilo.gd")
const DORADO := Color(0.961, 0.773, 0.259)

var goleador := ""
var colores: Array = [Color.WHITE, Color.RED]
var _t := 0.0
var _papeles: Array = []  # {p, v, giro, color, tam}
var _boton: Button
var _solo_cartel := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in 90:
		_papeles.append(_papel(true))
	_boton = Button.new()
	_boton.text = "Repetición"
	_boton.icon = icono_camara()
	_boton.add_theme_font_size_override("font_size", 20)
	_boton.custom_minimum_size = Vector2(210, 56)
	_boton.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_boton.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_boton.grow_vertical = Control.GROW_DIRECTION_BOTH
	_boton.position.y += 120
	_boton.pressed.connect(_al_tocar_repe)
	add_child(_boton)


## Durante la repetición solo queda un cartelito arriba.
func _al_tocar_repe() -> void:
	_solo_cartel = true
	_boton.visible = false
	_papeles = []
	repeticion.emit()


func _papel(arriba_de_todo := false) -> Dictionary:
	var ancho := maxf(size.x, 800.0)
	var y := randf_range(-size.y, 0.0) if arriba_de_todo else -20.0
	return {"p": Vector2(randf() * ancho, y), "v": Vector2(randf_range(-40, 40), randf_range(160, 320)),
		"giro": randf() * TAU, "color": colores[randi() % colores.size()] if randf() < 0.75 else DORADO,
		"tam": randf_range(6.0, 12.0)}


func _process(delta: float) -> void:
	_t += delta
	for p in _papeles:
		p.p += p.v * delta
		p.p.x += sin(_t * 3.0 + p.giro) * 30.0 * delta
		p.giro += delta * 5.0
	# Los que salen por abajo vuelven a caer desde arriba (los primeros 3 s).
	if _t < 3.0:
		for k in _papeles.size():
			if _papeles[k].p.y > size.y + 20.0:
				_papeles[k] = _papel()
	queue_redraw()


func _draw() -> void:
	var negrita := Estilo.negrita()
	if _solo_cartel:
		var txt := "REPETICIÓN"
		var tam := 24
		var ancho := negrita.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		var caja := Rect2(Vector2(size.x - ancho - 60, 56), Vector2(ancho + 40, 40))
		draw_style_box(Estilo.caja(Color(0.75, 0.1, 0.12, 0.92), 8), caja)
		if fmod(_t, 1.0) < 0.6:
			draw_circle(caja.position + Vector2(-14, 20), 7, Color(1, 0.2, 0.2))
		draw_string(negrita, caja.position + Vector2(20, 29), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color.WHITE)
		return
	for p in _papeles:
		draw_set_transform(p.p, p.giro)
		draw_rect(Rect2(Vector2(-p.tam / 2.0, -p.tam / 4.0), Vector2(p.tam, p.tam / 2.0)), p.color)
	draw_set_transform(Vector2.ZERO)
	# "¡GOL!" que entra grande y rebota.
	var entra := clampf(_t / 0.35, 0.0, 1.0)
	var escala := lerpf(2.4, 1.0, entra) + sin(_t * 6.0) * 0.04 * entra
	var txt := "¡GOL!"
	var tam := 120
	var ancho := negrita.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var centro := Vector2(size.x / 2.0, size.y * 0.42)
	draw_set_transform(centro, sin(_t * 4.0) * 0.04, Vector2(escala, escala))
	var base := Vector2(-ancho / 2.0, tam * 0.35)
	draw_string_outline(negrita, base + Vector2(4, 6), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 22, Color(0, 0, 0, 0.45))
	draw_string_outline(negrita, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 18, Estilo.OSCURO)
	draw_string(negrita, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, DORADO)
	draw_set_transform(Vector2.ZERO)
	if goleador != "" and _t > 0.3:
		var t2 := 30
		var a2 := negrita.get_string_size(goleador, HORIZONTAL_ALIGNMENT_LEFT, -1, t2).x
		var pos := Vector2((size.x - a2) / 2.0, centro.y + 78)
		draw_string_outline(negrita, pos, goleador, HORIZONTAL_ALIGNMENT_LEFT, -1, t2, 10, Estilo.OSCURO)
		draw_string(negrita, pos, goleador, HORIZONTAL_ALIGNMENT_LEFT, -1, t2, Color.WHITE)


## Cámara de video dibujada (la letra no trae el símbolo): cuerpo con dos
## rollos arriba y el lente en triángulo a la derecha.
static func icono_camara() -> ImageTexture:
	var img := Image.create(40, 30, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var blanco := Color.WHITE
	img.fill_rect(Rect2i(2, 12, 24, 16), blanco)
	for c in [Vector2(8, 7), Vector2(19, 7)]:
		for y in 30:
			for x in 40:
				if Vector2(x, y).distance_to(c) <= 5.0:
					img.set_pixel(x, y, blanco)
	for y in range(12, 29):
		var medio := 20.0
		var alto := absf(y - medio)
		for x in range(27, 39):
			if alto <= (x - 26) * 0.75:
				img.set_pixel(x, y, blanco)
	return ImageTexture.create_from_image(img)
