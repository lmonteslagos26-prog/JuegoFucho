extends SceneTree
## Prueba sin pantalla de la defensa jugable (scripts/defensa_clave.gd):
## juega muchos ataques del rival con tres "bots" y mide cuántos terminan en
## gol. Lo esperado: un jugador perfecto recibe un poco menos que la
## simulación (goles esperados del rival / ataques), uno que no toca, más.
##   nada: nunca toca. pronto: toca apenas aparece el anillo.
##   perfecto: desliza hacia el atacante en la mitad de la ventana verde.
##   torcido: igual pero con el dedo ~45° desviado.
## Uso: godot --headless --path . -s herramientas/probar_defensa.gd -- [club] [liga] [semilla]
func _initialize() -> void:
	_correr.call_deferred()


func _jugar(c, bot: String) -> Dictionary:
	var fin := {}
	var cb := func(r): fin.merge(r)
	c.terminada.connect(cb)
	var paso := 0
	while fin.is_empty() and paso < 3000:
		paso += 1
		if c.estado == "listo" and c._anillo_t >= 0.0 and not c._tocado:
			if bot == "pronto":
				c.tocar()
			elif bot == "perfecto" and c._anillo_t >= c.JA.DEF_CICLO - c.ventana * 0.5:
				c.tocar()
			elif bot == "torcido" and c._anillo_t >= c.JA.DEF_CICLO - c.ventana * 0.5:
				# Desliza a tiempo pero con el dedo torcido (unos 45°).
				var v: Vector2 = c.atacantes[c.lleva].pos - c.defensores[c.activo].pos
				c.deslizar(v.rotated(0.8 if randf() < 0.5 else -0.8))
		c._process(0.02)
	c.terminada.disconnect(cb)
	return fin


func _correr() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var club := str(args[0]) if args.size() > 0 else "Arsenol"
	var id_liga := str(args[1]) if args.size() > 1 else "premier"
	if args.size() > 2:
		seed(int(args[2]))
	var J = root.get_node("Juego")
	J.nueva_carrera(club, 50000000, id_liga)
	var d: Dictionary = J.preparar_partido()
	var JA = load("res://datos/jugadas.gd")
	var n := maxf(1.0, roundf(float(d.xg_rival) * JA.ATAQUES_POR_GOL))
	print("%s vs %s  xg rival %.2f -> %d ataques, objetivo %.0f%% por ataque" % [club, d.rival, d.xg_rival, n, 100.0 * d.xg_rival / n])
	var c = load("res://scripts/defensa_clave.gd").new()
	c.size = Vector2(688, 760)
	root.add_child(c)
	for bot in ["nada", "pronto", "perfecto", "torcido"]:
		var goles := 0
		var textos := {}
		var total := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 300
		for k in total:
			c.empezar(d.equipo_tuyo, d.equipo_rival, [Color.RED, Color.WHITE], [Color.BLUE, Color.WHITE])
			var r := _jugar(c, bot)
			goles += 1 if r.get("gol", false) else 0
			var t: String = str(r.get("texto", "?")).split(" ")[0] + " " + str(r.get("texto", "?")).split(" ")[1] if str(r.get("texto", "?")).split(" ").size() > 1 else str(r.get("texto", "?"))
			textos[t] = int(textos.get(t, 0)) + 1
		print("%-8s gol %.0f%%  %s" % [bot, goles * 100.0 / total, textos])
	quit()
