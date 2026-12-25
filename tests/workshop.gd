extends SceneTree
## Contrôle le résultat à l’écran avec Forward+ ou GL Compatibility.
## Lancer avec une fenêtre et, en option, -- <dossier de captures>.

const REFERENCE := Vector2(1672, 941)
# Mur libre entre les étiquettes Esquive et AIRSTYLE.
const WALL := Vector2(365, 288)
const TARGETS := {
	"pneus": Vector2(136, 627),
	"moteur": Vector2(832, 428),
	"cabine": Vector2(1350, 575),
	"airstyle": Vector2(507, 507),
	"objectifs": Vector2(1157, 393),
	"fosse": Vector2(801, 875),
}
# Creux de silhouette, ressort, liste du tableau et bord jaune de la fosse.
const GAPS := [Vector2(235, 793), Vector2(800, 351), Vector2(1266, 694), Vector2(484, 595), Vector2(1157, 468), Vector2(810, 722)]
const MARGINS := [Vector2(34, 650), Vector2(564, 630), Vector2(1644, 492), Vector2(553, 402), Vector2(1200, 340), Vector2(682, 725)]
# Les deux postes en retrait sont à cheval sur les anciens tiers de l’écran.
const BOUNDS := [
	Rect2(30, 440, 395, 440), Rect2(550, 185, 568, 570), Rect2(1130, 390, 530, 490),
	Rect2(400, 350, 220, 320), Rect2(1060, 305, 180, 307), Rect2(325, 705, 835, 705),
]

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
		for target: String in TARGETS:
			var highlighted := await _hover(workshop, TARGETS[target], target)
			var expected := TARGETS.keys().find(target)
			_check_outline(idle, highlighted, expected, target)
			var gap := await _hover(workshop, GAPS[expected], "vide-" + target)
			var margin := await _hover(workshop, MARGINS[expected], "marge-" + target)
			if gap.get_data() != highlighted.get_data() or margin.get_data() != highlighted.get_data():
				printerr("Le contour s’interrompt dans un creux ou sur la marge du poste ", target)
				failed = true
		var cleared := await _hover(workshop, WALL, "mur")
		if cleared.get_data() != idle.get_data():
			printerr("Contour résiduel sur le mur, format ", format)
			failed = true
		var garage := workshop.get_node("Scene/Garage")
		garage.animate(2.15)
		var moved := await _hover(workshop, WALL, "mouvement")
		if moved.get_data() == idle.get_data():
			printerr("La nouvelle pose du garage n’est pas affichée.")
			failed = true
		var active := await _hover(workshop, TARGETS.moteur, "balancement")
		_check_outline(moved, active, 1, "moteur suspendu")
		garage.set_reduced_motion(true)
		var still := await _hover(workshop, WALL, "immobile")
		# Une nouvelle passe d’éclairage peut arrondir quelques pixels différemment.
		if still.compute_image_metrics(idle, false).peak_snr < 65.0:
			printerr("L’option d’animations réduites doit rétablir la pose de repos.")
			failed = true
		await _check_stations(workshop)
		_check_lamps(workshop)
	workshop.queue_free()
	await process_frame
	quit(1 if failed else 0)


func _click(point: Vector2, touch := false) -> void:
	for down in [true, false]:
		if touch:
			var finger := InputEventScreenTouch.new()
			finger.position = point
			finger.pressed = down
			root.push_input(finger, true)
			continue
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		root.push_input(event, true)


func _check_stations(workshop: Control) -> void:
	var camera := workshop.get_node("Scene/Garage/Camera3D") as Camera3D
	var home := camera.transform
	var tree: Control = workshop.get_node("Talents")
	var back: Button = workshop.get_node("Back")
	_click(_screen(workshop, WALL))
	if workshop._station != -1:
		printerr("Le mur ne doit pas ouvrir de poste")
		failed = true
		return
	for target: String in TARGETS:
		var expected := TARGETS.keys().find(target)
		# La souris peut viser un espace vide ou dépasser légèrement de la silhouette.
		_click(_screen(workshop, GAPS[expected] if root.size.x > 1000 else MARGINS[expected]), root.size.x < 1000)
		if target in ["objectifs", "fosse"]:
			var panel := workshop.get_node("ObjectivesPanel" if target == "objectifs" else "ResetPanel") as Control
			if workshop._station != expected or not panel.visible or tree.visible or back.visible \
					or not workshop.get_global_rect().encloses(panel.get_global_rect()):
				printerr("Fenêtre absente ou incorrecte pour ", target)
				failed = true
				return
			_click(panel.get_node("Close").get_global_rect().get_center())
			continue
		if workshop._station != expected or not tree.visible or back.visible or camera.position.z >= home.origin.z:
			printerr("Un clic doit cadrer le poste et ouvrir directement son arbre ", target)
			failed = true
			return
		await _hover(workshop, WALL, "arbre-" + target)
		if not tree.visible or not workshop.get_global_rect().encloses(tree.get_global_rect()) \
				or tree._branch != tree.Talents.BRANCHES[expected]:
			printerr("Arbre absent, mal placé ou incorrect pour ", target)
			failed = true
			return
		if target == "moteur":
			_click(workshop.size * Vector2(0.1, 0.1))
		else:
			_click(tree.get_node("Close").get_global_rect().get_center())
		await RenderingServer.frame_post_draw
		if not camera.transform.is_equal_approx(home) or not back.visible or tree.visible:
			printerr("Le garage doit retrouver sa vue d’ensemble.")
			failed = true
			return


