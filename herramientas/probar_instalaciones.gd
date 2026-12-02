extends SceneTree
## Prueba sin pantalla de las instalaciones de entrenamiento.
##  1. Jugadores inventados: cuánto crecen en 6 temporadas según el nivel
##     de las instalaciones y los minutos que juegan (promedio de 400).
##  2. Carrera completa de varias temporadas (la IA maneja todos los clubes):
##     nivel de cada club al empezar y al final, cuánto invirtieron, y si la
##     media de la liga se mantiene estable.
## Uso: godot --headless --path . -s herramientas/probar_instalaciones.gd -- 8

const NIVELES := [1, 10, 22, 35, 45, 50]
const REPETICIONES := 400


func _initialize() -> void:
	var temporadas := 8
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		temporadas = int(args[0])
	var J = load("res://scripts/juego.gd").new()
	root.add_child(J)
	J.mercado.ia_controla_tu_club = true
	J.nueva_carrera("Arsenol", 180000000, "premier")
	_aislado(J)
	_carrera(J, temporadas)
	quit()


func _promedio(J, edad: int, media: int, pot: int, minutos: float, rend: float, nivel: float, anios: int) -> Array:
	var sm := 0.0
	var sp := 0.0
	for r in REPETICIONES:
		var j := {"edad": edad, "media": media, "potencial": pot, "atributos": [], "pos": "MED"}
		for t in anios:
			J._evolucionar_jugador(j, minutos, rend, 1.0, 92.0, nivel)
		sm += j.media
		sp += j.potencial
	return [sm / REPETICIONES, sp / REPETICIONES]


func _aislado(J) -> void:
	print("\n== 1. Joven de 18 años, media 65, potencial 85, después de 6 temporadas (a los 24)")
	print("nivel   | titular (90%)  | rotación (40%) | banco (5%)     | titular + gran rendimiento")
	for n in NIVELES:
		var a := _promedio(J, 18, 65, 85, 0.9, 0.0, n, 6)
		var b := _promedio(J, 18, 65, 85, 0.4, 0.0, n, 6)
		var c := _promedio(J, 18, 65, 85, 0.05, 0.0, n, 6)
		var d := _promedio(J, 18, 65, 85, 0.9, 1.0, n, 6)
		print("%2d      | %.1f (pot %.1f) | %.1f (pot %.1f) | %.1f (pot %.1f) | %.1f (pot %.1f)" % [
			n, a[0], a[1], b[0], b[1], c[0], c[1], d[0], d[1]])
	print("\n== 2. Jugador de 22, media 74, potencial 82, después de 3 temporadas")
	for n in NIVELES:
		var a := _promedio(J, 22, 74, 82, 0.9, 0.0, n, 3)
		var c := _promedio(J, 22, 74, 82, 0.05, 0.0, n, 3)
		print("nivel %2d: titular %.1f · banco %.1f" % [n, a[0], c[0]])
	print("\n== 3. Veterano de 30, media 84, después de 4 temporadas (a los 34)")
	for n in NIVELES:
		var a := _promedio(J, 30, 84, 84, 0.9, 0.0, n, 4)
		print("nivel %2d: %.1f" % [n, a[0]])
	print("\n== 4. Juvenil de cantera: potencial extra según nivel")
	for n in NIVELES:
		print("nivel %2d: %+.1f de potencial" % [n, J.Instalaciones.extra_cantera(n)])
	print("\n== 5. Costo por nivel")
	var total := 0
	for n in range(1, 50):
		total += J.Instalaciones.costo(n)
		if n in [1, 5, 10, 15, 20, 25, 30, 35, 40, 45, 49]:
			print("%2d → %2d: %s   (acumulado desde 1: %s)" % [n, n + 1, J.dinero_corto(J.Instalaciones.costo(n)), J.dinero_corto(total)])


func _carrera(J, temporadas: int) -> void:
	var inst = J.instalaciones
	var inicio := {}
	print("\n== 6. Carrera de %d temporadas" % temporadas)
	for f in inst.ranking_liga():
		inicio[f.club] = f.nivel
	var exteriores := []
	for c in J.mercado.clubes_exteriores():
		exteriores.append("%s %d" % [c.nombre, inst.nivel(c.nombre)])
	print("Clubes de afuera: ", ", ".join(exteriores))
	# Crecimiento de los jóvenes (≤21 al empezar) según nivel del club.
	var jovenes := {}
	for club in J.clubes_de_la_liga():
		for j in J.plantilla_de(club):
			if j.edad <= 21:
				jovenes[j.id] = {"club": club, "media": j.media, "nivel": inst.nivel(club)}
	var invertido := 0
	for t in temporadas:
		for jornada in J.calendario:
			for p in jornada:
				J._jugar(p[0], p[1])
			J.pasar_jornada()
		J._cerrar_temporada()
		var gasto := 0
		for m in inst.ultimas_mejoras:
			gasto += m.costo
		invertido += gasto
		print("T%d media liga %.1f | mejoras de la IA: %d (%s)" % [t + 1, J.media_de_la_liga(),
			inst.ultimas_mejoras.size(), J.dinero_corto(gasto)])
		J.siguiente_temporada()
	print("Nivel de instalaciones al empezar → al final:")
	for f in inst.ranking_liga():
		print("   %-20s %2s → %2d" % [f.club, str(inicio.get(f.club, "-")), f.nivel])
	print("Invertido por la IA en total: ", J.dinero_corto(invertido))
	# Los jóvenes que siguen en el mismo club.
	var grupos := {"alto (40+)": [0, 0.0], "medio (30-39)": [0, 0.0], "bajo (<30)": [0, 0.0]}
	for id in jovenes:
		var x: Dictionary = jovenes[id]
		var j: Dictionary = J.jugadores.get(id, {})
		if j.is_empty() or j.club != x.club:
			continue
		var g := "alto (40+)" if x.nivel >= 40 else ("medio (30-39)" if x.nivel >= 30 else "bajo (<30)")
		grupos[g][0] += 1
		grupos[g][1] += j.media - x.media
	print("Jóvenes (≤21) que siguieron en su club: subida media de su media")
	for g in grupos:
		if grupos[g][0] > 0:
			print("   instalaciones %s: +%.1f (%d jugadores)" % [g, grupos[g][1] / grupos[g][0], grupos[g][0]])
