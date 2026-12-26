extends Tree
## Tableau commun aux résultats signés sur cet appareil et au top mondial.

const Pixel := preload("res://ui/pixel.gd")
const Style := preload("res://ui/cabinet_options_style.gd")
const CareerUI := preload("res://ui/career_ui.gd")
const PODIUM := [
	[preload("res://ui/icons/rank-gold.svg"), Color(Style.GOLD, .53)],
	[preload("res://ui/icons/rank-silver.svg"), Color("c3d9dc9e")],
	[preload("res://ui/icons/rank-bronze.svg"), Color("efa96975")],
]
const HEADERS := {"score": "Score", "distance": "Distance", "difficulty": "Difficulté", "speedrun": "Temps"}


func _ready() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_theme_stylebox_override("focus", Style.focus())
	add_theme_font_override("font", Pixel.font(700))
	add_theme_font_override("title_button_font", Pixel.font(700))
	add_theme_font_size_override("font_size", 20)
	add_theme_font_size_override("title_button_font_size", 20)
	add_theme_color_override("font_color", Style.INK)
	add_theme_color_override("font_selected_color", Style.INK)
	add_theme_color_override("title_button_color", Style.TEAL)
	var heading := StyleBoxFlat.new()
	heading.draw_center = false
	heading.border_width_bottom = 2
	heading.border_color = Style.TEAL
	heading.content_margin_bottom = 5
	for kind in ["title_button_normal", "title_button_hover", "title_button_pressed"]:
		add_theme_stylebox_override(kind, heading)
	var selection := StyleBoxFlat.new()
	selection.bg_color = Color(Style.GOLD, .65)
	selection.border_color = Style.TEAL
	selection.set_border_width_all(2)
	for kind in ["selected", "selected_focus"]:
		add_theme_stylebox_override(kind, selection)
	get_parent().get_parent().resized.connect(_layout)
	visibility_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var board := get_parent_control()
	board.visible = visible
	%Podium.visible = board.get_parent_control().size.x >= 870
	if get_root() and get_root().get_child_count() > 1:
		get_root().get_first_child().visible = not %Podium.visible


static func _format_stat(metric: String, value: int) -> String:
	match metric:
		"distance": return CareerUI.format_stat(value) + " m"
		"difficulty": return "%d %%" % value
		"speedrun":
			@warning_ignore("integer_division")
			return "%02d:%02d:%02d,%03d" % [value / 3600000, value / 60000 % 60, value / 1000 % 60, value % 1000]
	return CareerUI.format_stat(value) + " pts"


func display(rows: Array, metric: String, legacy: bool) -> void:
	clear()
	visible = not rows.is_empty()
	columns = 4 if legacy else 3
	var headers := ["Rang", "Joueur", HEADERS[metric], "Version"]
	var ratios := [1, 2, 3, 2]
	for i in columns:
		set_column_title(i, headers[i])
		set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT if i == 1 else HORIZONTAL_ALIGNMENT_CENTER)
		set_column_expand_ratio(i, ratios[i])
	var root := create_item()
	for i in rows.size():
		var row: Dictionary = rows[i]
		var item := create_item(root)
		item.set_text(0, "%02d" % (i + 1))
		item.set_text(1, row.name)
		item.set_text(2, _format_stat(metric, row[metric]))
		if legacy:
			item.set_text(3, row.get("version", "—"))
		item.set_custom_minimum_height(32)
		if i < PODIUM.size():
			item.set_icon(1, PODIUM[i][0])
		for column in columns:
			if column != 1:
				item.set_text_alignment(column, HORIZONTAL_ALIGNMENT_CENTER)
			if i < PODIUM.size():
				item.set_custom_bg_color(column, PODIUM[i][1])
	if not rows.is_empty():
		%Podium.refresh(root.get_first_child())
	_layout()
