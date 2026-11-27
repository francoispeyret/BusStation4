extends SceneTree
## Compare des pixels de sortie consécutifs sur une empreinte de bus immobile.

const Run := preload("res://arcade/run.gd")
const RoadView := preload("res://view/road_view.gd")
const PATCH := 40
var failed := false

func _initialize() -> void:
	_test.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func _test() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Ce test nécessite un rendu graphique.")
		quit(1)
		return
	# Même étirement de canevas que le jeu, avec un facteur non entier.
	root.content_scale_size = Vector2i(480, 320)
	root.size = Vector2i(720, 480)
	var road := RoadView.new()
	root.add_child(road)
	var run := Run.new()
	run.start(27)
	run.objects.clear()
	road.render_run(run)
	# Dégager la vue du bitume sans modifier la pose transmise à son matériau.
	var coach := road._stage.coach
	coach.hide()
	var camera := road._stage.camera
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10.0
	camera.position = coach.position + Vector3(0, 10, 0)
	camera.look_at(coach.position, Vector3.FORWARD)
	var reference := await _check_scale(1)
	var supersampled := await _check_scale(2)
	_check(supersampled > reference * 0.75 and supersampled < reference * 1.3,
		"Le suréchantillonnage doit préserver le contraste du grain au pixel de sortie")
	road.free()
	if not failed:
		print("Grain animé au pixel de sortie vérifié à 1× et 2×.")
	quit(1 if failed else 0)

func _check_scale(scale: int) -> float:
	root.scaling_3d_scale = scale
	for i in 3:
		await RenderingServer.frame_post_draw
	var previous := root.get_texture().get_image()
	await RenderingServer.frame_post_draw
	var current := root.get_texture().get_image()
	_check(current.get_size() != root.content_scale_size, "La fenêtre doit étirer le canevas logique")
	# Les différences temporelles isolent le grain de la forme de l’ombre.
	var center := (current.get_size() - Vector2i(PATCH, PATCH)) / 2
	var changes := PackedFloat32Array()
	for y in PATCH + 1:
		for x in PATCH + 1:
			var p := center + Vector2i(x, y)
			changes.append(current.get_pixelv(p).r - previous.get_pixelv(p).r)
	var amplitude := 0.0
	var energy := 0.0
	var adjacent := Vector2.ZERO
	for y in PATCH:
		for x in PATCH:
			var i := y * (PATCH + 1) + x
			var change := changes[i]
			amplitude += absf(change)
			energy += change * change
			adjacent += change * Vector2(changes[i + 1], changes[i + PATCH + 1])
	amplitude /= PATCH * PATCH
	_check(amplitude > 0.015, "Le grain doit évoluer entre deux images à %d×" % scale)
	_check(maxf(absf(adjacent.x), absf(adjacent.y)) < 0.15 * energy,
		"Le grain doit être décorrélé entre deux pixels adjacents de la fenêtre à %d×" % scale)
	var lit := Rect2i(center + Vector2i(roundi(current.get_height() * 0.40), 0), Vector2i(PATCH, PATCH))
	_check(current.get_region(lit).get_data() == previous.get_region(lit).get_data(),
		"Le bitume éclairé doit rester stable à %d×" % scale)
	return amplitude
