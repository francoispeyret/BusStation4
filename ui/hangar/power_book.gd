extends Control
## Dossier du hangar. La grille, les fiches et les infobulles lisent le même catalogue.
signal closed

const Catalogue := preload("res://ui/hangar/power_catalogue.gd")
const Page := preload("res://ui/hangar/power_page.gd")
const Pixel := preload("res://ui/pixel.gd")
const Choice := preload("res://ui/hangar/choice.gd")
const DESIGN := Vector2(1672, 941)
const TINT := ["88edbf", "8fd6ff", "c6abff", "ffd456"]
const PER_PAGE := 8

var tabs: Array[BaseButton] = []
var slots: Array[BaseButton] = []
var arrows: Array[BaseButton] = []
var back: BaseButton
var tier := 1
var pages := [0, 0, 0, 0]
var detail := ""
var locked: Array = []
var hint := Control.new()
var _leaves: Array[Page] = []
var _shown: Array = []
var _hot := -1
var _turn: Tween
var _instant := false
var _count := ""


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	size = DESIGN
	var x := 845
	for i in 4:
		var width: int = [147, 209, 103, 125][i]
		tabs.append(_button(Catalogue.TITLES[i], Rect2(x, 117, width, 58), choose.bind(i)))
		x += width + 10
	back = _button("Retour", Rect2(1328, 222, 135, 49), go_back)
	arrows.append(_button("Page précédente", Rect2(730, 225, 58, 43), turn.bind(-1)))
	arrows.append(_button("Page suivante", Rect2(884, 225, 58, 43), turn.bind(1)))
	for i in PER_PAGE:
		var slot := _button("", Rect2(), select.bind(i))
		slot.mouse_entered.connect(_describe.bind(i))
		slot.focus_entered.connect(_describe.bind(i))
		slot.mouse_exited.connect(_clear.bind(i))
		slot.focus_exited.connect(_clear.bind(i))
		slots.append(slot)
	hint.mouse_filter = MOUSE_FILTER_IGNORE
	hint.z_index = 4
	hint.draw.connect(_draw_hint)
	add_child(hint)
	hint.hide()


func _has_point(point: Vector2) -> bool:
	return Rect2(150, 171, 1372, 650).has_point(point) or Rect2(845, 111, 614, 60).has_point(point)


func clear_hint() -> void:
	_describe(-1)


func _button(title: String, rect: Rect2, callback: Callable) -> BaseButton:
	var button := BaseButton.new()
	button.focus_mode = FOCUS_ALL
	button.accessibility_name = title
	button.position = rect.position
	button.size = rect.size
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	for event: Signal in [button.mouse_entered, button.mouse_exited, button.focus_entered, button.focus_exited]:
		event.connect(queue_redraw)
	add_child(button)
	return button


func arrange(area: Vector2) -> void:
	scale = Vector2.ONE * minf(area.x / DESIGN.x, area.y / DESIGN.y)
	position = (area - scale * DESIGN) * .5


func open(unlocked: Array[String], instant: bool) -> void:
	_instant = instant
	locked.clear()
	for kind: String in Catalogue.CARDS:
		if Catalogue.Unlocks.known(kind) and kind not in unlocked:
			locked.append(kind)
	choose(tier)


func choose(index: int) -> void:
	if _turn:
		return
	tier = index
	detail = ""
	_fill()
	tabs[tier].grab_focus()


func _page_count() -> int:
	return ceili(Catalogue.group(tier).size() / float(PER_PAGE))


func turn(delta: int) -> void:
	var dest: int = pages[tier] + delta
	if _turn or detail != "" or dest < 0 or dest >= _page_count():
		return
	pages[tier] = dest
	_fill(true, delta < 0)
	arrows[0 if delta > 0 else 1].grab_focus()


func select(index: int) -> void:
	if _turn or index >= _shown.size() or detail != "":
		return
	if _shown[index] in locked:
		_describe(index)
		return
	detail = _shown[index]
	_fill(true)
	back.grab_focus()


func go_back() -> void:
	if _turn:
		return
	if detail.is_empty():
		_describe(-1)
		closed.emit()
		return
	var slot := _shown.find(detail)
	detail = ""
	_fill(true, true)
	slots[slot].grab_focus()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or detail != "" or _page_count() < 2:
		return
	var step := 0
	if event is InputEventKey and not event.echo and not event.alt_pressed and not event.ctrl_pressed and not event.meta_pressed:
		if event.keycode in [KEY_LEFT, KEY_PAGEUP]:
			step = -1
		elif event.keycode in [KEY_RIGHT, KEY_PAGEDOWN]:
			step = 1
	elif event is InputEventJoypadButton:
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			step = -1
		elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			step = 1
	if step != 0:
		get_viewport().set_input_as_handled()
		turn(step)


