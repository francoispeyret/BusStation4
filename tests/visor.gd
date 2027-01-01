extends SceneTree
## Feuilles du pare-soleil sur deux profils temporaires, sans service en ligne.

const Profiles := preload("res://ui/player_profiles.gd")
const Options := preload("res://ui/cabinet_options.tscn")
const Visor := preload("res://ui/cockpit/visor.gd")

class RoadStub extends Node:
	func set_detail(_level: int) -> void:
		pass

var failed := false
var visor := Visor.new()
var options := Options.instantiate()
var profiles: Profiles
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
	var first := profiles.open_store(0)
	first.complete_quest("tickets_10")
	options.switch_profile(first)
	visor.open_objectives(options)
	visor.focus_entry()
	_check(visor.size == Vector2(740, 480) and visor.get_node("Close").has_focus()
		and "10 sur 50" in visor.accessibility_description, "Ancien profil repris au dernier palier validé")
	_click(visor.get_node("Close"))
	_check(not visor.visible, "Replier les objectifs")

	options.switch_profile(profiles.open_store(1))
	options.complete_quest("tickets_10")
	options.complete_quest("passengers_10")
	options.complete_quest("score_10000")
	options.complete_quest("boss_nyc_taxi")
	options.record_quest_bests({"tickets": 36, "passengers": 18, "score": 18450})
	options.record_quest_bests({"tickets": 2, "passengers": 5, "score": 19100})
	options.switch_profile(profiles.open_store(1))
	visor.open_objectives(options)
	var text := visor.accessibility_description
	_check(("4 sur %d" % Visor.Career.ids().size()) in visor.accessibility_name and "36 sur 50" in text and "18 sur 25" in text
		and "19100 sur 25000" in text and "taxi" not in text, "Records solo, prochain boss et total après relecture")
	_check(options.talent_points == 4 and profiles.open_store(0).quest_bests.is_empty(),
		"Les records ne donnent aucun point et restent propres au profil")


func _legacy_objectives() -> void:
	var previous := profiles.open_store(0)
	previous.complete_quest("distance_10000")
	previous.unlock_powers(["super_shield", "snowflake", "alien", "super_magnet", "super_saw", "mega_eagle", "super_hen"])
	options.switch_profile(previous)
	_check(options.completed_quests.has_all(["distance_2000", "distance_5000", "all_rare"])
		and not options.completed_quests.has("all_epic"), "Anciens paliers et collection rare, sans les épiques")
	var balance: int = options.talent_points
	options.switch_profile(profiles.open_store(0))
	_check(balance == 5 and options.talent_points == balance, "Rattrapage des trois points une seule fois")
	options.switch_profile(profiles.open_store(1))
	_check(options.talent_points == 4 and not options.completed_quests.has("all_rare"), "Collections isolées par profil")


func _ranking() -> void:
	var coach_name := func(id: String): return id
	visor.open_scores(options, coach_name)
	_check(visor._rows.is_empty() and not visor.get_node("Next").visible
		and "signe" in visor.accessibility_description and "sans reprise" in visor.accessibility_name,
		"Le pare-soleil indique la catégorie avant la première signature")
	var first := profiles.open_store(0)
	for i in 6:
		first.add_score("ELS", 5000 - i * 100, 800 + i, 5, 0, "alpin")
	options.save_score("LIA", 4870, 980, 5, 0, "lagon")
	options.save_score("NOM", 123, 80)
	visor.open_scores(options, coach_name, 5)
	_check(visor.size == Vector2(1300, 610) and visor._rows.size() == 8
		and visor._rows[2].coach == "lagon" and visor._rows[2].personal_best and not visor._rows[0].personal_best
		and "LIA" in visor.accessibility_description, "Les deux profils sont classés et seul le record actif est marqué")
	_click(visor.get_node("Next"))
	_check(visor._page == 1 and "NOM" in visor.accessibility_description
		and not visor._rows.back().has("coach"), "Deuxième page, ancien résultat sans bus")
	_click(visor.get_node("Previous"))
	_check(visor._page == 0, "Retour à la première page")
	_click(visor.get_node("World"))
	_check("indisponible" in visor.accessibility_description and not visor.get_node("Next").visible,
		"Service mondial indisponible")
	var world := [{"name": "MAX", "coach": "lagon", "distance": 2800, "score": 3560}]
	visor._world.scores_received.emit(world, "", "1.0.0")
	_check("MAX" in visor.accessibility_description, "Résultat mondial reçu")
	_click(visor.get_node("Local"))
	visor._world.scores_received.emit(world, "", "1.0.0")
	_check("LIA" in visor.accessibility_description, "Une réponse tardive ne remplace pas le classement local")
	_click(visor.get_node("Details"))
	_check(details, "Accès au classement complet")


func _run() -> void:
	var temp := DirAccess.create_temp("bs4-visor-")
	profiles = Profiles.new(temp.get_current_dir())
	profiles.create(0, "Elsa", 0)
	profiles.create(1, "Lia", 5)
	var road := RoadStub.new()
	root.add_child(road)
	root.add_child(options)
	options.setup(road, temp.get_current_dir(), profiles.open_store(0))
	options.hide()
	root.add_child(visor)
	visor.scale = Vector2.ONE * 0.75
	visor._world.endpoint = ""
	visor.close_requested.connect(visor.hide)
	visor.details_requested.connect(func(): details = true)
	_objectives()
	_ranking()
	_legacy_objectives()
	if not failed:
		print("Pare-soleil vérifié, objectifs, records de profil et classement paginé.")
	quit(1 if failed else 0)
