extends SceneTree
## Carga una partida guardada con una versión anterior del juego (ruta como
## argumento; la copia a user://partida.json) y juega hasta el final de la
## temporada y la siguiente pretemporada, para ver que la migración funciona.
## Uso: godot --headless --path . -s herramientas/probar_carga_vieja.gd -- /ruta/partida.json
func _initialize() -> void:
	_c.call_deferred()


func _c() -> void:
	await process_frame
	var ruta := str(OS.get_cmdline_user_args()[0])
	DirAccess.copy_absolute(ruta, ProjectSettings.globalize_path("user://partida.json"))
	var J = root.get_node("Juego")
	print("Carga: ", J.cargar_partida())
	print("Club %s · liga %s · jornada %d · pts %d · jugadores %d" % [J.nombre_club, J.liga_id, J.jornada, J.puntos, J.jugadores.size()])
	for id in J.temp.ligas:
		print("  %s: jornada %d, clubes %d, con %d jugadores el 1º" % [id, J.temp.ligas[id].jornada,
			J.clubes_de(id).size(), J.plantilla_de(J.clubes_de(id)[0]).size()])
	print("  Próximo: ", J.proximo_partido())
	var n := 0
	while not J.temporada_terminada():
		J.jugar_partido_rapido()
		n += 1
	print("Jugados %d · posición %d · movimientos %d" % [n, J.posicion_actual(), J.temp.movimientos.size()])
	print("Copas: ", J.resumen_final.get("copas", []))
	J.siguiente_temporada()
	print("Temporada %d: jornada %d · próximo %s" % [J.temporada, J.jornada, str(J.proximo_partido())])
	quit()
