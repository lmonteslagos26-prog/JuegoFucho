extends SceneTree
## Prueba del equilibrio entre divisiones: simula N temporadas (la IA maneja
## todos los clubes) y muestra, por temporada, los puntos del podio de la
## Championship (y si el campeón bajó de la Premier el año anterior) y cómo
## les va en la Premier a los recién ascendidos (puesto, puntos y fuerza del
## once comparada con el promedio de la Premier). Al final, un resumen.
## Uso: godot --headless --path . -s herramientas/probar_ascensos.gd -- 6 [semilla]
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var temporadas := int(args[0]) if args.size() > 0 else 6
	if args.size() > 1:
		seed(int(args[1]))
	var J = load("res://scripts/juego.gd").new()
	root.add_child(J)
	J.mercado.ia_controla_tu_club = true
	J.nueva_carrera("Arsenol", 50000000, "premier")
	var ascendidos := []
	var descendidos := []
	var res := {"cha1": [], "cha2": [], "cha3": [], "cha_ult": [], "asc_pos": [], "asc_pts": [], "asc_dif": [],
		"pre_ult": [], "pre_1": [], "desc_pos": [], "cha_media_dif": []}
	for t in temporadas:
		var T = J.temp
		while not T.terminada():
			T.jugar_fecha()
		var pre: Array = J.tabla_ordenada("premier")
		var cha: Array = J.tabla_ordenada("championship")
		var media_pre: float = J.media_de_la_liga("premier")
		var media_cha: float = J.media_de_la_liga("championship")
		var txt := []
		for c in ascendidos:
			for i in pre.size():
				if pre[i].nombre == c:
					var dif: float = J.media_once(c) - media_pre
					txt.append("%s %dº %dpts (%+.1f)" % [c, i + 1, pre[i].pts, dif])
					if t > 0:
						res.asc_pos.append(i + 1)
						res.asc_pts.append(pre[i].pts)
						res.asc_dif.append(dif)
		var txt_d := []
		for c in descendidos:
			for i in cha.size():
				if cha[i].nombre == c:
					txt_d.append("%s %dº %dpts (%+.1f, %d jug.)" % [c, i + 1, cha[i].pts, J.media_once(c) - media_cha, J.plantilla_de(c).size()])
					res.desc_pos.append(i + 1)
		res.cha1.append(cha[0].pts)
		res.cha2.append(cha[1].pts)
		res.cha3.append(cha[2].pts)
		res.cha_ult.append(cha[-1].pts)
		res.pre_ult.append(pre[-1].pts)
		res.pre_1.append(pre[0].pts)
		res.cha_media_dif.append(media_pre - media_cha)
		print("T%d Premier 1º %d, último %d · media %.1f | Champ %s %d, %d, %d, último %s %d · media %.1f" % [t + 1,
			pre[0].pts, pre[-1].pts, media_pre, cha[0].nombre, cha[0].pts, cha[1].pts, cha[2].pts, cha[-1].nombre, cha[-1].pts, media_cha])
		print("   Ascendidos: " + ", ".join(txt))
		print("   Descendidos (en Champ): " + ", ".join(txt_d))
		J._cerrar_temporada()
		ascendidos = []
		descendidos = []
		for x in T.movimientos:
			if x.hacia == "premier":
				ascendidos.append(x.club)
			elif x.desde == "premier":
				descendidos.append(x.club)
		J.siguiente_temporada()
	print("RESUMEN " + JSON.stringify(res))
	quit()
