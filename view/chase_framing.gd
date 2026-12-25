extends RefCounted
## Dimensionne le plan de conduite dans le repère local de la chaussée.
## Les deux pilotes doivent rester visibles pendant les sauts, y compris si
## un seul décolle. Le panoramique d’un géant part ensuite de ce cadrage.

const Run := preload("res://arcade/run.gd")
const Road := preload("res://arcade/road.gd")
const RIDGE := atan((1.0 - 2.0 / 6.0) / 1.55)

var wide: bool
var scale_factor: float
var field: float
var height: float
var back: float
var air: float
var high_jump: float
var chase_pitch: float
var aim_lane: float
var dock_offset: float


func fit(run: Run, companion: Run, model: Dictionary, aspect: float, surfing: bool) -> void:
	wide = companion != null
	var placement_aspect := 1.24 if wide else 1.02
	field = 1.0 / 1.55
	var shore_framing := 0.0
	if surfing:
		# Cadrer tout le trajet au large sans suivre chaque aller-retour de Brice.
		shore_framing = smoothstep(0.0, 0.55, run.boss.entrance_progress) \
			* (1.0 - smoothstep(0.82, 1.0, run.boss.exit_progress))
		var shore_aspect := 2.12 if wide else 1.86
		field *= lerpf(1.0, maxf(1.0, shore_aspect / maxf(aspect, placement_aspect)), shore_framing)
	# Garder toute la zone de placement dans le cadre, même en portrait.
	scale_factor = maxf(1.0, placement_aspect / aspect)
	if wide:
		scale_factor *= 1.10
	var balloon := _balloon_framing(run)
	air = maxf(0, run.jump_height - 0.45) if run.balloon_elapsed < 0.0 else 0.0
	var rocket: float = run.rocket_remaining
	if wide:
		balloon = maxf(balloon, _balloon_framing(companion))
		rocket = maxf(rocket, companion.rocket_remaining)
		if companion.balloon_elapsed < 0.0 and not companion.alien_transport_active():
			air = maxf(air, companion.jump_height - 0.45)
	air = maxf(air, balloon * (Run.BALLOON_HEIGHT - 0.45))
	var pull := clampf(minf((400 - rocket) / 18, rocket / 28), 0, 1)
	var exhaust := (4.65 + 0.42 * maxf(0, model.length - 5) + clampf(4.8 * (aspect - 1.7), 0, 3.2)) * smoothstep(0, 1, pull)
	var boss_framing := 0.0
	if run.boss != null and run.boss.id == "alien":
		boss_framing = smoothstep(0.30, 0.94, run.boss.entrance_progress) \
			* (1.0 - smoothstep(0.82, 1.0, run.boss.exit_progress))
		boss_framing *= 1.0 - balloon
	var ride: Dictionary = run.alien_ride
	var ride_framing := 0.0 if ride.is_empty() else 1.0 - smoothstep(13.0, 26.0, float(ride.height))
	# Laisser de la place sous le bus pour les cœurs lorsque la caméra vise la soucoupe.
	back = (13.3 + 0.60 * boss_framing + 3.4 * ride_framing) * scale_factor + air * 0.24 + exhaust
	height = lerpf(12.9, 8.5, boss_framing) * scale_factor + air * 0.27
	# Au-dessus du vol en ballon, accompagner le ressort. À très grande hauteur,
	# passer en plongée pour garder le bus au sol visible sans trop reculer.
	high_jump = maxf(0.0, air - Run.BALLOON_HEIGHT) if ride.is_empty() else 0.0
	# Dégager la verrière sous la jauge de vie du boss et pendant le transport.
	chase_pitch = RIDGE + atan2(height - 2, 115) - 0.22 * maxf(boss_framing, ride_framing)
	if high_jump > 0.0:
		var dive := smoothstep(0.0, 68.0, high_jump)
		height += high_jump * 0.73 + 21.0 * dive
		back += high_jump * (0.50 if wide else 0.14)
		back = lerpf(back, 17.0 * scale_factor, dive)
		if wide:
			# Viser entre le dessus du car en vol à la butée avant et le
			# pare-choc au sol à la butée arrière, quel que soit le lanceur.
			var top := atan2(height - air - 5.0, back + Run.MAX_DEPTH_OFFSET + 4.0)
			var bottom := atan2(height, back - 4.0)
			chase_pitch = lerpf(chase_pitch, (top + bottom) * 0.5, smoothstep(0.0, 18.0, high_jump))
		else:
			chase_pitch = lerpf(chase_pitch, deg_to_rad(59.0), dive)
	_lateral_target(run, companion, aspect, shore_framing)


func _lateral_target(run: Run, companion: Run, aspect: float, shore_framing: float) -> void:
	aim_lane = run.lane_x
	dock_offset = 0.0
	if wide and not companion.finished:
		aim_lane = 0.5 * (aim_lane + companion.lane_x)
		dock_offset = 0.22 * aim_lane * Road.LANE_WIDTH
	dock_offset = lerpf(dock_offset, 1.85 if wide else 2.65, shore_framing)
	if aspect < 1.15 and run.phase in ["pulling_in", "boarding", "pulling_out"]:
		# En portrait, garder le quai et la porte dans le cadre pendant la manœuvre.
		var dock := 1.0 - smoothstep(5.0, 38.0, absf(run.road_z - Road.stop_z(run.road_lap())))
		var at_curb := smoothstep(0.75, float(run.stop_lane), run.lane_x * run.stop_side(run.road_lap()))
		var narrow := 1.0 - smoothstep(0.65, 1.15, aspect)
		dock_offset = run.lane_x * Road.LANE_WIDTH * dock * at_curb * narrow


## Le cadrage accompagne la chute des deux pilotes sans suivre le rebond.
static func _balloon_framing(run: Run) -> float:
	var elapsed := run.balloon_elapsed
	return smoothstep(0.0, Run.BALLOON_TRANSITION_SECONDS, elapsed) \
		* (1.0 - smoothstep(Run.BALLOON_BURST_AT, Run.BALLOON_SECONDS, elapsed))
