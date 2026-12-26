extends Control
## Le poste de conduite est dans son propre espace 3D. Le pare-brise reste
## transparent et la caméra du jeu continue de suivre la route en perspective.

signal profile_requested

const Road := preload("res://arcade/road.gd")
const Lighting := preload("res://ui/cockpit/lighting.gd")
const BodyShadow := preload("res://ui/cockpit/body_shadow.gd")
const MODEL := preload("res://assets/cockpit.glb")
const ENAMEL := preload("res://ui/cockpit/enamel.gdshader")
const FONT := preload("res://assets/fonts/Quicksand-Bold.ttf")
const Reflection := preload("res://ui/cockpit/reflection.gd")
const Visor := preload("res://ui/cockpit/visor.gd")
const DESIGN := Vector2(1670, 940)
const ROOF := [&"Roof", &"Visor", &"Mirror", &"Glass", &"Pine", &"Objectives", &"Ranking",
	&"ObjectiveSheet", &"RankingSheet"]
const INK := Color("50263c")
const PAPER := Color("ffedcb")

var visor := Visor.new()
var _view := SubViewport.new()
var _camera := Camera3D.new()
var _body_shadow := BodyShadow.new()
var _windshield := QuadMesh.new()
var _glass := ShaderMaterial.new()
var _model := MODEL.instantiate()
var _parts: Dictionary[StringName, MeshInstance3D] = {}
var _rest: Dictionary[StringName, Vector3] = {}
var _buttons: Dictionary[Button, StringName] = {}
var _mirror: Button
var _objectives: Button
var _ranking: Button
var _tree: Button
var _sheet: MeshInstance3D
var _progress := 0.0
var _fold: Tween
var _press_tweens: Dictionary[MeshInstance3D, Tween] = {}
var _spring := 0.0
var _swing := 0.0
var _press := 0.0
var _rev := Vector2.ZERO
var _time := 0.0
var _travelling := false
var _roof_shift := Vector2.ZERO
var _dash_shift := Vector2.ZERO
var _avatar := -1
var _inset := 0.0
var _extra := 0.0
var _focus: Button
var _keyboard := false
var _retracting := false
var _badge := StyleBoxFlat.new()
var _shadow := StyleBoxFlat.new()

