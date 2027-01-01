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
const Preview := preload("res://view/coop_coach_preview.gd")
const Visor := preload("res://ui/cockpit/visor.gd")
const DESIGN := Vector2(1670, 940)
const ROOF := [&"Roof", &"Visor", &"Mirror", &"Glass", &"Pine", &"Objectives", &"Ranking",
	&"ObjectiveSheet", &"RankingSheet"]
const INK := Color("50263c")
const PAPER := Color("ffedcb")
const MAIN_KEYS := [&"Play", &"Load", &"Workshop", &"Settings", &"Coop", &"LoadCoop", &"Hangar", &"More"]
const EXTRA_KEYS := [&"Cinematic", &"Help", &"Updates", &"Credits", &"Back"]
const SLIDERS := MAIN_KEYS + EXTRA_KEYS

var visor := Visor.new()
var _ink := ShaderMaterial.new()
var _view := SubViewport.new()
var _camera := Camera3D.new()
var _body_shadow := BodyShadow.new()
var _windshield := QuadMesh.new()
var _glass := ShaderMaterial.new()
var _model := MODEL.instantiate()
var _preview := Preview.new()
var _page := 0.0
var _more := false
var _slide: Tween
var _rock: Tween
var _parts: Dictionary[StringName, MeshInstance3D] = {}
var _rest: Dictionary[StringName, Vector3] = {}
var _buttons: Dictionary[Button, StringName] = {}
var _mirror: Button
var _objectives: Button
var _ranking: Button
var _tree: Button
var _sheet: MeshInstance3D
var _document: Control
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
var _checkpoint_error_time := 0.0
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
		_body_shadow.track(part, part.name in ROOF, paint, part.name in SLIDERS)
		_body_shadow.bind_maps(paint)
		paint.set_shader_parameter("key_strip", part.name in SLIDERS)
		paint.set_shader_parameter("roof_anchor", part.name in ROOF)
		paint.set_shader_parameter("post", part.name in [&"LeftPost", &"RightPost"])
		paint.set_shader_parameter("cloud_noise", preload("res://view/cloud_noise.tres"))
		match part.name:
			&"RankingSheet", &"ObjectiveSheet":
				paint.set_shader_parameter("paper", true)
				paint.set_shader_parameter("backlight", 1.85)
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
	_parts.Lock.hide()
	_preview.viewpoint = Vector3(17, 4, -7)
	_preview.hide()
	_view.add_child(_preview)
	_parts.Selector.material_override.set_shader_parameter(&"selector", true)
	_parts.Selector.material_override.set_shader_parameter(&"coach_preview", _preview.texture)
	_parts.GuideLamp.material_override.set_shader_parameter(&"indicator", 1.0)
	_set_guidance(false, false)
	_pose_keys(0.0)
	set_avatar(-1)
	_buttons = {
		%Primary: &"Play", %LoadRun: &"Load", %Coop: &"Coop", %LoadCoopRun: &"LoadCoop",
		%WorkshopButton: &"Workshop", %HangarTab: &"Hangar", %Settings: &"Settings",
		%More: &"More", %Guidance: &"Guidance", %Quit: &"Quit",
		%CinematicButton: &"Cinematic", %HelpKeys: &"Help", %Updates: &"Updates",
		%Credits: &"Credits", %MoreBack: &"Back",
		%Garage: &"Selector", %Previous: &"Selector", %Next: &"Selector",
	}
	%Quit.tooltip_text = "Quitter le jeu"
	%MoreBack.tooltip_text = "Retour au menu principal"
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
	_ink.shader = preload("res://ui/cockpit/ink.gdshader")
	_ink.set_shader_parameter(&"interior_map", _body_shadow.interior.get_texture())
	# La feuille commence presque à plat. Les glyphes doivent garder la
	# résolution de la fenêtre, même au premier dessin de chaque contrôle.
	visor.oversampling_with_scale = OVERSAMPLING_WITH_SCALE_DISABLED
	visor.material = _ink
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


