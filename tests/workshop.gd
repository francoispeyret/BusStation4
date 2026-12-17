extends SceneTree
## Contrôle le résultat à l’écran avec Forward+ ou GL Compatibility.
## Lancer avec une fenêtre et, en option, -- <dossier de captures>.

const REFERENCE := Vector2(1672, 941)
const TARGETS := {
	"pneus": Vector2(136, 627),
	"moteur": Vector2(832, 428),
	"cabine": Vector2(1350, 575),
	"fosse": Vector2(801, 875),
}

var failed := false
var directory := ""


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		print("Le test visuel du garage nécessite une fenêtre.")
		quit()
		return
	if OS.get_cmdline_user_args().size() > 0:
		directory = OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(directory)
	_run.call_deferred()


func _run() -> void:
	var workshop: Control = preload("res://ui/workshop.tscn").instantiate()
	# Comparer les contours à pose constante, même si plusieurs images s’écoulent.
	workshop.reduced_motion = true
	root.add_child(workshop)
	for format: Vector2i in [Vector2i(1280, 720), Vector2i(660, 720)]:
		root.size = format
		await process_frame
		await process_frame
		var idle := await _hover(workshop, Vector2(788, 63), "repos")
		var engine: Image
		for target: String in TARGETS:
			var highlighted := await _hover(workshop, TARGETS[target], target)
			var expected: int = 1 if target == "fosse" else TARGETS.keys().find(target)
			_check_outline(idle, highlighted, expected, target)
			if target == "moteur":
				engine = highlighted
			elif target == "fosse" and engine.get_data() != highlighted.get_data():
				printerr("La fosse doit activer le même contour que le moteur.")
				failed = true
		var cleared := await _hover(workshop, Vector2(455, 315), "mur")
		if cleared.get_data() != idle.get_data():
			printerr("Contour résiduel sur le mur, format ", format)
			failed = true
		var garage := workshop.get_node("Scene/Garage")
		garage.animate(2.15)
		var moved := await _hover(workshop, Vector2(455, 315), "mouvement")
		if moved.get_data() == idle.get_data():
			printerr("La nouvelle pose du garage n’est pas affichée.")
			failed = true
		var active := await _hover(workshop, TARGETS.moteur, "balancement")
		_check_outline(moved, active, 1, "moteur suspendu")
		garage.set_reduced_motion(true)
		var still := await _hover(workshop, Vector2(455, 315), "immobile")
		# Une nouvelle passe d’éclairage peut arrondir quelques pixels différemment.
		if still.compute_image_metrics(idle, false).peak_snr < 65.0:
			printerr("L’option d’animations réduites doit rétablir la pose de repos.")
			failed = true
	workshop.queue_free()
	await process_frame
	quit(1 if failed else 0)


func _hover(workshop: Control, point: Vector2, label: String) -> Image:
	var ratio := workshop.size / REFERENCE
	var event := InputEventMouseMotion.new()
	event.position = workshop.size * 0.5 + (point - REFERENCE * 0.5) * minf(ratio.x, ratio.y)
	# Laisser passer les événements de la fenêtre avant le survol simulé.
	await process_frame
	root.push_input(event, true)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not directory.is_empty():
		image.save_png(directory.path_join("%d-%s.png" % [image.get_width(), label]))
	return image


func _check_outline(idle: Image, active: Image, zone: int, title: String) -> void:
	var counts := Vector3i.ZERO
	# Comparer les tiers à hauteur des objets. En bas de l’image, la perspective
	# élargit la fosse au-delà du tiers central, surtout en portrait.
	var limit := roundi(active.get_height() * 0.5 + active.get_width() * 0.14)
	for y in range(0, limit, 2):
		for x in range(0, active.get_width(), 2):
			var color := active.get_pixel(x, y)
			if color.r > 0.97 and color.g > 0.97 and color.b > 0.97 and idle.get_pixel(x, y).g < 0.9:
				counts[mini(2, floori(3.0 * x / active.get_width()))] += 1
	print("%s · %s · pixels blancs par tiers %s" % [active.get_size(), title, counts])
	if counts[zone] < 100 or counts[(zone + 1) % 3] > 0 or counts[(zone + 2) % 3] > 0:
		printerr("Le contour de %s ne correspond pas au poste survolé." % title)
		failed = true
