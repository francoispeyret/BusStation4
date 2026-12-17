extends SceneTree
## Achats et progression du garage sur des profils temporaires.

const Options := preload("res://ui/cabinet_options.tscn")
const Store := preload("res://ui/cabinet_store.gd")
const Talents := preload("res://arcade/talents.gd")

var failed := false
var changes := 0


func _initialize() -> void:
	_exercise.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr(message)


func _exercise() -> void:
	var temp := DirAccess.create_temp("bs4-talents-")
	if not temp:
		quit(1)
		return
	var directory := temp.get_current_dir()
	var path := directory.path_join("cabinet.json")
	_check(Talents.valid_ranks({}) and Talents.valid_ranks(Talents.LIMITS), "Rangs initiaux et maximaux valides")
	for invalid in [{"capacity": 3}, {"swap": 2}, {"speed": -1}, {"direct": false}, {"hydro": 2.5}, {"other": 1}]:
		_check(not Talents.valid_ranks(invalid), "Rangs invalides acceptés %s" % invalid)

	# Le profil précédent ne contenait que le solde de points.
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"talent_points":2,"volume":27,"future_key":42}')
	file.close()
	var options = Options.instantiate()
	root.add_child(options)
	options.setup(null, directory, Store.new(directory))
	options.talent_points_changed.connect(func(): changes += 1)
	_check(options.talent_points == 2 and options.talent_ranks.is_empty(), "Reprise du solde précédent")
	_check(not options.buy_talent("other") and options.buy_talent("direct")
		and not options.buy_talent("direct") and options.talent_points == 1 and changes == 1,
		"Un seul point et une seule notification pour un talent à rang unique")
	var other := Store.new(directory)
	_check(options.buy_talent("speed") and not options.buy_talent("speed") and changes == 2
		and options.talent_points == 0, "Aucun achat à crédit")
	_check(not other.buy_talent("swap") and other.values.talent_points == 0,
		"Le dernier point dépensé ne peut être repris par une session plus ancienne")
	var saved := Store.new(directory)
	_check(saved.values.talent_ranks == {"direct": 1, "speed": 1} and saved.values.talent_ranks.speed is int
		and saved.values.volume == 27 and JSON.parse_string(FileAccess.get_file_as_string(path)).future_key == 42,
		"La relecture conserve les rangs entiers et les autres préférences")

	# Solde préexistant supérieur au coût total, pour vérifier la conservation du reste.
	options.talent_points = 30
	for branch in Talents.BRANCHES:
		for id in branch:
			for i in range(options.talent_ranks.get(id, 0), Talents.LIMITS[id]):
				_check(options.buy_talent(id), "Achat de %s au rang %d" % [id, i + 1])
			_check(not options.buy_talent(id), "Le rang maximal bloque tout nouvel achat de %s" % id)
	_check(options.talent_points == 8 and Store.new(directory).values.talent_ranks == Talents.LIMITS,
		"Les 22 rangs restants sont acquis, le solde non utilisé est conservé")
	options.queue_free()
	await process_frame

	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"talent_points":5,"talent_ranks":{"capacity":3,"swap":1}}')
	file.close()
	var previous := Store.new(directory)
	_check(previous.values.talent_ranks == {"capacity": 2, "swap": 1}
		and not previous.buy_talent("capacity") and previous.values.talent_points == 5,
		"L’ancien rang trois reste au maximum sans changer le solde")

	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"talent_points":-1,"talent_ranks":{"dodge":2,"hydro":4,"capacity":4,"speed":0.5,"swap":true,"other":1}}')
	file.close()
	var malformed := Store.new(directory)
	_check(malformed.values.talent_points == 0 and malformed.values.talent_ranks == {"dodge": 2},
		"Les entrées incorrectes sont isolées")
	var unavailable := Store.new(directory.path_join("absent"))
	unavailable.values.talent_points = 1
	_check(not unavailable.buy_talent("swap")
		and unavailable.values.talent_points == 1
		and unavailable.values.talent_ranks.is_empty(), "Une écriture impossible ne valide aucune transaction")
	if not failed:
		print("Garage vérifié, huit talents, achats et reprise des profils.")
	quit(1 if failed else 0)
