extends Node
## Le salon appartient à l’hôte. Les deux machines rejouent les mêmes pas de Run.

signal lobby_changed
signal status_changed(text: String)
signal race_started
signal race_advanced(delta: float)
signal race_paused(paused: bool)
signal race_finished
signal ultra_started(kinds: Array[String])
signal ultra_ended
signal session_lost(text: String)

const CoopRun := preload("res://arcade/coop_run.gd")
const PowerUnlocks := preload("res://arcade/power_unlocks.gd")
const Lan := preload("res://arcade/coop_lan.gd")
const Shortcuts := preload("res://ui/spell_shortcuts.gd")
const SPELL_ACTIONS := ["swap", "direct1", "direct2", "direct3"]
const CoopInput := preload("res://ui/coop_driver_input.gd")
const Store := preload("res://ui/cabinet_store.gd")
const MODELS := preload("res://view/arcade_meshes.res")

const KEYBOARD := "local_keyboard"
const GAMEPADS := "local_gamepads"
const HOST := "lan_host"
const JOIN := "lan_join"
const MAX_QUEUED_MESSAGES := 180

var mode := ""
var players: Array[Dictionary] = []
var unlocked: Array[String] = []
var talent_ranks := {}
var unlocked_powers: Array[String] = []
var race: CoopRun
var paused := false
var finished := false
var cinematic := true
var ultra_enabled := false
var _after_ultra := Callable()
var _showing_ultra := false
var lan := Lan.new()

var _remote_input := Vector4.ZERO
var _remote_spell_presses := CoopInput.SpellPresses.new()
var _remote_dodge := 0
var _last_sent_input := Vector4.ZERO
var _incoming: Array[Dictionary] = []
var _pads_available := false


func _ready() -> void:
	add_child(lan)
	lan.peer_ready.connect(_on_peer_ready)
	lan.peer_lost.connect(_on_peer_lost)
	lan.message_received.connect(_on_message)


func open(selected_mode: String, host_catalogue: Array[String], powers: Array[String] = [], ranks := {}) -> void:
	close()
	mode = selected_mode
	if mode == JOIN:
		return
	unlocked = host_catalogue.duplicate()
	unlocked_powers = powers.duplicate()
	talent_ranks = ranks.duplicate()
	_reset_players()
	if mode == HOST:
		var result := lan.host()
		if result != OK:
			status_changed.emit("Impossible d’héberger la partie · %s" % error_string(result))
			return
	lobby_changed.emit()
	if mode == HOST:
		_show_host_address()


func join(address: String) -> void:
	if mode != JOIN:
		return
	var result := lan.join(address)
	if result == OK:
		status_changed.emit("Connexion à %s…" % address)
	else:
		status_changed.emit("Connexion impossible · %s" % error_string(result))


func close() -> void:
	lan.close()
	mode = ""
	players.clear()
	unlocked.clear()
	unlocked_powers.clear()
	talent_ranks.clear()
	_clear_race()


func can_save() -> bool:
	return mode in [KEYBOARD, GAMEPADS] and paused and not finished and race != null and not race.is_finished()


func restore_local(selected_mode: String, catalogue: Array[String], coaches: Array[String], saved_race: CoopRun) -> void:
	close()
	mode = selected_mode
	unlocked = catalogue.duplicate()
	for index in coaches.size():
		players.append({"coach": coaches[index], "confirmed": true, "ready": true,
			"guidance": saved_race.players[index].guidance_enabled})
	race = saved_race
	paused = true


func local_players() -> Array:
	if mode == HOST:
		return [0]
	if mode == JOIN:
		return [1]
	return [0, 1]


func set_pads_available(available: bool) -> void:
	_pads_available = available
	if mode == GAMEPADS and not available:
		for player in players:
			player.ready = false
		lobby_changed.emit()


func select_coach(player: int, id: String) -> void:
	_submit_lobby({"type": "select", "id": id}, player)


func confirm_coach(player: int) -> void:
	_submit_lobby({"type": "confirm"}, player)


func set_guidance(player: int, enabled: bool) -> void:
	_submit_lobby({"type": "guidance", "enabled": enabled}, player)


func set_ready(player: int, ready: bool) -> void:
	_submit_lobby({"type": "ready", "ready": ready}, player)


func request_action(action: String, player := -1) -> void:
	if player == -1:
		player = local_players()[0]
	if player not in local_players():
		return
	if mode == JOIN:
		lan.send({"type": "action", "action": action})
	else:
		_apply_and_relay_action(action, player)


