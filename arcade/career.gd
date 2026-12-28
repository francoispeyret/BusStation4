extends RefCounted
## État des quêtes d’une seule course. Le profil arbitre les récompenses
## après chaque pas de simulation, y compris à la reprise d’une sauvegarde.

enum Award { FAILED, DUPLICATE, POINT, BONUS, PENDING }
const Giants := preload("res://arcade/giants.gd")
const Talents := preload("res://arcade/talents.gd")
const CUMULATIVE := ["speeding", "airstyle", "epic"]
const COLLECTIONS := {"all_rare": "R", "all_epic": "EPIC"}
const TARGETS := {
	"tickets": [10, 50, 100, 200],
	"passengers": [10, 25, 50, 100, 200],
	"score": [10000, 25000, 50000, 100000, 200000, 500000, 1000000, 2000000, 5000000, 10000000],
	"collisions": [100],
	"speeding": [100],
	"figures": [4, 6],
	"airstyle": [30],
	"epic": [10],
	"distance": [2000, 5000, 10000, 20000, 50000, 100000],
	"vehicles": [5, 15],
	"jump": [50, 100],
}
const BOSSES := ["nyc_taxi", "snowplow", "alien", "surfer", "jackie_tuning", "mechanical_spider", "gwen", "michu"]
const GIANT_NEAR := -10.0
const GIANT_FAR := 48.0
const STOP_SECONDS := 1.0

var targets: Dictionary[String, int] = {}
var counts: Dictionary[String, int] = {}
var reached: Dictionary[String, int] = {}
var seen_giants := PackedStringArray()
var stopped := 0.0


func _init() -> void:
	for family in TARGETS:
		counts[family] = 0


static func max_points() -> int:
	return Talents.spent(Talents.LIMITS)


static func ids() -> Array[String]:
	var all: Array[String] = ["giant", "all_giants"]
	for family in TARGETS:
		for mark in TARGETS[family]:
			all.append(key(family, mark))
	all.append_array(COLLECTIONS.keys())
	for boss in BOSSES:
		all.append("boss_" + boss)
	return all


static func key(family: String, mark: int) -> String:
	return family + "_" + str(mark)


static func valid_id(id: String) -> bool:
	if id in ["giant", "all_giants"] or id in COLLECTIONS:
		return true
	if id.begins_with("boss_"):
		return id.trim_prefix("boss_") in BOSSES
	var family := id.get_slice("_", 0)
	if not TARGETS.has(family):
		return false
	var mark := id.get_slice("_", 1).to_int()
	return mark in TARGETS[family] and id == key(family, mark)


static func next_target(family: String, completed: Dictionary) -> int:
	for mark in TARGETS[family]:
		if not completed.has(key(family, mark)):
			return mark
	return 0


func begin(completed: Dictionary, score: int) -> void:
	# Au départ comme à la reprise, rattraper les paliers déjà franchis par
	# les compteurs de cette course, y compris dans les anciennes sauvegardes.
	for family in TARGETS:
		targets[family] = next_target(family, completed)
		_count(family, counts[family])
	record_score(score)


func record_score(value: int) -> void:
	if value > counts.score:
		_count("score", value)


func record_figures(completed_in_flight: int) -> void:
	if completed_in_flight > counts.figures:
		_count("figures", completed_in_flight)


func record_distance(metres: int) -> void:
	if metres > counts.distance:
		_count("distance", metres)


func record_jump(metres: int) -> void:
	if metres > counts.jump:
		_count("jump", metres)


func collect(family: String, amount: int) -> void:
	_count(family, counts[family] + amount)


func _count(family: String, value: int) -> void:
	counts[family] = value
	var target: int = targets.get(family, 0)
	if target == 0 or value < target:
		return
	# Un seul gain peut franchir plusieurs seuils. Les attribuer dans l’ordre.
	for mark: int in TARGETS[family]:
		if mark < target:
			continue
		if mark > value:
			targets[family] = mark
			return
		reach(key(family, mark))
	targets[family] = 0


func reach(id: String) -> void:
	if not reached.has(id):
		reached[id] = Award.PENDING


func see_giant(id: String) -> void:
	if id in seen_giants or Giants.find(id).is_empty():
		return
	seen_giants.append(id)
	if seen_giants.size() == Giants.ALL.size():
		reach("all_giants")


# Une reprise conserve les rencontres et les excès déjà enregistrés sur le profil.
func merge_progress(giants: PackedStringArray, records: Dictionary) -> void:
	for id in giants:
		see_giant(id)
	for family in CUMULATIVE:
		_count(family, maxi(counts[family], records.get(family, 0)))


func watch_stop(delta: float, distance: float) -> void:
	if distance < GIANT_NEAR or distance > GIANT_FAR:
		stopped = 0.0
		return
	stopped = minf(STOP_SECONDS, stopped + delta)
	if is_equal_approx(stopped, STOP_SECONDS):
		reach("giant")


func valid() -> bool:
	if not is_finite(stopped) or stopped < 0.0 or stopped > STOP_SECONDS:
		return false
	if seen_giants.size() > Giants.ALL.size():
		return false
	for id in seen_giants:
		if seen_giants.count(id) != 1 or Giants.find(id).is_empty():
			return false
	if counts.size() != TARGETS.size() or (not targets.is_empty() and targets.size() != TARGETS.size()):
		return false
	for family in TARGETS:
		if counts.get(family, -1) < 0:
			return false
		if not targets.is_empty() and targets.get(family, -1) != 0 and targets.get(family, -1) not in TARGETS[family]:
			return false
	for id in reached:
		if not valid_id(id) or reached[id] not in Award.values():
			return false
		var family := id.get_slice("_", 0)
		if TARGETS.has(family):
			var mark := id.get_slice("_", 1).to_int()
			var target: int = targets.get(family, -1)
			# Les anciennes sauvegardes pointaient encore sur le palier atteint.
			if counts[family] < mark or (target != 0 and mark > target):
				return false
	return true
