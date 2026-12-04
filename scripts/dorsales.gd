extends RefCounted
## Números de camiseta. Cada jugador guarda su número en "dorsal" (se
## guarda con la partida); los que no tienen (partidas viejas, canteranos,
## fichajes que chocan con un número ya usado) reciben uno libre según su
## puesto: 1 el portero, 2-5 la defensa, 6/8/10 el medio, 7/9/11 arriba...
## Siempre da el mismo resultado para la misma plantilla.

const PREFERIDOS := {
	"POR": [1, 13, 25, 31], "DFC": [4, 5, 6, 15, 24], "LD": [2, 22, 12], "LI": [3, 12, 21],
	"CAD": [2, 22, 27], "CAI": [3, 21, 26], "MCD": [6, 16, 8, 28], "MC": [8, 14, 18, 16],
	"MD": [7, 17, 11], "MI": [11, 17, 7], "MCO": [10, 20, 8], "ED": [7, 11, 17, 19],
	"EI": [11, 7, 17, 19], "DC": [9, 19, 29, 14],
}


## Asegura que todos los de la plantilla tengan un número distinto.
static func asignar(plantilla: Array) -> void:
	var usados := {}
	var sin_numero := []
	for j in plantilla:
		var n := int(j.get("dorsal", 0))
		if n >= 1 and n <= 99 and not usados.has(n):
			usados[n] = true
		else:
			sin_numero.append(j)
	if sin_numero.is_empty():
		return
	# Primero los mejores: se quedan con los números clásicos de su puesto.
	sin_numero.sort_custom(func(a, b):
		var ma := int(a.get("media", 0))
		var mb := int(b.get("media", 0))
		if ma != mb:
			return ma > mb
		return str(a.get("id", "")) < str(b.get("id", "")))
	for j in sin_numero:
		var puesto := _puesto(j)
		var n := 0
		for p in PREFERIDOS.get(puesto, []):
			if not usados.has(p):
				n = p
				break
		if n == 0:
			n = 12
			while usados.has(n) and n < 99:
				n += 1
		usados[n] = true
		j["dorsal"] = n


## Número de un jugador (asigna los de su club si hace falta).
static func de(j: Dictionary, club: String) -> int:
	if not j.has("dorsal"):
		asignar(Juego.plantilla_de(club))
	return int(j.get("dorsal", 0))


static func _puesto(j: Dictionary) -> String:
	var p := str(j.get("puesto", ""))
	if PREFERIDOS.has(p):
		return p
	return {"POR": "POR", "DEF": "DFC", "MED": "MC", "DEL": "DC"}.get(str(j.get("pos", "")), "MC")
