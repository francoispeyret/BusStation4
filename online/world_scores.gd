extends Node
## Le classement local ne dépend jamais du réseau. Les tickets restent en mémoire.

signal scores_received(rows: Array, error: String, version: String)
signal sharing_status(message: String)
signal record_updated
signal checkpoint_failed

const Store := preload("res://ui/cabinet_store.gd")
const OFFLINE := "Classement mondial indisponible. Réessaie plus tard."
const INVALID := "Réponse du classement mondial illisible."


class Attempt:
	signal started
	signal checkpoint_finished
	var registering := false
	var opening := true
	var token := ""
	var error := ""
	var signed := false
	var cancelled := false


var endpoint := configured_url()
var _attempt: Attempt
var _reading := false
var _next_query := {}


static func configured_url() -> String:
	var address := str(ProjectSettings.get_setting("leaderboard/url", ""))
	if OS.has_environment("BS4_LEADERBOARD_URL"):
		address = OS.get_environment("BS4_LEADERBOARD_URL")
	elif "--script" in OS.get_cmdline_args() or "-s" in OS.get_cmdline_args():
		# Les scripts de test ne publient jamais de parties sur le service de production.
		return ""
	return validate_url(address)


static func validate_url(address: String) -> String:
	var url := address.strip_edges().trim_suffix("/")
	var origin := RegEx.create_from_string("^https://[a-z0-9-]+(?:[.][a-z0-9-]+)+$")
	if origin.search(url):
		return url
	# Le seul serveur HTTP autorisé est l'émulateur local en développement.
	if OS.has_feature("editor") and url == "http://127.0.0.1:8787":
		return url
	return ""


func reset_run() -> void:
	# Une publication déjà signée peut finir pendant la course suivante.
	if _attempt != null and not _attempt.signed:
		_attempt.cancelled = true
	_attempt = null
	sharing_status.emit("")


func set_sharing(enabled: bool) -> void:
	if not enabled and _attempt != null:
		_attempt.cancelled = true
		reset_run()
	sharing_status.emit("Partage actif dès la prochaine course solo sans guidage." if enabled else "")


func begin_run(player: String, coach: String, checkpoint := "") -> void:
	if endpoint.is_empty():
		return
	var attempt := Attempt.new()
	_attempt = attempt
	if player.is_empty():
		attempt.error = "Profil mondial indisponible sur cet appareil."
	else:
		var payload := {"player": player, "coach": coach, "version": Store.game_version()}
		if not checkpoint.is_empty():
			payload.checkpoint = checkpoint
		var reply := await _request("/v1/runs", payload)
		attempt.error = reply.error
		if attempt.error.is_empty():
			var token = reply.data.get("token")
			if token is String and token.length() == 64 and token.is_valid_hex_number(false):
				attempt.token = token
			else:
				attempt.error = INVALID
	attempt.opening = false
	attempt.started.emit()


# La clé identifie le checkpoint du profil. Le ticket de la course ne quitte
# jamais la mémoire et reste disponible pour la signature sans reprise.
func checkpoint_key() -> String:
	if _attempt == null or _attempt.signed or not _attempt.error.is_empty():
		return ""
	return Crypto.new().generate_random_bytes(32).hex_encode()


func register_checkpoint(key: String, duration: float) -> void:
	var attempt := _attempt
	if attempt == null or key.is_empty():
		return
	if attempt.opening:
		await attempt.started
	if attempt.registering:
		await attempt.checkpoint_finished
	if attempt.cancelled or not attempt.error.is_empty():
		return
	attempt.registering = true
	var reply := await _request("/v1/checkpoints", {
		"token": attempt.token, "checkpoint": key, "duration": ceili(duration),
	})
	attempt.registering = false
	attempt.checkpoint_finished.emit()
	if attempt == _attempt and (not reply.error.is_empty() or reply.data.get("saved") != true):
		checkpoint_failed.emit()


