extends SceneTree
## Vérifie les six clés, les objectifs et le catalogue coop de la démo.

const Arcade := preload("res://arcade.tscn")
const Store := preload("res://ui/cabinet_store.gd")
const Career := preload("res://arcade/career.gd")
const CareerUI := preload("res://ui/career_ui.gd")
const Pixel := preload("res://ui/pixel.gd")
const FLEET := ["alpin", "lagon", "ecolier", "nocturne", "imperiale", "lilas"]
var temp := DirAccess.create_temp("bs4-demo-garage-")
var failed := false
var game: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		failed = true


func _capture(label: String) -> void:
	for i in 3:
		await process_frame
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().is_empty():
		return
	var directory := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(directory)
	RenderingServer.force_draw(false)
	_check(root.get_texture().get_image().save_png(directory.path_join(label + ".png")) == OK, label)


func _run() -> void:
	var store := Store.new(temp.get_current_dir())
	store.set_value("sound", false)
	store.set_value("fullscreen", false)
	store.set_value("reduced_motion", true)
	root.size = Vector2i(1280, 720)
	game = Arcade.instantiate()
	game.storage_dir = temp.get_current_dir()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	var options := game.get_node("%CabinetOptions")
	_check(Store.COACHES == FLEET and game.fleet.size() == FLEET.size(), "Six bus au garage")
	_check(options.power_collections() == {"all_rare": Vector2i(1, 3), "all_epic": Vector2i(0, 3)},
		"Seule la fusée est disponible au départ parmi les rares et les ULTRA")
	for i in FLEET.size():
		var id: String = FLEET[i]
		_check(game.fleet[i].id == id and game.garage.preview_coach == id, "Ordre des clés · " + id)
		_check(options.is_coach_unlocked(id) == (i < 4), "Disponibilité au départ · " + id)
		game.get_node("%Next").pressed.emit()
	_check(game.garage.preview_coach == "alpin", "Retour au premier bus")
	game.get_node("%Garage").pressed.emit()
	var fleet := game.get_node("%HomeFleet")
	_check(fleet.summary() == "4 bus disponibles sur 6" and not fleet._pager.visible, "Sélecteur solo sur une page")
	await _capture("solo")
	game.menu.close_panel()
	game._visit(2)
	var hangar: Control = game._hangar_menu
	_check(hangar.rack.hooks.size() == 6 and not hangar.rack.arrows[0].visible, "Six clés sur une page")
	for i in FLEET.size():
		hangar.rack.hooks[i].pressed.emit()
		_check(game._travel.building.coach.coach_id == FLEET[i], "Modèle du hangar · " + FLEET[i])
	_check(options.get_coach() == "nocturne" and "Alien" in hangar._hints.text, "Aperçu de la clé verrouillée")
	await _capture("hangar")
	game._visit(1)
	var workshop: Control = game._workshop
	workshop._open_station(workshop.Station.BOARD)
	await _objectives(workshop._objectives)
	workshop.leave_station()
	game._visit(0)
	_check(game.garage.unlock_coaches("nyc_taxi").size() == 1, "Une clé pour le taxi")
	_check(game.garage.unlock_coaches("alien").size() == 1, "Une clé pour l’Alien")
	_check(game.garage.unlock_coaches("mechanical_spider").is_empty(), "Aucune clé hors démo")
	_check(options.complete_quest("boss_snowplow") == Career.Award.POINT, "Victoire enregistrée en carrière")
	var saved := Store.new(temp.get_current_dir())
	_check(not saved.unlock_coach("belvedere") and not saved.set_value("coach", "bivouac"), "Aucun ancien bus")
	_check(saved.is_coach_unlocked("imperiale") and saved.is_coach_unlocked("lilas"), "Clés enregistrées")
	_check("snowflake" in saved.unlocked_powers and "alien" in saved.unlocked_powers
		and not saved.unlocked_powers.any(func(kind: String): return kind.begins_with("ultra_")),
		"Trois victoires individuelles donnent les rares et gardent les ULTRA verrouillés")
	for id in ["imperiale", "lilas"]:
		options.acknowledge_coach_reveal(id)
	game._open_coop()
	game.coop.select_mode("local_keyboard")
	var catalogue: Control = game.coop.menu._catalogue
	_check(catalogue._tiles.size() == 6 and not catalogue._page_number.visible, "Catalogue coop sur une page")
	var session: Node = game.coop.session
	for player in 2:
		session.select_coach(player, FLEET[4 + player])
		session.confirm_coach(player)
	await _capture("coop")
	for player in 2:
		session.set_ready(player, true)
	for player in 2:
		var spec: Dictionary = catalogue._tiles[4 + player].spec
		_check(spec.id == FLEET[4 + player] and session.race.players[player].coach_contact_size
			== Vector2(spec.width, spec.length), "Gabarit de " + spec.name)
	game.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	if not failed:
		print("Garage démo validé · 6 bus, 3 boss, %d objectifs" % Career.ids().size())
	quit(1 if failed else 0)


func _objectives(panel: Control) -> void:
	var bosses := CareerUI.boss_catalogue()
	_check(bosses.keys() == ["boss_nyc_taxi", "boss_snowplow", "boss_alien"], "Trois défis de boss")
	for i in Career.BOSSES.size():
		_check(bosses["boss_" + Career.BOSSES[i]][1] == "Tour %d" % (3 * (i + 1)), "Calendrier de carrière")
	var ids := {}
	for index in 2:
		if index > 0:
			panel.turn(1)
		await _capture("objectifs-%d" % (index + 1))
		for leaf in panel._leaves:
			for row: Dictionary in leaf.get_meta("rows"):
				if not row.has("id") and not row.has("hint"):
					continue
				var width := Pixel.font(600).get_string_size(row.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
				if row.has("id"):
					_check(not ids.has(row.id) and Career.valid_id(row.id), "Objectif unique · " + row.id)
					ids[row.id] = true
					width += 38
				if row.has("note"):
					width += Pixel.font(600).get_string_size(row.note, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
				_check(width <= row.get("width", 522), "Largeur du texte · " + row.title)
	_check(ids.has_all(Career.ids()) and ids.size() >= Career.max_points(), "Tous les objectifs et points de talent")
