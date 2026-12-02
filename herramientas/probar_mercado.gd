extends SceneTree
## Prueba sin pantalla del mercado: abre la sección Fichajes, ficha un
## jugador (oferta al club + contrato), renueva, cede, ficha un libre,
## guarda y carga, y juega hasta el resumen de la temporada.
## Uso: godot --headless --path . -s herramientas/probar_mercado.gd
func _initialize() -> void:
	await process_frame
	var J = root.get_node("Juego")
	J.nueva_carrera("Brigthon", 75000000, "premier")
	var hub = load("res://escenas/hub_manager.tscn").instantiate()
	root.add_child(hub)
	await process_frame
	var f = hub.fichajes
	hub._al_elegir_seccion("Fichajes")
	for v in ["Buscar", "Libres", "Mi club", "Ofertas", "Noticias", "Finanzas"]:
		f.vista = v
		hub.refrescar_seccion()
		await process_frame
		print(v, ": ", hub.get_node("%ListaSeccion").get_child_count(), " filas")
	# Buscar un delantero y ofertar
	var M = J.mercado
	var obj = null
	for j in J.jugadores.values():
		if j.pos == "DEL" and j.club != "Brigthon" and j.media >= 78 and j.media <= 81 and not M.es_exterior(j.club) and j.edad < 29:
			obj = j
			break
	print("Objetivo: ", obj.nombre, " ", obj.club, " media ", obj.media, " valor ", J.dinero_corto(M.valor(obj)), " pide ", J.dinero_corto(M.precio_pedido(obj, "Brigthon")))
	hub._mostrar_carta(obj, f._acciones_mercado.bind(obj))
	f._abrir_traspaso(obj)
	f._dlg_monto = int(M.valor(obj) * 0.6)
	f._enviar()
	print("Oferta 60%: ", f._dlg_texto)
	f._dlg_monto = M.precio_pedido(obj, "Brigthon")
	f._enviar()
	print("Oferta precio: ", f._dlg_texto)
	print("Contrato tipo ", f._dlg_tipo, " sueldo ", f._dlg_monto)
	var pide = f._dlg_monto
	f._dlg_monto = int(pide * 0.8)
	f._enviar()
	print("Sueldo 80%: ", f._dlg_texto)
	f._dlg_monto = pide
	f._enviar()
	print("Sueldo pedido: ", f._dlg_texto, " -> club ahora ", obj.club, " dinero ", J.dinero_corto(J.dinero))
	f._cerrar_dialogo()
	# Renovar a un jugador propio
	var mio = J.plantilla_de("Brigthon")[0]
	f._abrir_contrato(mio, "renovacion")
	f._enviar()
	print("Renovación: ", f._dlg_texto)
	f._cerrar_dialogo()
	# Ceder a un joven
	for j in J.plantilla_de("Brigthon"):
		if j.edad <= 21:
			print("Ceder: ", M.ceder_tuyo(j).texto)
			break
	# Fichar un libre (dejamos libre a alguien)
	var otro = J.plantilla_de("Fulhem")[5]
	M._dejar_libre(otro)
	f._abrir_contrato(otro, "libre")
	f._dlg_monto = int(f._dlg_monto * 1.05)
	f._enviar()
	print("Libre: ", f._dlg_texto)
	f._cerrar_dialogo()
	# Jugar jornadas y ver ofertas
	for i in 3:
		var r = J.jugar_partido_rapido()
		print("Jornada: ", r.avisos)
	for o in M.ofertas_por_tus_jugadores():
		print("Oferta: ", o)
	for v in ["Ofertas", "Mi club", "Noticias"]:
		f.vista = v
		hub.refrescar_seccion()
		await process_frame
	# Guardar y cargar
	J.guardar_partida()
	var n = J.jugadores.size()
	J.jugadores = {}
	print("Cargar: ", J.cargar_partida(), " jugadores ", J.jugadores.size(), "/", n, " club obj ", J.jugadores[obj.id].club)
	# Hasta fin de temporada
	while not J.temporada_terminada():
		J.jugar_partido_rapido()
	print("Resumen presupuesto: ", J.resumen_final.presupuesto, " total ", J.dinero_corto(J.resumen_final.dinero_total))
	print("Se van: ", J.resumen_final.se_van.size(), " vuelven: ", J.resumen_final.vuelven)
	var res = load("res://escenas/resumen_temporada.tscn").instantiate()
	root.add_child(res)
	await process_frame
	J.siguiente_temporada()
	print("T2 jornada ", J.jornada, " ventana ", M.ventana_abierta(), " noticias ", M.noticias.size())
	quit()