func tick(delta: float, input: Array[Vector4], spell_presses := 0, dodges := Vector2i.ZERO) -> void:
	if race == null:
		return
	if mode == JOIN:
		var spell_requested := (spell_presses & 2) != 0
		if not _showing_ultra and not paused and not finished and (input[1] != _last_sent_input or input[1].w > 0.0
				or spell_requested or dodges.y != 0):
			lan.send({"type": "input", "input": _encode_input(input[1]), "spell": spell_requested,
				"dodge": dodges.y})
			_last_sent_input = input[1]
		_advance_client()
		return
	if paused or finished or _after_ultra.is_valid():
		return
	if mode == HOST:
		input[1] = _remote_input
		_remote_input.w = 0.0
		spell_presses &= 1
		if _remote_spell_presses.consume():
			input[1].y = float(_remote_spell_presses.brake)
			spell_presses |= 2
		dodges.y = _remote_dodge
		_remote_dodge = 0
	if ultra_enabled and spell_presses:
		var kinds: Array[String] = []
		for i in 2:
			if spell_presses & (1 << i):
				var kind := race.players[i].spells.pending_ultra(0, input[i].y > 0.0)
				if not kind.is_empty() and not kinds.has(kind):
					kinds.append(kind)
		if not kinds.is_empty():
			_begin_ultra(kinds, _relay_frame.bind(delta, input.duplicate(), spell_presses, dodges))
			return
	_relay_frame(delta, input, spell_presses, dodges)


# L’hôte garde la trame complète, y compris les commandes simultanées de J2.
# Le client attend cette trame pour appliquer les pouvoirs, quelle que soit
# sa cadence de rendu ou sa préférence locale d’animations réduites.
func _begin_ultra(kinds: Array[String], command: Callable) -> void:
	if mode == HOST and not lan.send({"type": "ultra", "kinds": kinds}):
		return
	_after_ultra = command
	_remote_input = Vector4.ZERO
	_remote_dodge = 0
	ultra_started.emit(kinds)


func finish_ultra() -> void:
	var command := _after_ultra
	_after_ultra = Callable()
	if command.is_valid():
		command.call()


func _relay_frame(delta: float, input: Array[Vector4], spell_presses: int, dodges: Vector2i) -> void:
	if mode == HOST:
		if not lan.send({"type": "frame", "p1": _encode_input(input[0]), "p2": _encode_input(input[1]),
				"spells": spell_presses, "dodge1": dodges.x, "dodge2": dodges.y}):
			return
		delta = _network_step()
	_advance_race(delta, input, spell_presses, dodges)


func _clear_race() -> void:
	_showing_ultra = false
	_after_ultra = Callable()
	race = null
	paused = false
	finished = false
	_incoming.clear()
	_remote_input = Vector4.ZERO
	_remote_spell_presses.clear()
	_remote_dodge = 0
	_last_sent_input = Vector4.ZERO


func _reset_players() -> void:
	players.clear()
	for index in 2:
		players.append({"coach": unlocked[index] if index < unlocked.size() else "",
			"confirmed": false, "ready": false, "guidance": false})


func _submit_lobby(message: Dictionary, player: int) -> void:
	if race != null or player not in local_players():
		return
	if mode == JOIN:
		lan.send(message)
	else:
		_apply_lobby(message, player)


func _apply_lobby(message: Dictionary, player: int) -> void:
	if players.size() != 2 or race != null:
		return
	var current := players[player]
	var partner := players[1 - player]
	match message.get("type"):
		"select":
			var id: Variant = message.get("id")
			if id not in unlocked or (partner.confirmed and id == partner.coach):
				return
			current.coach = id
			current.confirmed = false
			current.ready = false
		"confirm":
			if current.coach not in unlocked or (partner.confirmed and current.coach == partner.coach):
				return
			current.confirmed = true
		"guidance":
			if not message.get("enabled") is bool:
				return
			current.guidance = message.enabled
		"ready":
			var value: Variant = message.get("ready")
			if not current.confirmed or not value is bool or (mode == GAMEPADS and not _pads_available):
				return
			current.ready = value
		_:
			return
	_publish_lobby()
	if players[0].ready and players[1].ready and (mode != HOST or lan.connected()):
		var seed := randi()
		if mode == HOST and not lan.send({"type": "start", "seed": seed, "cinematic": cinematic,
				"powers": unlocked_powers, "talents": talent_ranks}):
			return
		_start_race(seed, cinematic)


func _publish_lobby() -> void:
	if mode == HOST:
		lan.send({"type": "lobby", "players": players, "unlocked": unlocked})
	lobby_changed.emit()


func _start_race(seed: int, play_intro: bool) -> void:
	_clear_race()
	race = CoopRun.new()
	race.start(seed, play_intro, unlocked_powers, talent_ranks)
	for player in players.size():
		if not play_intro:
			race.players[player].cinematics.resume_driving()
		race.players[player].guidance_enabled = players[player].guidance
		for model: Dictionary in MODELS.get_meta("fleet"):
			if players[player].coach == model.id:
				race.players[player].coach_contact_size = Vector2(model.width, model.length)
				break
	status_changed.emit("")
	race_started.emit()


