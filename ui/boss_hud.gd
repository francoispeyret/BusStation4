extends "res://ui/pixel_draw.gd"

const Michu := preload("res://arcade/bosses/michu.gd")
var title := ""
var instruction := ""
var count := ""
var _health := 0
var _max_health := 0


func show_encounter(boss) -> void:
	visible = boss != null and boss.active
	if not visible:
		return
	var seconds := ceili(boss.invulnerability)
	var shield := "Bouclier %d s · " % seconds if boss is Michu and seconds > 0 else ""
	# Michu attaque aussi sous son bouclier. Garder la consigne d’esquive visible.
	var hint: String = "Invulnérable · %d s" % seconds if seconds > 0 and shield.is_empty() else boss.instruction
	var value := shield + "%d / %d" % [boss.health, boss.max_health]
	if value == count and hint == instruction and title == boss.title:
		return
	_health = boss.health
	_max_health = boss.max_health
	count = value
	title = boss.title
	instruction = hint
	accessibility_name = "%s · %s · %s" % [title, count, instruction]
	queue_redraw()


func _draw() -> void:
	var reserved := minf(170.0, width(count, 600, 26))
	txt(title, 0, 20, 33, 700, GOLD, "l", -1, 365 - reserved)
	txt(count, 388, 20, 26, 600, PAPER, "r", -1, reserved)
	if _max_health > 0:
		bar(0, 48, 390, 16, float(_health) / _max_health, RED, _max_health)
	txt(instruction, 0, 92, 25, 500, PAPER, "l", -1, 447)
