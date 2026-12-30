extends TextureRect
## Les deux mondes de l’accueil sont déjà chargés. On en affiche uniquement
## les vues 3D sous le chronomètre, sans ouvrir de menu ni modifier le profil.

const Building := preload("res://view/hangar/hangar.gd")
const Workshop := preload("res://ui/workshop.gd")
const Garage := preload("res://view/garage/garage.gd")
const Store := preload("res://ui/cabinet_store.gd")
const MOTION_FPS := Garage.MOTION_FPS
const Station := Workshop.Station
const POSTS := [Station.WHEELS, Station.ENGINE, Station.CABIN]
const POST_SECONDS := 3.0
const PAINT := Vector3i(27, 8, 6)

var _hangar: Building
var _workshop: Workshop
var _garage: Garage
var _stage := ""
var _previous := 0.0
var _reduced := false


func setup(hangar: Building, workshop: Workshop) -> void:
	_hangar = hangar
	_workshop = workshop
	_garage = workshop.get_node("Scene/Garage")


func sample(stage: String, t: float, reduced: bool) -> void:
	if stage != _stage or t < _previous or reduced != _reduced:
		stop()
		_stage = stage
		_reduced = reduced
		_previous = 0.0
		if stage == "hangar":
			_hangar.process_mode = PROCESS_MODE_DISABLED
			_hangar.reset_view()
			_hangar.reset_lamps()
			_display(0, Vector3i.ZERO, true)
			if not reduced:
				_hangar.kick_lamp(1, 1.0)
			texture = _hangar.get_viewport().get_texture()
		else:
			_workshop.leave_station()
			_garage.set_reduced_motion(reduced, true)
			var picture: TextureRect = _workshop.get_node("Picture")
			texture = picture.texture
			material = picture.material
		show()
	if stage == "hangar":
		_sample_hangar(t)
		_hangar.get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		_sample_garage(t)
		_garage.get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE
	_previous = t


func stop() -> void:
	if _stage == "hangar":
		_hangar.reset_view()
		_hangar.reset_lamps()
		_hangar.process_mode = PROCESS_MODE_INHERIT
		_hangar.get_viewport().render_target_update_mode = SubViewport.UPDATE_DISABLED
	elif _stage == "garage":
		_garage.set_reduced_motion(_workshop.reduced_motion, true)
		_workshop.leave_station()
		_garage.get_viewport().render_target_update_mode = SubViewport.UPDATE_DISABLED
	_stage = ""
	texture = null
	material = null
	hide()


func _display(index: int, style: Vector3i, instant: bool) -> void:
	_hangar.display(Store.available_fleet(Building.Models)[index], style, instant)
	for slot in _hangar.keys.size():
		_hangar.set_key(slot, slot, slot >= Store.STARTER_COACH_COUNT, slot == index)


func _swap(t: float, at: float, angle: float, index: int, style: Vector3i) -> void:
	# Franchir les repères dans l’ordre, même après une image très lente.
	if t < at or _previous >= at + Building.SWAP_SECONDS:
		return
	if _previous < at:
		if not _reduced:
			_hangar.turn_by(angle - _hangar.turntable.rotation.y)
		_display(index, style, _reduced)
	if not _reduced:
		_hangar.advance_motion(t - maxf(at, _previous))


func _sample_hangar(t: float) -> void:
	if _previous < 1.8 and t >= 1.8:
		_display(0, PAINT, true)
	_swap(t, 4.0, -.95, 1, Vector3i(3, 5, 9))
	_swap(t, 8.0, 1.6, 0, PAINT)
	if _reduced:
		return
	var frames := floori(t * MOTION_FPS) - floori(_previous * MOTION_FPS)
	if frames > 0:
		_hangar.advance_lamps(frames)
	if t < 4.0 or (t >= 5.5 and t < 8.0):
		var angle := -.95 * smoothstep(.25, 2.8, t) if t < 4.0 else 1.6 * smoothstep(5.5, 7.7, t)
		_hangar.turn_by(angle - _hangar.turntable.rotation.y)


func _sample_garage(t: float) -> void:
	var index := mini(POSTS.size(), floori(t / POST_SECONDS))
	var previous: int = POSTS[index - 1] if index > 0 else -1
	var station: int = POSTS[index] if index < POSTS.size() else -1
	var travel := smoothstep(0.0, 1.0 if station < 0 else 1.7, t - index * POST_SECONDS)
	_workshop.preview_station(previous, station, travel, _reduced)
	if _reduced:
		return
	# Un coup sur la suspension de chaque poste au passage de la caméra.
	var frame := floori(_previous * MOTION_FPS)
	var end := floori(t * MOTION_FPS)
	for i in POSTS.size():
		var at := roundi(i * POST_SECONDS * MOTION_FPS)
		if frame <= at and at < end:
			_garage.animate(at / MOTION_FPS, at - frame)
			_garage.kick_lamp(i, -1.0 if i == 2 else 1.0)
			frame = at
	if end > frame:
		_garage.animate(end / MOTION_FPS, end - frame)