func _advance_race(delta: float, input: Array[Vector4], spell_presses: int, dodges: Vector2i) -> void:
	race.step(delta, input, spell_presses, dodges)
	race_advanced.emit(delta)
	if race.is_finished():
		finished = true
		race_finished.emit()


func _apply_and_relay_action(action: String, player: int) -> void:
	if not _can_apply_action(action, player):
		return
	if ultra_enabled and action.begins_with("direct") and race.players[player].talent_ranks.get("direct", 0):
		var kind := race.players[player].spells.pending_ultra(int(action.right(1)) - 1)
		if not kind.is_empty():
			_begin_ultra([kind], _relay_action.bind(action, player))
			return
	_relay_action(action, player)


func _relay_action(action: String, player: int) -> void:
	if mode == HOST and not lan.send({"type": "race_action", "action": action, "player": player}):
		return
	_apply_race_action(action, player)


func _can_apply_action(action: String, player: int) -> bool:
	if race == null:
		return false
	if _after_ultra.is_valid() and action != "pause":
		return false
	if action in SPELL_ACTIONS:
		var pilot := race.players[player]
		return not paused and not finished and pilot.phase == "driving" and not pilot.finished
	match action:
		"pause": return not paused and not finished
		"resume", "end": return paused and not finished
		"dialogue": return not paused and not finished and race.players[player].phase == "boss_dialogue"
		"reselect": return finished
	return false


func _apply_race_action(action: String, pilot: int) -> void:
	if action in SPELL_ACTIONS:
		Shortcuts.apply_command(action, race.players[pilot])
		return
	match action:
		"pause":
			_after_ultra = Callable()
			race.release_controls()
			_remote_input = Vector4.ZERO
			_remote_spell_presses.clear()
			_remote_dodge = 0
			_last_sent_input = Vector4.ZERO
			paused = true
			race_paused.emit(true)
		"resume":
			paused = false
			race_paused.emit(false)
		"end":
			race.end_run()
			paused = false
			race_paused.emit(false)
		"dialogue":
			race.continue_boss_dialogue()
		"reselect":
			var queued := _incoming.duplicate()
			_clear_race()
			_incoming.assign(queued)
			for player in players:
				player.confirmed = false
				player.ready = false
			_publish_lobby()


func _advance_client() -> void:
	# La file est ordonnée par le transport. Rattraper un retard sans perdre de pas.
	var frames := 0
	while not _incoming.is_empty() and frames < 5:
		var message: Dictionary = _incoming.pop_front()
		if message.type == "ultra":
			_showing_ultra = true
			_last_sent_input = Vector4.ZERO
			ultra_started.emit(message.kinds)
			continue
		if _showing_ultra:
			_showing_ultra = false
			ultra_ended.emit()
		if message.type == "race_action":
			_apply_race_action(message.action, int(message.player))
		elif message.type == "lobby":
			_receive_lobby(message)
		elif race != null and not paused and not finished:
			var input: Array[Vector4] = [message.p1, message.p2]
			_advance_race(_network_step(), input, message.spells, message.dodges)
			frames += 1


func _on_peer_ready() -> void:
	if mode == HOST:
		_publish_lobby()
		status_changed.emit("Joueur 2 connecté")
	elif mode == JOIN:
		status_changed.emit("Connecté · réception du catalogue…")


func _show_host_address() -> void:
	var addresses := Lan.local_addresses()
	var address := "l’adresse IP de cet ordinateur" if addresses.is_empty() else " / ".join(addresses)
	status_changed.emit("En attente du joueur 2 · %s · port %d" % [address, lan.listening_port()])


func _on_peer_lost(reason: String) -> void:
	_clear_race()
	if mode == HOST:
		_reset_players()
		lobby_changed.emit()
		_show_host_address()
	elif mode == JOIN:
		players.clear()
		unlocked.clear()
		session_lost.emit(reason)