func _check_lamps(workshop: Control) -> void:
	var garage := workshop.get_node("Scene/Garage")
	var camera := garage.get_node("Camera3D") as Camera3D
	var scale_to_ui := workshop.size / Vector2(camera.get_viewport().size)
	for i in 5:
		var rest: Vector3 = garage.lamp_center(i)
		var anchor: Vector3 = garage.lamp_anchor(i)
		var point := camera.unproject_position(rest) * scale_to_ui
		workshop.reduced_motion = false
		_click(point + Vector2(-5.0, 0.0), i == 1)
		for step in 4:
			garage._process(1.0 / 30.0)
		var rope: PackedVector3Array = garage._cables[i].points
		if rope[0] != Vector3.ZERO or rope[3].distance_to(rope[6] * 0.5) < 0.02:
			printerr("Le câble doit fléchir en restant fixé au plafond ", i)
			failed = true
		for step in 16:
			garage._process(1.0 / 30.0)
		var moved: Vector3 = garage.lamp_center(i)
		var neighbour := (i + 1) % 5
		if moved.x - rest.x < 0.4 or workshop._station != -1 or garage.lamp_anchor(i) != anchor \
				or absf(garage.lamp_center(neighbour).x - garage.lamp_anchor(neighbour).x) > 0.1:
			printerr("Seule la lampe visée doit osciller sous son point d’attache ", i)
			failed = true
		# Le second appui vise la lampe en mouvement, au-delà de son emplacement initial.
		_click(camera.unproject_position(moved) * scale_to_ui + Vector2(5.0, 0.0), i == 1)
		for step in 6:
			garage._process(1.0 / 30.0)
		if moved.x - garage.lamp_center(i).x < 0.18 or workshop._station != -1:
			printerr("La seconde impulsion doit suivre l’abat-jour ", i)
			failed = true
		workshop.reduced_motion = true
		_click(point)
		if not rest.is_equal_approx(garage.lamp_center(i)) or workshop._station != -1:
			printerr("En mode réduit, une lampe doit rester au repos ", i)
			failed = true


func _screen(workshop: Control, point: Vector2) -> Vector2:
	var ratio := workshop.size / REFERENCE
	return workshop.size * 0.5 + (point - REFERENCE * 0.5) * minf(ratio.x, ratio.y)


func _hover(workshop: Control, point: Vector2, label: String) -> Image:
	var event := InputEventMouseMotion.new()
	event.position = _screen(workshop, point)
	# Laisser passer les événements de la fenêtre avant le survol simulé.
	await process_frame
	root.push_input(event, true)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not directory.is_empty():
		image.save_png(directory.path_join("%d-%s.png" % [image.get_width(), label]))
	return image


func _check_outline(idle: Image, active: Image, zone: int, title: String) -> void:
	var count := 0
	var spring := 0
	var scale := minf(active.get_width() / REFERENCE.x, active.get_height() / REFERENCE.y)
	var origin := (Vector2(active.get_size()) - REFERENCE * scale) * 0.5
	for y in range(0, active.get_height(), 2):
		for x in range(0, active.get_width(), 2):
			var color := active.get_pixel(x, y)
			if color.r > 0.97 and color.g > 0.97 and color.b > 0.97 and idle.get_pixel(x, y).g < 0.9:
				var point := (Vector2(x, y) - origin) / scale
				# Le pot d’échappement dépasse à droite de la fosse, sans en faire partie.
				if not BOUNDS[zone].has_point(point) or (zone == 1 and point.y > 726 and point.x < 950):
					printerr("Contour hors du poste ", title, " en ", point)
					failed = true
					return
				count += 1
				if zone == 3 and point.y > 625:
					spring += 1
	print("%s · %s · %d pixels de contour" % [active.get_size(), title, count])
	if count < (100 if zone < 3 else 50) or (zone == 3 and spring == 0):
		printerr("Le contour de %s ne correspond pas au poste survolé." % title)
		failed = true
