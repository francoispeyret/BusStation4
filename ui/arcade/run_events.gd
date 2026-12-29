extends Node
## Synchronise sons, points, illustrations et messages avec les événements de la course.

const Run := preload("res://arcade/run.gd")
const Captions := preload("res://ui/arcade/event_captions.gd")
const PickupPopup := preload("res://ui/pickup_popup.gd")

var _pending_radar := Vector2.INF
var _shared_boss_events: Dictionary[String, bool] = {}


func _ready() -> void:
	%ScoreGains.gain_started.connect(%Audio.play_score_gain)
	%ScoreGains.series_finished.connect(%Audio.play_score_finish)


func reset() -> void:
	%Notice.reset_notices()
	for popup in %HUD.pickups:
		popup.clear()
	%ScoreGains.clear()


func clear_radar() -> void:
	%RadarFlash.clear()
	_pending_radar = Vector2.INF


func radar_speeding(lane: float, absolute_z: float) -> void:
	var radar := Vector2(lane, absolute_z)
	if radar != _pending_radar:
		_pending_radar = radar
		%Audio.effect("speeding")


func after_render(state: Run) -> void:
	%ScoreGains.render_run(state, %Road, %CabinetOptions.reduced_motion)
	if _pending_radar == Vector2.INF:
		return
	if not %CabinetOptions.reduced_motion:
		%RadarFlash.play_at(%Road.radar_flash_origin(state, _pending_radar.x, _pending_radar.y))
	_pending_radar = Vector2.INF


# Les deux simulations peuvent annoncer le même événement de combat avant
# le prochain affichage. Un impact personnel reste propre au bus touché.
static func _shared_boss_event(kind: String) -> bool:
	return kind.begins_with("boss_") and kind != "boss_player_hit"


func accept_coop_event(kind: String) -> bool:
	if not _shared_boss_event(kind):
		return true
	if _shared_boss_events.has(kind):
		return false
	_shared_boss_events[kind] = true
	return true


func coop_prefix(kind: String, player: int) -> String:
	if _shared_boss_event(kind) or kind.begins_with("toll_") \
			or kind.begins_with("blockade_") or kind == "michu_announced":
		return ""
	return "J%d · " % (player + 1)


func finish_coop_frame() -> void:
	_shared_boss_events.clear()


func present(state: Run, kind: String, points: int, prefix := "",
		stop_engine_on_crash := true, unlocked := PackedStringArray()) -> void:
	if points > 0:
		%ScoreGains.add_gain(state, points)
	elif points < 0:
		%ScoreGains.discard(state)
	if kind in ["dodge", "spin", "radar_clear"]:
		return
	var popup: PickupPopup = %HUD.pickups[state.player_index]
	if kind == "airstyle":
		_show_airstyle(state, prefix, popup)
		return
	if kind == "bus_crash":
		%Notice.reset_notices()
		popup.clear()
	var boss_id := state.boss.id if state.boss != null else ""
	# « jump » désigne un tremplin, « jump_stored » le sort ramassé.
	var pickup := "jump" if kind == "jump_stored" else kind
	var illustrated := kind != "jump" and popup.enqueue(pickup, "", "", points > 0)
	if not illustrated and kind != "speeding":
		%Audio.effect(kind, boss_id, stop_engine_on_crash)
	var caption := Captions.describe(state, kind, points, unlocked)
	if not caption.is_empty():
		%Notice.push_notice(prefix + caption, kind)


func _show_airstyle(state: Run, prefix: String, popup: PickupPopup) -> void:
	var message := prefix + Captions.airstyle(state)
	if not popup.enqueue(state.airstyle_reward, state.airstyle_rarity, message):
		var cue := "airstyle_" + state.airstyle_rarity
		%Notice.push_notice(message, cue)
		%Audio.effect(cue)