func _on_message(message: Dictionary) -> void:
	if mode == HOST:
		match message.get("type"):
			"select", "confirm", "guidance", "ready":
				_apply_lobby(message, 1)
			"input":
				var input := _decode_input(message.get("input"))
				var spell_requested: Variant = message.get("spell")
				var dodge: Variant = message.get("dodge")
				if input.is_finite() and spell_requested is bool and _valid_dodge(dodge) \
						and race != null and not paused and not finished and not _after_ultra.is_valid():
					var stop := clampf(maxf(input.w, _remote_input.w), 0.0, 1.0)
					_remote_input = Vector4(clampf(input.x, -1.0, 1.0), clampf(input.y, 0.0, 1.0),
						clampf(input.z, -1.0, 1.0), stop)
					if spell_requested:
						_remote_spell_presses.record(input.y > 0.0)
					if dodge != 0:
						_remote_dodge = int(dodge)
			"action":
				var action: Variant = message.get("action")
				if action is String:
					_apply_and_relay_action(action, 1)
	elif mode == JOIN:
		match message.get("type"):
			"lobby":
				if race == null:
					_receive_lobby(message)
				else:
					_incoming.append(message)
			"start":
				var world_seed: Variant = message.get("seed")
				if (race == null and players.size() == 2 and players[0].ready and players[1].ready
						and _valid_uint32(world_seed) and message.get("cinematic") is bool
						and PowerUnlocks.valid_list(message.get("powers")) and _receive_talents(message.get("talents"))):
					unlocked_powers.assign(message.powers)
					_start_race(int(world_seed), message.cinematic)
			"frame", "race_action", "ultra":
				_receive_race_message(message)


func _receive_talents(raw: Variant) -> bool:
	if not raw is Dictionary:
		return false
	var ranks := {}
	for id in raw:
		# JSON transporte les rangs sous forme de nombres flottants.
		if not _valid_uint32(raw[id]):
			return false
		ranks[id] = int(raw[id])
	if not CoopRun.Run.Talents.valid_ranks(ranks):
		return false
	talent_ranks = ranks
	return true


func _receive_lobby(message: Dictionary) -> void:
	var incoming_players: Variant = message.get("players")
	var incoming_coaches: Variant = message.get("unlocked")
	if race != null or not incoming_players is Array or incoming_players.size() != 2 or not incoming_coaches is Array:
		return
	var available: Array[String] = []
	for id: Variant in incoming_coaches:
		if not id is String or not Store.COACHES.has(id) or available.has(id):
			return
		available.append(id)
	var lineup: Array[Dictionary] = []
	for player: Variant in incoming_players:
		if (not player is Dictionary or player.get("coach") not in available
				or not player.get("confirmed") is bool or not player.get("ready") is bool
				or not player.get("guidance") is bool):
			return
		if player.ready and not player.confirmed:
			return
		lineup.append(player)
	if lineup[0].confirmed and lineup[1].confirmed and lineup[0].coach == lineup[1].coach:
		return
	unlocked = available
	players = lineup
	lobby_changed.emit()


func _receive_race_message(message: Dictionary) -> void:
	if race == null:
		return
	if message.type == "ultra":
		var kinds: Variant = message.get("kinds")
		if not kinds is Array or kinds.size() not in [1, 2]:
			return
		var validated: Array[String] = []
		for kind in kinds:
			if kind not in CoopRun.Run.ULTRA_SPELLS or kind in validated:
				return
			validated.append(kind)
		message = {"type": "ultra", "kinds": validated}
	elif message.type == "frame":
		var p1 := _decode_input(message.get("p1"))
		var p2 := _decode_input(message.get("p2"))
		var spells: Variant = message.get("spells")
		if not p1.is_finite() or not p2.is_finite() or not (spells is int or spells is float) \
				or spells < 0 or spells > 3 or spells != floorf(spells) \
				or not _valid_dodge(message.get("dodge1")) or not _valid_dodge(message.get("dodge2")):
			return
		message = {"type": "frame", "p1": p1, "p2": p2, "spells": int(spells),
			"dodges": Vector2i(int(message.dodge1), int(message.dodge2))}
	elif message.get("player") not in [0, 1, 0.0, 1.0] or (message.get("action") not in SPELL_ACTIONS
			and message.get("action") not in ["pause", "resume", "end", "dialogue", "reselect"]):
		return
	if _incoming.size() >= MAX_QUEUED_MESSAGES:
		lan.close()
		_on_peer_lost("La connexion LAN est trop lente.")
		return
	_incoming.append(message)


static func _network_step() -> float:
	# Les deux pairs appliquent exactement le même pas, sans arrondi de sérialisation.
	return 1.0 / Engine.physics_ticks_per_second


static func _valid_uint32(value: Variant) -> bool:
	return (value is int or value is float) and value >= 0 and value <= 0xffffffff and value == floorf(value)


static func _valid_dodge(value: Variant) -> bool:
	return (value is int or value is float) and (value == -1 or value == 0 or value == 1)


static func _encode_input(input: Vector4) -> Array:
	return [input.x, input.y, input.z, input.w]


static func _decode_input(value: Variant) -> Vector4:
	if not value is Array or value.size() != 4:
		return Vector4(INF, INF, INF, INF)
	for component: Variant in value:
		if not (component is int or component is float) or not is_finite(component):
			return Vector4(INF, INF, INF, INF)
	return Vector4(clampf(value[0], -1, 1), clampf(value[1], 0, 1),
		clampf(value[2], -1, 1), clampf(value[3], 0, 1))