func _fill(animate := false, reverse := false) -> void:
	_describe(-1)
	var all := Catalogue.group(tier)
	var start: int = PER_PAGE * pages[tier]
	_shown = all.slice(start, start + PER_PAGE)
	var mid := ceili(_shown.size() * .5)
	var known := all.filter(func(kind: String): return kind not in locked)
	_count = "%d / %d débloqués" % [known.size(), all.size()] if detail == "" else Catalogue.TITLES[tier]
	for i in tabs.size():
		tabs[i].position.y = 111 if i == tier else 117
	for i in 2:
		arrows[i].visible = detail == "" and _page_count() > 1
		arrows[i].disabled = pages[tier] == (0 if i == 0 else _page_count() - 1)
	var old := _leaves
	_leaves = [Page.new(false), Page.new(true)]
	for i in 2:
		var leaf := _leaves[i]
		leaf.entries = _shown.slice(0, mid) if i == 0 else _shown.slice(mid)
		leaf.detail = detail
		leaf.locked = locked
		add_child(leaf)
		move_child(leaf, 0)
	for i in slots.size():
		var slot := slots[i]
		slot.visible = detail == "" and i < _shown.size()
		if slot.visible:
			var leaf := _leaves[0 if i < mid else 1]
			var kind: String = _shown[i]
			slot.size = Vector2(430, 340) if leaf.entries.size() == 1 else Vector2(270, 212)
			slot.position = leaf.position + leaf.center(i if i < mid else i - mid) - slot.size * .5
			slot.accessibility_name = Catalogue.CARDS[kind][0]
			slot.accessibility_description = Catalogue.requirement(kind) if kind in locked else ""
			slot.mouse_default_cursor_shape = CURSOR_HELP if kind in locked else CURSOR_POINTING_HAND
	queue_redraw()
	if animate and not _instant:
		_flip(old, reverse)
	else:
		for leaf in old:
			leaf.queue_free()


func _flip(old: Array[Page], reverse: bool) -> void:
	# La face sortante masque la nouvelle page jusqu'au passage sur la tranche.
	var front := old[0 if reverse else 1]
	var verso := _leaves[1 if reverse else 0]
	front.z_index = 2
	verso.z_index = 2
	verso.hide()
	_turn = create_tween()
	_turn.tween_method(func(t: float):
		front.visible = t < .5
		verso.visible = t >= .5
		var leaf := front if t < .5 else verso
		leaf.face.set_shader_parameter("angle", PI * minf(t, 1.0 - t))
	, 0.0, 1.0, .68).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_turn.tween_callback(func():
		for leaf in old:
			leaf.queue_free()
		verso.z_index = 0
		_turn = null
		for i in _shown.size():
			if slots[i].is_hovered() or slots[i].has_focus():
				_describe(i)
				break
	)


func _clear(index: int) -> void:
	if _hot == index:
		_describe(-1)


func _describe(index: int) -> void:
	if _turn:
		return
	_hot = index
	var kind: String = _shown[index] if index >= 0 else ""
	for leaf in _leaves:
		leaf.hot = kind
		leaf.queue_redraw()
	hint.visible = kind in locked
	hint.queue_redraw()


func _draw_hint() -> void:
	if _hot < 0:
		return
	var kind: String = _shown[_hot]
	var where := slots[_hot].get_rect().get_center()
	var side := 1 if where.x < 836 else -1
	var font := Pixel.font(700)
	var text := Catalogue.requirement(kind)
	var height := 76 + font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, 345, 21).y
	var pos := where + Vector2(132 if side == 1 else -520, -height * .5)
	var frame := Choice.frame(Color("34223e"), Color("ffe7b2"), 17, 2)
	frame.shadow_size = 12
	frame.shadow_color = Color("32183545")
	frame.shadow_offset = Vector2(0, 6)
	hint.draw_style_box(frame, Rect2(pos, Vector2(388, height)))
	var edge := where + Vector2(135 * side, 0)
	hint.draw_colored_polygon(PackedVector2Array([edge + Vector2(0, -16),
		edge - Vector2(16 * side, 0), edge + Vector2(0, 16)]), frame.bg_color)
	hint.draw_string(font, pos + Vector2(22, 38), Catalogue.CARDS[kind][0],
		HORIZONTAL_ALIGNMENT_LEFT, 345, 23, Color("ffda72"))
	hint.draw_multiline_string(font, pos + Vector2(22, 74), text,
		HORIZONTAL_ALIGNMENT_LEFT, 345, 21, -1, Page.PAPER)


