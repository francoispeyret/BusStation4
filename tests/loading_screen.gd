extends SceneTree
## Vérifie le chargement centré, le fond et la progression sur le moteur graphique.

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
	var bar := Rect2i(Screen.TRACK)
	var logo := Rect2i(Screen.LOGO)
	var ok := Screen.Backdrop.IMAGE.get_width() >= 1280 and Screen.Backdrop.IMAGE.get_height() >= 720
	# Le grain varie à l’échelle du pixel, même loin du logo.
	var grain := 0.0
	for x in range(320, 960):
		grain += absf(first.get_pixel(x, 180).r - first.get_pixel(x + 1, 180).r)
	ok = ok and grain / 640.0 > 0.002
	ok = _check_backdrop(first, Screen.SIZE * 0.5 + Vector2(0, 35)) and ok
	ok = ok and first.get_region(bar).get_data() != snapshot.get_region(bar).get_data()
	ok = ok and snapshot.get_region(bar).get_data() != later.get_region(bar).get_data()
	ok = ok and later.get_region(logo).get_data() == first.get_region(logo).get_data()
	# À 75 %, les 15 premiers segments sont pleins. La pulsation ne change pas la progression.
	for i in Screen.SEGMENTS:
		var x := bar.position.x + roundi((i + 0.5) * bar.size.x / Screen.SEGMENTS)
		var pixel := snapshot.get_pixel(x, bar.get_center().y)
		ok = ok and (pixel.r > 0.9 and pixel.g > 0.75) == (i < 15)
	screen.reduced_motion = true
	screen._process(0.1)
	ok = ok and is_equal_approx(screen.elapsed, 1.8)
	for dimensions in [Vector2i(660, 384), Vector2i(1600, 680), Vector2i(1024, 768)]:
		viewport.size = dimensions
		screen.size = dimensions
		var scaled := await _frame(viewport, directory, "loading-%d" % dimensions.x)
		ok = ok and scaled.get_size() == dimensions
		var center := Vector2(dimensions) * 0.5
		var ratio := Vector2(dimensions) / Screen.SIZE
		var scale := minf(ratio.x, ratio.y)
		var bar_center := center + (Screen.TRACK.get_center() - Screen.SIZE * 0.5) * scale
		var logo_center := center + (Screen.LOGO.get_center() - Screen.SIZE * 0.5) * scale
		# Mesurer le papier du billet de part et d’autre du lettrage sombre.
		for side in [-1, 1]:
			var paper := logo_center + Vector2(side * 210, -47) * scale
			ok = ok and scaled.get_pixelv(Vector2i(paper)).r > 0.65
		ok = ok and scaled.get_pixelv(Vector2i(bar_center - Vector2(9 * scale, 0))).r > 0.85
		ok = _check_backdrop(scaled, center + Vector2(0, 35 * scale)) and ok
	var before_error := viewport.get_texture().get_image()
	screen.caption = "CHARGEMENT IMPOSSIBLE"
	var error := await _frame(viewport, directory, "error")
	ok = ok and error.get_data() != before_error.get_data()
	viewport.free()
	if ok:
		print("Chargement vérifié, logo fixe, segments, progression et animations réduites.")
	else:
		printerr("L’affiche de chargement ne respecte pas la composition ou les animations prévues.")
	quit(0 if ok else 1)


func _check_backdrop(frame: Image, sample: Vector2) -> bool:
	# La bande entre le billet et la barre reste libre, juste sous le centre.
	var tint := Color(0, 0, 0, 0)
	for x in range(-16, 16):
		tint += frame.get_pixelv(Vector2i(sample) + Vector2i(x, 0)) / 32.0
	print("Fond ", frame.get_size(), " · #", tint.to_html(false))
	var target := Color("2b3a3e")
	for channel in 3:
		if absf(tint[channel] - target[channel]) > 4.0 / 255.0:
			return false
	var center := frame.get_size() / 2
	for side in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var edge := frame.get_pixelv(center + side * (center - Vector2i(2, 2)))
		if edge.get_luminance() > tint.get_luminance() * 0.75:
			return false
	return true


func _frame(viewport: SubViewport, directory: String, label: String) -> Image:
	await RenderingServer.frame_post_draw
	var frame := viewport.get_texture().get_image()
	if not directory.is_empty():
		var err := frame.save_png(directory.path_join(label + ".png"))
		if err != OK:
			push_error(error_string(err))
	return frame
