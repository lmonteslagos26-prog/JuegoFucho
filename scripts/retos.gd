extends RefCounted
## RETOS DE LA TEMPORADA (ver datos/retos.gd): al empezar cada temporada se
## sortean unos retos; después de cada partido de tu club se actualiza el
## progreso y, al cumplir uno, se paga el premio (dinero y confianza de la
## directiva) y sale un titular.

const R = preload("res://datos/retos.gd")
const K = preload("res://datos/carrera.gd")

var J  # el autoload Juego

## Retos de esta temporada: {id, meta, progreso, hecho, premio, confianza}
var activos: Array = []
## Retos cumplidos en toda la carrera: {texto, temporada, icono}
var cumplidos: Array = []
var _racha_invicto := 0
var _racha_victorias := 0
var _temporada := -1


func _init(juego) -> void:
	J = juego


static func texto(r: Dictionary) -> String:
	var def: Dictionary = R.RETOS[r.id]
	if int(r.meta) == 1 and def.has("texto_uno"):
		return str(def.texto_uno)
	return str(def.texto) % int(r.meta)


static func icono(r: Dictionary) -> String:
	return str(R.RETOS[r.id].icono)


## Lo fuerte que es tu club en su liga: 0 débil, 1 medio, 2 favorito.
func _nivel() -> int:
	var obj: Dictionary = J.objetivo()
	var total: int = maxi(1, J.clubes_de(J.liga_id).size())
	if obj.get("ascenso", false) or int(obj.puesto) <= 4:
		return 2
	if int(obj.puesto) <= total / 2:
		return 1
	return 0


func _tiene_joven() -> bool:
	for j in J.plantilla_de(J.nombre_club):
		if int(j.edad) <= R.EDAD_JOVEN and j.pos != "POR":
			return true
	return false


func _tiene_derbi() -> bool:
	for d in K.DERBIS:
		if J.nombre_club in [d[0], d[1]]:
			return true
	return false


## Sortea los retos de la temporada.
func empezar_temporada() -> void:
	_temporada = J.temporada
	_racha_invicto = 0
	_racha_victorias = 0
	activos = []
	var nivel := _nivel()
	var ids: Array = R.RETOS.keys()
	ids.shuffle()
	var base := float(J.mercado.economia_liga(J.liga_id).get("base", 0))
	for id in ids:
		if activos.size() >= R.RETOS_POR_TEMPORADA:
			break
		if (id == "joven" and not _tiene_joven()) or (id == "derbi" and not _tiene_derbi()):
			continue
		var def: Dictionary = R.RETOS[id]
		var meta := int(def.metas[nivel])
		if id == "goles":
			meta = roundi(meta * J.total_jornadas() / R.JORNADAS_REFERENCIA)
		activos.append({"id": id, "meta": meta, "progreso": 0, "hecho": false,
			"premio": maxi(1000, roundi(base * float(def.premio) / 1000.0) * 1000),
			"confianza": float(def.confianza)})


## Después de cada partido de tu club ("r" de Juego.jugar_partido_rapido).
## Devuelve los avisos de retos cumplidos.
func despues_del_partido(r: Dictionary) -> Array:
	if _temporada != J.temporada:
		empezar_temporada()
	var gf := int(r.goles_tuyos)
	var gc := int(r.goles_rival)
	_racha_invicto = _racha_invicto + 1 if gf >= gc else 0
	_racha_victorias = _racha_victorias + 1 if gf > gc else 0
	var avisos := []
	for x in activos:
		if x.hecho:
			continue
		match str(x.id):
			"invicto":
				x.progreso = maxi(int(x.progreso), _racha_invicto)
			"victorias":
				x.progreso = maxi(int(x.progreso), _racha_victorias)
			"vallas":
				x.progreso = int(x.progreso) + (1 if gc == 0 else 0)
			"goles":
				if str(r.get("comp", "")) == J.liga_id:
					x.progreso = int(x.progreso) + gf
			"joven":
				x.progreso = _goles_joven()
			"goleada":
				x.progreso = maxi(int(x.progreso), gf - gc)
			"derbi":
				if gf > gc and J.carrera.es_derbi(J.nombre_club, str(r.rival)):
					x.progreso = int(x.progreso) + 1
		if int(x.progreso) >= int(x.meta):
			avisos.append(_cumplir(x))
	return avisos


func _goles_joven() -> int:
	var mejor := 0
	for j in J.plantilla_de(J.nombre_club):
		if int(j.edad) <= R.EDAD_JOVEN:
			mejor = maxi(mejor, int(J.estadistica_jugador(j).goles))
	return mejor


func _cumplir(x: Dictionary) -> String:
	x.hecho = true
	x.progreso = int(x.meta)
	J.dinero += int(x.premio)
	if not J.carrera.eres_dueno():
		J.carrera.confianza = clampf(J.carrera.confianza + float(x.confianza), 0.0, 100.0)
	cumplidos.append({"texto": texto(x), "temporada": J.temporada, "icono": icono(x)})
	J.carrera._noticia("Reto cumplido: %s" % texto(x), "oro")
	return "¡Reto cumplido! %s (+%s)" % [texto(x), J.dinero_corto(int(x.premio))]


## Para el resumen de la temporada: [{texto, icono, hecho, progreso, meta}]
func resumen() -> Array:
	return activos.map(func(x): return {"texto": texto(x), "icono": icono(x), "hecho": x.hecho,
		"progreso": int(x.progreso), "meta": int(x.meta), "premio": int(x.premio)})


func guardar() -> Dictionary:
	return {"activos": activos, "cumplidos": cumplidos, "racha_invicto": _racha_invicto,
		"racha_victorias": _racha_victorias, "temporada": _temporada}


## Partidas de antes de los retos: se sortean los de la temporada en curso.
func cargar(d) -> void:
	if typeof(d) != TYPE_DICTIONARY or d.is_empty():
		if not J.temporada_terminada():
			empezar_temporada()
		return
	activos = []
	for x in d.get("activos", []):
		if R.RETOS.has(str(x.get("id", ""))):
			activos.append({"id": str(x.id), "meta": int(x.meta), "progreso": int(x.progreso),
				"hecho": bool(x.hecho), "premio": int(x.premio), "confianza": float(x.confianza)})
	cumplidos = []
	for x in d.get("cumplidos", []):
		cumplidos.append({"texto": str(x.texto), "temporada": int(x.temporada), "icono": str(x.icono)})
	_racha_invicto = int(d.get("racha_invicto", 0))
	_racha_victorias = int(d.get("racha_victorias", 0))
	_temporada = int(d.get("temporada", J.temporada))
