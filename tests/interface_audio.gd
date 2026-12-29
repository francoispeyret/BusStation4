extends SceneTree
## Parcours des commandes sonores et des notifications sur un profil éphémère.

const Arcade := preload("res://arcade.tscn")
const Store := preload("res://ui/cabinet_store.gd")
const InterfaceAudio := preload("res://ui/arcade/interface_audio.gd")
var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(value: bool, message: String) -> void:
	if not value:
		_failed = true
		push_error(message)


func _test_bank(audio: InterfaceAudio) -> void:
	_check(audio._controls.bus == &"SoundEffects" and audio._award.bus == &"SoundEffects",
		"Les menus et les objectifs suivent le réglage des effets sonores.")
	for name: String in InterfaceAudio.PRIORITY.keys() + ["quest_talent", "quest_bonus"]:
		var sample: AudioStreamWAV = audio._bank[name]
		var pcm := sample.data
		var peak := 0
		var side := 0
		var center := 0
		for i in range(0, pcm.size(), 4):
			var left := pcm.decode_s16(i)
			var right := pcm.decode_s16(i + 2)
			peak = maxi(peak, maxi(absi(left), absi(right)))
			side += absi(left - right)
			center += absi(left + right)
		_check(sample.stereo and sample.format == AudioStreamWAV.FORMAT_16_BITS
			and sample.get_length() < 0.8 and peak > 500 and peak < 12000
			and side > center * 0.04 and side < center,
			"Stéréo, réserve de volume et compatibilité mono de " + name)


func _test() -> void:
	var temp := DirAccess.create_temp("bs4-interface-audio-")
	var store := Store.new(temp.get_current_dir())
	store.set_value("fullscreen", false)
	var game = Arcade.instantiate()
	game.storage_dir = temp.get_current_dir()
	root.add_child(game)
	game.set_physics_process(false)
	var audio: InterfaceAudio = game._interface_audio
	var notice = game.get_node("%HUD/QuestNotice")
	var announcements: Array[bool] = []
	notice.appeared.connect(func(talent: bool): announcements.append(talent))
	_test_bank(audio)
	await process_frame
	_check(not audio._controls.playing, "Le focus programmatique du démarrage reste silencieux.")
	var pad := InputEventJoypadButton.new()
	pad.device = 3
	pad.pressed = true
	pad.button_index = JOY_BUTTON_DPAD_DOWN
	game.get_node("%Primary").grab_focus()
	root.push_input(pad, true)
	_check(audio._pending == "ui_focus", "Déplacement du focus à la manette.")
	pad.pressed = false
	root.push_input(pad, true)
	await process_frame
	var button: Button = game.get_node("%Next")
	audio._input(InputEventMouseMotion.new())
	button.mouse_entered.emit()
	_check(audio._pending == "ui_focus", "Le survol joue une touche discrète.")
	button.pressed.emit()
	_check(audio._pending == "ui_right", "Le défilement l’emporte sur le survol au même instant.")
	await process_frame
	_check(audio._controls.playing and audio._pending.is_empty(), "Le lecteur du menu fonctionne avant la course.")
	game.get_node("%Previous").pressed.emit()
	_check(audio._pending == "ui_left", "Le sens de parcours des bus reste audible.")
	await process_frame
	game.get_node("%Settings").pressed.emit()
	_check(audio._pending == "ui_tab", "Le panneau des réglages s’ouvre.")
	await process_frame
	var settings := game.get_node("%CabinetOptions") as Control
	var tabs: TabContainer = settings.get_node("%SettingsTabs")
	var slider: Slider = settings.get_node("%EffectsVolume")
	tabs.current_tab = 1
	_check(audio._pending == "ui_tab", "Changement d’onglet.")
	await process_frame
	slider.value = 0
	_check(audio._pending == "ui_slider" and audio._muted(), "Les effets respectent le curseur à zéro.")
	await process_frame
	slider.value = 94
	_check(not audio._muted(), "Le curseur peut réactiver les sons.")
	await process_frame
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	escape.pressed = false
	root.push_input(escape, true)
	_check(audio._pending == "ui_back", "Le retour a une attaque distincte.")
	await process_frame
	game.get_node("%Primary").pressed.emit()
	_check(audio._pending == "ui_confirm", "Validation du départ.")
	await process_frame
	notice.push("10 tickets ramassés", true)
	notice.push("Défi bonus", false)
	_check(announcements.is_empty(), "Aucun effet avant la présentation réelle.")
	notice.advance(0.01, false, 0)
	_check(audio._award.stream == audio._bank.quest_talent and audio._award.playing,
		"L’obtention d’un point de talent déclenche la première notification.")
	game._pause()
	_check(audio._pending == "ui_pause" and audio._award.stream_paused and not audio._controls.stream_paused,
		"En pause la file des objectifs est figée, les menus restent sonores.")
	await process_frame
	game.get_node("%Primary").pressed.emit()
	_check(audio._pending == "ui_resume" and not audio._award.stream_paused,
		"Une seule attaque à la reprise du jeu.")
	notice.advance(notice.DURATION, true, 0)
	_check(audio._award.stream == audio._bank.quest_bonus and announcements == [true, false],
		"Le défi bonus attend sa place et la reprise ne répète pas la première notification.")
	notice.clear_all()
	_check(not audio._award.playing, "L’effacement de la file coupe les anciennes notifications.")
	game.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	if not _failed:
		print("Interface stéréo, navigation, pause et notifications d’objectifs vérifiées.")
	quit(1 if _failed else 0)
