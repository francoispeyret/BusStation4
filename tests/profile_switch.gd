extends SceneTree
## Deux joueurs se partagent la même scène, sans redémarrage du jeu.

const Profiles := preload("res://ui/player_profiles.gd")
const Reflection := preload("res://ui/cockpit/reflection.gd")
const Store := preload("res://ui/cabinet_store.gd")
const RunStore := preload("res://ui/run_store.gd")

var failed := false
var game
var picker: Control


func _initialize() -> void:
	_exercise.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("ÉCHEC — " + message)


func _key(code: Key, shift := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.shift_pressed = shift
		event.pressed = down
		root.push_input(event, true)


func _tap(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _check_mirror(player_name: String, avatar: int) -> void:
	var mirror: Button = game.get_node("%Cockpit/Mirror")
	var glass: ShaderMaterial = game.get_node("%Cockpit")._parts.Glass.material_override
	var expected := Reflection.material(avatar)
	_check(mirror.is_visible_in_tree() and player_name in mirror.tooltip_text
		and not game.get_node("%ProfileMenu").is_visible_in_tree()
		and glass.shader == expected.shader and glass.get_shader_parameter("crop") == expected.get_shader_parameter("crop"),
		"Le rétroviseur cadre les yeux de " + player_name)


func _sign_out() -> void:
	game.get_node("%Primary").grab_focus()
	_tap(JOY_BUTTON_DPAD_UP)
	_tap(JOY_BUTTON_DPAD_UP)
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(game.get_node("%Cockpit/Mirror").has_focus(), "La croix rejoint le rétroviseur depuis le pare-soleil")
	_tap(JOY_BUTTON_A)
	await process_frame
	_check(game.active_slot == -1 and picker.is_visible_in_tree()
		and not game.get_node("%ProfileMenu").get_popup().visible,
		"Une validation du rétroviseur revient au choix des profils")


func _sign_out_during_reveal(menu: MenuButton) -> void:
	_check(menu.is_visible_in_tree() and not game.get_node("%Cockpit").is_visible_in_tree(),
		"La présentation du bus conserve le menu du profil")
	menu.grab_focus()
	_tap(JOY_BUTTON_A)
	await process_frame
	var popup := menu.get_popup()
	_check(popup.visible and popup.item_count == 1 and popup.get_item_text(0) == "Se déconnecter",
		"L’avatar propose uniquement de se déconnecter")
	_tap(JOY_BUTTON_A)
	await process_frame


func _create(slot: int, player_name: String, avatar: int) -> void:
	picker.get_node("%Slots").get_child(slot).pressed.emit()
	var field: LineEdit = picker.get_node("%PlayerName")
	_check(field.is_visible_in_tree() and picker._folder.is_visible_in_tree()
		and picker._folder._sheet.name == &"RankingSheet", "Le choix d’un emplacement libre déplie la fiche du profil")
	field.text = player_name
	var portrait: Button = picker.get_node("%Avatars").get_child(avatar)
	portrait.button_pressed = true
	picker.get_node("%Create").pressed.emit()
	_check(game.screen == game.Screen.HOME and game.active_slot == slot
		and game.profiles.get_profile(slot) == {"name": player_name, "avatar": avatar},
		"Connexion de " + player_name + " avec son avatar")


func _exercise() -> void:
	var temp := DirAccess.create_temp("bs4-profile-switch-")
	var store := Store.new(temp.get_current_dir())
	store.set_value("sound", false)
	store.set_value("fullscreen", false)
	store.set_value("reduced_motion", true)
	game = preload("res://arcade.tscn").instantiate()
	game.storage_dir = temp.get_current_dir()
	game.profiles = Profiles.new(game.storage_dir)
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	picker = game.get_node("%ProfilePicker")
	var slots := picker.get_node("%Slots")
	var menu: MenuButton = game.get_node("%ProfileMenu")
	var profile = game.get_node("%CabinetOptions")
	var badge: Label = game.get_node("%TalentBadge")
	var workshop: Control = game._workshop
	_key(KEY_P)
	_key(KEY_O, true)
	_check(game.screen == game.Screen.PROFILES and game.active_slot == -1 and picker.is_visible_in_tree()
		and not game.get_node("%Menu").visible and not game.has_node("%DebugPanel"),
		"Les raccourcis du jeu sont inactifs avant la connexion")
	_check(slots.get_child_count() == 3 and picker.get_node("%Avatars").get_child_count() == 12,
		"Trois emplacements et douze avatars")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_tap(JOY_BUTTON_A)
	await process_frame
	for step in [JOY_BUTTON_A, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_A]:
		_tap(step)
	_check(picker.get_node("%PlayerName").text == "BA" and picker.get_node("%Avatars").get_child(2).has_focus(),
		"La manette compose le nom et rejoint le portrait proposé")
	_key(KEY_ESCAPE)
	_check(slots.is_visible_in_tree() and game.profiles.get_profile(2).is_empty(), "Échap annule la création")

	# Commencer hors du répertoire historique permet de détecter une écriture à la racine.
	_create(1, "Lia", 5)
	_check_mirror("Lia", 5)
	await process_frame
	game.get_node("%Coop").pressed.emit()
	await process_frame
	var lobby = game.coop.menu
	var cabin = game.get_node("%Cockpit")
	_check(lobby.is_visible_in_tree() and lobby.on_paper and cabin.is_visible_in_tree()
		and cabin._parts.RankingSheet.visible and cabin._document == lobby
		and not menu.is_visible_in_tree() and not game.get_node("%More").is_visible_in_tree(),
		"La feuille du salon coop occupe le pare-soleil sans afficher les boutons de l’accueil")
	_check(lobby.oversampling_with_scale == CanvasItem.OVERSAMPLING_WITH_SCALE_DISABLED
		and lobby._content.oversampling_with_scale != CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED,
		"Le salon coop hérite de la résolution de la feuille pendant son ouverture")
	_check(lobby._mode_buttons[0].has_focus(), "Le clavier partagé est sélectionné à l’ouverture du salon")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(lobby._mode_buttons[2].has_focus(), "La croix rejoint les modes réseau sur la même feuille")
	_tap(JOY_BUTTON_DPAD_LEFT)
	_check(lobby._mode_buttons[0].has_focus(), "La croix revient aux modes sur le même écran")
	game.coop.select_mode(game.coop.session.KEYBOARD)
	_check(lobby._catalogue._profile_name == "Lia" and "Lia" in lobby._catalogue._player_panels[0]._picker.text,
		"Le salon coop garde le nom du pilote local")
	game.coop.back()
	game.coop.back()
	_check_mirror("Lia", 5)
	var guidance: Button = game.get_node("%Guidance")
	guidance.button_pressed = true
	var style := Vector3i(16, 2, 4)
	profile.set_coach_style("lagon", style)
	game.get_node("%Next").pressed.emit()
	_check(cabin._preview._style == style, "Le tableau de bord montre le Combi de Lia")
	game.get_node("%Garage").pressed.emit()
	_check(game.get_node("%HomeFleet/Grid/Bus1/Preview")._style == style
		and game.get_node("%HomeFleet/Grid/Bus0/Preview")._style == Vector3i.ZERO,
		"Chaque miniature du catalogue utilise les pièces du bon bus")
	game.menu.close_panel()
	profile.unlock_coach(Store.TAXI_REWARD_COACH)
	profile.acknowledge_coach_reveal(Store.TAXI_REWARD_COACH)
	profile.complete_quest("tickets_2")
	profile.complete_quest("giant")
	_check(profile.buy_talent("capacity") and profile.save_score("LIA", 4242, 42.0), "Achat et record de Lia")
	game.get_node("%Primary").pressed.emit()
	_check(game.run.guidance_enabled and not guidance.is_visible_in_tree(),
		"Le guidage reste actif au départ après un changement de bus")
	game._pause()
	await game._save_run()
	var saves := RunStore.new(game.profiles.directory(1)).list_runs()
	_check(saves.size() == 1 and not menu.is_visible_in_tree(), "Sauvegarde dans le profil, avatar masqué en pause")
	game._home()
	await _sign_out()
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_tap(JOY_BUTTON_DPAD_UP)
	_tap(JOY_BUTTON_A)
	await process_frame
	var field: LineEdit = picker.get_node("%PlayerName")
	var avatar: Button = picker.get_node("%Avatars").get_child(11)
	_check(field.is_visible_in_tree() and field.text == "Lia" and picker.get_node("%Avatars").get_child(5).button_pressed,
		"Le crayon ouvre la fiche de Lia à la manette")
	_tap(JOY_BUTTON_A)
	_check(field.text == "Lia", "L’édition à la manette préserve le nom existant")
	_tap(JOY_BUTTON_DPAD_UP)
	_tap(JOY_BUTTON_A)
	for step in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_A]:
		_tap(step)
	_check(avatar.button_pressed and picker.get_node("%Preview").portrait == avatar.icon,
		"Le dernier avatar est accessible à la manette")
	_tap(JOY_BUTTON_DPAD_DOWN)
	_tap(JOY_BUTTON_A)
	_check(game.active_slot == -1 and slots.get_child(1).has_focus()
		and game.profiles.get_profile(1) == {"name": "Mia", "avatar": 11},
		"Modifier une fiche conserve la sélection sans connecter le joueur")
	_create(0, "Noé", 2)
	_check_mirror("Noé", 2)
	_check(profile.coach_styles.is_empty() and cabin._preview._style == Vector3i.ZERO,
		"Le nouveau pilote retrouve les bus d’origine")
	_check(not guidance.button_pressed and not game.run.guidance_enabled,
		"Le guidage de Lia ne s’applique pas au nouveau profil")
	_check(game.garage.preview_coach == "alpin" and not profile.is_coach_unlocked(Store.TAXI_REWARD_COACH)
		and profile.completed_quests.is_empty() and profile.talent_ranks.is_empty()
		and profile.talent_points == 0 and not badge.visible, "Noé commence avec un garage vierge")
	game.get_node("%WorkshopButton").pressed.emit()
	_check(workshop.visible and workshop._points.text == "0 points disponibles"
		and workshop.profile.completed_quests.is_empty(), "Le garage affiche la carrière de Noé")
	workshop.exit_arrow.pressed.emit()
	game.get_node("%Cockpit/Ranking").pressed.emit()
	game.get_node("%Cockpit/Visor/Details").pressed.emit()
	var ranking: Tree = profile.get_node("%Ranking")
	_check(ranking.is_visible_in_tree() and ranking.get_root().get_child(0).get_text(1) == "LIA"
		and not profile.has_node("%ShareScores") and not profile.has_node("%RefreshWorld"),
		"Noé voit le record local de Lia, sans commande de partage en ligne")
	game.menu.close_panel()
	profile.save_score("NOE", 9876, 98.0)
	game.get_node("%LoadRun").pressed.emit()
	_check(game.get_node("%RunSaves/Notice").is_visible_in_tree(), "Aucune sauvegarde de Lia chez Noé")
	if saves.size() == 1:
		game._load_run(saves[0].id)
		_check(game.screen == game.Screen.HOME, "Même avec son identifiant, la course de Lia reste inaccessible")
	game.menu.close_panel()

	# Interrompre la révélation d’un bus ne la valide pas pour l’autre pilote.
	profile.unlock_coach(Store.ALIEN_REWARD_COACH)
	game._home()
	_check(game.garage.revealing, "Le nouveau bus de Noé est présenté")
	_check(game.get_node("%LoadRun").disabled and game.get_node("%LoadCoopRun").disabled,
		"Les deux chargements attendent la fin de la présentation")
	await _sign_out_during_reveal(menu)
	slots.get_child(1).pressed.emit()
	_check_mirror("Mia", 11)
	_check(game.menu.profile.name == "Mia" and menu.text.is_empty() and menu.icon == avatar.icon,
		"Le profil modifié garde son nom et affiche seulement son avatar")
	_check(guidance.button_pressed, "Le profil retrouve son guidage")
	_check(cabin._preview._style == style and game.get_node("%Road")._stage._style == style,
		"Le profil retrouve sa livrée sur le tableau de bord et sur la route")
	guidance.button_pressed = false
	_check(game.active_slot == 1 and game.garage.preview_coach == "lagon" and profile.is_coach_unlocked(Store.TAXI_REWARD_COACH)
		and not game.garage.revealing and not profile.is_coach_unlocked(Store.ALIEN_REWARD_COACH)
		and profile.completed_quests == {"tickets_2": true, "giant": true} and profile.talent_ranks == {"capacity": 1}
		and badge.visible and badge.text == "1", "Le bus, les objectifs et les talents suivent le profil modifié")
	game.get_node("%WorkshopButton").pressed.emit()
	_check(not menu.is_visible_in_tree() and game.menu.profile.name == "Mia" and menu.text.is_empty() and menu.icon == avatar.icon,
		"Le garage conserve le profil de Mia sans afficher son avatar")
	_check(workshop.visible and workshop._points.text == "1 point disponible"
		and workshop.profile.completed_quests.size() == 2, "Le même garage retrouve la carrière de Mia")
	workshop.exit_arrow.pressed.emit()
	game.get_node("%Cockpit/Ranking").pressed.emit()
	game.get_node("%Cockpit/Visor/Details").pressed.emit()
	_check(ranking.is_visible_in_tree() and ranking.get_root().get_child_count() == 2
		and ranking.get_root().get_child(0).get_text(1) == "NOE"
		and ranking.get_root().get_child(1).get_text(1) == "LIA", "Les résultats des deux profils sont classés ensemble")
	game.menu.close_panel()
	game.get_node("%LoadRun").pressed.emit()
	var rows: VBoxContainer = game.get_node("%RunSaves").rows
	if rows.get_child_count() == 1:
		rows.get_child(0).pressed.emit()
	_check(game.screen == game.Screen.PAUSED and game._race_coach == "lagon", "Reprise après modification du profil")
	_check(game.get_node("%Road")._stage._style == style, "La course sauvegardée retrouve les pièces du pilote")
	_check(game.run.guidance_enabled, "La reprise respecte le guidage de la course sauvegardée")
	game._home()
	_check(not guidance.button_pressed, "La reprise n’a pas remplacé le choix du profil")
	await _sign_out()
	slots.get_child(0).pressed.emit()
	_check(game.active_slot == 0 and game.garage.revealing and game.garage.preview_coach == Store.ALIEN_REWARD_COACH,
		"La présentation du Tramway des Lilas reprend au retour de Noé")
	game.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	if not failed:
		print("Profils vérifiés, création, déconnexion, changement, garage, scores et reprise.")
	quit(1 if failed else 0)