func prepare_opening() -> void:
	# Rendre la cabine et ses deux cartes d'ombres sans ouvrir le menu.
	_view.size = Vector2i(168, 96)
	_camera.size = DESIGN.y * .01
	_windshield.size = (DESIGN - Vector2(0, 306)) * .01
	_glass.set_shader_parameter("extent", _windshield.size)
	_body_shadow.project(Vector3.UP)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	_body_shadow.suspend()


func set_avatar(avatar: int) -> void:
	_avatar = avatar
	var material := Reflection.material(avatar)
	_body_shadow.bind_maps(material)
	_parts.Glass.material_override = material


func set_coach(spec: Dictionary, locked: bool) -> void:
	# Comme dans le catalogue, le véhicule reste identifiable sous le cadenas.
	_preview.show_coach(spec, false, _options.coach_style(spec.id))
	_parts.Lock.visible = locked
	for part in [_parts.Play, _parts.Cinematic]:
		part.material_override.set_shader_parameter(&"locked", locked)


func _set_guidance(enabled: bool, animate: bool) -> void:
	var target := .32 if enabled else -.32
	if animate and enabled == _parts.GuideLamp.visible:
		return
	_parts.GuideLamp.visible = enabled
	_parts.Guidance.material_override.set_shader_parameter(&"indicator", .37 if enabled else 0.0)
	if _rock:
		_rock.kill()
	if not animate:
		_parts.Rocker.rotation.y = target
		return
	_rock = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_rock.tween_property(_parts.Rocker, "rotation:y", target, .18)


func _select_page(more: bool, animate: bool) -> void:
	if animate and _more == more:
		return
	_more = more
	if _slide:
		_slide.kill()
	var target := float(more)
	if not animate or is_equal_approx(_page, target):
		_pose_keys(target)
		return
	_slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_slide.tween_method(_pose_keys, _page, target, .36 * sqrt(absf(target - _page)))


func _pose_keys(progress: float) -> void:
	_page = progress
	for id in SLIDERS:
		var part := _parts[id]
		var offset := (1.0 if id in EXTRA_KEYS else 0.0) - progress
		part.visible = absf(offset) < 1.0
		var distance := 8.19 if _rest[id].y > -3.08 else 6.96
		part.position.x = _rest[id].x + _dash_shift.x * .01 + distance * offset
	# Éviter qu’un clic sur une touche en train de disparaître déclenche
	# l’action qui va la remplacer. Plus et Retour permettent le demi-tour.
	var sliding := progress != float(_more)
	for button in _buttons:
		var id := _buttons[button]
		if id in SLIDERS and id not in [&"More", &"Back"]:
			button.mouse_filter = MOUSE_FILTER_IGNORE if sliding else MOUSE_FILTER_STOP
	queue_redraw()


func _visibility() -> void:
	var active := is_visible_in_tree()
	set_process(active)
	set_process_input(active)
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if active else SubViewport.UPDATE_DISABLED
	if not active:
		_body_shadow.suspend()
		# La bande-annonce masque le menu et revient aux crédits sur la même feuille.
		if not _document or not visible:
			_clear_interaction()


func _clear_interaction() -> void:
	_document = null
	_checkpoint_error_time = 0.0
	_reset_sheet()
	_select_page(false, false)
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


