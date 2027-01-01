extends SceneTree

const Run := preload("res://arcade/run.gd")
const Store := preload("res://ui/run_store.gd")
const SOLO := Store.Mode.SOLO
const KEY := "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
var failed := false


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr(message)


func _initialize() -> void:
	var temp := DirAccess.create_temp("bs4-runs-")
	var directory := temp.get_current_dir()
	var store := Store.new(directory)
	var run := Run.new()
	run.start(0xffffffff)
	for i in 120:
		run.step(1.0 / 60.0, 0.0, false)
	_check(store.checkpoints().is_empty(), "Aucun checkpoint initial")
	var presentation := {"music": 12.5, "notices": [{"text": "Turbo"}]}
	_check(store.save(run, "lagon", presentation, KEY), "Premier checkpoint")
	presentation.notices.clear()
	var again := Store.new(directory)
	var id: String = Store.SLOTS[SOLO]
	var restored := again.restore(id, SOLO)
	_check(restored.get("coach") == "lagon" and restored.checkpoint == KEY and restored.run.time == run.time
		and restored.run.course_seed == run.course_seed, "Course et référence mondiale après relance")
	_check(restored.get("presentation") == {"music": 12.5, "notices": [{"text": "Turbo"}]},
		"La présentation est figée")
	_check(again.restore(id, Store.Mode.COOP).is_empty() and again.restore("run-child/../" + id, SOLO).is_empty(),
		"Chargement croisé et traversée de répertoire refusés")
	_check(not store.save(run, "inconnu") and not store.save(run, "alpin", {}, "invalide")
		and again.restore(id, SOLO).coach == "lagon", "Un échec préserve le checkpoint précédent")
	_check(not Store.new(directory.path_join("absent")).save(run, "alpin"), "Échec d’écriture signalé")
	var path := directory.path_join(id)
	var row := store._read(id, temp)
	row.game_version = "0.1.0"
	_check(store._write(row, SOLO, {}) and store.restore(id, SOLO).checkpoint == "",
		"Reprise d’une version antérieure exclusivement locale")
	run.start(17)
	_check(store.save(run, "alpin") and temp.get_files().size() == 1
		and again.restore(id, SOLO).run.course_seed == 17, "Un seul fichier remplacé, sans résidu")
	# Compatibilité avec les anciens fichiers manuels, sans écrasement ni ticket.
	row.erase("checkpoint")
	row.erase("game_version")
	for number in [1, 2]:
		row.coach = "lagon" if number == 1 else "alpin"
		_check(store._write(row, SOLO, {}) and temp.rename(id, "run-%d-old.bs4" % number) == OK, "Fichier antérieur")
	var debug := Run.new()
	debug.start_boss_debug(Run.TAXI_BOSS_LAP, 11)
	_check(store.save(debug, "alpin") and temp.rename(id, "run-3-debug.bs4") == OK, "Ancien test de boss")
	var legacy: String = again.checkpoints()[SOLO].id
	_check(legacy == "run-2-old.bs4" and again.restore(legacy, SOLO).checkpoint.is_empty(),
		"Reprise locale de la dernière sauvegarde manuelle")
	_check(store.save(run, "lagon") and again.checkpoints()[SOLO].id == id and temp.get_files().size() == 4,
		"Le nouveau checkpoint est prioritaire et respecte les anciennes sauvegardes")
	var file := FileAccess.open(path, FileAccess.READ_WRITE)
	file.seek_end(-1)
	var byte := file.get_8()
	file.seek_end(-1)
	file.store_8(byte ^ 1)
	file.close()
	_check(again.restore(id, SOLO).is_empty(), "Altération détectée avant lecture")
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("incomplet")
	file.close()
	_check(again.restore(id, SOLO).is_empty(), "Fichier tronqué ignoré")
	if not failed:
		print("Remplacement, intégrité, versions et reprise des anciennes courses vérifiés.")
	quit(1 if failed else 0)
