extends SceneTree

const Updater = preload("res://updates/game_updater.gd")

# Exercise the real request callbacks and cancellation without contacting GitHub.
class OfflineUpdater extends Updater:
	var last_url := ""
	func _send(_http: HTTPRequest, url: String) -> Error:
		last_url = url
		return OK
	func _archive_name() -> String:
		return "BusStation4-linux-x86_64.tar.gz"
	func _installation_target() -> String:
		return "/unused/BusStation4.x86_64"
	func respond(data: Variant, code := 200) -> void:
		_request.request_completed.emit(HTTPRequest.RESULT_SUCCESS, code, PackedStringArray(), JSON.stringify(data).to_utf8_buffer())

var failures := 0

func check(condition: bool, label: String) -> void:
	if not condition:
		printerr(label)
		failures += 1

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var sandbox := DirAccess.create_temp("bs4-update-test")
	check(sandbox != null, "Création du répertoire de test")
	if sandbox == null:
		quit(1)
		return
	var storage := sandbox.get_current_dir()
	var old := {"cabinet.json": "{\"coach\":\"mistral\",\"futureKey\":42}", "score-123.json": "{\"score\":123}", "benchmark-123.json": "rapport"}
	for filename in old:
		FileAccess.open(storage.path_join(filename), FileAccess.WRITE).store_string(old[filename])
	var updater := OfflineUpdater.new()
	root.add_child(updater)
	updater.initialize(storage)
	check(updater.state == "idle" and updater.last_url.is_empty(), "L’accueil fonctionne hors ligne")
	check(not Updater._newer(Updater._version_parts("1.9.10"), Updater._version_parts("1.10.0")), "Comparaison numérique des versions")
	for invalid in ["1.2", "01.2.3", "1.2.3-rc1", "-1.2.0", "1.2.3000000000"]:
		check(Updater._version_parts(invalid).is_empty(), "Version incorrecte acceptée : " + invalid)
	var name_on_github := updater._archive_name()
	var tag := "v99.10.0"
	var url := Updater.DOWNLOAD + tag + "/" + name_on_github
	var asset := {"name": name_on_github, "state": "uploaded", "size": 32, "digest": "sha256:" + "a".repeat(64), "browser_download_url": url}
	var release := {"draft": false, "prerelease": false, "tag_name": tag, "assets": [asset]}
	updater.check_for_update()
	check(updater.last_url == Updater.LATEST and updater.state == "checking", "Recherche sur le dépôt officiel")
	updater.respond(release)
	check(updater.state == "available" and updater.release_version == "99.10.0", "Version stable proposée")
	updater.install_update()
	var first_job := updater._job
	var cancelled_request := updater._request
	check(updater.state == "downloading" and updater.last_url == url and first_job.begins_with(storage), "Téléchargement dans un dossier dédié")
	FileAccess.open(first_job.path_join("archive"), FileAccess.WRITE).store_string("partiel")
	updater.cancel()
	check(updater.state == "available" and not DirAccess.dir_exists_absolute(first_job), "Annulation et nettoyage du téléchargement")
	updater.install_update()
	cancelled_request.request_completed.emit(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), PackedByteArray())
	check(updater.state == "downloading" and updater._job != first_job, "Une ancienne réponse ne peut pas lancer une installation")
	var second_job := updater._job
	FileAccess.open(second_job.path_join("archive"), FileAccess.WRITE).store_string("incomplet")
	updater.respond(null)
	check(updater.state == "error" and not DirAccess.dir_exists_absolute(second_job), "Archive tronquée rejetée avant redémarrage")
	for field in ["digest", "browser_download_url", "name", "size"]:
		var damaged := release.duplicate(true)
		damaged.assets[0][field] = 0 if field == "size" else "invalide"
		updater.check_for_update()
		updater.respond(damaged)
		check(updater.state == "error", "Archive incorrectement acceptée : " + field)
	for flag in ["draft", "prerelease"]:
		var hidden := release.duplicate(true)
		hidden[flag] = true
		updater.check_for_update()
		updater.respond(hidden)
		check(updater.state == "error", "Release non stable acceptée")
	for version in [ProjectSettings.get_setting("application/config/version"), "0.0.0"]:
		var older := release.duplicate(true)
		older.tag_name = "v" + str(version)
		updater.check_for_update()
		updater.respond(older)
		check(updater.state == "current", "Aucune réinstallation ni rétrogradation")
	updater.check_for_update()
	updater.respond({}, 403)
	check(updater.state == "error" and updater.message.contains("limite"), "Limite de l’API signalée")
	updater.check_for_update()
	updater.cancel()
	check(updater.state == "idle", "Annulation de la recherche")
	var finished := storage.path_join("updates/job-100-abcd")
	DirAccess.make_dir_absolute(finished)
	FileAccess.open(finished.path_join("result.txt"), FileAccess.WRITE).store_string("Version mise à jour.")
	updater.initialize(storage)
	check(updater.message == "Version mise à jour." and not DirAccess.dir_exists_absolute(finished), "Résultat retrouvé au lancement suivant")
	for filename in old:
		check(FileAccess.get_file_as_string(storage.path_join(filename)) == old[filename], "Sauvegarde modifiée : " + filename)
	updater.queue_free()
	await process_frame
	print("Vérification des mises à jour : %d échec(s)." % failures)
	quit(1 if failures else 0)
