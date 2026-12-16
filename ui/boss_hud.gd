extends PanelContainer

const Michu := preload("res://arcade/bosses/michu.gd")
const FULL := Color("#ff404c")
const EMPTY := Color("#4c3038")
const GAP := 3.0

@onready var _route: Control = $"../TopRight/RoutePanel"
@onready var _title: Label = $Display/Header/Title
@onready var _count: Label = $Display/Header/Count
@onready var _meter: Control = $Display/Meter
@onready var _instruction: Label = $Display/Instruction

var _health := 0
var _max_health := 0

func _ready() -> void:
	_meter.draw.connect(_draw_meter)

func show_encounter(boss) -> void:
	visible = boss != null and boss.active
	if not visible:
		return
	# Le libellé de la Grande ville en fin de journée peut atteindre le centre de l’écran.
	var right: float = _route.global_position.x - get_parent().global_position.x - 12.0
	position.x = minf((get_parent_area_size().x - size.x) * 0.5, right - size.x)
	_title.text = boss.title
	var seconds := ceili(boss.invulnerability)
	var shield := "Bouclier %d s" % seconds if boss is Michu and seconds > 0 else ""
	# Michu attaque aussi sous son bouclier. Garder la consigne d’esquive visible.
	_instruction.text = ("Invulnérable · %d s" % seconds
		if seconds > 0 and shield.is_empty() else boss.instruction)
	_count.text = ("" if shield.is_empty() else shield + "    ") + "%d / %d" % [boss.health, boss.max_health]
	_count.accessibility_name = ("Vie du boss, %d sur %d" % [boss.health, boss.max_health]
		+ ("" if shield.is_empty() else ", " + shield))
	if boss.health == _health and boss.max_health == _max_health:
		return
	_health = boss.health
	_max_health = boss.max_health
	_meter.queue_redraw()

func _draw_meter() -> void:
	if _max_health <= 0:
		return
	var stride := _meter.size.x / _max_health
	var gap := minf(GAP, stride * 0.2)
	var segment := Vector2(stride - gap, _meter.size.y)
	for i in _max_health:
		_meter.draw_rect(Rect2(Vector2(stride * i + gap * 0.5, 0), segment), FULL if i < _health else EMPTY)
