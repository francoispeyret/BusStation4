extends SceneTree
## Parcourt l’animation en temps simulé pour vérifier les transitions sans dépendre des FPS.

const Pixel := preload("res://ui/pixel.gd")
const Weight := preload("res://ui/button_weight.gd")
var _failed := false
var _tag := TextServerManager.get_primary_interface().name_to_tag("wght")


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		push_error(message)


func _move(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)


func _step(face: Weight, seconds: float) -> void:
	if face._tween and face._tween.is_valid():
		face._tween.custom_step(seconds)


func _run() -> void:
	var button := Button.new()
	button.text = "Réglages"
	button.position = Vector2(70, 60)
	button.size = Vector2(220, 70)
	Pixel.button(button)
	var child := Label.new()
	Pixel.button_label(button, child)
	button.add_child(child)
	root.add_child(button)
	var sibling := Button.new()
	Pixel.button(sibling)
	root.add_child(sibling)
	var face := button.get_theme_font("font") as Weight
	var other := sibling.get_theme_font("font") as Weight
	_check(face.base_font == Pixel.FACE and face.base_font.get_supported_variation_list().has(_tag),
		"La version variable de Quicksand expose la graisse")
	_check(face != other and face == child.get_theme_font("font"), "Seuls les libellés du même bouton partagent la graisse")
	_move(Vector2(400, 200))
	_move(button.get_global_rect().get_center())
	_step(face, 0.15)
	_check(face.variation_opentype[_tag] == 600, "Le survol passe à 600 après 0,15 s")
	_check(other.variation_opentype[_tag] == 500, "Le bouton voisin reste à 500")
	Pixel.button(button, "gold")
	button.grab_focus()
	_step(face, 0.15)
	_check(button.get_theme_font("font") == face and face.variation_opentype[_tag] == 700,
		"Le focus et le changement de couleur ne relancent pas les 0,3 s")
	_move(Vector2(400, 200))
	_step(face, 0.3)
	_check(face.variation_opentype[_tag] == 700, "Le focus retient le gras après la sortie de la souris")
	button.release_focus()
	_step(face, 0.15)
	_check(face.variation_opentype[_tag] == 600, "Retour progressif à la graisse normale")
	button.grab_focus()
	_step(face, 0.15)
	_check(face.variation_opentype[_tag] == 650, "Un changement de sens repart de la graisse courante")
	_step(face, 0.15)
	button.release_focus()
	_step(face, 0.3)
	_check(face.variation_opentype[_tag] == 500, "Retour à 500 après 0,3 s")
	Weight.reduced_motion = true
	button.grab_focus()
	_check(face.variation_opentype[_tag] == 700, "Focus immédiat si les animations sont réduites")
	button.hide()
	_check(face.variation_opentype[_tag] == 500, "Le bouton masqué est prêt pour sa prochaine apparition")
	Weight.reduced_motion = false
	button.free()
	sibling.free()
	if not _failed:
		print("Graisse de Quicksand vérifiée au survol, au focus et en mode réduit.")
	quit(1 if _failed else 0)
