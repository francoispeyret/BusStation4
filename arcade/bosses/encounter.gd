extends RefCounted
## État partagé avec la course, le HUD et le rendu. Les positions Z sont relatives au bus.

const AttackSpell := preload("res://arcade/attack_spell.gd")

var id: String
var title: String
var speaker := ""
var dialogue := ""
var biome: String
var instruction: String
var max_health: int
var health: int
var active := true
var entrance_progress := 1.0
var entrance_seconds := 0.0
var entrance_cruise_speed := 0.0
var exit_progress := 0.0
var outro_seconds := 0.0
var outro_focus := Vector3.ZERO
var scenery_end_z := 0.0
var unlocks_shield_pickups := false
var lane := 0.0
var z := 0.0
var invulnerability := 0.0
var last_hit_at := -100.0
var defeated_at := -100.0
var attack_warning := 0.0
var target_lane := 0.0
var attack_target_lanes: Array[float] = []
var projectiles: Array[Dictionary] = []
var pickup_footprints: Dictionary[String, Vector2] = {}
var attack_spell_recovery := 0.0

var _vulnerable_at := 0.0
var _last_target_index := -1


func begin(_run) -> void:
	health = max_health
	_last_target_index = -1


func advance_entrance(_run, _previous: float, elapsed: float) -> void:
	entrance_progress = clampf(elapsed / entrance_seconds, 0.0, 1.0)


func begin_combat(_run) -> void:
	pass


func advance(run, _dt: float) -> void:
	invulnerability = maxf(0.0, _vulnerable_at - run.time)


func rebase(delta: float) -> void:
	z += delta
	for shot in projectiles:
		shot.z += delta
		if shot.has("from_z"):
			shot.from_z += delta


func begin_outro(_run) -> void:
	pass


func stop_attacks() -> void:
	attack_warning = 0.0
	attack_target_lanes.clear()
	projectiles.clear()


func advance_outro(_run, elapsed: float) -> void:
	exit_progress = 1.0 if outro_seconds <= 0.0 else clampf(elapsed / outro_seconds, 0.0, 1.0)


func replaces_scenery(_kind: String, _offset: float, _z: float) -> bool:
	return false


func fill_road(_run) -> void:
	pass


func collect(_kind: String, _run) -> void:
	pass


func attack_spell_targets(_run, _kind: String) -> Array[Dictionary]:
	return [_spell_target(0, lane, z, 2.4, Vector2(3.2, 4.0))]


func receive_attack_spell(_run, player, _kind: String, _target_id: int) -> bool:
	var before := health
	_take_hit(player, attack_spell_recovery)
	return health < before


static func _spell_target(target_id: int, target_x: float, target_z: float, height: float,
		footprint: Vector2, yaw := 0.0) -> Dictionary:
	return {"id": target_id, "lane": target_x, "z": target_z, "height": height,
		"footprint": footprint, "yaw": yaw}


func _touches_zone(run, aim_lane: float, relative_z: float, half_width: float, half_depth: float) -> bool:
	var absolute_z: float = run.road_z + relative_z
	var angle := atan(run.road_slope(absolute_z))
	var dx: float = run.road_x(absolute_z) - run.road_x(run.road_z) + (aim_lane - run.lane_x) * run.LANE_WIDTH
	var c := cos(angle)
	var s := sin(angle)
	return run._touches(dx * c - relative_z * s, dx * s + relative_z * c,
		run.world_heading - angle, half_width, half_depth)


func _next_attack_target(run):
	var target = run
	var partner = run.teammate()
	if partner != null and partner.health > 0.0 and not partner.finished:
		var first_turn_for_partner: bool = _last_target_index < 0 and partner.player_index < run.player_index
		if first_turn_for_partner or _last_target_index == run.player_index or run.health <= 0.0 or run.finished:
			target = partner
	_last_target_index = target.player_index
	return target



func _take_hit(run, recovery_seconds: float) -> void:
	if not active or invulnerability > 0.0:
		return
	health -= 1
	last_hit_at = run.time
	if health == 0:
		active = false
		defeated_at = run.time
		stop_attacks()
	else:
		invulnerability = recovery_seconds
		_vulnerable_at = run.time + recovery_seconds
	run._event("boss_hit")
	if not active:
		run._event("boss_defeated")
		var partner = run.teammate()
		if partner != null:
			partner._event("boss_defeated")