func arrange(area: Vector2, more: bool, travelling := false, factor := Vector2.ONE,
		document: Control = null) -> void:
	_travelling = travelling
	var blocked := _travelling or document != null
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED if blocked else MOUSE_BEHAVIOR_INHERITED
	focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED if blocked else FOCUS_BEHAVIOR_INHERITED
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
	var animate: bool = is_visible_in_tree() and not travelling and not %Road._stage.reduced_motion
	_set_guidance(%Guidance.button_pressed, animate)
	_parts.Load.material_override.set_shader_parameter(&"locked", %LoadRun.disabled)
	_parts.LoadCoop.material_override.set_shader_parameter(&"locked", %LoadCoopRun.disabled)
	_select_page(more, animate)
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
	_hit(%Guidance, 33, 648, 163, 75)
	_hit(%Previous, 13, 733, 30, 113)
	_hit(%Garage, 44, 733, 106, 113)
	_hit(%Next, 151, 733, 30, 113)
	# Le pivot Blender est au centre de la face avant de chaque touche.
	# La lèvre sous la touche ne fait pas partie de la surface de clic.
	for button in _buttons:
		var id := _buttons[button]
		if id in SLIDERS or id == &"Quit":
			var bounds := _parts[id].get_aabb()
			var center := DESIGN * .5 + Vector2(_rest[id].x, -_rest[id].y) * 100.0
			var half := (Vector2(-bounds.position.x, bounds.end.y) * 100.0).round()
			_hit(button, roundf(center.x - half.x), roundf(center.y - half.y), half.x * 2, half.y * 2)
	%Coach.position = Vector2.ZERO
	%Coach.size = %Garage.size
	%CoachIndex.position = Vector2(0, 114)
	%CoachIndex.size = Vector2(%Garage.size.x, 20)
	_show_document(document)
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
	_pose_keys(_page)
	_body_shadow.set_offsets(
		Vector4(_dash_shift.x, -_dash_shift.y - _extra, _roof_shift.x, -_roof_shift.y) * .01)
	_update_light(station)
	queue_redraw()


func _update_light(station: float) -> void:
	if is_visible_in_tree():
		_body_shadow.project(Lighting.update(%Road._stage.daylight, %Road._stage.camera, station))


func focus_links() -> void:
	# La navigation spatiale relie les touches voisines des deux rangées.
	for button in _buttons:
		for side in 4:
			button.set_focus_neighbor(side, NodePath())
	var first: Button = %CinematicButton if _more else %Primary
	var lower: Button = %Credits if _more else %Coop
	first.focus_neighbor_top = first.get_path_to(_ranking)
	lower.focus_neighbor_left = lower.get_path_to(%Next)
	%Next.focus_neighbor_right = %Next.get_path_to(lower)
	%Quit.focus_neighbor_top = %Quit.get_path_to(%Updates if _more else %Settings)
	if _more:
		%CinematicButton.focus_neighbor_bottom = %CinematicButton.get_path_to(%Credits)
		%HelpKeys.focus_neighbor_bottom = %HelpKeys.get_path_to(%Credits)
		%Credits.focus_neighbor_top = %Credits.get_path_to(%HelpKeys if first.disabled else first)
		%Credits.focus_neighbor_right = %Credits.get_path_to(%MoreBack)
		%MoreBack.focus_neighbor_top = %MoreBack.get_path_to(%Updates)
		%Updates.focus_neighbor_bottom = %Updates.get_path_to(%MoreBack)
	else:
		# Sauter un dossier vide sans passer à la reprise de l’autre mode.
		%Primary.focus_neighbor_right = %Primary.get_path_to(%WorkshopButton if %LoadRun.disabled else %LoadRun)
		%Coop.focus_neighbor_right = %Coop.get_path_to(%HangarTab if %LoadCoopRun.disabled else %LoadCoopRun)
		%WorkshopButton.focus_neighbor_left = %WorkshopButton.get_path_to(%Primary if %LoadRun.disabled else %LoadRun)
		%HangarTab.focus_neighbor_left = %HangarTab.get_path_to(%Coop if %LoadCoopRun.disabled else %LoadCoopRun)
	_ranking.focus_neighbor_bottom = _ranking.get_path_to(%Guidance)
	%Guidance.focus_neighbor_bottom = %Guidance.get_path_to(%Garage)
	%Guidance.focus_neighbor_top = %Guidance.get_path_to(_ranking)
	%Garage.focus_neighbor_top = %Garage.get_path_to(%Guidance)