func _draw() -> void:
	var font := Pixel.font(700)
	var folder := Choice.frame(Color("ffbf30"), Color("ffdf68"), 32, 4)
	folder.shadow_color = Color("140b2688")
	folder.shadow_offset = Vector2(0, 15)
	folder.shadow_size = 24
	draw_style_box(folder, Rect2(150, 178, 1372, 650))
	draw_style_box(Choice.frame(Color("b56c15"), Color.TRANSPARENT, 32, 0), Rect2(150, 178, 1372, 650))
	draw_style_box(Choice.frame(Color("ffcb43"), Color("ffdf68"), 32, 3), Rect2(150, 171, 1372, 650))
	var paper := Choice.frame(Page.PAPER, Color.TRANSPARENT, 17, 0)
	paper.shadow_color = Color("6b411688")
	paper.shadow_size = 7
	paper.shadow_offset = Vector2(0, 4)
	draw_style_box(paper, Rect2(176, 197, 1320, 597))
	for i in 26:
		for side in [-1, 1]:
			draw_rect(Rect2(836 + side * i, 197, 1, 101), Color("8e642a", .12 * (1.0 - i / 26.0)))
	for i in tabs.size():
		if i != tier:
			_tab(i)
	_tab(tier)
	draw_line(Vector2(208, 297), Vector2(1464, 297), Color("90bab2"), 2)
	draw_string(font, Vector2(208, 259), "POUVOIRS", HORIZONTAL_ALIGNMENT_LEFT, -1, 33, Page.INK)
	draw_string(font, Vector2(1020, 255), _count, HORIZONTAL_ALIGNMENT_RIGHT, 275, 23, Page.TEAL)
	var border := Page.TEAL if _active(back) else Color("b69483")
	draw_style_box(Choice.frame(Color("fff0d4"), border, 12, 2), back.get_rect())
	draw_string(font, Vector2(1328, 255), "Retour", HORIZONTAL_ALIGNMENT_CENTER, 135, 22, Page.INK)
	if arrows[0].visible:
		var number := "%d / %d" % [pages[tier] + 1, _page_count()]
		draw_string(font, Vector2(790, 255), number, HORIZONTAL_ALIGNMENT_CENTER, 92, 23, Page.INK)
		for i in 2:
			var arrow := arrows[i]
			var color := Color("a89c87") if arrow.disabled else Page.INK
			var fill := Color("efe4cd") if arrow.disabled else Color("ffcb54")
			draw_style_box(Choice.frame(fill, Page.TEAL if _active(arrow) else fill, 11, 3), arrow.get_rect())
			var tip := arrow.get_rect().get_center() + Vector2(-5 if i == 0 else 5, 0)
			var dx := 10 if i == 0 else -10
			draw_polyline(PackedVector2Array([tip + Vector2(dx, -10), tip, tip + Vector2(dx, 10)]), color, 4, true)


func _active(button: BaseButton) -> bool:
	return not button.disabled and (button.is_hovered() or button.has_focus())


func _tab(i: int) -> void:
	var tab := tabs[i]
	var rect := tab.get_rect()
	var base := Choice.frame(Page.PAPER, Color.TRANSPARENT, 16, 0)
	base.corner_radius_bottom_left = 0
	base.corner_radius_bottom_right = 0
	rect.size.y = (198 if i == tier else 175) - rect.position.y
	draw_style_box(base, rect)
	if i == tier:
		# Congés concaves entre la languette active et le bord de la feuille.
		for sign_x in [-1, 1]:
			var x := rect.position.x if sign_x < 0 else rect.end.x
			var points := PackedVector2Array([Vector2(x - sign_x, 198)])
			for j in 17:
				var a := j * PI / 32
				points.append(Vector2(x + sign_x * 20 * (1.0 - cos(a)), 178 + 20 * sin(a)))
			draw_colored_polygon(points, Page.PAPER)
	var label := Rect2(rect.position + Vector2(10, 9), Vector2(rect.size.x - 20, 39))
	var fill := Color(TINT[i])
	draw_style_box(Choice.frame(fill, Page.TEAL if _active(tab) else fill, 8, 2), label)
	var name_text: String = Catalogue.TITLES[i]
	if i == tier:
		name_text = "• " + name_text
	draw_string(Pixel.font(700), label.position + Vector2(0, 27), name_text,
		HORIZONTAL_ALIGNMENT_CENTER, label.size.x, 22, Color("322043"))
