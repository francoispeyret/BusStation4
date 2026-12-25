extends FontVariation
## Une variation par bouton, également utilisable par ses libellés et son dessin personnalisé.

const REST := 500
const ACTIVE := 700
const DURATION := 0.3
const KEY := &"_button_weight"
static var reduced_motion := false

var _control: Control
var _tween: Tween
var _target := REST
var _weight := REST
var _tag := TextServerManager.get_primary_interface().name_to_tag("wght")


func attach(control: Control, face: Font) -> void:
	_control = control
	control.set_meta(KEY, self)
	base_font = face
	variation_opentype = {_tag: REST}
	if control is Button:
		for event in [control.mouse_entered, control.mouse_exited, control.focus_entered,
				control.focus_exited, control.visibility_changed]:
			event.connect(_sync)
		# BaseButton ne signale pas les changements de disabled, mais se redessine.
		control.draw.connect(_sync)
		_sync()


func _sync() -> void:
	var button := _control as Button
	var enabled := button.is_visible_in_tree() and not button.disabled
	set_active(enabled and (button.is_hovered() or button.has_focus()), not enabled)


# Les zones interactives 3D du garage pilotent aussi leurs libellés par cette méthode.
func set_active(active: bool, instant := false) -> void:
	var target := ACTIVE if active else REST
	instant = instant or reduced_motion
	if target == _target and (not instant or _weight == target):
		return
	_target = target
	if _tween and _tween.is_valid():
		_tween.kill()
	if instant or _weight == target:
		_apply(target)
		return
	_tween = _control.create_tween()
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_apply, float(_weight), float(target), DURATION)


func _apply(weight: float) -> void:
	# Borne le nombre de variantes rasterisées, même à haute fréquence d'affichage.
	var next := roundi(weight / 5.0) * 5
	if next == _weight:
		return
	_weight = next
	variation_opentype = {_tag: next}
	_control.queue_redraw()
