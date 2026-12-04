extends SceneTree
## Capturas de los monitos (scripts/mono.gd): todas las poses en grande y
## varios cuadros de la carrera, para revisar el dibujo y la animación.
## Uso: xvfb-run godot --rendering-driver opengl3 --resolution 1560x720 --path . -s herramientas/capturas_monos.gd -- carpeta

const Mono = preload("res://scripts/mono.gd")

var _dir := "/tmp"


class Lienzo extends Control:
	var monos: Array = []  # {ent, p, u, o}
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.2, 0.55, 0.27))
		for m in monos:
			Mono.dibujar(self, m.ent, m.p, m.u, m.o)


func _initialize() -> void:
	_correr.call_deferred()


func _foto(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir + "/" + nombre + ".png")
	print("foto ", nombre)


func _correr() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		_dir = OS.get_cmdline_user_args()[0]
	var l := Lienzo.new()
	l.size = Vector2(1560, 720)
	root.add_child(l)
	var fuente: Font = l.get_theme_default_font()
	var rojo := {"camiseta": Color(0.86, 0.1, 0.12), "short": Color.WHITE, "fuente": fuente}
	var azul := {"camiseta": Color(0.15, 0.3, 0.75), "short": Color(0.95, 0.95, 0.95), "fuente": fuente}
	var poses := [["", true, 9], ["", false, 4], ["patada", true, 10], ["barrida", false, 5],
		["tirado", false, 3], ["festejo", true, 7], ["estirada", false, 1]]
	var x := 110.0
	for k in poses.size():
		var o: Dictionary = (rojo if k % 2 == 0 else azul).duplicate()
		o.pose = poses[k][0]
		o.mira_arriba = poses[k][1]
		o.numero = poses[k][2]
		o.portero = poses[k][0] == "estirada"
		if o.portero:
			o.camiseta = Color(0.95, 0.85, 0.2)
			o.short = Color(0.1, 0.1, 0.1)
		var ent := {"pos": Vector2.ZERO, "nombre": "Mono%d" % k}
		if o.pose == "patada" or o.pose == "barrida":
			Mono.accion(ent, o.pose, Vector2.RIGHT)
			o.pose = ""
		l.monos.append({"ent": ent, "p": Vector2(x, 250), "u": 48.0, "o": o})
		x += 210.0
	# Fila de abajo: un mono corriendo hacia arriba y otro hacia abajo.
	var corre_arriba := {"pos": Vector2(0, 100), "nombre": "Corre"}
	var corre_abajo := {"pos": Vector2(0, 0), "nombre": "Baja"}
	l.monos.append({"ent": corre_arriba, "p": Vector2(500, 560), "u": 48.0,
		"o": rojo.merged({"numero": 11, "mira_arriba": true})})
	l.monos.append({"ent": corre_abajo, "p": Vector2(1000, 560), "u": 48.0,
		"o": azul.merged({"numero": 8, "mira_arriba": false})})
	for cuadro in 40:
		# Corren a 5 m/s en tiempo real, para que la animación se vea como en el juego.
		corre_arriba.pos += Vector2(0.06, -0.3)
		corre_abajo.pos += Vector2(-0.05, 0.3)
		if cuadro == 6:
			# Las acciones vuelven a empezar para la foto (duran poquito).
			for m in l.monos:
				if m.ent.has("_ani") and m.ent._ani.pose != "":
					m.ent._ani.pose_t = m.ent._ani.pose_dur * 0.5
		l.queue_redraw()
		await create_timer(0.06).timeout
		if cuadro == 6 or cuadro >= 24:
			await _foto("monos-%02d" % cuadro)
	quit()
