extends RefCounted
## Un checkpoint par mode et par profil. Les anciennes sauvegardes restent lisibles.

const Run := preload("res://arcade/run.gd")
const CoopSession := preload("res://arcade/coop_session.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const CabinetStore := preload("res://ui/cabinet_store.gd")
const SOLO_VERSION := 1
const COOP_VERSION := 2
const HASH_BYTES := 32
const MAX_BYTES := 16 * 1024 * 1024
const MAX_PREVIEW := Vector2i(384, 216)

enum Mode { SOLO, COOP }
const SLOTS := {Mode.SOLO: "run-checkpoint-solo.bs4", Mode.COOP: "run-checkpoint-coop.bs4"}

var _base_dir: String


func _init(directory: String) -> void:
	_base_dir = ProjectSettings.globalize_path(directory)


func save(run: Run, coach: String, presentation: Dictionary = {}, checkpoint := "") -> bool:
	var row := _stats(run)
	row.version = SOLO_VERSION
	row.coach = coach
	row.level_test_laps = -1
	row.game_version = CabinetStore.game_version()
	row.checkpoint = checkpoint
	row.snapshot = Snapshot.encode(run)
	return _write(row, Mode.SOLO, presentation)


func save_coop(session: CoopSession, presentation: Dictionary = {}) -> bool:
	if not session.can_save():
		return false
	var row := _stats(session.race.camera_run())
	row.version = COOP_VERSION
	row.mode = session.mode
	row.players = []
	for player in session.race.players:
		row.players.append({"coach": session.players[player.player_index].coach,
			"score": player.score, "distance": player.distance})
	row.snapshot = Snapshot.encode_coop(session.race)
	return _write(row, Mode.COOP, presentation)


func _write(row: Dictionary, mode: Mode, presentation: Dictionary) -> bool:
	row.timestamp = int(Time.get_unix_time_from_system() * 1e6)
	var now := Time.get_datetime_dict_from_system()
	row.date = "%02d/%02d/%04d · %02d:%02d:%02d" % [now.day, now.month, now.year, now.hour, now.minute, now.second]
	row.presentation = presentation
	row.preview_size = Vector2i.ZERO
	row.preview = PackedByteArray()
	if not _valid(row):
		return false
	var bytes := var_to_bytes(row)
	if bytes.size() > MAX_BYTES:
		return false
	# Le fichier précédent reste disponible jusqu’au renommage de l’écriture terminée.
	var path := _base_dir.path_join(SLOTS[mode])
	var temp := path + "." + Crypto.new().generate_random_bytes(12).hex_encode() + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return false
	var written := file.store_buffer(_digest(bytes)) and file.store_buffer(bytes)
	file.flush()
	written = written and file.get_error() == OK
	file.close()
	if written and DirAccess.rename_absolute(temp, path) == OK:
		return true
	DirAccess.remove_absolute(temp)
	return false


func checkpoints() -> Dictionary:
	var slots := {}
	var dir := DirAccess.open(_base_dir)
	if not dir:
		return slots
	# Avant les checkpoints, les noms commençaient par l’horodatage. À défaut
	# de checkpoint, proposer la dernière sauvegarde manuelle du même mode.
	var files := dir.get_files()
	files.reverse()
	for id in files:
		if slots.size() == SLOTS.size():
			break
		if not id.begins_with("run-") or not id.ends_with(".bs4"):
			continue
		var row := _read(id, dir)
		if row.is_empty() or row.get("level_test_laps", -1) != -1:
			continue
		var mode := Mode.COOP if row.version == COOP_VERSION else Mode.SOLO
		if slots.has(mode):
			continue
		# Une sauvegarde de débogage portait le même marqueur qu’une carrière.
		# Si elle est plus récente, continuer à chercher la vraie course.
		if id != SLOTS[mode] and _decode(id, row).is_empty():
			continue
		slots[mode] = {"id": id, "lap": row.lap}
	return slots


func restore(id: String, mode: Mode) -> Dictionary:
	var row := _read(id, DirAccess.open(_base_dir))
	if row.is_empty() or (row.version == COOP_VERSION) != (mode == Mode.COOP):
		return {}
	return _decode(id, row)


func _decode(id: String, row: Dictionary) -> Dictionary:
	if row.version == COOP_VERSION:
		var race := Snapshot.decode_coop(row.snapshot)
		if race == null or not _matches(row, race.camera_run()):
			return {}
		var coaches: Array[String] = []
		for player in race.players:
			var info: Dictionary = row.players[player.player_index]
			if info.score != player.score or info.distance != player.distance:
				return {}
			coaches.append(info.coach)
		return {"race": race, "mode": row.mode, "coaches": coaches, "presentation": row.presentation}
	var run := Snapshot.decode(row.snapshot)
	if run == null or not _matches(row, run) or row.level_test_laps != -1 \
			or run.debug_boss_lap > 0 or not run.debug_giant_id.is_empty():
		return {}
	# Seul un checkpoint de la version courante peut ouvrir une session mondiale.
	var key := ""
	if id == SLOTS[Mode.SOLO] and row.get("game_version") == CabinetStore.game_version():
		key = row.get("checkpoint", "")
	return {"run": run, "coach": row.coach, "presentation": row.presentation, "checkpoint": key}


func _read(id: String, dir: DirAccess) -> Dictionary:
	if not id.begins_with("run-") or not id.ends_with(".bs4") or not id.is_valid_filename():
		return {}
	if not dir or dir.is_link(id):
		return {}
	var file := FileAccess.open(_base_dir.path_join(id), FileAccess.READ)
	if not file:
		return {}
	var length := file.get_length() - HASH_BYTES
	if length <= 0 or length > MAX_BYTES:
		return {}
	var digest := file.get_buffer(HASH_BYTES)
	var bytes := file.get_buffer(length)
	if bytes.size() != length or digest != _digest(bytes):
		return {}
	var row = bytes_to_var(bytes)
	if not row is Dictionary or row.is_typed() or not _valid(row):
		return {}
	return row


static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var sha := HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	sha.update(bytes)
	return sha.finish()


static func _stats(run: Run) -> Dictionary:
	var stats := {"time": run.time, "difficulty": run.difficulty_percent, "lap": run.lap, "seed": run.course_seed}
	if run.player_count == 1:
		stats.score = run.score
		stats.distance = run.distance
	return stats


static func _matches(row: Dictionary, run: Run) -> bool:
	var stats := _stats(run)
	for key in stats:
		if row[key] != stats[key]:
			return false
	return true


static func _valid_size(size: Vector2i) -> bool:
	return size.x > 0 and size.x <= MAX_PREVIEW.x and size.y > 0 and size.y <= MAX_PREVIEW.y


static func _valid_player(info: Variant) -> bool:
	return info is Dictionary and info.get("coach") is String and info.coach in CabinetStore.COACHES \
		and info.get("score") is int and info.score >= 0 \
		and info.get("distance") is float and is_finite(info.distance) and info.distance >= 0.0


static func _valid(row: Dictionary) -> bool:
	if not row.get("version") is int:
		return false
	match row.version:
		SOLO_VERSION:
			var key = row.get("checkpoint", "")
			if not key is String or (not key.is_empty() and (key.length() != 64 or not key.is_valid_hex_number(false))):
				return false
			if row.has("players") or not _valid_player(row) or not row.get("level_test_laps") is int \
					or row.level_test_laps < -1 or row.level_test_laps > Run.MAX_LEVEL_TEST_LAPS:
				return false
		COOP_VERSION:
			if not row.get("mode") is String or row.mode not in [CoopSession.KEYBOARD, CoopSession.GAMEPADS] \
					or not row.get("players") is Array or row.players.size() != 2 \
					or not _valid_player(row.players[0]) or not _valid_player(row.players[1]) \
					or row.players[0].coach == row.players[1].coach:
				return false
		_:
			return false
	return row.get("timestamp") is int and row.timestamp > 0 and row.get("date") is String and row.date.length() == 21 \
		and row.get("time") is float and is_finite(row.time) and row.time >= 0.0 \
		and row.get("difficulty") is int and row.difficulty >= Run.RoadDensity.START_PERCENT \
		and row.get("lap") is int and row.lap > 0 \
		and row.get("seed") is int and row.seed >= 0 and row.seed <= 0xffffffff \
		and row.get("preview_size") is Vector2i and (row.preview_size == Vector2i.ZERO or _valid_size(row.preview_size)) \
		and row.get("preview") is PackedByteArray and row.preview.size() == row.preview_size.x * row.preview_size.y * 3 \
		and row.get("presentation") is Dictionary \
		and row.get("snapshot") is PackedByteArray and not row.snapshot.is_empty()
