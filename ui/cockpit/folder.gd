extends Control
## La pochette du classement hors de la cabine, sur les profils, dans l’atelier ou en course.
## Le papier immobile n’est pas redessiné.

const MODEL := preload("res://assets/cockpit.glb")
const Pixel := preload("res://ui/pixel.gd")
const FRAME := Vector2(1330, 660)
const HINGE := Vector2(15, 35)
const PAPER := Vector2(1300, 610)

var _view: SubViewport
var _sheet: MeshInstance3D
var _content: Control
var _shadow := StyleBoxFlat.new()
var _fold: Tween
var _progress := 0.0
var _bounds := Rect2()


func _ready() -> void:
	hide()
	size = FRAME
	_shadow.bg_color = Color("271426")
	_shadow.shadow_color = Color("28122777")
	_shadow.shadow_size = 16
	_shadow.shadow_offset = Vector2(0, 9)
	_shadow.set_corner_radius_all(32)


func _build() -> void:
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.positional_shadow_atlas_size = 0
	_view.msaa_3d = Viewport.MSAA_2X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	get_viewport().size_changed.connect(_on_viewport_resized, CONNECT_DEFERRED)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = FRAME.y * .01
	camera.position.z = 10
	camera.far = 12
	_view.add_child(camera)
	var model := MODEL.instantiate()
	_sheet = model.get_node("RankingSheet")
	model.remove_child(_sheet)
	model.free()
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://ui/cockpit/paper.gdshader")
	_sheet.material_override = finish
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_view.add_child(_sheet)
	_sheet.show()


func prepare_opening() -> void:
	if not _view:
		_build()
	_view.size = Vector2i(132, 66)
	_pose(1.0)
	await RenderingServer.frame_post_draw
	_pose(0.0)


func _on_viewport_resized() -> void:
	_resize_paper()
	# Quand le facteur de la fenêtre change, certains libellés conservent
	# les anciens glyphes jusqu’au prochain dessin de leur propre canevas.
	if _content:
		for label in _content.find_children("*", "Label", true, false):
			label.queue_redraw()


func _resize_paper() -> void:
	if not visible:
		return
	# Mesurer le cadre fixe, jamais la feuille en rotation. Le plafond couvre
	# une fenêtre 4K sans multiplier la mémoire sur les très grands écrans.
	var pixels := get_viewport().get_stretch_transform().get_scale() * get_global_transform().get_scale()
	var target := Vector2i((FRAME * clampf(pixels.x, 1.0, 2.5)).round())
	if _view.size != target:
		_view.size = target
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func arrange(area: Vector2, workshop := true) -> void:
	# La mise en page de la course apporte déjà son échelle. Dans l’atelier,
	# réserver les 87 premières unités pour les onglets du garage.
	scale = Vector2.ONE * Pixel.fit(area) if workshop else Vector2.ONE
	var offset := Vector2(0, 45) if workshop else Vector2.ZERO
	position = ((area - size * scale) * .5 + offset * scale).round()
	if _content:
		_resize_paper()
		_place_content()


func present(panel: Control, instant: bool) -> void:
	if not panel and not _view:
		return
	if not instant and panel == _content and _fold and _fold.is_running():
		return
	if _fold:
		_fold.kill()
	_content = panel
	if panel:
		# La projection animée ne doit pas réduire la résolution des glyphes.
		panel.oversampling_with_scale = OVERSAMPLING_WITH_SCALE_DISABLED
		if not _view:
			_build()
		show()
		_resize_paper()
		_pose(_progress)
	var target := 1.0 if panel else 0.0
	if instant or is_equal_approx(_progress, target):
		_pose(target)
		return
	_fold = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_fold.tween_method(_pose, _progress, target, .35 if panel else .24)


func _pose(t: float) -> void:
	_progress = t
	if not _content and t <= 0:
		hide()
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		# Les pochettes des profils, du garage et de la course ne se superposent pas.
		_view.size = Vector2i(2, 2)
		return
	var ratio := Vector2(lerpf(.55, 1.0, t), maxf(.001, t))
	_bounds = Rect2(HINGE, PAPER * ratio)
	_sheet.position = Vector3((_bounds.get_center().x - size.x * .5) * .01,
		(size.y * .5 - HINGE.y) * .01, 0)
	_sheet.rotation.x = -acos(ratio.y)
	_sheet.scale.x = ratio.x
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _content:
		_place_content()
	queue_redraw()


func _place_content() -> void:
	# La face crème dépasse la charnière de 10 unités. Suivre sa projection
	# et garder les touches natives dans leur repère, y compris au redimensionnement.
	var ratio := _bounds.size / PAPER
	var inset := (PAPER - _content.size) * .5 * ratio + Vector2(0, 10 * sin(_sheet.rotation.x))
	_content.position = position + (HINGE + inset) * scale
	_content.scale = scale * ratio
	_content.modulate.a = smoothstep(.32, .94, _progress)


func _has_point(point: Vector2) -> bool:
	return _content != null and _bounds.has_point(point)


func _draw() -> void:
	if _progress > .1:
		draw_style_box(_shadow, _bounds.grow(-6))
	draw_texture_rect(_view.get_texture(), Rect2(Vector2.ZERO, size), false)
