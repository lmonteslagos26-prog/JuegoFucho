extends SceneTree
## Calibra el estadio y la afición (scripts/club.gd): juega una temporada
## con varios clubes (tácticas automáticas) y muestra el estadio inicial, la
## plata de las entradas comparada con lo que se cobraba antes (35% de lo
## comercial), el ánimo (mínimo, máximo, final) y el costo de ampliar.
## Con "precio" juega toda la temporada con ese precio de entradas.
## Uso: godot --headless --path . -s herramientas/probar_club.gd -- [cantidad] [precio]
func _initialize() -> void:
	_correr.call_deferred()


func _correr() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var cantidad := int(args[0]) if args.size() > 0 else 8
	var precio := str(args[1]) if args.size() > 1 else "normal"
	var J = root.get_node("Juego")
	var K = load("res://datos/club.gd")
	var todos := []
	for id in ["premier", "championship", "league_one"]:
		for c in J.liga(id).clubes:
			todos.append([c.nombre, id])
	todos.shuffle()
	var suma_ratio := 0.0
	for k in cantidad:
		var club: String = todos[k][0]
		J.nueva_carrera(club, 30000000, todos[k][1])
		var e = J.estadio
		e.cambiar_precio(precio)
		var antes: float = J.mercado.ingreso_comercial(club) * K.PARTE_ENTRADAS
		var nivel: int = e.nivel
		var demanda: int = e.demanda_base()
		var costo: int = e.costo(nivel + 1)
		var extra: int = (e.ingreso_partido(nivel + 1) - e.ingreso_partido()) * int(J.total_jornadas() / 2.0)
		var minimo := 100.0
		var maximo := 0.0
		var conf := 0.0
		while not J.temporada_terminada():
			var r: Dictionary = J.jugar_partido_rapido()
			if not r.descanso:
				conf += e.efecto_directiva()
			minimo = minf(minimo, e.animo)
			maximo = maxf(maximo, e.animo)
			if J.carrera.despedido:
				break
		var ratio: float = e.entradas / maxf(1.0, antes)
		suma_ratio += ratio
		print("%s (%s, rep %.0f): nivel %d, gente %d/%d · entradas %s vs antes %s (×%.2f) · ánimo %.0f-%.0f final %.0f · directiva %+.1f · %dº · ampliar %s → +%s/año (%.1f años)" % [
			club, todos[k][1], J.mercado.info_club(club).rep, nivel, mini(demanda, e.capacidad(nivel)), e.capacidad(nivel),
			J.dinero_corto(e.entradas), J.dinero_corto(int(antes)), ratio, minimo, maximo, e.animo, conf,
			J.resumen_final.get("posicion", 0), J.dinero_corto(costo), J.dinero_corto(extra),
			costo / maxf(1.0, extra) if extra > 0 else 0.0])
	print("Entradas / antes, promedio: %.2f (precio %s)" % [suma_ratio / cantidad, precio])
	quit()
