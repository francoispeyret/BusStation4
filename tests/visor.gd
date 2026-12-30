extends SceneTree
## Feuilles du pare-soleil, objectifs de démo et anciens scores locaux.

const Store := preload("res://ui/cabinet_store.gd")
const Options := preload("res://ui/cabinet_options.tscn")
const Visor := preload("res://ui/cockpit/visor.gd")

class RoadStub extends Node:
	func set_detail(_level: int) -> void:
		pass

var failed := false
var visor := Visor.new()
var options := Options.instantiate()
var directory: String
var details := false


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		printerr(message)


func _click(control: Control) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = control.get_global_rect().get_center()
		event.pressed = down
		root.push_input(event, true)


func _objectives() -> void:
	options.complete_quest("tickets_2")
	options.switch_profile(Store.new(directory))
	visor.open_objectives(options)
	visor.focus_entry()
	_check(visor.size == Vector2(740, 480) and visor.get_node("Close").has_focus()
		and "2 sur 4" in visor.accessibility_description, "Ancienne sauvegarde reprise au dernier palier validé")
	_click(visor.get_node("Close"))
	_check(not visor.visible, "Replier les objectifs")

	options.complete_quest("passengers_1")
	options.complete_quest("score_1500")
	options.complete_quest("boss_nyc_taxi")
	options.record_quest_bests({"tickets": 3, "passengers": 2, "score": 1845})
	options.record_quest_bests({"tickets": 2, "passengers": 1, "score": 1910})
	options.switch_profile(Store.new(directory))
	visor.open_objectives(options)
	var text := visor.accessibility_description
	_check(("4 sur %d" % Visor.Career.ids().size()) in visor.accessibility_name and "3 sur 4" in text and "2 sur 3" in text
		and "1910 sur 3000" in text and "taxi" not in text, "Records solo, prochain boss et total après relecture")
	_check(options.talent_points == 4, "Les records ne donnent aucun point")


func _legacy_objectives() -> void:
	var previous := Store.new(directory)
	previous.complete_quest("distance_7000")
	previous.unlock_powers(["snowflake", "alien"])
	options.switch_profile(Store.new(directory))
	_check(options.completed_quests.has_all(["distance_2000", "distance_5000", "all_rare"])
		and not options.completed_quests.has("all_epic"), "Anciens paliers et collection rare, sans les épiques")
	var balance: int = options.talent_points
	options.switch_profile(Store.new(directory))
	_check(balance == 8 and options.talent_points == balance, "Rattrapage des trois points une seule fois")


func _ranking() -> void:
	var coach_name := func(id: String): return id
	visor.open_scores(options, coach_name)
	_check(visor._rows.is_empty() and not visor.get_node("Next").visible
		and "signe" in visor.accessibility_description, "Aucun score avant signature")
	var previous := directory.path_join("profile-2")
	DirAccess.make_dir_absolute(previous)
	var first := Store.new(previous)
	for i in 6:
		first.add_score("ELS", 5000 - i * 100, 800 + i, 5, 0, "alpin")
	options.save_score("LIA", 4870, 980, 5, 0, "lagon")
	options.save_score("NOM", 123, 80)
	visor.open_scores(options, coach_name)
	_check(visor.size == Vector2(1300, 610) and visor._rows.size() == 8
		and visor._rows[2].coach == "lagon" and visor._rows[2].personal_best and not visor._rows[0].personal_best
		and "LIA" in visor.accessibility_description, "Les anciens scores sont conservés et seul le meilleur score actuel est marqué")
	_click(visor.get_node("Next"))
	_check(visor._page == 1 and "NOM" in visor.accessibility_description
		and not visor._rows.back().has("coach"), "Deuxième page, ancien résultat sans bus")
	_click(visor.get_node("Previous"))
	_check(visor._page == 0, "Retour à la première page")
	_check(not visor.has_node("World") and not visor.has_node("Local"), "Seul le classement local est disponible")
	_click(visor.get_node("Details"))
	_check(details, "Accès au classement complet")


func _run() -> void:
	var temp := DirAccess.create_temp("bs4-visor-")
	directory = temp.get_current_dir()
	var road := RoadStub.new()
	root.add_child(road)
	root.add_child(options)
	options.setup(road, directory, Store.new(directory))
	options.hide()
	root.add_child(visor)
	visor.scale = Vector2.ONE * 0.75
	visor.close_requested.connect(visor.hide)
	visor.details_requested.connect(func(): details = true)
	_objectives()
	_ranking()
	_legacy_objectives()
	if not failed:
		print("Pare-soleil vérifié, objectifs, records locaux et classement paginé.")
	quit(1 if failed else 0)
