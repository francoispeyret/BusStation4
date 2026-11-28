extends Node

signal changed

const REPO := "francoispeyret/BusStation4"
const LATEST := "https://api.github.com/repos/" + REPO + "/releases/latest"
const DOWNLOAD := "https://github.com/" + REPO + "/releases/download/"
const MAX_ARCHIVE_BYTES := 1024 * 1024 * 1024
const JOB_FILES := ["install.sh", "install.ps1", "archive", "ready", "result.txt", "result.pending", "helper.pid"]

var state := "idle"
var message := "Recherche une nouvelle version du jeu sur GitHub."
var release_version := ""
var progress := -1.0

var _root: String
var _job := ""
var _asset := {}
var _request: HTTPRequest
var _helper_pid := -1
var _poll_time := 0.0

func initialize(storage_dir: String) -> void:
	_root = ProjectSettings.globalize_path(storage_dir.path_join("updates"))
	set_process(false)
	var dir := DirAccess.open(_root)
	if dir == null:
		return
	# Ne lire que les résultats terminés. Un autre exemplaire du jeu peut télécharger.
	var jobs := dir.get_directories()
	jobs.sort()
	for job in jobs:
		if not job.begins_with("job-") or dir.is_link(job):
			continue
		var path := _root.path_join(job)
		var result := _read_result(path)
		if not result.is_empty():
			message = result
			_retire_job(path)
		else:
			# Le premier nombre du nom est la date de création du téléchargement.
			var timestamp := job.get_slice("-", 1)
			if timestamp.is_valid_int() and Time.get_unix_time_from_system() - timestamp.to_int() > 86400:
				_retire_job(path)

func check_for_update() -> void:
	if state in ["checking", "downloading", "preparing", "restarting"]:
		return
	release_version = ""
	_asset.clear()
	if _archive_name().is_empty():
		_set_state("unsupported", "Les mises à jour sont disponibles sur Linux x86-64, Windows x86-64 et macOS.")
		return
	_set_state("checking", "Recherche de la dernière version sur GitHub…")
	_start_request(LATEST)

func install_update() -> void:
	if state != "available" or _asset.is_empty():
		return
	if _installation_target().is_empty():
		_set_state("unsupported", "Pour installer une mise à jour, ouvre la version exportée du jeu.")
		return
	if DirAccess.make_dir_recursive_absolute(_root) != OK:
		_fail("Impossible de créer le dossier temporaire de mise à jour.")
		return
	var job := _root.path_join("job-%d-%s" % [int(Time.get_unix_time_from_system()), Crypto.new().generate_random_bytes(12).hex_encode()])
	if DirAccess.make_dir_absolute(job) != OK:
		_fail("Impossible de préparer le téléchargement sur le disque.")
		return
	_job = job
	_set_state("downloading", "Téléchargement de la version %s…" % release_version)
	_start_request(_asset.url, _job.path_join("archive"))

func cancel() -> void:
	if state not in ["checking", "downloading"]:
		return
	_dispose_request()
	_remove_current_job()
	if _asset.is_empty():
		_set_state("idle", "Recherche annulée.")
	else:
		_set_state("available", "Téléchargement annulé. La version %s est disponible." % release_version)

func _archive_name() -> String:
	match OS.get_name():
		"macOS":
			return "BusStation4-macos-universal.zip"
		"Windows":
			if Engine.get_architecture_name() == "x86_64":
				return "BusStation4-windows-x86_64.zip"
		"Linux":
			if Engine.get_architecture_name() == "x86_64":
				return "BusStation4-linux-x86_64.tar.gz"
	return ""

func _installation_target() -> String:
	if OS.has_feature("editor") or _archive_name().is_empty():
		return ""
	var exe := OS.get_executable_path()
	if OS.get_name() == "macOS":
		var bundle := exe.get_base_dir().get_base_dir().get_base_dir()
		if bundle.ends_with(".app") and exe.get_base_dir() == bundle.path_join("Contents/MacOS"):
			return bundle
		return ""
	return exe

func _start_request(url: String, destination := "") -> void:
	var http := HTTPRequest.new()
	_request = http
	add_child(http)
	http.use_threads = true
	http.accept_gzip = false
	http.body_size_limit = 1024 * 1024 if destination.is_empty() else int(_asset.size)
	http.timeout = 20 if destination.is_empty() else 900
	http.download_file = destination
	http.request_completed.connect(_completed.bind(http), CONNECT_ONE_SHOT)
	if _send(http, url) != OK:
		_fail("Impossible de contacter GitHub. Vérifie ta connexion et réessaie.")

func _send(http: HTTPRequest, url: String) -> Error:
	return http.request(url, ["User-Agent: BusStation4-Updater", "Accept: application/vnd.github+json" if url == LATEST else "Accept: application/octet-stream"])

func _completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	if http != _request:
		return
	_request = null
	http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		if code == 404 and state == "checking":
			_fail("GitHub ne propose aucune version publique à cette adresse.")
		elif code in [403, 429]:
			_fail("GitHub limite les requêtes. Réessaie plus tard.")
		elif state == "checking":
			_fail("Impossible de joindre GitHub. Vérifie ta connexion et réessaie.")
		else:
			_fail("Téléchargement interrompu. Vérifie ta connexion et l’espace disque, puis réessaie.")
		return
	if state == "checking":
		_read_release(JSON.parse_string(body.get_string_from_utf8()))
	elif state == "downloading":
		var archive := FileAccess.open(_job.path_join("archive"), FileAccess.READ)
		if archive == null or archive.get_length() != int(_asset.size):
			_fail("L’archive téléchargée est incomplète. Réessaie.")
			return
		archive.close()
		_prepare_install()

