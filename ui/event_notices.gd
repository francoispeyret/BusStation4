extends Label

const Pixel := preload("res://ui/pixel.gd")
const DURATION := 1.12
const MAX_DURATION := 2.8
const FADE_IN := 0.08
const FADE_OUT := 0.16

const COLORS := {
	"boost": Color("#ffda75"), "jump": Color("#ffda75"), "repair": Color("#a0f7d3"),
	"rocket": Color("#ffb96b"), "oil": Color("#b1eaff"),
	"lap": Color("#e0c3ff"), "spin": Color("#e0c3ff"),
	"airstyle_C": Color("#8effd0"), "airstyle_U": Color("#78e7ff"), "airstyle_R": Color("#deacff"),
	"airstyle_EPIC": Color("#ffcf4c"),
	"stop_arrived": Color("#a4efd2"), "stop_departed": Color("#a4efd2"),
	"ticket": Color("#ffda75"),
	"shield": Color("#91f3e9"), "shield_used": Color("#91f3e9"),
	"hypnosis": Color("#e0c3ff"),
	"spring": Color("#ffda75"), "spring_jump": Color("#ffda75"),
	"shock_absorber": Color("#a0f7d3"), "snowflake": Color("#b1eaff"),
	"ghost": Color("#e0c3ff"), "bumper": Color("#e0e9ef"), "bumper_used": Color("#d0d8df"),
	"alien": Color("#9eefca"), "balloon": Color("#ffc0b4"),
	"spell_snowflake": Color("#b1eaff"), "spell_alien": Color("#9eefca"),
	"spell_balloon": Color("#ffc0b4"),
	"surfer_ball": Color("#74e8ce"), "spell_surfer_ball": Color("#74e8ce"),
	"gwen_eagle": Color("#ffda75"), "spell_gwen_eagle": Color("#ffda75"),
	"gwen_saw": Color("#e0e9ef"), "spell_gwen_saw": Color("#e0e9ef"),
	"warp": Color("#f0a3ff"), "super_shield": Color("#ffcf46"), "shield_block": Color("#ffcf46"),
	"super_spring": Color("#b7ff55"), "spell_rocket": Color("#ffb96b"),
	"jump_stored": Color("#7deaff"), "spell_jump": Color("#7deaff"),
	"double_jump": Color("#d0a6ff"), "spell_double_jump": Color("#d0a6ff"), "double_jump_again": Color("#ffaff1"),
	"magnet": Color("#73e8ff"), "spell_magnet": Color("#73e8ff"),
	"super_magnet": Color("#ff8dd9"), "spell_super_magnet": Color("#ff8dd9"),
	"bike": Color("#b7ff55"), "spell_bike": Color("#b7ff55"),
	"super_bike": Color("#ff86c5"), "spell_super_bike": Color("#ff86c5"),
	"super_saw": Color("#ffb449"), "spell_super_saw": Color("#ffb449"),
	"super_eagle": Color("#69dfff"), "spell_super_eagle": Color("#69dfff"),
	"mega_eagle": Color("#ff8659"), "spell_mega_eagle": Color("#ff8659"),
	"hen": Color("#78e7ff"), "spell_hen": Color("#78e7ff"),
	"super_hen": Color("#deacff"), "spell_super_hen": Color("#deacff"),
	"mega_hen": Color("#ffcf4c"), "spell_mega_hen": Color("#ffcf4c"),
	"ultra_eagle": Color("#ff6375"), "spell_ultra_eagle": Color("#ff6375"),
	"ultra_ram": Color("#ffbf64"), "spell_ultra_ram": Color("#ffbf64"),
	"ultra_moth": Color("#d0a6ff"), "spell_ultra_moth": Color("#d0a6ff"),
	"ultra_butterfly": Color("#63ffcb"), "spell_ultra_butterfly": Color("#63ffcb"),
	"ultra_turtle": Color("#a9ff71"), "spell_ultra_turtle": Color("#a9ff71"),
	"ultra_cat": Color("#ffaeeb"), "spell_ultra_cat": Color("#ffaeeb"),
	"ultra_rabbit": Color("#ffe4f7"), "spell_ultra_rabbit": Color("#ffe4f7"),
	"ultra_fennec": Color("#ffa741"), "spell_ultra_fennec": Color("#ffa741"),
	"ultra_whale": Color("#61efff"), "spell_ultra_whale": Color("#61efff"),
	"giga_eagle": Color("#ffdc62"), "spell_giga_eagle": Color("#ffdc62"),
	"boss_defeated": Color("#ffda75"),
}

var reduced_motion := false
var _queue: Array[Dictionary] = []
var _score_notice := false
var _elapsed := 0.0
var _duration := DURATION

func _ready() -> void:
	reset_notices()

func push_notice(message: String, kind := "") -> void:
	if message.is_empty() or kind in ["radar_clear", "speeding", "toll_easy", "toll_hard"] or message.contains("en réserve"):
		return
	var urgent := kind.begins_with("blockade_")
	var entry := {"message": message, "kind": kind}
	if urgent:
		_queue.push_front(entry)
	else:
		_queue.append(entry)
	if urgent or _queue.size() == 1:
		_elapsed = 0.0
		_show_first()
		show()
		_animate()

func reset_notices() -> void:
	_queue.clear()
	_elapsed = 0.0
	text = ""
	scale = Vector2.ONE
	hide()

func snapshot(pending: Array[Dictionary] = []) -> Dictionary:
	return {"queue": _queue + pending, "elapsed": _elapsed}

func restore(data: Variant) -> void:
	reset_notices()
	if not data is Dictionary or not data.get("queue") is Array or not data.get("elapsed") is float:
		return
	for entry in data.queue:
		if entry is Dictionary and entry.get("message") is String and entry.get("kind") is String:
			push_notice(entry.message, entry.kind)
	advance(data.elapsed)

func advance(dt: float) -> void:
	if _queue.is_empty() or dt < 0.0:
		return
	_elapsed += dt
	while _elapsed >= _duration:
		_elapsed -= _duration
		_queue.pop_front()
		if _queue.is_empty():
			reset_notices()
			return
		_show_first()
	_animate()

func _show_first() -> void:
	text = _queue[0].message
	_duration = clampf(text.length() * 0.055, DURATION, MAX_DURATION)
	var accent: Color = COLORS.get(_queue[0].kind, Color("#ff9b84"))
	_score_notice = text.ends_with(" pts")
	Pixel.label(self, 58 if _score_notice else 46, 600, accent, 18 if _score_notice else 9)


func _animate() -> void:
	# Le rebond démarre à la présentation, même pour une annonce mise en file.
	var bump := 0.0
	if not reduced_motion and _score_notice:
		bump = 0.15 * smoothstep(0.0, 0.07, _elapsed) * (1.0 - smoothstep(0.07, 0.245, _elapsed))
		pivot_offset = size * 0.5
	scale = Vector2(1.0 + 0.8 * bump, 1.0 + bump)
	var fade_in := 1.0 if reduced_motion else smoothstep(0.0, FADE_IN, _elapsed)
	modulate.a = fade_in * (1.0 - smoothstep(_duration - FADE_OUT, _duration, _elapsed))
