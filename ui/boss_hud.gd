extends PanelContainer

const FULL := Color("#ff404c")
const EMPTY := Color("#4c3038")
const GAP := 3.0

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
	_title.text = boss.title
	_instruction.text = ("Invulnérable · %d s" % ceili(boss.invulnerability)
		if boss.invulnerability > 0.0 else boss.instruction)
	if boss.health == _health and boss.max_health == _max_health:
		return
	_health = boss.health
	_max_health = boss.max_health
	_count.text = "%d / %d" % [_health, _max_health]
	_count.accessibility_name = "Vie du boss, %d sur %d" % [_health, _max_health]
	_meter.queue_redraw()

func _draw_meter() -> void:
	if _max_health <= 0:
		return
	var stride := _meter.size.x / _max_health
	var gap := minf(GAP, stride * 0.2)
	var segment := Vector2(stride - gap, _meter.size.y)
	for i in _max_health:
		_meter.draw_rect(Rect2(Vector2(stride * i + gap * 0.5, 0), segment), FULL if i < _health else EMPTY)