func _read_release(data: Variant) -> void:
	if not data is Dictionary or data.get("draft") != false or data.get("prerelease") != false:
		_fail("GitHub n’a pas renvoyé de version stable valide.")
		return
	var tag := str(data.get("tag_name", ""))
	var remote := _version_parts(tag.trim_prefix("v"))
	var local := _version_parts(ProjectSettings.get_setting("application/config/version", ""))
	if not tag.begins_with("v") or remote.is_empty() or local.is_empty():
		_fail("Le numéro de version est illisible.")
		return
	release_version = tag.substr(1)
	if not _newer(remote, local):
		_set_state("current", "Ton jeu est à jour.")
		return
	var name_on_github := _archive_name()
	var url := DOWNLOAD + tag + "/" + name_on_github
	if data.get("assets") is Array:
		for item in data.assets:
			if not item is Dictionary or item.get("name") != name_on_github or item.get("state") != "uploaded":
				continue
			var digest := str(item.get("digest", ""))
			var size: Variant = item.get("size")
			if item.get("browser_download_url") != url or not _valid_digest(digest):
				continue
			if typeof(size) not in [TYPE_INT, TYPE_FLOAT] or size < 1 or size > MAX_ARCHIVE_BYTES or int(size) != size:
				continue
			_asset = {"url": url, "digest": digest.substr(7), "size": int(size)}
			_set_state("available", "La version %s est disponible." % release_version)
			return
	_fail("L’archive de cette plateforme ou son empreinte SHA-256 est absente de la release.")

static func _version_parts(version: String) -> PackedInt32Array:
	var parts := version.split(".")
	var numbers := PackedInt32Array()
	if parts.size() != 3:
		return numbers
	for part in parts:
		if part.length() > 9 or not part.is_valid_int() or part != str(part.to_int()) or part.to_int() < 0:
			return PackedInt32Array()
		numbers.append(part.to_int())
	return numbers

static func _newer(remote: PackedInt32Array, local: PackedInt32Array) -> bool:
	for i in 3:
		if remote[i] != local[i]:
			return remote[i] > local[i]
	return false

static func _valid_digest(digest: String) -> bool:
	if digest.length() != 71 or not digest.begins_with("sha256:"):
		return false
	for digit in digest.substr(7):
		if digit not in "0123456789abcdef":
			return false
	return true

func _prepare_install() -> void:
	var windows := OS.get_name() == "Windows"
	var filename := "install.ps1" if windows else "install.sh"
	var helper := _job.path_join(filename)
	var content := FileAccess.get_file_as_bytes("res://updates/" + filename)
	var file := FileAccess.open(helper, FileAccess.WRITE)
	if content.is_empty() or file == null:
		_fail("Impossible de préparer l’outil de mise à jour.")
		return
	var copied := file.store_buffer(content)
	file.close()
	if not copied:
		_fail("Impossible d’écrire l’outil de mise à jour sur le disque.")
		return
	var program := "/bin/sh"
	var args := PackedStringArray()
	if windows:
		program = OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
		args.append_array(["-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden", "-ExecutionPolicy", "RemoteSigned", "-File"])
	args.append_array([helper, str(OS.get_process_id()), _job.path_join("archive"), _installation_target(), _asset.digest, _job])
	_helper_pid = OS.create_process(program, args)
	if _helper_pid <= 0:
		_fail("Impossible de lancer l’outil de mise à jour.")
		return
	var owner := FileAccess.open(_job.path_join("helper.pid"), FileAccess.WRITE)
	if owner != null:
		owner.store_string(str(_helper_pid))
		owner.close()
	_set_state("preparing", "Vérification de l’archive et préparation du redémarrage…")

func _process(delta: float) -> void:
	_poll_time += delta
	if _poll_time < 0.2:
		return
	_poll_time = 0.0
	if state == "downloading" and _request != null:
		var fraction := clampf(float(_request.get_downloaded_bytes()) / float(_asset.size), 0.0, 1.0)
		if fraction != progress:
			progress = fraction
			changed.emit()
	elif state == "preparing":
		var report := _read_result(_job)
		if not report.is_empty():
			_fail(report)
		elif FileAccess.file_exists(_job.path_join("ready")):
			_set_state("restarting", "Redémarrage du jeu…")
			get_tree().quit()
		elif not OS.is_process_running(_helper_pid):
			_fail("L’outil de mise à jour s’est arrêté avant de pouvoir redémarrer le jeu.")

func _set_state(next: String, detail: String) -> void:
	state = next
	message = detail
	progress = 0.0 if next == "downloading" else -1.0
	set_process(next in ["downloading", "preparing"])
	changed.emit()

func _fail(detail: String) -> void:
	_dispose_request()
	_remove_current_job()
	_set_state("error", detail)

func _dispose_request() -> void:
	if _request != null:
		var http := _request
		_request = null
		http.cancel_request()
		http.queue_free()

func _remove_current_job() -> void:
	if not _job.is_empty():
		_retire_job(_job)
		_job = ""

static func _read_result(job: String) -> String:
	var path := job.path_join("result.txt")
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_buffer(4096).get_string_from_utf8().strip_edges()

func _retire_job(path: String) -> void:
	# Le nouvel exécutable démarre pendant que l’installateur vérifie sa relance.
	# Laisser son dossier disponible en cas de restauration de l’ancienne version.
	var marker := path.path_join("helper.pid")
	if FileAccess.file_exists(marker):
		var pid := FileAccess.get_file_as_string(marker).to_int()
		if pid > 0 and OS.is_process_running(pid):
			get_tree().create_timer(3.0).timeout.connect(_retire_job.bind(path))
			return
	_remove_job(path)

static func _remove_job(path: String) -> void:
	for filename in JOB_FILES:
		var file := path.path_join(filename)
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(path)
