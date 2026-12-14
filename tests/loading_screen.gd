extends SceneTree
## Contrôle la composition de l’affiche et le mode réduit sur le vrai moteur graphique.

const Screen := preload("res://ui/loading_screen.gd")

func _initialize() -> void:
	await process_frame
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(Screen.SIZE)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var screen := Screen.new()
	screen.size = Screen.SIZE
	viewport.add_child(screen)
	screen.set_process(false)
	var directory := ""
	if OS.get_cmdline_user_args().size() == 1:
		directory = OS.get_cmdline_user_args()[0]
	var first := await _frame(viewport, directory, "boot")
	screen.progress = 0.75
	var snapshot := await _frame(viewport, directory, "loading")
	screen.elapsed = 1.8
	screen.queue_redraw()
	var later := await _frame(viewport, directory, "moving")
	var ok := first.get_region(Rect2i(565, 705, 540, 46)).get_data() != snapshot.get_region(Rect2i(565, 705, 540, 46)).get_data()
	for region in [Rect2i(670, 591, 70, 56), Rect2i(270, 635, 300, 12), Rect2i(286, 450, 180, 90), Rect2i(1320, 585, 100, 40)]:
		ok = ok and later.get_region(region).get_data() != snapshot.get_region(region).get_data()
	var logo := Rect2i(440, 145, 790, 191)
	ok = ok and later.get_region(logo).get_data() == first.get_region(logo).get_data()
	# Derrière le bus, seul le paysage doit défiler. Les trois anciens traits
	# orange et rouge traversaient cette colonne à chaque oscillation du bus.
	for frame: Image in [first, later]:
		for y in range(566, 611):
			if frame.get_pixel(532, y).r > 0.75:
				printerr("Trait de vitesse derrière le bus à la hauteur ", y)
				ok = false
				break
	screen.reduced_motion = true
	screen._process(0.1)
	ok = ok and is_equal_approx(screen.elapsed, 1.8)
	for dimensions in [Vector2i(660, 384), Vector2i(1600, 680), Vector2i(1024, 768)]:
		viewport.size = dimensions
		screen.size = dimensions
		var scaled := await _frame(viewport, directory, "loading-%d" % dimensions.x)
		ok = ok and scaled.get_size() == dimensions
	viewport.free()
	if ok:
		print("Chargement vérifié, logo fixe, roues, route, montagnes, sapins, progression et animations réduites.")
	else:
		printerr("L’affiche de chargement ne respecte pas la composition ou les animations prévues.")
	quit(0 if ok else 1)


func _frame(viewport: SubViewport, directory: String, label: String) -> Image:
	await RenderingServer.frame_post_draw
	var frame := viewport.get_texture().get_image()
	if not directory.is_empty():
		var err := frame.save_png(directory.path_join(label + ".png"))
		if err != OK:
			push_error(error_string(err))
	return frame
