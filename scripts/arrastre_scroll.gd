extends Node
## Desplazar cualquier lista arrastrando el dedo (en el teléfono, y también
## con el mouse en el computador), como en una app normal.
##
## Godot solo desplaza una lista si tocas su fondo: si el dedo cae sobre una
## tarjeta o un botón, no se mueve. Esto lo arregla para todo el juego:
## - Al tocar, se busca la lista (ScrollContainer) que está bajo el dedo.
## - Si el dedo se mueve más de UMBRAL píxeles, se desplaza la lista y el
##   botón que tocaste ya no se aprieta al soltar.
## - Al soltar con velocidad, la lista sigue un poco (inercia).
## Las fichas que se arrastran en Plantilla no están en listas: no cambian.

const UMBRAL := 16.0
## Cuánto frena la inercia (más alto = frena antes).
const FRENO := 4.0

var _lista: ScrollContainer = null
var _desde := Vector2.ZERO
var _scroll_inicial := Vector2.ZERO
var _arrastrando := false
var _reenviando := false
var _velocidad := Vector2.ZERO
var _ultima_pos := Vector2.ZERO
var _ultimo_t := 0
var _inercia: ScrollContainer = null
var _pos_inercia := Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	if _reenviando:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_apretar(event.position)
		else:
			_soltar(event)
	elif event is InputEventMouseMotion and _lista != null:
		_mover(event.position)


func _apretar(pos: Vector2) -> void:
	_inercia = null
	_arrastrando = false
	_velocidad = Vector2.ZERO
	_lista = _buscar_lista(pos)
	if _lista == null:
		return
	_desde = pos
	_ultima_pos = pos
	_ultimo_t = Time.get_ticks_msec()
	_scroll_inicial = Vector2(_lista.scroll_horizontal, _lista.scroll_vertical)


func _mover(pos: Vector2) -> void:
	if not is_instance_valid(_lista) or not _lista.is_visible_in_tree():
		_lista = null
		return
	var d := pos - _desde
	if not _puede(_lista, true):
		d.x = 0.0
	if not _puede(_lista, false):
		d.y = 0.0
	if not _arrastrando:
		if d.length() < UMBRAL or get_viewport().gui_is_dragging():
			return
		_arrastrando = true
	var ahora := Time.get_ticks_msec()
	var dt := maxf(0.001, (ahora - _ultimo_t) / 1000.0)
	_velocidad = _velocidad.lerp((pos - _ultima_pos) / dt, 0.5)
	_ultima_pos = pos
	_ultimo_t = ahora
	_lista.scroll_horizontal = int(_scroll_inicial.x - d.x)
	_lista.scroll_vertical = int(_scroll_inicial.y - d.y)
	get_viewport().set_input_as_handled()


func _soltar(event: InputEventMouseButton) -> void:
	if _arrastrando and is_instance_valid(_lista):
		# El botón que se tocó al empezar no debe apretarse: se le manda el
		# "soltar" lejos de él.
		get_viewport().set_input_as_handled()
		var fuera := event.duplicate() as InputEventMouseButton
		fuera.position = Vector2(-10000, -10000)
		fuera.global_position = fuera.position
		_reenviando = true
		get_viewport().push_input(fuera)
		_reenviando = false
		if Time.get_ticks_msec() - _ultimo_t < 120 and _velocidad.length() > 300.0:
			_inercia = _lista
			_pos_inercia = Vector2(_lista.scroll_horizontal, _lista.scroll_vertical)
	_lista = null
	_arrastrando = false


func _process(delta: float) -> void:
	if _inercia == null:
		return
	if not is_instance_valid(_inercia) or not _inercia.is_visible_in_tree() or _velocidad.length() < 30.0:
		_inercia = null
		return
	_pos_inercia -= _velocidad * delta
	_inercia.scroll_horizontal = int(_pos_inercia.x)
	_inercia.scroll_vertical = int(_pos_inercia.y)
	_velocidad *= maxf(0.0, 1.0 - FRENO * delta)


## ¿La lista se puede mover en ese sentido (tiene más contenido que alto/ancho)?
func _puede(sc: ScrollContainer, horizontal: bool) -> bool:
	if horizontal:
		var barra := sc.get_h_scroll_bar()
		return sc.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED \
			and barra.max_value - barra.page > 1.0
	var barra_v := sc.get_v_scroll_bar()
	return sc.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED \
		and barra_v.max_value - barra_v.page > 1.0


## La lista más interna que está bajo el dedo y que no está tapada por una
## ventana encima (la carta de un jugador, por ejemplo).
func _buscar_lista(pos: Vector2) -> ScrollContainer:
	var mejor: ScrollContainer = null
	var mejor_nivel := -1
	for n in get_tree().root.find_children("*", "ScrollContainer", true, false):
		var sc := n as ScrollContainer
		if not sc.is_visible_in_tree() or not sc.get_global_rect().has_point(pos):
			continue
		if not (_puede(sc, true) or _puede(sc, false)) or _tapada(sc, pos):
			continue
		var nivel := sc.get_path().get_name_count()
		if nivel > mejor_nivel:
			mejor = sc
			mejor_nivel = nivel
	return mejor


func _tapada(nodo: Node, pos: Vector2) -> bool:
	while nodo != null and nodo.get_parent() != null:
		var padre := nodo.get_parent()
		for i in range(nodo.get_index() + 1, padre.get_child_count()):
			var h := padre.get_child(i) as Control
			if h != null and h.visible and h.mouse_filter != Control.MOUSE_FILTER_IGNORE \
					and h.get_global_rect().has_point(pos):
				return true
		if padre is CanvasLayer:
			return false
		nodo = padre
	return false