@onready var _options := %CabinetOptions


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR
	_view.name = "Cabin"
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.environment = Lighting.exposure(%Road._stage.daylight.environment)
	_camera.position.z = 11
	_camera.far = 16
	_view.add_child(_camera)
	_view.add_child(_model)
	_view.add_child(_body_shadow)
	_body_shadow.setup(_model.get_node("Coachwork"))
	var pane := MeshInstance3D.new()
	pane.name = "Windshield"
	_glass.shader = preload("res://ui/cockpit/windshield.gdshader")
	_glass.set_shader_parameter("cloud_noise", preload("res://view/cloud_noise.tres"))
	pane.mesh = _windshield
	pane.material_override = _glass
	pane.position.z = -.1
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_view.add_child(pane)
	for part: MeshInstance3D in _model.get_children():
		_parts[part.name] = part
		_rest[part.name] = part.position
		var paint := ShaderMaterial.new()
		paint.shader = ENAMEL
		paint.set_shader_parameter("body_map", _body_shadow.get_texture())
		paint.set_shader_parameter("roof_anchor", part.name in ROOF)
		paint.set_shader_parameter("post", part.name in [&"LeftPost", &"RightPost"])
		paint.set_shader_parameter("cloud_noise", preload("res://view/cloud_noise.tres"))
		paint.set_shader_parameter("under_wheel", part.name in [
			&"Dashboard", &"Speed", &"Fuel", &"Sockets", &"Guidance", &"Selector", &"Quit"])
		paint.set_shader_parameter("paper", part.name in [&"Objectives", &"ObjectiveSheet", &"RankingSheet"])
		match part.name:
			&"Speed", &"Fuel", &"Dashboard":
				paint.set_shader_parameter("backlight", .7)
			&"Wheel", &"Horn":
				paint.set_shader_parameter("backlight", .17)
			&"Roof", &"Visor", &"Mirror", &"LeftPost", &"RightPost", &"Pine":
				pass
			_:
				paint.set_shader_parameter("backlight", 1.0)
		part.material_override = paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parts.ObjectiveSheet.hide()
	_parts.RankingSheet.hide()
	set_avatar(-1)
	_buttons = {
		%Primary: &"Play", %LoadRun: &"Load", %Coop: &"Coop", %LoadCoopRun: &"LoadCoop",
		%WorkshopButton: &"Workshop", %HangarTab: &"Hangar", %Settings: &"Settings",
		%More: &"More", %Guidance: &"Guidance", %Quit: &"Quit",
		%Garage: &"Selector", %Previous: &"Selector", %Next: &"Selector",
	}
	_mirror = _action("Mirror", "Changer de profil", profile_requested.emit)
	_objectives = _action("Objectives", "Objectifs", _unfold.bind(false))
	_ranking = _action("Ranking", "Classement", _unfold.bind(true))
	_tree = _action("Pine", "Balancer le sapin", _sway)
	_action("Speed", "Faire grimper le compteur", _sweep.bind(0))
	_action("Fuel", "Faire bouger la jauge", _sweep.bind(1))
	_action("Horn", "Klaxonner", _honk)
	for button in _buttons:
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button.mouse_entered.connect(_emphasize.bind(button, true))
		button.mouse_exited.connect(_emphasize.bind(button, false))
		button.focus_entered.connect(_focus_button.bind(button))
		button.focus_exited.connect(_blur.bind(button))
		button.button_down.connect(_push.bind(button, true))
		button.button_up.connect(_push.bind(button, false))
	visor.name = "Visor"
	add_child(visor)
	visor.close_requested.connect(fold)
	visor.details_requested.connect(_show_details)
	_badge.bg_color = Color("e83231")
	_badge.shadow_color = Color("360d2188")
	_badge.shadow_size = 4
	_badge.shadow_offset.y = 3
	_badge.set_corner_radius_all(24)
	_shadow.bg_color = Color.TRANSPARENT
	_shadow.shadow_color = Color("230d1e66")
	_shadow.shadow_size = 16
	_shadow.set_corner_radius_all(20)
	_shadow.shadow_offset = Vector2(-4, 9)
	visibility_changed.connect(_visibility)
	_visibility()