func submit(initials: String, score: int, distance: float, duration: float, difficulty: int, speedrun_ms: int) -> void:
	var attempt := _attempt
	if attempt == null:
		sharing_status.emit("Course locale. Le partage commence au prochain départ solo sans guidage.")
		return
	if attempt.signed:
		return
	attempt.signed = true
	sharing_status.emit("Envoi du score au classement mondial…")
	if attempt.opening:
		await attempt.started
	# Un arrêt juste après la victoire ne doit pas consommer le ticket
	# pendant l'enregistrement du checkpoint.
	if attempt.registering:
		await attempt.checkpoint_finished
	if attempt.cancelled:
		return
	var message := attempt.error
	if message.is_empty():
		var reply := await _request("/v1/scores", {
			"token": attempt.token, "name": Store.initials(initials), "score": score,
			"distance": floori(distance), "duration": ceili(duration),
			"difficulty": difficulty, "speedrun": speedrun_ms if speedrun_ms > 0 else null,
		})
		message = reply.error
		if message.is_empty():
			if not reply.data.get("improved") is bool:
				message = INVALID
			elif reply.data.improved:
				message = "Nouveau record personnel au classement mondial !"
				record_updated.emit()
			else:
				message = "Ton record mondial personnel reste inchangé."
	if attempt == _attempt:
		sharing_status.emit(message)


func fetch(metric: String, legacy: bool, resumed := false) -> void:
	if endpoint.is_empty():
		scores_received.emit([], OFFLINE, "")
		return
	_next_query = {"metric": metric, "legacy": legacy, "resumed": resumed}
	if _reading:
		return
	_reading = true
	# Les changements d’onglet pendant une lecture remplacent la prochaine
	# requête. Seule la réponse du dernier filtre peut arriver dans le tableau.
	var reply: Dictionary
	while not _next_query.is_empty():
		metric = _next_query.metric
		legacy = _next_query.legacy
		resumed = _next_query.resumed
		_next_query = {}
		reply = await _request("/v1/scores?metric=" + metric + ("&legacy=1" if legacy else "")
			+ ("&resumed=1" if resumed else ""))
	_reading = false
	if not reply.error.is_empty():
		scores_received.emit([], reply.error, "")
		return
	var rows = reply.data.get("scores")
	var version = reply.data.get("version")
	if not rows is Array or rows.size() > 100 or not Store.valid_version(version) \
			or reply.data.get("resumed", false) != resumed:
		scores_received.emit([], INVALID, "")
		return
	for row in rows:
		if not row is Dictionary or not row.get("name") is String or not Store._valid_initials(row.name) \
				or row.get("coach") not in Store.COACHES or not _valid_number(row.get("score")) \
				or not _valid_number(row.get("distance")) or not Store.valid_version(row.get("version")) \
				or (not legacy and row.version != version) \
				or (row.get("difficulty") != null and (not _valid_number(row.difficulty) or row.difficulty < 1)) \
				or (row.get("speedrun") != null and (not _valid_number(row.speedrun) or row.speedrun < 1)) \
				or row.get(metric) == null:
			scores_received.emit([], INVALID, "")
			return
	scores_received.emit(rows, "", version)


static func _valid_number(value: Variant) -> bool:
	return Store._whole(value) and value >= 0 and value <= 9007199254740991


func _request(path: String, payload := {}) -> Dictionary:
	var http := HTTPRequest.new()
	add_child(http)
	http.timeout = 8.0
	http.body_size_limit = 32 * 1024
	http.accept_gzip = false
	http.max_redirects = 0
	http.use_threads = true
	var error := OFFLINE
	if _send(http, endpoint + path, payload) == OK:
		var result: Array = await http.request_completed
		http.queue_free()
		if result[0] == HTTPRequest.RESULT_SUCCESS:
			match result[1]:
				200, 201:
					var json := JSON.new()
					if json.parse(result[3].get_string_from_utf8()) == OK and json.data is Dictionary:
						return {"data": json.data, "error": ""}
					error = INVALID
				409, 410: error = "Session mondiale expirée ou déjà utilisée."
				400, 422: error = "Course refusée par le classement mondial."
				429: error = "Trop de demandes. Réessaie dans une minute."
	else:
		http.queue_free()
	return {"data": {}, "error": error}


func _send(http: HTTPRequest, url: String, payload: Dictionary) -> Error:
	var headers := PackedStringArray(["Accept: application/json"])
	if payload.is_empty():
		return http.request(url, headers)
	headers.append("Content-Type: application/json")
	return http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
