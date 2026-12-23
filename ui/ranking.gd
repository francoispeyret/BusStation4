extends Tree
## Tableau commun aux résultats signés sur cet appareil et au top mondial.

const CareerUI := preload("res://ui/career_ui.gd")
const PODIUM := [
	[preload("res://ui/icons/rank-gold.svg"), Color("55431e"), Color("ffdb75")],
	[preload("res://ui/icons/rank-silver.svg"), Color("364858"), Color("e1edf9")],
	[preload("res://ui/icons/rank-bronze.svg"), Color("513528"), Color("ffb888")],
]
const HEADERS := {"score": "Score", "distance": "Distance", "difficulty": "Difficulté", "speedrun": "Temps"}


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
				item.set_custom_color(column, PODIUM[i][2])