func _emphasize(button: Button, active: bool) -> void:
	if not visible or _travelling:
		return
	var part := _parts[_buttons[button]]
	part.material_override.set_shader_parameter("highlight", 1.0 if active and not button.disabled else 0.0)


func _focus_button(button: Button) -> void:
	_focus = button
	queue_redraw()


func _blur(button: Button) -> void:
	if button == _focus:
		_focus = null
		queue_redraw()


func _push(button: Button, pressed: bool) -> void:
	if _travelling or not is_visible_in_tree() or button.get_parent() == self or button == %Guidance or _options.reduced_motion:
		return
	var part := _parts[_buttons[button]]
	if _press_tweens.has(part):
		_press_tweens[part].kill()
	var tween := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_press_tweens[part] = tween
	# L’axe X appartient à la glissière, même si on relâche en plein mouvement.
	var depth := (_rest[part.name].z - part.position.z) / .06
	tween.tween_method(_depress.bind(part), depth, float(pressed), .065 if pressed else .12)


func _depress(depth: float, part: MeshInstance3D) -> void:
	part.position.y = _rest[part.name].y - _extra * .01 - .045 * depth
	part.position.z = _rest[part.name].z - .06 * depth
	if part == _parts.Selector:
		_parts.Lock.position = _rest.Lock + (part.position - _rest.Selector)
		queue_redraw()


func _sway() -> void:
	_spring = -3.8 if _swing >= 0 else 3.8


func _sweep(index: int) -> void:
	_rev[index] = 1.0


func _honk() -> void:
	%Audio.play_cue(%Audio.HORN)
	_press = 1.0
	_sway()


func checkpoint_error() -> void:
	_checkpoint_error_time = 4.0
	queue_redraw()


func _process(delta: float) -> void:
	if _checkpoint_error_time > 0.0:
		_checkpoint_error_time -= delta
		if _checkpoint_error_time <= 0.0:
			queue_redraw()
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


# Les contrôles restent natifs pour conserver la saisie et la navigation.
# Ils suivent la même projection et les mêmes ombres que l’encre du classement.
func _inherit_ink(node: Control) -> void:
	for child in node.get_children():
		if child is Control and not child.material:
			child.use_parent_material = true
			_inherit_ink(child)


func _show_document(document: Control) -> void:
	if document:
		if _sheet and _sheet != _parts.RankingSheet:
			_reset_sheet()
		var opening := not _sheet or _retracting
		_sheet = _parts.RankingSheet
		_sheet.show()
		_retracting = false
		visor.hide()
		visor.size = Vector2(1300, 610)
		_document = document
		_document.oversampling_with_scale = OVERSAMPLING_WITH_SCALE_DISABLED
		_document.material = _ink
		_inherit_ink(_document)
		_pose_sheet(_progress)
		if opening:
			_animate_to(1.0)
	elif _document:
		_document = null
		fold()
	elif _sheet:
		_pose_sheet(_progress)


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
	# Relever la charnière et le papier juste assez pour dégager la première
	# commande. Les touches et leurs zones de clic restent fixes.
	var hinge := 100.0
	var lift := maxf(0.0, hinge + visor.size.y + 12.0 - %Guidance.position.y) * t if wide else 0.0
	_sheet.position.y = _rest[_sheet.name].y + lift * .01
	_parts.Visor.position.y = _rest.Visor.y + lift * .01
	visor.position = Vector2((115 if wide else 40) + _inset, hinge - lift)
	visor.scale = factor
	# Le papier crème du classement est 10 unités de dessin devant sa charnière.
	var slope := -tan(_sheet.rotation.x)
	var depth := _sheet.position.z + (.10 / factor.y if wide else 0.0)
	_ink.set_shader_parameter(&"paper_plane",
		Vector4(size.x * .01, size.y * .01, depth - slope * visor.position.y * .01, slope))
	visor.modulate.a = smoothstep(.32, .94, t)
	if _document:
		var ratio := minf(1.0, 516.0 / _document.size.y)
		_document.scale = factor * ratio
		_document.position = visor.position + (visor.size - _document.size * ratio) * .5 * factor
		_document.position.y += 10.0 * sin(_sheet.rotation.x)
		_document.modulate.a = visor.modulate.a
	_parts.Objectives.visible = t < .06
	_parts.Ranking.visible = not wide or t < .06
	_parts.Ranking.position.y = _rest.Ranking.y - (0.0 if wide else 4.17*t)
	_parts.Ranking.position.z = _rest.Ranking.z + (0.0 if wide else 1.18*t)
	# Le bourrelet passe devant le papier quand on déplie l’une ou l’autre fiche.
	_parts.Visor.position.z = _rest.Visor.z + 1.45 * smoothstep(0.0, .45, t)
	queue_redraw()
	_ranking.position.y = 162 + (0.0 if wide else 417*t)
	_ranking.visible = _parts.Ranking.visible or (_retracting and not visor.visible)
	_objectives.visible = _parts.Objectives.visible


