extends RefCounted
## Les acquis du profil sont figés au départ. Seules les victoires de cette
## course comptent pour les paliers de difficulté à l’arrivée.

const Career := preload("res://arcade/career.gd")
const Attack := preload("res://arcade/attack_spell.gd")
const Epic := preload("res://arcade/epic_spell.gd")
const Hen := preload("res://arcade/hen_spell.gd")

const AFTER_BOSS := {
	"nyc_taxi": {"lap": 11, "kinds": ["shield", Attack.BIKE]},
	"snowplow": {"lap": 21, "kinds": ["snowflake"]},
	"alien": {"lap": 31, "kinds": ["alien", "warp", "double_jump"]},
	"surfer": {"lap": 41, "kinds": [Attack.BALL]},
	"jackie_tuning": {"lap": 51, "kinds": ["hypnosis"]},
	"gwen": {"lap": 71, "kinds": [Attack.SAW, Attack.EAGLE]},
}
const AFTER_FINISH := {
	50: ["super_magnet", Attack.SUPER_BIKE, Attack.SUPER_EAGLE, Attack.SUPER_SAW, "super_spring", "super_shield", Hen.SUPER],
	100: [Attack.MEGA_EAGLE, Hen.MEGA] + Epic.ULTRAS,
	150: [Attack.ULTRA_EAGLE, Epic.GIGA],
}

static var _requirements: Dictionary[String, String] = {}
var inherited: Array[String] = []
var victories: Array[String] = []
var legacy_boss_order := false


static func _static_init() -> void:
	for id: String in AFTER_BOSS:
		for kind: String in AFTER_BOSS[id].kinds:
			_requirements[kind] = id
	for tier in AFTER_FINISH.values():
		for kind: String in tier:
			_requirements[kind] = ""


static func known(kind: Variant) -> bool:
	return kind is String and _requirements.has(kind)


static func valid_list(kinds: Variant) -> bool:
	if not kinds is Array or kinds.size() > _requirements.size():
		return false
	var seen := {}
	for kind in kinds:
		if not known(kind) or seen.has(kind):
			return false
		seen[kind] = true
	return true


func valid() -> bool:
	if not valid_list(inherited) or victories.size() > Career.BOSSES.size():
		return false
	for id in victories:
		if id not in Career.BOSSES or victories.count(id) != 1:
			return false
	return true


func defeat(id: String) -> void:
	if id in Career.BOSSES and id not in victories:
		victories.append(id)


func surfer_ball_lap() -> int:
	return 61 if legacy_boss_order else AFTER_BOSS.surfer.lap


func available(kind: String, lap: int) -> bool:
	if not _requirements.has(kind) or kind in inherited:
		return true
	var id := _requirements[kind]
	return id in victories and lap >= (surfer_ball_lap() if id == "surfer" else AFTER_BOSS[id].lap)


func earned(final_difficulty := 0) -> Array[String]:
	var result: Array[String] = []
	for id in victories:
		if AFTER_BOSS.has(id):
			result.append_array(AFTER_BOSS[id].kinds)
	if victories.size() == Career.BOSSES.size():
		for threshold: int in AFTER_FINISH:
			if final_difficulty > threshold:
				result.append_array(AFTER_FINISH[threshold])
	return result
