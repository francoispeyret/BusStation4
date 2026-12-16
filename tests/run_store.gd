extends SceneTree

const Run := preload("res://arcade/run.gd")
const Store := preload("res://ui/run_store.gd")
var failed := false


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr(message)


func _initialize() -> void:
	var temp := DirAccess.create_temp("bs4-runs-")
	if not temp:
		printerr("Impossible de créer le stockage de test.")
		quit(1)
		return
	var directory := temp.get_current_dir()
	var store := Store.new(directory)
	var run := Run.new()
	run.start(0xffffffff)
	for i in 120:
		run.step(1.0 / 60.0, 0.0, false)
	var preview := Image.create_empty(384, 216, false, Image.FORMAT_RGBA8)
	preview.fill(Color.CORAL)
	_check(store.list_runs().is_empty(), "Liste initialement vide")
	var presentation := {"music": 12.5, "notices": [{"text": "Turbo"}]}
	_check(store.save(run, "lagon", -1, preview, presentation), "Première sauvegarde avec vignette")
	presentation.notices.clear()
	var other := Run.new()
	other.start_level_test(4, 17)
	_check(store.save(other, "alpin", 4, null), "Seconde sauvegarde sans écran")
	var again := Store.new(directory)
	var rows := again.list_runs()
	_check(rows.size() == 2 and temp.get_files().size() == 2, "Un fichier par sauvegarde sans résidu")
	if rows.size() != 2:
		quit(1)
		return
	var latest := rows[0]
	var first := rows[1]
	_check(latest.seed == 17 and latest.preview == null and latest.lap == 5 and not latest.date.is_empty(),
		"La plus récente en tête, même avec un score inférieur")
	_check(first.coach == "lagon" and first.time == run.time and first.distance == run.distance \
		and first.score == run.score and first.difficulty == run.difficulty_percent and first.seed == 0xffffffff,
		"La fiche conserve les valeurs de la course")
	_check(first.preview is Image and first.preview.get_size() == preview.get_size() \
		and first.preview.get_pixel(0, 0) == preview.get_pixel(0, 0), "Vignette relue après relance")
	var restored := again.restore(first.id)
	_check(restored.get("coach") == "lagon" and restored.level_test_laps == -1 \
		and restored.run.time == run.time and restored.run.course_seed == run.course_seed, "Chargement de la première course")
	_check(restored.get("presentation") == {"music": 12.5, "notices": [{"text": "Turbo"}]} \
		and not first.has("presentation"), "La présentation est figée et indépendante de la fiche du menu")
	_check(again.restore(latest.id).get("level_test_laps") == 4, "Le Level Test reste hors classement")
	temp.make_dir("run-child")
	_check(again.restore("run-child/../" + first.id).is_empty() and not store.save(run, "inconnu", -1, null),
		"Chemin et modèle de bus invalides rejetés")
	var too_wide := Image.create_empty(385, 216, false, Image.FORMAT_RGB8)
	_check(not store.save(run, "alpin", -1, too_wide) and temp.get_files().size() == 2,
		"Une vignette hors limites ne produit aucun fichier")
	_check(not Store.new(directory.path_join("absent")).save(run, "alpin", -1, null), "Échec d’écriture signalé")
	var file := FileAccess.open(directory.path_join(first.id), FileAccess.READ_WRITE)
	file.seek_end(-1)
	var byte := file.get_8()
	file.seek_end(-1)
	file.store_8(byte ^ 1)
	file.close()
	_check(again.restore(first.id).is_empty() and again.list_runs().size() == 1, "Altération détectée avant lecture")
	file = FileAccess.open(directory.path_join(latest.id), FileAccess.WRITE)
	file.store_string("incomplet")
	file.close()
	_check(again.restore(latest.id).is_empty() and again.list_runs().is_empty(), "Fichier tronqué ignoré")
	if not failed:
		print("Sauvegardes, ordre, vignettes et intégrité des courses vérifiés.")
	quit(1 if failed else 0)
