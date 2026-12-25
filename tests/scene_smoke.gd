extends SceneTree
## Parcourt les commandes de la scène depuis l'accueil, en mode headless.

# La CI exécute ce script en dehors du paquet exporté, qui exclut res://tests.
const Layout := preload("scene_smoke/layout.gd")
const Garage := preload("scene_smoke/garage.gd")
const Updates := preload("scene_smoke/updates.gd")
const Bosses := preload("scene_smoke/bosses.gd")
const LevelTest := preload("scene_smoke/level_test.gd")
const Driving := preload("scene_smoke/driving.gd")

var failed := false


func _initialize() -> void:
	_check_scene.call_deferred()


func _check(condition: bool, label: String) -> void:
	if not condition:
		printerr("ÉCHEC — " + label)
		failed = true


func _check_scene() -> void:
	var arcade = load("res://arcade.tscn").instantiate()
	_check(not arcade.saved and arcade.cinematic_run == null and arcade.bench_audio == null
		and arcade.last_report.is_empty(), "État initial avant l’entrée de la scène dans l’arbre")
	arcade.get_node("%UpdatePanel/Service").set_script(Updates.TestUpdater)
	var temp := OS.get_temp_dir().path_join("bs4-scene-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(temp)
	arcade.storage_dir = temp
	root.add_child(arcade)
	await process_frame
	arcade.set_physics_process(false)

	var layout := Layout.new(self, _check)
	var garage := Garage.new(self, _check)
	var updates := Updates.new(self, _check)
	var bosses := Bosses.new(self, _check)
	var level_test := LevelTest.new(self, _check)
	var driving := Driving.new(self, _check)

	_check(arcade.get_node("%Menu").visible, "Accueil visible")
	arcade.get_node("%Scores").pressed.emit()
	await process_frame
	await process_frame
	var scores: Control = arcade.get_node("%CabinetOptions/ScoresPanel")
	var pages: Control = arcade.get_node("%MenuPanel/Content/Pages")
	var back: Button = arcade.get_node("%PanelBack")
	_check(scores.is_visible_in_tree() and scores.get_global_rect().is_equal_approx(pages.get_global_rect()) and
		arcade.get_node("%PlayTab").is_visible_in_tree(), "Le premier affichage du classement vide tient dans le panneau")
	back.pressed.emit()
	await process_frame
	arcade.get_node("%Primary").grab_focus()
	await layout.check_resize(arcade.get_node("%Menu"))
	await updates.check_updates(arcade)
	var home_title: TextureRect = arcade.get_node("%HomeTitle")
	var title: Label = arcade.get_node("%Title")
	_check(home_title.is_visible_in_tree() and home_title.texture != null and home_title.accessibility_name == "BusStation4" and not title.visible, "Lettrage de l'accueil")
	garage.check_fleet(arcade)
	await garage.check_workshop(arcade)
	await garage.check_home_panels(arcade)
	arcade.get_node("%Next").pressed.emit()
	_check(arcade.get_node("%Coach").text == "Combi Lagon", "Choix du bus")

	await garage.check_credits(arcade)
	await bosses.check_debug_bosses(arcade)
	await level_test.check_debug_giants(arcade)
	await level_test.check_level_test(arcade)

	driving.check_start(arcade)
	await layout.check_hud_layout(arcade)
	driving.check_driving(arcade)
	await layout.check_pause_controls(arcade)
	await driving.check_benchmark(arcade)
	driving.check_game_over(arcade)
	await layout.check_results(arcade)
	await driving.check_ranking_and_replay(arcade, temp)
	await bosses.check_boss_dialogue(arcade)

	if not failed:
		print("Scène arcade vérifiée avec accueil, crédits, tests des boss et géants, Level Test, son, conduite, pause, reprise et résultats.")
	arcade.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	for filename in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(temp.path_join(filename))
	DirAccess.remove_absolute(temp)
	quit(1 if failed else 0)
