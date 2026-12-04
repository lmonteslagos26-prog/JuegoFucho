extends SceneTree
## Captura de todos los trofeos dibujados, grandes, para revisarlos.
## Uso: xvfb-run godot --rendering-driver opengl3 --resolution 1560x720 --path . -s herramientas/capturas_trofeos.gd -- archivo.png
const Dibujo = preload("res://scripts/dibujo_trofeos.gd")
const COMPS := ["premier", "championship", "league_one", "fa_cup", "copa_liga", "champions", "otra"]


class Lienzo extends Control:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.13, 0.19, 0.27))
		var alto := 420.0
		var ancho := alto * Dibujo.PROPORCION
		for i in COMPS.size():
			Dibujo.dibujar(self, COMPS[i], Rect2(Vector2(20 + i * (ancho * 0.62 + 10), 150), Vector2(ancho * 0.62, alto * 0.62)))
		for i in 3:
			Dibujo.dibujar(self, COMPS[i * 2 + 1], Rect2(Vector2(20 + i * 60, 20), Vector2(48, 60)))


func _initialize() -> void:
	var l := Lienzo.new()
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(l)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
