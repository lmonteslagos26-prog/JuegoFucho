extends RefCounted
## La sección "Fichajes" del hub: buscar jugadores, hacer ofertas, negociar
## contratos, ver las ofertas por tus jugadores, los libres, las noticias del
## mercado y las finanzas del club. Todo lo que decide está en scripts/mercado.gd.

const DORADO := Color(0.961, 0.773, 0.259)
const VERDE := Color(0.18, 0.8, 0.44)
const ROJO := Color(0.91, 0.3, 0.24)
const GRIS := Estilo.TEXTO_CLARO
const E = preload("res://datos/economia.gd")
const Estilo = preload("res://scripts/estilo.gd")

var hub  # la pantalla hub_manager
var vista := "Buscar"
var filtro_pos := "Todos"
var filtro_edad := "Todas"
var orden := "Media"
var solo_alcance := false

## Color de cada pestaña.
const COLOR_VISTA := {"Buscar": Estilo.VERDE, "Libres": Estilo.AZUL, "Mi club": Estilo.DORADO,
	"Ofertas": Estilo.NARANJA, "Noticias": Estilo.MORADO, "Finanzas": Estilo.AMARILLO}

# Diálogo de negociación abierto
var _dlg_fondo: Control = null
var _dlg_col: VBoxContainer = null
var _dlg_j: Dictionary = {}
var _dlg_tipo := ""        # "oferta" (al club) o el contrato: "traspaso", "libre", "renovacion"
var _dlg_monto := 0
var _dlg_anios := 3
var _dlg_texto := ""
var _dlg_color := Color.WHITE
var _dlg_contraoferta := 0
var _dlg_terminado := false


func _init(pantalla) -> void:
	hub = pantalla


func M():
	return Juego.mercado


# ================================================================ SECCIÓN

func mostrar(lista: VBoxContainer, texto: Label) -> void:
	var m = M()
	texto.text = m.texto_ventana_corto()
	_n_fila = 0
	var cifras := HBoxContainer.new()
	cifras.add_theme_constant_override("separation", 10)
	lista.add_child(cifras)
	cifras.add_child(Estilo.chip("PRESUPUESTO  %s" % Juego.dinero_corto(Juego.dinero), Estilo.VERDE, 18, true))
	var masa: int = m.masa_salarial(Juego.nombre_club)
	var limite: int = m.limite_sueldos(Juego.nombre_club)
	cifras.add_child(Estilo.chip("SUELDOS  %s de %s por semana" % [Juego.dinero_corto(masa), Juego.dinero_corto(limite)],
		Estilo.ROJO if masa > limite else Estilo.AZUL, 18))
	cifras.add_child(Estilo.chip("MERCADO ABIERTO" if m.ventana_abierta() else "MERCADO CERRADO",
		Estilo.VERDE if m.ventana_abierta() else Estilo.NARANJA, 18))
	var n_ofertas: int = m.ofertas_por_tus_jugadores().size()
	var vistas := ["Buscar", "Libres", "Mi club", "Ofertas", "Noticias", "Finanzas"]
	lista.add_child(_botones(vistas, vista, func(v): vista = v,
		{"Ofertas": "Ofertas (%d)" % n_ofertas if n_ofertas > 0 else "Ofertas"}, COLOR_VISTA))
	match vista:
		"Buscar":
			_mostrar_buscar(lista, false)
		"Libres":
			_mostrar_buscar(lista, true)
		"Mi club":
			_mostrar_mi_club(lista)
		"Ofertas":
			_mostrar_ofertas(lista)
		"Noticias":
			_mostrar_noticias(lista)
		"Finanzas":
			_mostrar_finanzas(lista)


func _refrescar() -> void:
	hub.refrescar_seccion()