func _animate_to(target: float) -> void:
	if _fold:
		_fold.kill()
	if %Road._stage.reduced_motion:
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
		if not visor.visible:
			_ranking.show()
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
	if _retracting and visor.visible and is_visible_in_tree():
		var focused := get_viewport().gui_get_focus_owner()
		if not focused or visor.is_ancestor_of(focused):
			opener.grab_focus()
	visor.hide()
	_retracting = false


func _show_details() -> void:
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
	while px > 10 and FONT.get_string_size(coach, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 151:
		px -= 1
	var caption_y := 470.0 - _parts.Selector.position.y * 100.0 + 38.0 + px*.35
	draw_string(FONT, Vector2(x+21,caption_y), coach, HORIZONTAL_ALIGNMENT_CENTER, 152, px, INK)
	draw_string(FONT, Vector2(x+10,y+865), %CoachIndex.text, HORIZONTAL_ALIGNMENT_CENTER, 174, 15, PAPER)
	draw_string(FONT, Vector2(x+913,y+935), %HomeVersion.text, HORIZONTAL_ALIGNMENT_CENTER, 165, 16, PAPER)
	var message: String = %Primary.tooltip_text if %Primary.disabled else ""
	if _checkpoint_error_time > 0.0:
		message = "Reprise impossible. Le point de reprise est absent ou endommagé."
	elif _keyboard and _focus in [%LoadRun, %LoadCoopRun] and _focus.is_visible_in_tree():
		message = _focus.tooltip_text
	if not message.is_empty() and not _sheet and not _travelling:
		var width := FONT.get_string_size(message, HORIZONTAL_ALIGNMENT_CENTER, -1, 25).x + 56
		var note := StyleBoxFlat.new()
		note.bg_color = Color("301b30eb")
		note.set_corner_radius_all(23)
		var left := size.x * .5 - width * .5
		draw_style_box(note, Rect2(left, 248, width, 54))
		draw_string(FONT, Vector2(left, 284), message, HORIZONTAL_ALIGNMENT_CENTER, width, 25, PAPER)
	if %TalentBadge.visible and _page == 0.0 and (not _travelling or %WorkshopButton.position.y < -50):
		var badge_y := y + 665
		draw_style_box(_badge, Rect2(x+1348, badge_y, 38, 38))
		draw_string(FONT, Vector2(x+1348,badge_y+27), %TalentBadge.text, HORIZONTAL_ALIGNMENT_CENTER, 38, 23, Color.WHITE)
	if not _travelling and _keyboard and _focus and _focus.is_visible_in_tree() and _page == float(_more):
		var rect := get_global_transform().affine_inverse() * _focus.get_global_rect()
		var frame := StyleBoxFlat.new()
		frame.draw_center = false
		frame.set_border_width_all(4)
		frame.set_corner_radius_all(18)
		frame.border_color = Color("ffe67a")
		draw_style_box(frame, rect.grow(3))
