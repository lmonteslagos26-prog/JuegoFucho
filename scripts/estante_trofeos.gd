extends Control
## Un estante de la vitrina: dibuja una copa por cada título ganado,
## en una o más filas (cada fila con su repisa de madera). Si son muchas,
## las copas se achican para que entren todas.
## Al pasar el mouse o tocar una copa, aparece la temporada en que se ganó.

const Dibujo = preload("res://scripts/dibujo_trofeos.gd")
const REPISA := 12.0
const ALTO_MAX := 120.0

var comp: String = ""
var cantidad: int = 0
## Temporada de cada copa ("2019-20"), en el mismo orden en que se dibujan.
var etiquetas: Array = []
var _rects: Array = []
var _elegida := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(_elegir.bind(-1))


func _gui_input(evento: InputEvent) -> void:
	if evento is InputEventMouseMotion or (evento is InputEventMouseButton and evento.pressed):
		var i := -1
		for k in _rects.size():
			if _rects[k].grow(4.0).has_point(evento.position):
				i = k
				break
		_elegir(i)


func _elegir(i: int) -> void:
	if i == _elegida:
		return
	_elegida = i
	# Por encima de los demás estantes, para que el cartel no quede tapado.
	z_index = 1 if i >= 0 else 0
	queue_redraw()


func _draw() -> void:
	_rects = []
	var w := size.x
	var h := size.y
	if cantidad <= 0:
		_repisa(w, h - REPISA)
		return
	# Busca cuántas filas dan las copas más grandes.
	var mejor_alto := 0.0
	var filas := 1
	for f in range(1, 7):
		var por_fila := ceili(cantidad / float(f))
		var alto := minf(h / f - REPISA - 4.0, (w / por_fila) / Dibujo.PROPORCION * 0.92)
		alto = minf(alto, ALTO_MAX)
		if alto > mejor_alto + 0.5:
			mejor_alto = alto
			filas = f
	var por_fila := ceili(cantidad / float(filas))
	var ancho := mejor_alto * Dibujo.PROPORCION
	var paso := minf(ancho * 1.08, w / por_fila)
	var alto_fila := h / filas
	var quedan := cantidad
	for f in filas:
		var n := mini(quedan, por_fila)
		quedan -= n
		var piso := alto_fila * (f + 1) - REPISA
		_repisa(w, piso)
		var x0 := (w - paso * n) / 2.0 + (paso - ancho) / 2.0
		for i in n:
			var r := Rect2(x0 + paso * i, piso - mejor_alto, ancho, mejor_alto)
			if _rects.size() == _elegida:
				draw_circle(r.get_center(), r.size.y * 0.42, Color(1, 0.85, 0.4, 0.18))
			_rects.append(r)
			Dibujo.dibujar(self, comp, r)
	if _elegida >= 0 and _elegida < _rects.size():
		_cartel(_rects[_elegida], str(etiquetas[_elegida]) if _elegida < etiquetas.size() else "")


## Repisa de madera (también en los estantes vacíos, para que se vea el mueble).
func _repisa(w: float, piso: float) -> void:
	draw_rect(Rect2(0, piso, w, REPISA * 0.55), Color(0.55, 0.34, 0.17))
	draw_rect(Rect2(0, piso + REPISA * 0.55, w, REPISA * 0.45), Color(0.36, 0.21, 0.1))


## Globito con la temporada arriba de la copa elegida.
func _cartel(r: Rect2, texto: String) -> void:
	if texto == "":
		return
	var fuente := get_theme_default_font()
	var tam := 24
	var ancho := fuente.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x + 28.0
	var alto := 40.0
	var x := clampf(r.get_center().x - ancho / 2.0, 0.0, size.x - ancho)
	var y := maxf(r.position.y - alto - 6.0, -alto - 30.0)
	var caja := StyleBoxFlat.new()
	caja.bg_color = Color(0.05, 0.08, 0.13, 0.95)
	caja.border_color = Color(0.961, 0.773, 0.259)
	caja.set_border_width_all(2)
	caja.set_corner_radius_all(10)
	draw_style_box(caja, Rect2(x, y, ancho, alto))
	draw_string(fuente, Vector2(x + 14.0, y + alto / 2.0 + tam * 0.35), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam,
		Color(0.961, 0.773, 0.259))
