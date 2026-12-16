extends RefCounted
## Chaque fichier réunit la fiche, sa vignette et l’état autonome de la course.

const Run := preload("res://arcade/run.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const CabinetStore := preload("res://ui/cabinet_store.gd")
const VERSION := 1
const HASH_BYTES := 32
const MAX_BYTES := 16 * 1024 * 1024
const MAX_PREVIEW := Vector2i(384, 216)

var _base_dir: String


func _init(directory: String) -> void:
	_base_dir = ProjectSettings.globalize_path(directory)


func save(run: Run, coach: String, level_test_laps: int, preview: Image, presentation: Dictionary = {}) -> bool:
	var row := _stats(run)
	row.version = VERSION
	row.timestamp = int(Time.get_unix_time_from_system() * 1e6)
	var now := Time.get_datetime_dict_from_system()
	row.date = "%02d/%02d/%04d · %02d:%02d:%02d" % [now.day, now.month, now.year, now.hour, now.minute, now.second]
	row.coach = coach
	row.level_test_laps = level_test_laps
	row.presentation = presentation
	row.preview_size = Vector2i.ZERO
	row.preview = PackedByteArray()
	if preview != null:
		if preview.is_empty() or preview.is_compressed() or not _valid_size(preview.get_size()):
			return false
		var image: Image = preview.duplicate()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGB8)
		row.preview_size = image.get_size()
		row.preview = image.get_data()
	row.snapshot = Snapshot.encode(run)
	if not _valid(row):
		return false
	var bytes := var_to_bytes(row)
	if bytes.size() > MAX_BYTES:
		return false
	var suffix := Crypto.new().generate_random_bytes(12).hex_encode()
	# Départager deux écritures dans le même tic de l’horloge système.
	var id := "run-%d-%020d-%s.bs4" % [row.timestamp, Time.get_ticks_usec(), suffix]
	var path := _base_dir.path_join(id)
	var temp := path + ".tmp"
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


func list_runs() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var dir := DirAccess.open(_base_dir)
	if not dir:
		return rows
	for id in dir.get_files():
		var row := _read(id, dir)
		if row.is_empty():
			continue
		# La liste ne reconstruit ni la simulation ni les générateurs aléatoires.
		row.erase("snapshot")
		row.erase("presentation")
		row.id = id
		var size: Vector2i = row.preview_size
		row.preview = null if size == Vector2i.ZERO else Image.create_from_data(
			size.x, size.y, false, Image.FORMAT_RGB8, row.preview)
		rows.append(row)
	rows.sort_custom(func(a: Dictionary, b: Dictionary):
		return a.id > b.id if a.timestamp == b.timestamp else a.timestamp > b.timestamp)
	return rows


func restore(id: String) -> Dictionary:
	var row := _read(id, DirAccess.open(_base_dir))
	if row.is_empty():
		return {}
	var run := Snapshot.decode(row.snapshot)
	if run == null:
		return {}
	var stats := _stats(run)
	for key in stats:
		if row[key] != stats[key]:
			return {}
	return {"run": run, "coach": row.coach, "level_test_laps": row.level_test_laps, "presentation": row.presentation}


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
	return row if row is Dictionary and not row.is_typed() and _valid(row) else {}


static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var sha := HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	sha.update(bytes)
	return sha.finish()


static func _stats(run: Run) -> Dictionary:
	return {"time": run.time, "difficulty": run.difficulty_percent, "lap": run.lap,
		"score": run.score, "distance": run.distance, "seed": run.course_seed}


static func _valid_size(size: Vector2i) -> bool:
	return size.x > 0 and size.x <= MAX_PREVIEW.x and size.y > 0 and size.y <= MAX_PREVIEW.y


static func _valid(row: Dictionary) -> bool:
	return row.get("version") is int and row.version == VERSION \
		and row.get("timestamp") is int and row.timestamp > 0 and row.get("date") is String and row.date.length() == 21 \
		and row.get("coach") is String and row.coach in CabinetStore.COACHES \
		and row.get("level_test_laps") is int and row.level_test_laps >= -1 and row.level_test_laps <= Run.MAX_LEVEL_TEST_LAPS \
		and row.get("time") is float and is_finite(row.time) and row.time >= 0.0 \
		and row.get("difficulty") is int and row.difficulty >= Run.RoadDensity.START_PERCENT \
		and row.get("lap") is int and row.lap > 0 and row.get("score") is int and row.score >= 0 \
		and row.get("distance") is float and is_finite(row.distance) and row.distance >= 0.0 \
		and row.get("seed") is int and row.seed >= 0 and row.seed <= 0xffffffff \
		and row.get("preview_size") is Vector2i and (row.preview_size == Vector2i.ZERO or _valid_size(row.preview_size)) \
		and row.get("preview") is PackedByteArray and row.preview.size() == row.preview_size.x * row.preview_size.y * 3 \
		and row.get("presentation") is Dictionary \
		and row.get("snapshot") is PackedByteArray and not row.snapshot.is_empty()