## Fila de botones tipo pestaña. Al tocar uno se llama a "al_elegir" y se refresca.
## Cada pestaña tiene su color: sin elegir va teñida y la elegida, rellena.
func _botones(opciones: Array, actual: String, al_elegir: Callable, textos: Dictionary = {},
		colores: Dictionary = {}) -> HBoxContainer:
	var caja := HBoxContainer.new()
	caja.add_theme_constant_override("separation", 8)
	for o in opciones:
		var b := Button.new()
		b.text = textos.get(o, o)
		b.toggle_mode = true
		b.button_pressed = o == actual
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 48)
		Estilo.pintar_boton(b, colores.get(o, Estilo.AZUL), false, 18, 12, Vector2(10, 6))
		b.pressed.connect(func():
			al_elegir.call(o)
			_refrescar())
		caja.add_child(b)
	return caja


## Lista desplegable (para los filtros).
func _desplegable(opciones: Array, actual: String, al_elegir: Callable, textos: Dictionary = {},
		color: Color = Estilo.AZUL) -> OptionButton:
	var o := OptionButton.new()
	for i in opciones.size():
		o.add_item(textos.get(opciones[i], opciones[i]))
		if opciones[i] == actual:
			o.select(i)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.custom_minimum_size = Vector2(0, 46)
	Estilo.pintar_boton(o, color, false, 17, 12, Vector2(14, 5))
	o.get_popup().add_theme_font_size_override("font_size", 30)
	o.item_selected.connect(func(i):
		al_elegir.call(opciones[i])
		_refrescar())
	return o


