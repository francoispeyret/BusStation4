extends VBoxContainer
## Les commandes de carrière restent à droite, entre les avis et les boutons de conduite.

const Run := preload("res://arcade/run.gd")
const Keyboard := preload("res://ui/keyboard_bindings.gd")
const Notices := preload("res://ui/event_notices.gd")
const TITLES := {
	"snowflake": "Flocon", "alien": "OVNI", "balloon": "Ballon",
	Run.Surfer.BALL: "Ballon de plage", "rocket": "Fusée",
	"jump": "Saut", "double_jump": "Double saut",
	"magnet": "Aimant", "super_magnet": "Super aimant",
	"bike": "Vélo", "super_bike": "Super vélo", "super_saw": "Super scie",
	"super_eagle": "Super aigle", "mega_eagle": "Méga aigle",
	"ultra_eagle": "ULTRA aigle", "ultra_ram": "ULTRA moutmout", "ultra_moth": "ULTRA sphynx",
	"ultra_butterfly": "ULTRA papillon", "ultra_turtle": "ULTRA tortue", "ultra_cat": "ULTRA chat",
	"ultra_rabbit": "ULTRA lapin", "ultra_fennec": "ULTRA fennec", "ultra_whale": "ULTRA baleine",
	"giga_eagle": "GIGA aigle",
	Run.AttackSpell.SAW: "Scie", Run.AttackSpell.EAGLE: "Aigle",
}

var _run: Run
var _swap: Button
var _slots: Array[Button] = []


func _ready() -> void:
	name = "SpellShortcuts"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_left = -176
	offset_right = -24
	offset_top = -184
	offset_bottom = -184
	add_theme_constant_override("separation", 6)
	_swap = _button("Tab", -1)
	_swap.text = "Décaler"
	_swap.accessibility_name = "Envoyer le premier pouvoir en fin de file"
	_swap.tooltip_text = "Décaler la file · Tab ou Y / triangle"
	for index in Run.MAX_SPELL_CAPACITY:
		_slots.append(_button(str(index + 1), index))
	hide()


func _button(key: String, index: int) -> Button:
	var button := Button.new()
	button.custom_minimum_size.y = 44
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_stylebox_override("normal", _style(Color("14262de8")))
	button.add_theme_stylebox_override("hover", _style(Color("32505e")))
	button.add_theme_stylebox_override("pressed", _style(Color("935016")))
	button.add_theme_stylebox_override("disabled", _style(Color("14262dc0")))
	button.pressed.connect(_activate.bind(index))
	add_child(button)

	var cap := Label.new()
	cap.name = "Key"
	cap.text = key
	cap.theme_type_variation = &"LapNumber"
	cap.position = Vector2(8, 8)
	cap.size = Vector2(38, 28)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.add_theme_color_override("font_color", Color("14262d"))
	var badge := StyleBoxFlat.new()
	badge.set_corner_radius_all(5)
	badge.bg_color = Color("ffcb73")
	cap.add_theme_stylebox_override("normal", badge)
	button.add_child(cap)
	return button


func _style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.content_margin_left = 56
	style.content_margin_right = 10
	style.set_corner_radius_all(8)
	return style


func refresh(run: Run) -> void:
	var can_swap: bool = run != null and run.talent_ranks.get("swap", 0) > 0
	var direct: bool = run != null and run.talent_ranks.get("direct", 0) > 0
	visible = (can_swap or direct) and run.player_count == 1 and run.phase == "driving" \
		and not run.finished and not run.spell_queue.is_empty() and not run.alien_transport_active()
	_run = run if visible else null
	if not visible:
		return
	var busy := not run.active_spell.is_empty()
	_swap.visible = can_swap
	_swap.disabled = busy or run.spell_queue.size() < 2
	for i in _slots.size():
		var button := _slots[i]
		button.visible = direct and i < run.spell_queue.size()
		if not button.visible:
			continue
		var second_jump := i == 0 and (run.can_double_jump() or run.can_rabbit_jump())
		button.disabled = busy and not second_jump
		button.modulate.a = 0.62 if busy and i != 0 else 1.0
		var kind := run.spell_queue[i]
		var title: String = "Ressauter" if second_jump else TITLES.get(kind, kind)
		if button.text != title:
			button.text = title
			button.accessibility_name = title if second_jump else "Lancer %s, pouvoir %d" % [title, i + 1]
			var badge: StyleBoxFlat = button.get_node("Key").get_theme_stylebox("normal")
			badge.bg_color = Notices.COLORS.get("jump_stored" if kind == "jump" else kind, Color.WHITE)


func _activate(index: int) -> void:
	if not is_visible_in_tree() or _run == null:
		return
	if index == -1:
		_run.swap_spell()
	else:
		_run.release_spell(index)
	refresh(_run)


func handle_input(event: InputEvent, run: Run) -> bool:
	if not is_visible_in_tree() or run != _run or not event.is_pressed() or event.is_echo():
		return false
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		# La souris native utilise le signal du bouton. Un appui tactile peut aussi
		# engendrer un clic émulé, à ignorer pour ne pas décaler deux fois la file.
		if (event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION) \
				or (event is InputEventScreenTouch and event.device == InputEvent.DEVICE_ID_EMULATION):
			return false
		for button: Button in get_children():
			if button.visible and button.get_global_rect().has_point(event.position):
				if event is InputEventScreenTouch and not event.canceled and not button.disabled:
					_activate(-1 if button == _swap else _slots.find(button))
				return true
		return false
	var swap: bool = event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y
	if event is InputEventKey:
		if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
			return false
		# Laisser la priorité aux deux colonnes du clavier personnalisable.
		for action in Keyboard.LEFT + Keyboard.RIGHT:
			if event.is_action(action):
				return false
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		swap = key == KEY_TAB
		var index := int(key) - KEY_1
		if index >= 0 and index < _slots.size() and _slots[index].visible:
			if not _slots[index].disabled:
				_activate(index)
			return true
	if swap and _swap.visible:
		if not _swap.disabled:
			_activate(-1)
		return true
	return false
