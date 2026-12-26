extends SceneTree
## Parcourt la boucle sans dépendre de la fréquence de l’écran.

const Scene := preload("res://ui/driver_blinks.tscn")
const ButtonWeight := preload("res://ui/button_weight.gd")
const Portrait := preload("res://ui/driver_portrait.gd")
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr(message)


func _run() -> void:
	var scene := Scene.instantiate()
	root.add_child(scene)
	var sheet: Sprite2D = scene.get_node("Portraits")
	var player: AnimationPlayer = sheet.get_node("AnimationPlayer")
	var eyes: Sprite2D = sheet.get_node("Paupieres")
	var glasses: Sprite2D = sheet.get_node("Lunettes")
	_check(sheet.texture == Portrait.SHEET, "La scène doit partager la planche des profils.")
	_check(player.is_playing(), "La boucle doit démarrer.")
	_check(glasses.texture == eyes.texture and glasses.frame == 1, "Pose au repos des lunettes")
	_check(eyes.get_rect().size == Vector2(192, 80), "Dimensions de la zone des yeux")
	var loop := player.get_animation(&"Clignements")
	_check(is_equal_approx(loop.length, 8.4) and loop.loop_mode == Animation.LOOP_LINEAR, "Durée et boucle")
	var order := []
	var previous := 0
	var last_tile := 1
	for tick in 420:
		player.seek((tick + 0.5) / 50.0, true)
		if eyes.frame > 0:
			if previous == 0:
				order.append(Vector2i(eyes.position / 362.0))
			var avatar := Portrait.texture(order.size() - 1)
			_check(avatar.region.encloses(Rect2(eyes.position, eyes.get_rect().size)), "Hors portrait au pas %d" % tick)
			if eyes.frame != previous:
				_check(eyes.frame == last_tile + 1, "Ordre des poses au pas %d" % tick)
				last_tile = eyes.frame
		previous = eyes.frame
	_check(order.size() == Portrait.NAMES.size(), "Un clignement par avatar")
	for i in order.size():
		_check(order[i] == Vector2i(i % 4, i / 4), "Ordre de lecture du portrait %d" % i)
	_check(previous == 0 and last_tile == 154, "Retour au repos après les 153 poses")
	player.advance(0.1)
	_check(eyes.frame == 0 and player.current_animation_position < 0.11, "Raccord de la boucle")
	scene.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for area in [Vector2(1100, 640), Vector2(640, 820), Vector2(1448, 1086)]:
		scene.size = area
		var extent := sheet.texture.get_size() * sheet.scale
		_check(extent.x <= area.x + 0.01 and extent.y <= area.y + 0.01
			and (sheet.position + extent / 2).is_equal_approx(area / 2), "Cadrage en %s" % area)
	scene.free()
	ButtonWeight.reduced_motion = true
	scene = Scene.instantiate()
	root.add_child(scene)
	_check(not scene.get_node("Portraits/AnimationPlayer").is_playing(), "Animations réduites")
	scene.free()
	ButtonWeight.reduced_motion = false
	if not failed:
		print("Douze clignements, ordre, cadrage, boucle et animations réduites vérifiés.")
	quit(1 if failed else 0)