func _texto(padre: Control, texto: String, tam: int = 22, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	padre.add_child(l)
	return l


var _n_fila := 0


## Fila que se puede tocar, con franjas alternadas, el puesto y la media en color.
func _fila_boton(textos: Array, anchos: Array, al_tocar: Callable, atenuar: bool = false,
		resaltar: bool = false, col_media := -1) -> Control:
	var fila: HBoxContainer = hub._fila(textos, anchos, resaltar, 20)
	hub.colorear_fila(fila, col_media)
	if atenuar:
		fila.modulate = Color(1, 1, 1, 0.55)
	_n_fila += 1
	return Estilo.fila(fila, _n_fila, resaltar, al_tocar, 44)


func _corto(club: String) -> String:
	if club == "":
		return "LIB"
	return str(M().info_club(club).corto)


func _contrato_corto(j: Dictionary) -> String:
	var anios: int = M().anios_contrato(j)
	return "Últ." if anios == 0 else str(M().anio_fin_contrato(j))


# ================================================================ BUSCAR

func _mostrar_buscar(lista: VBoxContainer, libres: bool) -> void:
	var filtros := HBoxContainer.new()
	filtros.add_theme_constant_override("separation", 8)
	lista.add_child(filtros)
	filtros.add_child(_desplegable(["Todos", "POR", "DEF", "MED", "DEL"], filtro_pos, func(v): filtro_pos = v,
		{"Todos": "Puesto: todos"}, Estilo.AZUL))
	filtros.add_child(_desplegable(["Todas", "Sub-21", "Sub-25", "26-30", "31+"], filtro_edad, func(v): filtro_edad = v,
		{"Todas": "Edad: todas"}, Estilo.MORADO))
	filtros.add_child(_desplegable(["Media", "Potencial", "Barato"], orden, func(v): orden = v,
		{"Media": "Mejor media", "Potencial": "Más potencial", "Barato": "Más baratos"}, Estilo.NARANJA))
	if not libres:
		var alcance := Estilo.boton_casilla("Puedo pagar", Estilo.VERDE, solo_alcance, func(v):
			solo_alcance = v
			_refrescar())
		alcance.custom_minimum_size = Vector2(196, 46)
		filtros.add_child(alcance)
	var m = M()
	var jugadores: Array = []
	if libres:
		jugadores = Juego.libres().duplicate()
		_texto(lista, "Jugadores sin club: no se paga traspaso y se pueden fichar en cualquier momento.", 19, GRIS)
	else:
		for j in Juego.jugadores.values():
			if j.club != "" and j.club != Juego.nombre_club and str(j.get("cedido_de", "")) == "":
				jugadores.append(j)
	jugadores = jugadores.filter(func(j): return _pasa_filtros(j))
	var con_valor := []
	for j in jugadores:
		var v: int = m.valor(j)
		if solo_alcance and not libres and v > Juego.dinero:
			continue
		con_valor.append([j, v])
	match orden:
		"Potencial":
			con_valor.sort_custom(func(a, b): return _pot_medio(a[0]) > _pot_medio(b[0]))
		"Barato":
			con_valor.sort_custom(func(a, b): return a[1] < b[1])
		_:
			con_valor.sort_custom(func(a, b): return a[0].media > b[0].media)
	if con_valor.is_empty():
		_texto(lista, "No hay jugadores con esos filtros.", 22)
		return
	var anchos := [58, 0, 70, 40, 46, 72, 92]
	var t := Estilo.tarjeta(lista, "")
	Estilo.cabecera_en_franja(t, ["POS", "JUGADOR", "CLUB", "ED", "MED", "POT", "VALOR"], anchos)
	var cuerpo: VBoxContainer = t[1]
	cuerpo.add_theme_constant_override("separation", 2)
	for par in con_valor.slice(0, 60):
		var j: Dictionary = par[0]
		cuerpo.add_child(_fila_boton([j.puesto, j.nombre, _corto(j.club), j.edad, j.media, Juego.texto_potencial(j),
			Juego.dinero_corto(par[1]).replace("$ ", "")], anchos, _carta_mercado.bind(j), false, false, 4))
	if con_valor.size() > 60:
		_texto(lista, "Se muestran los 60 primeros: usa los filtros para ver otros.", 18, GRIS)


func _pasa_filtros(j: Dictionary) -> bool:
	if filtro_pos != "Todos" and j.pos != filtro_pos:
		return false
	match filtro_edad:
		"Sub-21":
			return j.edad <= 21
		"Sub-25":
			return j.edad <= 25
		"26-30":
			return j.edad >= 26 and j.edad <= 30
		"31+":
			return j.edad >= 31
	return true


## Carta de un jugador de otro club (o libre) con lo que puedes hacer.
func _carta_mercado(j: Dictionary) -> void:
	hub._mostrar_carta(j, _acciones_mercado.bind(j))


func _acciones_mercado(col: VBoxContainer, cerrar: Callable, j: Dictionary) -> void:
	var m = M()
	if j.club == "":
		_boton_accion(col, "Negociar contrato (libre)", func():
			cerrar.call()
			_abrir_contrato(j, "libre"))
		return
	var abierto: bool = m.ventana_abierta()
	var b := _boton_accion(col, "Hacer una oferta" if abierto else "Mercado cerrado", func():
		cerrar.call()
		_abrir_traspaso(j))
	b.disabled = not abierto
	if m.acuerdos.has(j.id):
		_boton_accion(col, "Negociar contrato (ya hay acuerdo con el club)", func():
			cerrar.call()
			_abrir_contrato(j, "traspaso"))
	if j.edad <= E.EDAD_MAXIMA_CESION and abierto:
		_boton_accion(col, "Pedir cedido hasta fin de temporada", func():
			var r: Dictionary = m.pedir_cesion(j)
			cerrar.call()
			_aviso(r.texto, VERDE if r.ok else ROJO)
			_refrescar())


## Botón grande de una acción, con color según lo que hace: verde para
## avanzar (ofertar, fichar), rojo para lo que pierde algo, azul el resto.
func _boton_accion(col: VBoxContainer, texto: String, al_tocar: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(0, 64)
	var color := Estilo.AZUL
	for clave in ["Hacer una oferta", "Negociar", "Enviar", "Ofrecer", "Aceptar", "Renovar"]:
		if texto.begins_with(clave):
			color = Estilo.VERDE
	for clave in ["Rescindir", "Cancelar", "Poner en venta", "Quitar de la venta"]:
		if texto.begins_with(clave):
			color = Estilo.ROJO if clave != "Quitar de la venta" else Estilo.NARANJA
	if texto.begins_with("Pedir cedido") or texto.begins_with("Ceder"):
		color = Estilo.MORADO
	Estilo.pintar_boton(b, color, false, 22, 14, Vector2(20, 10))
	b.pressed.connect(al_tocar)
	col.add_child(b)
	return b


# ================================================================ MI CLUB

func _mostrar_mi_club(lista: VBoxContainer) -> void:
	var m = M()
	_texto(lista, "Toca un jugador para renovarle, ponerlo en venta o cederlo. En rojo: su contrato termina este año (si no renueva, se va gratis).", 19, GRIS)
	var anchos := [58, 0, 40, 46, 92, 88, 66]
	var t := Estilo.tarjeta(lista, "")
	Estilo.cabecera_en_franja(t, ["POS", "JUGADOR", "ED", "MED", "VALOR", "SUELDO", "HASTA"], anchos)
	var cuerpo: VBoxContainer = t[1]
	cuerpo.add_theme_constant_override("separation", 2)
	var mios: Array = Juego.plantilla_de(Juego.nombre_club).duplicate()
	mios.sort_custom(func(a, b): return ["POR", "DEF", "MED", "DEL"].find(a.pos) * 100 - a.media < ["POR", "DEF", "MED", "DEL"].find(b.pos) * 100 - b.media)
	for j in mios:
		var nombre: String = j.nombre
		if j.get("transferible", false):
			nombre = "€ " + nombre
		if str(j.get("cedido_de", "")) != "":
			nombre += " (cedido)"
		var b := _fila_boton([j.puesto, nombre, j.edad, j.media, Juego.dinero_corto(m.valor(j)).replace("$ ", ""),
			Juego.dinero_corto(j.salario).replace("$ ", ""), _contrato_corto(j)], anchos, _carta_mia.bind(j), false, false, 3)
		if m.anios_contrato(j) == 0 and str(j.get("cedido_de", "")) == "":
			b.get_child(0).modulate = Color(1, 0.55, 0.5)
		cuerpo.add_child(b)
	_texto(lista, "€ = en venta: los otros clubes ofrecen más seguido y piden menos.", 18, GRIS)
	var fuera: Array = Juego.jugadores.values().filter(func(j): return j.get("cedido_de", "") == Juego.nombre_club)
	if not fuera.is_empty():
		var tc := Estilo.tarjeta(lista, "CEDIDOS EN OTROS CLUBES (vuelven al terminar la temporada)", Callable(), false, Estilo.DORADO)
		for j in fuera:
			var f: HBoxContainer = hub._fila([j.puesto, j.nombre, j.edad, j.media, _corto(j.club)], [58, 0, 40, 46, 100], false, 20)
			hub.colorear_fila(f, 3)
			_n_fila += 1
			tc[1].add_child(Estilo.fila(f, _n_fila))


func _carta_mia(j: Dictionary) -> void:
	hub._mostrar_carta(j, _acciones_mias.bind(j))


func _acciones_mias(col: VBoxContainer, cerrar: Callable, j: Dictionary) -> void:
	var m = M()
	if str(j.get("cedido_de", "")) != "":
		_texto(col, "Está cedido por %s hasta final de temporada." % j.cedido_de, 22, DORADO)
		return
	_boton_accion(col, "Renovar contrato", func():
		cerrar.call()
		_abrir_contrato(j, "renovacion"))
	var en_venta: bool = j.get("transferible", false)
	_boton_accion(col, "Quitar de la venta" if en_venta else "Poner en venta", func():
		m.poner_en_venta(j, not en_venta)
		cerrar.call()
		_refrescar())
	if j.edad <= E.EDAD_MAXIMA_CESION and m.ventana_abierta():
		_boton_accion(col, "Ceder a una liga menor (para que juegue)", func():
			var r: Dictionary = m.ceder_tuyo(j)
			cerrar.call()
			_aviso(r.texto, VERDE if r.ok else ROJO)
			_refrescar())
	var costo: int = m.costo_rescision(j)
	var rescindir := _boton_accion(col, "Rescindir contrato (cuesta %s)" % Juego.dinero_corto(costo), Callable())
	rescindir.pressed.connect(func():
		if not rescindir.has_meta("seguro"):
			rescindir.set_meta("seguro", true)
			rescindir.text = "¿Seguro? Toca otra vez para dejarlo libre"
			return
		var r: Dictionary = m.rescindir(j)
		cerrar.call()
		_aviso(r.texto, VERDE if r.ok else ROJO)
		_refrescar())


# ================================================================ OFERTAS

func _mostrar_ofertas(lista: VBoxContainer) -> void:
	var m = M()
	var ofertas: Array = m.ofertas_por_tus_jugadores()
	if ofertas.is_empty():
		_texto(lista, "No hay ofertas por tus jugadores." + ("" if m.ventana_abierta() else " Con el mercado cerrado no llegan ofertas."), 22)
		_texto(lista, "Las ofertas duran una jornada: si juegas sin responder, vencen.", 19, GRIS)
		return
	_texto(lista, "Las ofertas duran una jornada: si juegas sin responder, vencen.", 19, GRIS)
	for o in ofertas:
		var j: Dictionary = Juego.jugadores[o.id]
		var col: VBoxContainer = Estilo.tarjeta(lista, "%s ofrece %s" % [o.club, Juego.dinero_corto(o.monto)],
			Callable(), false, Estilo.DORADO, 22)[1]
		col.add_theme_constant_override("separation", 8)
		_texto(col, "por %s (%s, %d años, media %d). Valor de mercado: %s." % [j.nombre, j.puesto, j.edad,
			j.media, Juego.dinero_corto(m.valor(j))], 21)
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)
		col.add_child(fila)
		for accion in [["Aceptar", "aceptar"], ["Pedir +20%", "pedir_mas"], ["Rechazar", "rechazar"]]:
			var b := Button.new()
			b.text = accion[0]
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(0, 58)
			Estilo.pintar_boton(b, {"aceptar": Estilo.VERDE, "pedir_mas": Estilo.DORADO, "rechazar": Estilo.ROJO}[accion[1]],
				false, 20, 12, Vector2(10, 6))
			b.disabled = accion[1] == "pedir_mas" and o.get("contraofertada", false)
			b.pressed.connect(func():
				var texto: String = m.responder_oferta(o, accion[1])
				_aviso(texto, Color.WHITE)
				_refrescar())
			fila.add_child(b)


# ================================================================ NOTICIAS Y FINANZAS

func _mostrar_noticias(lista: VBoxContainer) -> void:
	var m = M()
	var noticias: Array = m.noticias.filter(func(n): return n.tipo != "vuelta")
	if noticias.is_empty():
		_texto(lista, "Todavía no hay movimientos en el mercado.", 22)
		return
	var mostradas := 0
	for i in range(noticias.size() - 1, -1, -1):
		var n: Dictionary = noticias[i]
		var tuyo: bool = n.desde == Juego.nombre_club or n.hacia == Juego.nombre_club
		var texto := ""
		match n.tipo:
			"traspaso":
				texto = "%s ficha a %s (%s, %d) de %s por %s" % [n.hacia, n.nombre, n.pos, n.media, n.desde, Juego.dinero_corto(n.monto)]
			"libre":
				texto = "%s ficha libre a %s (%s, %d)" % [n.hacia, n.nombre, n.pos, n.media]
			"cesion":
				texto = "%s se va cedido de %s a %s" % [n.nombre, n.desde, n.hacia]
			"sale_libre":
				texto = "%s (%s, %d) deja %s: queda libre" % [n.nombre, n.pos, n.media, n.desde]
		var f := HBoxContainer.new()
		f.add_theme_constant_override("separation", 10)
		f.add_child(Estilo.chip("T%d · J%d" % [n.temporada, n.jornada], Estilo.GRIS, 15))
		var color_tipo: Color = {"traspaso": Estilo.VERDE, "libre": Estilo.AZUL, "cesion": Estilo.MORADO}.get(n.tipo, Estilo.ROJO)
		f.add_child(Estilo.marca(color_tipo, 22))
		var l := Estilo.texto(texto, 19, Estilo.DORADO if tuyo else Color.WHITE)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		f.add_child(l)
		lista.add_child(Estilo.fila(f, mostradas, tuyo))
		mostradas += 1
		if mostradas >= 80:
			break


func _mostrar_finanzas(lista: VBoxContainer) -> void:
	var m = M()
	var club := Juego.nombre_club
	var info: Dictionary = m.info_club(club)
	var tarjeta := _tarjeta(lista, "TU CLUB")
	_texto(tarjeta, "Presupuesto de fichajes: %s" % Juego.dinero_con_formato(), 26, DORADO)
	_texto(tarjeta, "Sueldos: %s de %s por semana (límite de la directiva)" % [
		Juego.dinero_corto(m.masa_salarial(club)), Juego.dinero_corto(m.limite_sueldos(club))], 22)
	_texto(tarjeta, "Reputación del club: %d / 99" % roundi(info.rep), 22)
	var valor_total := 0
	for j in Juego.plantilla_de(club):
		valor_total += m.valor(j)
	_texto(tarjeta, "Valor de la plantilla: %s" % Juego.dinero_corto(valor_total), 22)
	tarjeta = _tarjeta(lista, "ESTA TEMPORADA")
	_texto(tarjeta, "Gastado en fichajes: %s" % Juego.dinero_corto(int(m.balance.gastado)), 22)
	_texto(tarjeta, "Ingresado por ventas: %s" % Juego.dinero_corto(int(m.balance.ingresado)), 22)
	tarjeta = _tarjeta(lista, "CÓMO LLEGA EL DINERO")
	_texto(tarjeta, "No se cobra por partido. Al terminar la temporada se hace el balance: ingresos según tu puesto y la fama del club, más el fondo de sueldos de la directiva, menos los sueldos pagados y el mantenimiento de las instalaciones. Las ventas suman al momento.", 20, GRIS)
	_texto(tarjeta, "Tope de ahorro: %s (el doble de tus ingresos del año). Lo que pase de ahí al cerrar la temporada se lo queda la directiva: el dinero está para gastarlo." % Juego.dinero_corto(m.tope_ahorro(club, _ingresos(m, club, Juego.posicion_actual()))), 20, GRIS)
	_texto(tarjeta, "Sueldos por año: %s · fondo de la directiva: %s" % [
		Juego.dinero_corto(m.sueldos_anuales(club)), Juego.dinero_corto(m.fondo_sueldos(club))], 20)
	var filas: Array = Juego.tabla_ordenada()
	var total := filas.size()
	var pos := Juego.posicion_actual()
	var puestos := [1, pos, total]
	if pos == 1 or pos == total:
		puestos = [1, total]
	for p in puestos:
		var cierre: Dictionary = m.cierre_por_puesto(club, p, total)
		var etiqueta := "Si terminas %dº" % p + (" (vas así)" if p == pos else "")
		var texto := "%s: %s%s" % [etiqueta, "+" if int(cierre.neto) >= 0 else "", Juego.dinero_corto(int(cierre.neto))]
		if int(cierre.retenido) > 0:
			texto += " (tope)"
		_texto(tarjeta, texto, 22, DORADO if p == pos else Color.WHITE)
	_texto(tarjeta, "Más adelante también pagarán las copas y la Champions.", 18, GRIS)
	_texto(tarjeta, "El límite de sueldos sube si el club gana fama (terminando más arriba de lo esperado).", 18, GRIS)


func _ingresos(m, club: String, puesto: int) -> int:
	var total := 0
	for p in m.presupuesto_por_puesto(club, puesto, Juego.tabla_ordenada().size()):
		total += int(p.monto)
	return total


func _tarjeta(padre: Control, etiqueta: String) -> VBoxContainer:
	var col: VBoxContainer = Estilo.tarjeta(padre, etiqueta)[1]
	col.add_theme_constant_override("separation", 8)
	return col


## Mensaje corto encima de todo, que se cierra tocando.
func _aviso(texto: String, color: Color) -> void:
	if texto == "":
		return
	var d := _crear_dialogo("Mercado")
	_texto(d.col, texto, 26, color)
	_boton_accion(d.col, "Cerrar", d.fondo.queue_free)


# ================================================================ NEGOCIAR

func _crear_dialogo(titulo: String) -> Dictionary:
	var fondo := ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.8)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hub.add_child(fondo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.add_child(centro)
	var t := Estilo.tarjeta(centro, titulo, Callable(), false, Estilo.VERDE, 20)
	t[0].custom_minimum_size = Vector2(640, 0)
	var col: VBoxContainer = t[1]
	col.add_theme_constant_override("separation", 14)
	return {"fondo": fondo, "col": col}


func _abrir_dialogo(j: Dictionary, tipo: String) -> void:
	var d := _crear_dialogo("NEGOCIACIÓN")
	_dlg_fondo = d.fondo
	_dlg_col = d.col
	_dlg_j = j
	_dlg_tipo = tipo
	_dlg_texto = ""
	_dlg_color = Color.WHITE
	_dlg_contraoferta = 0
	_dlg_terminado = false


func _abrir_traspaso(j: Dictionary) -> void:
	_abrir_dialogo(j, "oferta")
	_dlg_monto = M().valor(j)
	_dibujar()


func _abrir_contrato(j: Dictionary, tipo: String) -> void:
	var c: Dictionary = M().condiciones_contrato(j, tipo)
	if not c.posible:
		_aviso(c.texto, ROJO)
		return
	if _dlg_fondo == null or not is_instance_valid(_dlg_fondo):
		_abrir_dialogo(j, tipo)
	_dlg_tipo = tipo
	_dlg_monto = c.sueldo
	_dlg_anios = c.anios
	_dlg_contraoferta = 0
	if tipo == "renovacion":
		_dlg_texto = "%s pide %s por semana (hoy cobra %s)." % [j.nombre, Juego.dinero_corto(c.sueldo), Juego.dinero_corto(j.salario)]
	else:
		_dlg_texto = "%s pide %s por semana." % [j.nombre, Juego.dinero_corto(c.sueldo)]
	_dlg_color = Color.WHITE
	_dibujar()


func _cerrar_dialogo() -> void:
	if _dlg_fondo and is_instance_valid(_dlg_fondo):
		_dlg_fondo.queue_free()
	_dlg_fondo = null
	_refrescar()


func _dibujar() -> void:
	var col := _dlg_col
	for i in range(col.get_child_count() - 1, 0, -1):
		var h := col.get_child(i)
		col.remove_child(h)
		h.queue_free()
	var m = M()
	var j := _dlg_j
	var es_traspaso := _dlg_tipo == "oferta"
	var titulo := ""
	match _dlg_tipo:
		"oferta":
			titulo = "Oferta a %s por %s" % [j.club, j.nombre]
		"renovacion":
			titulo = "Renovar a %s" % j.nombre
		_:
			titulo = "Contrato para %s" % j.nombre
	_texto(col, titulo, 32)
	_texto(col, "%s · %d años · media %d · potencial %s" % [j.puesto, j.edad, j.media, Juego.texto_potencial(j)], 22, GRIS)
	if es_traspaso:
		_texto(col, "Valor de mercado: %s  ·  Tu presupuesto: %s" % [Juego.dinero_corto(m.valor(j)),
			Juego.dinero_corto(Juego.dinero)], 21)
	else:
		_texto(col, "Sueldos de tu club: %s de %s por semana" % [Juego.dinero_corto(m.masa_salarial(Juego.nombre_club)),
			Juego.dinero_corto(m.limite_sueldos(Juego.nombre_club))], 21)
	if _dlg_texto != "":
		_texto(col, _dlg_texto, 24, _dlg_color)
	if _dlg_terminado:
		_boton_accion(col, "Cerrar", _cerrar_dialogo)
		return
	# Monto (traspaso) o sueldo por semana (contrato)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	col.add_child(fila)
	var paso: int = m._paso(_dlg_monto) if es_traspaso else maxi(500, m.redondear_sueldo(_dlg_monto * 0.05))
	var menos := Button.new()
	menos.text = "  −  "
	menos.custom_minimum_size = Vector2(90, 70)
	Estilo.pintar_boton(menos, Estilo.ROJO, false, 34)
	menos.pressed.connect(func():
		_dlg_monto = maxi(0, _dlg_monto - paso)
		_dibujar())
	fila.add_child(menos)
	var monto := Label.new()
	monto.text = Juego.dinero_corto(_dlg_monto) + ("" if es_traspaso else " /sem")
	monto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	monto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	monto.add_theme_font_size_override("font_size", 40)
	monto.add_theme_color_override("font_color", DORADO)
	fila.add_child(monto)
	var mas := Button.new()
	mas.text = "  +  "
	mas.custom_minimum_size = Vector2(90, 70)
	Estilo.pintar_boton(mas, Estilo.VERDE, false, 34)
	mas.pressed.connect(func():
		_dlg_monto += paso
		_dibujar())
	fila.add_child(mas)
	if not es_traspaso:
		_texto(col, "Años de contrato:", 21, GRIS)
		var anios := HBoxContainer.new()
		anios.add_theme_constant_override("separation", 8)
		col.add_child(anios)
		for a in [1, 2, 3, 4, 5]:
			var b := Button.new()
			b.text = str(a)
			b.toggle_mode = true
			b.button_pressed = a == _dlg_anios
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(0, 54)
			Estilo.pintar_boton(b, Estilo.DORADO, false, 22)
			b.pressed.connect(func():
				_dlg_anios = a
				_dibujar())
			anios.add_child(b)
	if _dlg_contraoferta > 0:
		_boton_accion(col, "Aceptar lo que piden (%s%s)" % [Juego.dinero_corto(_dlg_contraoferta),
			"" if es_traspaso else " /sem"], func():
			_dlg_monto = _dlg_contraoferta
			_enviar())
	var enviar := _boton_accion(col, "Enviar oferta" if es_traspaso else "Ofrecer contrato", _enviar)
	enviar.theme_type_variation = &"BotonPrincipal"
	_boton_accion(col, "Cancelar", _cerrar_dialogo)


func _enviar() -> void:
	var m = M()
	var j := _dlg_j
	if _dlg_tipo == "oferta":
		var r: Dictionary = m.ofertar_traspaso(j, _dlg_monto)
		_dlg_texto = r.texto
		_dlg_contraoferta = int(r.monto) if r.resultado == "contraoferta" else 0
		_dlg_color = VERDE if r.resultado == "acepta" else (DORADO if r.resultado == "contraoferta" else ROJO)
		if r.resultado == "acepta":
			var texto_club: String = r.texto
			_abrir_contrato(j, "traspaso")
			if _dlg_fondo:
				_dlg_texto = texto_club + "\n" + _dlg_texto
				_dlg_color = VERDE
				_dibujar()
			return
		if r.resultado == "no":
			_dlg_terminado = true
		_dibujar()
		return
	var r2: Dictionary = m.ofertar_contrato(j, _dlg_tipo, _dlg_monto, _dlg_anios)
	_dlg_texto = r2.texto
	_dlg_contraoferta = int(r2.sueldo) if r2.resultado == "contraoferta" else 0
	_dlg_color = VERDE if r2.resultado == "acepta" else (DORADO if r2.resultado == "contraoferta" else ROJO)
	if r2.resultado == "acepta" or r2.resultado == "no":
		_dlg_terminado = true
	_dibujar()


## Para ordenar por potencial: el medio del rango que ves (no el de verdad).
func _pot_medio(j: Dictionary) -> float:
	var r: Array = Juego.rango_potencial(j)
	return (float(r[0]) + float(r[1])) / 2.0
