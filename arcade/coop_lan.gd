extends Node

signal peer_ready
signal peer_lost(reason: String)
signal message_received(message: Dictionary)

const DEFAULT_PORT := 45124
# Une démo et le jeu complet peuvent afficher la même version, mais rejouent des parcours différents.
# Garder un nombre pour que le jeu complet puisse aussi refuser proprement la connexion.
const PROTOCOL_VERSION := -2
const HEADER_SIZE := 4
const MAX_PACKET_SIZE := 16 * 1024
const MAX_BUFFER_SIZE := 8 * MAX_PACKET_SIZE
const HANDSHAKE_TIMEOUT_MS := 12000
const PEER_TIMEOUT_MS := 15000
const HEARTBEAT_MS := 1500
const CONNECTION_LOST := "La connexion à l’autre joueur a été interrompue."

var _server: TCPServer
var _peer: StreamPeerTCP
var _incoming := PackedByteArray()
var _outgoing := PackedByteArray()
var _greeting_sent := false
var _ready_peer := false
var _latest_packet := 0
var _latest_write := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(_server != null or _peer != null)


func _exit_tree() -> void:
	close()


func host(port := DEFAULT_PORT) -> Error:
	close()
	var server := TCPServer.new()
	var result := server.listen(port)
	if result != OK:
		return result
	_server = server
	set_process(true)
	return OK


func join(address: String, port := DEFAULT_PORT) -> Error:
	close()
	var ip := address.strip_edges().trim_prefix("[").trim_suffix("]")
	if not ip.is_valid_ip_address() or port < 1 or port > 65535:
		return ERR_INVALID_PARAMETER
	var peer := StreamPeerTCP.new()
	var result := peer.connect_to_host(ip, port)
	if result != OK:
		return result
	_attach_peer(peer)
	set_process(true)
	return OK


func close() -> void:
	_drop_peer()
	if _server != null:
		_server.stop()
		_server = null
	set_process(false)


func connected() -> bool:
	return _ready_peer


func listening_port() -> int:
	return 0 if _server == null else _server.get_local_port()


static func local_addresses() -> PackedStringArray:
	var ipv4 := PackedStringArray()
	var ipv6 := PackedStringArray()
	for address in IP.get_local_addresses():
		if address.contains(":"):
			if address != "::1" and not address.begins_with("fe80:"):
				ipv6.append(address)
		elif not address.begins_with("127.") and address != "0.0.0.0":
			ipv4.append(address)
	ipv4.append_array(ipv6)
	return ipv4


func send(message: Dictionary) -> bool:
	if not connected():
		return false
	if not _queue({"message": message}):
		_lose_peer("La synchronisation du jeu a été interrompue.")
		return false
	_flush(Time.get_ticks_msec())
	return connected()


func _process(_delta: float) -> void:
	if _server != null and _server.is_connection_available():
		var incoming := _server.take_connection()
		if incoming != null:
			if _peer == null:
				_attach_peer(incoming)
			else:
				incoming.disconnect_from_host()
	if _peer == null:
		return

	var now := Time.get_ticks_msec()
	var timeout := PEER_TIMEOUT_MS if connected() else HANDSHAKE_TIMEOUT_MS
	if now - _latest_packet >= timeout:
		_lose_peer("Le délai de connexion a expiré.")
		return
	if _peer.poll() != OK:
		_lose_peer(CONNECTION_LOST)
		return
	match _peer.get_status():
		StreamPeerTCP.STATUS_CONNECTING:
			return
		StreamPeerTCP.STATUS_CONNECTED:
			if not _greeting_sent:
				_peer.set_no_delay(true)
				_queue({"protocol": PROTOCOL_VERSION,
					"version": ProjectSettings.get_setting("application/config/version"),
					"host": _server != null})
				_greeting_sent = true
		_:
			_lose_peer(CONNECTION_LOST if connected() else "Hôte indisponible ou partie complète.")
			return
	if connected() and now - _latest_write >= HEARTBEAT_MS and _outgoing.is_empty():
		_queue({"heartbeat": true})
	_flush(now)
	if _peer != null:
		_read(now)


func _attach_peer(peer: StreamPeerTCP) -> void:
	_peer = peer
	_latest_packet = Time.get_ticks_msec()
	_latest_write = _latest_packet


func _drop_peer() -> void:
	if _peer != null:
		_peer.disconnect_from_host()
		_peer = null
	_incoming.clear()
	_outgoing.clear()
	_greeting_sent = false
	_ready_peer = false


func _lose_peer(reason: String) -> void:
	_drop_peer()
	set_process(_server != null)
	peer_lost.emit(reason)


func _queue(envelope: Dictionary) -> bool:
	var payload := JSON.stringify(envelope, "", false, true).to_utf8_buffer()
	if payload.size() > MAX_PACKET_SIZE or _outgoing.size() + HEADER_SIZE + payload.size() > MAX_BUFFER_SIZE:
		return false
	var offset := _outgoing.size()
	_outgoing.resize(offset + HEADER_SIZE)
	_outgoing.encode_u32(offset, payload.size())
	_outgoing.append_array(payload)
	return true


func _flush(now: int) -> void:
	if _outgoing.is_empty():
		return
	var result := _peer.put_partial_data(_outgoing)
	if result[0] != OK:
		_lose_peer(CONNECTION_LOST)
		return
	var written: int = result[1]
	if written > 0:
		_outgoing = _outgoing.slice(written)
		_latest_write = now


func _read(now: int) -> void:
	var available := mini(_peer.get_available_bytes(), MAX_BUFFER_SIZE - _incoming.size())
	if available <= 0:
		return
	var result := _peer.get_partial_data(available)
	if result[0] != OK:
		_lose_peer(CONNECTION_LOST)
		return
	_incoming.append_array(result[1])

	var offset := 0
	var reading_peer := _peer
	while _peer == reading_peer and _incoming.size() - offset >= HEADER_SIZE:
		var size := _incoming.decode_u32(offset)
		if size == 0 or size > MAX_PACKET_SIZE:
			_lose_peer("Le message réseau reçu est invalide.")
			return
		var start := offset + HEADER_SIZE
		offset = start + size
		if offset > _incoming.size():
			offset = start - HEADER_SIZE
			break
		var envelope = JSON.parse_string(_incoming.slice(start, offset).get_string_from_utf8())
		if not envelope is Dictionary:
			_lose_peer("Le message réseau reçu est invalide.")
			return
		_latest_packet = now
		_receive(envelope)
	if _peer == reading_peer and offset > 0:
		_incoming = _incoming.slice(offset)


func _receive(envelope: Dictionary) -> void:
	if not connected():
		if typeof(envelope.get("protocol")) not in [TYPE_INT, TYPE_FLOAT] or envelope.protocol != PROTOCOL_VERSION \
				or not envelope.get("host") is bool or envelope.host != (_server == null) \
				or not envelope.get("version") is String or envelope.version != ProjectSettings.get_setting("application/config/version"):
			_lose_peer("Utilisez la même version de la démo sur les deux ordinateurs.")
			return
		_ready_peer = true
		peer_ready.emit()
	elif envelope.get("message") is Dictionary:
		message_received.emit(envelope["message"])
	elif envelope.get("heartbeat") != true:
		_lose_peer("Le message réseau reçu est invalide.")
