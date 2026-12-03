extends Control
## Un estante de la vitrina: dibuja una copa por cada título ganado,
## en una o más filas (cada fila con su repisa de madera). Si son muchas,
## las copas se achican para que entren todas.

const Dibujo = preload("res://scripts/dibujo_trofeos.gd")
const REPISA := 12.0
const ALTO_MAX := 120.0

var comp: String = ""
var cantidad: int = 0


func _draw() -> void:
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
			Dibujo.dibujar(self, comp, Rect2(x0 + paso * i, piso - mejor_alto, ancho, mejor_alto))


## Repisa de madera (también en los estantes vacíos, para que se vea el mueble).
func _repisa(w: float, piso: float) -> void:
	draw_rect(Rect2(0, piso, w, REPISA * 0.55), Color(0.55, 0.34, 0.17))
	draw_rect(Rect2(0, piso + REPISA * 0.55, w, REPISA * 0.45), Color(0.36, 0.21, 0.1))
