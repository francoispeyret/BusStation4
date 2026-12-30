extends RefCounted
## La finale tient compte des victoires de la course et de la difficulté face à l’Alien.
## La poursuite ajoute les gains aux acquis, sans effacer ces victoires.

const Career := preload("res://arcade/career.gd")
const Attack := preload("res://arcade/attack_spell.gd")
const Epic := preload("res://arcade/epic_spell.gd")

# Le Hangar et AIRSTYLE puisent dans les mêmes quatre familles.
const COMMON := ["spring", "shield", "bumper", Attack.EAGLE, Attack.BIKE, "jump", "balloon"]
const UNCOMMON := ["super_spring", "double_jump", Attack.SAW, "magnet", Attack.SUPER_BIKE]
const RARE := ["snowflake", "alien", "rocket"]
const ROAD := COMMON + UNCOMMON + RARE + ["boost", "ticket", "repair", "shock_absorber", "ghost", "stop_sign"]
const BOSS_INTERVAL := 3
const AFTER_BOSS := {
	"nyc_taxi": {"lap": BOSS_INTERVAL + 1, "kinds": ["shield", Attack.BIKE]},
	"snowplow": {"lap": 2 * BOSS_INTERVAL + 1, "kinds": ["snowflake"]},
	"alien": {"lap": 3 * BOSS_INTERVAL + 1, "kinds": ["alien", "double_jump"]},
}
const ULTRA_DIFFICULTY := 100

static var _requirements: Dictionary[String, String] = {}
var inherited: Array[String] = []
var victories: Array[String] = []
var legacy_boss_order := false


static func _static_init() -> void:
	for id: String in AFTER_BOSS:
		for kind: String in AFTER_BOSS[id].kinds:
			_requirements[kind] = id
	for kind: String in Epic.ULTRAS:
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


func available(kind: String, lap: int) -> bool:
	if not known(kind):
		return kind in ROAD
	if kind in inherited:
		return true
	var id := _requirements[kind]
	return id in victories and lap >= AFTER_BOSS[id].lap


func earned(final_difficulty := 0) -> Array[String]:
	var result: Array[String] = []
	for id in victories:
		if AFTER_BOSS.has(id):
			result.append_array(AFTER_BOSS[id].kinds)
	if final_difficulty >= ULTRA_DIFFICULTY and Career.BOSSES.all(victories.has):
		result.append_array(Epic.ULTRAS)
	return result
