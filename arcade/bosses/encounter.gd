extends RefCounted
## État partagé avec la course, le HUD et le rendu. Les positions Z sont relatives au bus.

var id: String
var title: String
var biome: String
var instruction: String
var max_health: int
var health: int
var active := true
var lane := 0.0
var z := 0.0
var invulnerability := 0.0
var last_hit_at := -100.0
var defeated_at := -100.0
var attack_warning := 0.0
var target_lane := 0.0
var projectiles: Array[Dictionary] = []
var pickup_footprints: Dictionary[String, Vector2] = {}

var _vulnerable_at := 0.0


func begin(_run) -> void:
	health = max_health


func advance(run, _dt: float) -> void:
	invulnerability = maxf(0.0, _vulnerable_at - run.time)


func fill_road(_run) -> void:
	pass


func collect(_kind: String, _run) -> void:
	pass


func _take_hit(run, recovery_seconds: float) -> void:
	if not active or invulnerability > 0.0:
		return
	health -= 1
	last_hit_at = run.time
	if health == 0:
		active = false
		defeated_at = run.time
		attack_warning = 0.0
		projectiles.clear()
	else:
		invulnerability = recovery_seconds
		_vulnerable_at = run.time + recovery_seconds
	run._event("boss_hit")
	if not active:
		run._event("boss_defeated")
