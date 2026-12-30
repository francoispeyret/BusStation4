extends SceneTree
## Parcours des vues Jouer. Avec -- <dossier>, conserve les captures du rendu.

const Coop := preload("res://ui/coop_menu.gd")
const Session := preload("res://arcade/coop_session.gd")
const Fleet := preload("res://ui/home_fleet.gd")
const Pixel := preload("res://ui/pixel.gd")
const Models := preload("res://view/arcade_meshes.res")
const Backdrop := preload("res://assets/profiles/coast.webp")

var _failed := false
var _viewport := SubViewport.new()


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)


func _capture(label: String) -> void:
	await process_frame
	await process_frame
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().is_empty():
		return
	await RenderingServer.frame_post_draw
	var filename := OS.get_cmdline_user_args()[0].path_join(label + ".png")
	_check(_viewport.get_texture().get_image().save_png(filename) == OK, "Rendu de " + label)


func _run() -> void:
	_viewport.size = Vector2i(1280, 720)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	var road := TextureRect.new()
	road.texture = Backdrop
	road.z_index = -2
	road.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	road.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport.add_child(road)
	var guidance := preload("res://ui/guidance_button.gd").new()
	guidance.theme = preload("res://ui/menu_theme.tres")
	Pixel.install(guidance.theme)
	_viewport.add_child(guidance)
	guidance.size = Vector2(158, 70)
	_check(guidance.size == Vector2(158, 70), "Guidage reste aligné sur le sélecteur de bus.")
	guidance.free()
	var menu := Coop.new()
	_viewport.add_child(menu)
	menu.show_modes()
	await _capture("modes")
	_check(menu._mode_buttons[0].has_focus(), "Le clavier partagé a le focus par défaut.")
	menu.show_join()
	menu._join_page._set_keypad_open(true)
	for digit in ["1", "9", "2", ".", "1", "0", "Effacer"]:
		menu._join_page._press_address_key(digit)
	_check(menu._join_page._address.text == "192.1", "Le clavier manette compose et corrige une adresse.")
	await _capture("join")
	var fleet: Array = preload("res://ui/cabinet_store.gd").available_fleet(Models)
	var unlocked := fleet.slice(0, 4).map(func(entry): return entry.id)
	var pilots := [{"coach": fleet[0].id, "confirmed": true}, {"coach": fleet[1].id, "guidance": true}]
	menu.show_catalogue(Session.KEYBOARD, [0, 1], unlocked, pilots, [], "Lou")
	await _capture("keyboard")
	var catalogue := menu._catalogue
	var tiles := catalogue._tiles
	_check(tiles.size() == 6 and tiles.all(func(tile): return tile.visible), "Six bus sur une seule page.")
	catalogue._turn_page(-1)
	_check(tiles[0].visible and tiles[5].visible, "Aucune page cachée.")
	catalogue._move_cursor(0, Vector2i.RIGHT)
	_check(tiles[1].visible, "Le clavier rejoint la page du véhicule sélectionné.")
	menu.show_catalogue(Session.GAMEPADS, [0, 1], unlocked, pilots, [-1, -1], "Lou")
	menu.set_status("Connecte deux manettes pour lancer la course.")
	await _capture("pads")
	menu.show_catalogue(Session.HOST, [0], unlocked, pilots, [], "Lou")
	menu.set_host(PackedStringArray(["192.168.1.20"]), 45124)
	await _capture("host")
	_check(catalogue._player_panels[1]._waiting.is_visible_in_tree(), "Le salon affiche son adresse.")
	menu.show_catalogue(Session.JOIN, [1], unlocked, pilots, [], "Lou")
	await _capture("guest")
	_check(not catalogue._player_panels[1]._waiting.visible, "Le pilote remplace l’adresse une fois connecté.")
	for dimensions in [Vector2i(660, 384), Vector2i(660, 720), Vector2i(1600, 680)]:
		_viewport.size = dimensions
		await process_frame
		_check(Rect2(Vector2.ZERO, dimensions).encloses(catalogue.get_global_rect()),
			"Catalogue coop visible en %s" % dimensions)
	menu.free()
	_viewport.size = Vector2i(1280, 720)
	var area := Control.new()
	area.position = Vector2(54, 182)
	area.size = Vector2(1172, 500)
	_viewport.add_child(area)
	var buses := Fleet.new()
	area.add_child(buses)
	buses.prepare(fleet, 0, 1, func(id): return id in unlocked, func(_id): return "Bus verrouillé")
	buses.show()
	await _capture("fleet")
	buses._select(5)
	await _capture("locked")
	buses.free()
	var saves := preload("res://ui/run_saves.gd").new()
	var scroll := ScrollContainer.new()
	var inset := MarginContainer.new()
	var rows := VBoxContainer.new()
	var notice := Label.new()
	scroll.name = "Scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inset.name = "Inset"
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.name = "Rows"
	notice.name = "Notice"
	saves.add_child(scroll)
	saves.add_child(notice)
	scroll.add_child(inset)
	inset.add_child(rows)
	saves.size = area.size
	area.add_child(saves)
	saves.show()
	var entries := []
	var preview := Backdrop.get_image()
	preview.resize(384, 216)
	for i in 3:
		entries.append({"time": 438, "seed": 7435, "score": 19340, "distance": 8670.0, "lap": 9,
			"coach": fleet[i].name, "difficulty": 10, "date": "24/12/2026 · 18:20:00",
			"preview": preview, "id": str(i)})
	var first: Button = saves.prepare(entries, false)
	first.grab_focus()
	await _capture("saves")
	_check("8,67 km" in first.accessibility_name and saves._distance(531) == "531 m", "Unités des sauvegardes.")
	for row in entries:
		row.players = [{"coach": "L’Alpin", "score": 19340, "distance": 8670.0},
			{"coach": "Combi Lagon", "score": 17240, "distance": 8620.0}]
		row.mode = Session.KEYBOARD
	saves.prepare(entries, true).grab_focus()
	await _capture("saves-coop")
	_viewport.free()
	if not _failed:
		print("Vues Jouer vérifiées, choix des bus, catalogue coop, réseau local et sauvegardes.")
	quit(1 if _failed else 0)