func _action(id: String, description: String, callback: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.accessibility_name = description
	button.modulate.a = 0
	button.pressed.connect(callback)
	add_child(button)
	_buttons[button] = StringName(id)
	return button


func set_avatar(avatar: int) -> void:
	_avatar = avatar
	var material := Reflection.material(avatar)
	material.set_shader_parameter("body_map", _body_shadow.get_texture())
	_parts.Glass.material_override = material


func _visibility() -> void:
	var active := is_visible_in_tree()
	set_process(active)
	set_process_input(active)
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if active else SubViewport.UPDATE_DISABLED
	if not active:
		_body_shadow.suspend()
		_clear_interaction()


func _clear_interaction() -> void:
	_reset_sheet()
	_focus = null
	for tween in _press_tweens.values():
		tween.kill()
	_press_tweens.clear()
	for part in _parts.values():
		if part != _parts.Glass:
			part.material_override.set_shader_parameter("highlight", 0.0)


func _input(event: InputEvent) -> void:
	var previous := _keyboard
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_keyboard = true
	elif event is InputEventMouse:
		_keyboard = false
	if previous != _keyboard:
		queue_redraw()


# Les contrôles natifs restent responsables des raccourcis, du focus et de
# l’accessibilité. Leurs rectangles suivent la projection des touches en relief.
func _hit(button: Button, x: float, y: float, w: float, h: float, top := false) -> void:
	button.position = Vector2(x + _inset, y + (0.0 if top else _extra))
	button.modulate.a = 0.0
	# La graisse variable du libellé natif ne doit pas élargir une touche 3D.
	button.clip_text = true
	button.size = Vector2(w, h)
	button.scale = Vector2(w, h) / button.size


func release_layout(travelling: bool) -> void:
	if not visible:
		return
	if not travelling:
		hide()
	elif not _travelling:
		_clear_interaction()
	_travelling = travelling
	for button in _buttons:
		if button.get_parent() != self:
			for side in 4:
				button.set_focus_neighbor(side, NodePath())
			button.modulate.a = 1.0
			button.clip_text = false
			button.scale = Vector2.ONE
	%HomeVersion.modulate.a = 1.0


static func fit(area: Vector2) -> float:
	return minf(area.x / DESIGN.x, area.y / DESIGN.y)


func arrange(area: Vector2, travelling := false, factor := Vector2.ONE) -> void:
	_travelling = travelling
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED if _travelling else MOUSE_BEHAVIOR_INHERITED
	focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED if _travelling else FOCUS_BEHAVIOR_INHERITED
	scale = factor
	size = area
	_inset = (size.x - DESIGN.x) * .5
	_extra = size.y - DESIGN.y
	var pixels := get_viewport().get_stretch_transform().get_scale() * get_global_transform().get_scale() * size
	var resolution := minf(2560.0 / size.x, minf(1800.0 / size.y, maxf(1.0, pixels.x / size.x)))
	_view.size = Vector2i((size * resolution).round())
	_camera.size = size.y * .01
	_camera.position.y = -_extra * .005
	_windshield.size = (size - Vector2(0, 306)) * .01
	_windshield.center_offset.y = 1.53 - _extra * .005
	_glass.set_shader_parameter("extent", _windshield.size)
	_parts.Play.material_override.set_shader_parameter("locked", %Primary.disabled)
	_parts.GuideOn.visible = %Guidance.button_pressed
	_parts.GuideOff.visible = not %Guidance.button_pressed
	show()
	if _travelling:
		return
	travel_frame(0.0, 0.0)
	%Fleet.position = Vector2.ZERO
	%Fleet.size = size
	%HomeVersion.position = Vector2(_inset + 910, _extra + 907)
	%HomeVersion.size = Vector2(165, 28)
	%HomeVersion.modulate.a = 0
	%ProfileMenu.hide()
	%Scores.hide()
	%PlayTab.hide()
	_mirror.visible = not %Menu.profile.is_empty()
	_mirror.tooltip_text = "%s · Changer de profil" % %Menu.profile.get("name", "")
	_hit(_mirror, 1179, 25, 464, 182, true)
	_hit(_tree, 1380, 211, 100, 120, true)
	_hit(_objectives, 79, 98, 702, 64, true)
	_hit(_ranking, 108, 162, 626, 44, true)
	_hit($Speed, 305, 668, 160, 122)
	_hit($Fuel, 543, 676, 132, 112)
	_hit($Horn, 404, 791, 178, 149)
	_hit(%Quit, 82, 655, 124, 41)
	_hit(%Guidance, 46, 712, 127, 62)
	_hit(%Previous, 14, 791, 29, 54)
	_hit(%Garage, 43, 791, 113, 54)
	_hit(%Next, 156, 791, 29, 54)
	_key_rows(0.0)
	%Coach.position = Vector2.ZERO
	%Coach.size = %Garage.size
	%CoachIndex.position = Vector2(0, 55)
	%CoachIndex.size = Vector2(%Garage.size.x, 20)
	if _sheet:
		_pose_sheet(_progress)
	queue_redraw()


# La caméra avance entre le toit et la planche de bord. Les montants sortent
# sur les côtés, la jante du volant reste au premier plan jusqu’à l’arrivée.
func travel_frame(station: float, approach: float) -> void:
	_glass.set_shader_parameter("approach", approach)
	_roof_shift = Vector2(-72.0, -340.0) * (1.0 - pow(1.0 - approach, 2.0))
	_dash_shift = Vector2(-72.0 * approach, 384.0 * approach * approach)
	for id in _parts:
		var part := _parts[id]
		part.position = _rest[id]
		if id == &"LeftPost" or id == &"RightPost":
			part.position.x = (_inset + 106 * approach) * (.01 if id == &"RightPost" else -.01)
			part.scale.y = 1.0 + (_extra + _dash_shift.y) / 610.0
			part.position.y = 4.7 * (1.0 - part.scale.y)
		elif id in ROOF:
			part.position += Vector3(_roof_shift.x, -_roof_shift.y, 0) * .01
		else:
			part.position += Vector3(_dash_shift.x, -_dash_shift.y - _extra, 0) * .01
	RenderingServer.global_shader_parameter_set(&"cabin_offsets",
		Vector4(_dash_shift.x, -_dash_shift.y - _extra, _roof_shift.x, -_roof_shift.y) * .01)
	_update_light(station)
	queue_redraw()


func _update_light(station: float) -> void:
	if is_visible_in_tree():
		_body_shadow.project(Lighting.update(%Road._stage.daylight, %Road._stage.camera, station))


# La fiche de scores libère de la place en resserrant les deux rangées
# contre le bord inférieur de la console, avec leurs zones de clic.
func _key_rows(t: float) -> void:
	var ratio := 1.0 - .18*t
	for id in [&"Play", &"Load", &"Workshop", &"Settings", &"Coop", &"LoadCoop", &"Hangar", &"More", &"Keybeds"]:
		var part := _parts[id]
		part.scale.y = ratio
		part.position.y = (_rest[id].y + 3.96)*ratio - 3.96 - _extra*.01
	for row in 2:
		var y := 866.0 - (183 - row*99)*ratio
		_hit(%Primary if row == 0 else %Coop, 821, y, 217, 84*ratio)
		_hit(%LoadRun if row == 0 else %LoadCoopRun, 1052, y, 88, 84*ratio)
		_hit(%WorkshopButton if row == 0 else %HangarTab, 1156, y, 221, 84*ratio)
		_hit(%Settings if row == 0 else %More, 1393, y, 231, 84*ratio)


func focus_links() -> void:
	# La navigation spatiale relie les touches voisines des deux rangées.
	for button in _buttons:
		for side in 4:
			button.set_focus_neighbor(side, NodePath())
	%Primary.focus_neighbor_top = %Primary.get_path_to(_ranking)
	%Coop.focus_neighbor_left = %Coop.get_path_to(%Next)
	%Next.focus_neighbor_right = %Next.get_path_to(%Coop)
	_ranking.focus_neighbor_bottom = _ranking.get_path_to(%Guidance)
	%Guidance.focus_neighbor_bottom = %Guidance.get_path_to(%Garage)
	%Guidance.focus_neighbor_top = %Guidance.get_path_to(%Quit)
	%Garage.focus_neighbor_top = %Garage.get_path_to(%Guidance)


func _emphasize(button: Button, active: bool) -> void:
	if not visible or _travelling:
		return
	var part := _parts[_buttons[button]]
	part.material_override.set_shader_parameter("highlight", 1.0 if active else 0.0)


func _focus_button(button: Button) -> void:
	_focus = button
	queue_redraw()


func _blur(button: Button) -> void:
	if button == _focus:
		_focus = null
		queue_redraw()


func _push(button: Button, pressed: bool) -> void:
	if _travelling or not is_visible_in_tree() or button.get_parent() == self or _options.reduced_motion:
		return
	var part := _parts[_buttons[button]]
	var home := _rest[part.name] - Vector3.UP * _extra * .01
	if part.scale.y != 1:
		home.y -= (_rest[part.name].y + 3.96) * (1.0 - part.scale.y)
	if _press_tweens.has(part):
		_press_tweens[part].kill()
	var tween := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_press_tweens[part] = tween
	if pressed:
		tween.tween_property(part, "position", home + Vector3(0,-.045,-.06), .065)
	else:
		tween.tween_property(part, "position", home, .12)


func _sway() -> void:
	_spring = -3.8 if _swing >= 0 else 3.8


func _sweep(index: int) -> void:
	_rev[index] = 1.0


func _honk() -> void:
	%Audio.play_cue(%Audio.HORN)
	_press = 1.0
	_sway()


func _process(delta: float) -> void:
	if not _travelling:
		_update_light(0.0)
	var reduced: bool = _options.reduced_motion
	var dt := minf(delta, .05)
	if not reduced:
		_time += dt
	_spring -= (_swing * 42.0 + _spring * 3.5) * dt
	_swing += _spring * dt
	var angle := 0.0 if reduced else .055 * sin(_time*2.7) + _swing
	_parts.Pine.rotation.z = angle
	if reduced:
		_parts.Pine.scale = Vector3.ONE * (1.0 + .09 * absf(_swing))
	else:
		_parts.Pine.scale = Vector3.ONE
	_tree.position.x = 1380 + _inset + sin(angle)*80.0
	var z: float = owner.run.road_z
	var turn := clampf((Road.road_slope(z) - Road.road_slope(z + 16.0)) * .75, -.12, .12)
	_parts.Wheel.rotation.z = 0.0 if reduced else lerpf(_parts.Wheel.rotation.z, turn, 1.0 - exp(-5*dt))
	_parts.Horn.rotation.z = _parts.Wheel.rotation.z
	_press = move_toward(_press, 0, dt * 3.8)
	_parts.Horn.scale = Vector3.ONE * (1.0 - .10 * sin(PI * _press))
	for i in 2:
		_rev[i] = move_toward(_rev[i], 0, dt * .84)
		var reading := 54.0 if i == 0 else 82.0
		var sweep := sin(PI * (1.0-pow(_rev[i], 2)))
		reading += (116.0-reading) * sweep * (0.15 if reduced else 1.0)
		if not reduced:
			reading += sin(_time*(1.9 if i == 0 else .7)) * 1.2
		_parts[&"Speed" if i == 0 else &"Fuel"].rotation.z = -deg_to_rad(150+2*reading)


func _unfold(ranking: bool) -> void:
	_reset_sheet()
	_sheet = _parts.RankingSheet if ranking else _parts.ObjectiveSheet
	_sheet.show()
	if ranking:
		visor.open_scores(_options, owner.garage.coach_name, _avatar)
	else:
		visor.open_objectives(_options)
	visor.focus_entry()
	_pose_sheet(0.0)
	_animate_to(1.0)


func _pose_sheet(t: float) -> void:
	_progress = t
	var wide := _sheet == _parts.RankingSheet
	var width := lerpf(.55, 1.0, t) if wide else 1.0
	var factor := Vector2(width, maxf(.001, t))
	# Le pivot du papier est dans la couture haute du pare-soleil.
	# La projection orthographique raccourcit le texte du même cosinus.
	_sheet.rotation.x = -acos(clampf(factor.y, 0.0, 1.0))
	_sheet.scale = Vector3(factor.x, 1, 1)
	_sheet.position.x = _rest[_sheet.name].x - (1.0-width) * 6.5
	visor.position = Vector2((115 if wide else 40) + _inset, 100)
	visor.scale = factor
	visor.modulate.a = smoothstep(.32, .94, t)
	_parts.Objectives.visible = t < .06
	_parts.Ranking.visible = not wide or t < .06
	_parts.Ranking.position.y = _rest.Ranking.y - (0.0 if wide else 4.17*t)
	_parts.Ranking.position.z = _rest.Ranking.z + (0.0 if wide else 1.18*t)
	_parts.Visor.position.z = _rest.Visor.z + (0.0 if wide or t == 0 else 1.1)
	if wide:
		_key_rows(t)
	queue_redraw()
	_ranking.position.y = 162 + (0.0 if wide else 417*t)
	_ranking.visible = _parts.Ranking.visible
	_objectives.visible = _parts.Objectives.visible


func _animate_to(target: float) -> void:
	if _fold:
		_fold.kill()
	if _options.reduced_motion:
		_pose_sheet(target)
		if not target:
			_reset_sheet()
		return
	_fold = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_fold.tween_method(_pose_sheet, _progress, target, .35 if target else .24)
	if not target:
		_fold.tween_callback(_reset_sheet)


func fold() -> void:
	if _sheet and not _retracting:
		_retracting = true
		_animate_to(0.0)


func _reset_sheet() -> void:
	if not _sheet:
		return
	if _fold:
		_fold.kill()
	var opener := _ranking if _sheet == _parts.RankingSheet else _objectives
	_pose_sheet(0.0)
	_sheet.hide()
	_sheet = null
	if _retracting and is_visible_in_tree():
		var focused := get_viewport().gui_get_focus_owner()
		if not focused or visor.is_ancestor_of(focused):
			opener.grab_focus()
	visor.hide()
	_retracting = false


func _show_details() -> void:
	_reset_sheet()
	%Menu.open_scores()


func _draw() -> void:
	var x := _inset
	var y := _extra + _dash_shift.y
	draw_set_transform(_roof_shift)
	draw_style_box(_shadow, Rect2(x + 1202, 30, 419, 173))
	if _parts.Ranking.visible:
		draw_style_box(_shadow, Rect2(x + 112, _ranking.position.y - 36, 619, 76))
	if _sheet and _progress > .25:
		draw_style_box(_shadow, Rect2(visor.position, visor.size * visor.scale).grow(-3))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(_view.get_texture(), Rect2(Vector2.ZERO, size), false)
	x += _dash_shift.x
	var coach: String = %Coach.text
	var px := 22
	while px > 10 and FONT.get_string_size(coach, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 113:
		px -= 1
	draw_string(FONT, Vector2(x+43,y+825), coach, HORIZONTAL_ALIGNMENT_CENTER, 113, px, INK)
	draw_string(FONT, Vector2(x+13,y+865), %CoachIndex.text, HORIZONTAL_ALIGNMENT_CENTER, 174, 15, PAPER)
	draw_string(FONT, Vector2(x+913,y+935), %HomeVersion.text, HORIZONTAL_ALIGNMENT_CENTER, 165, 16, PAPER)
	if %Primary.disabled and not _sheet and not _travelling:
		var message: String = %Primary.tooltip_text
		var width := FONT.get_string_size(message, HORIZONTAL_ALIGNMENT_CENTER, -1, 25).x + 56
		var note := StyleBoxFlat.new()
		note.bg_color = Color("301b30eb")
		note.set_corner_radius_all(23)
		var left := size.x * .5 - width * .5
		draw_style_box(note, Rect2(left, 248, width, 54))
		draw_string(FONT, Vector2(left, 284), message, HORIZONTAL_ALIGNMENT_CENTER, width, 25, PAPER)
	if %TalentBadge.visible and (not _travelling or %WorkshopButton.position.y < -50):
		var badge_y := y+665 + (48*_progress if _sheet == _parts.RankingSheet else 0.0)
		draw_style_box(_badge, Rect2(x+1348, badge_y, 38, 38))
		draw_string(FONT, Vector2(x+1348,badge_y+27), %TalentBadge.text, HORIZONTAL_ALIGNMENT_CENTER, 38, 23, Color.WHITE)
	if not _travelling and _keyboard and _focus and _focus.is_visible_in_tree():
		var rect := get_global_transform().affine_inverse() * _focus.get_global_rect()
		var frame := StyleBoxFlat.new()
		frame.draw_center = false
		frame.set_border_width_all(4)
		frame.set_corner_radius_all(18)
		frame.border_color = Color("ffe67a")
		draw_style_box(frame, rect.grow(3))
