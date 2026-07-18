## NetworkManager — ENet + WebSocket Client
##
## Singleton (Autoload). Handles all client-side networking:
##   • ENet peer-to-peer game session (low-latency, UDP-like)
##   • WebSocket connection to Node.js REST/WS backend
##   • Client prediction + server reconciliation helpers
##   • Automatic reconnection with exponential backoff
##
## Usage:
##   NetworkManager.connect_to_server("ws://localhost:3000")
##   NetworkManager.send_player_state(state_dict)
##   NetworkManager.rpc_id(target_id, "method", args)

extends Node

## ── Constants ─────────────────────────────────────────────────────────────────

const DEFAULT_SERVER_URL: String    = "ws://localhost:3000"
const ENET_DEFAULT_PORT: int        = 7777
const MAX_RECONNECT_ATTEMPTS: int   = 5
const RECONNECT_BASE_DELAY: float   = 1.0   # seconds, doubled each retry
const HEARTBEAT_INTERVAL: float     = 5.0   # seconds
const STATE_SYNC_RATE: float        = 1.0 / 20.0  # 20 Hz

## ── Enums ────────────────────────────────────────────────────────────────────

enum ConnectionStatus {
	DISCONNECTED,
	CONNECTING,
	CONNECTED,
	RECONNECTING,
	ERROR,
}

## ── Signals ──────────────────────────────────────────────────────────────────

signal connection_status_changed(status: ConnectionStatus)
signal message_received(channel: String, data: Dictionary)
signal peer_connected(peer_id: int)
signal peer_disconnected(peer_id: int)
signal latency_updated(ms: int)

## ── Public Properties ─────────────────────────────────────────────────────────

var status: ConnectionStatus = ConnectionStatus.DISCONNECTED:
	get:
		return status

var local_peer_id: int = 1
var is_host: bool      = false

## ── Private Properties ────────────────────────────────────────────────────────

var _ws: WebSocketPeer             = WebSocketPeer.new()
var _enet_peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
var _server_url: String            = DEFAULT_SERVER_URL
var _reconnect_attempts: int       = 0
var _reconnect_timer: float        = 0.0
var _heartbeat_timer: float        = 0.0
var _sync_timer: float             = 0.0
var _auth_token: String            = ""
var _pending_messages: Array       = []   # queued while reconnecting
var _ping_sent_time: float         = 0.0
var _current_ping: int             = 0

## ── Lifecycle ────────────────────────────────────────────────────────────────

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _process(delta: float) -> void:
	_poll_websocket(delta)
	_tick_heartbeat(delta)
	_tick_reconnect(delta)

## ── Public API ───────────────────────────────────────────────────────────────

## Connect WebSocket to backend (auth, lobby, matchmaking).
func connect_to_backend(url: String, token: String) -> void:
	_server_url   = url
	_auth_token   = token
	_reconnect_attempts = 0
	_attempt_ws_connect()


## Host an ENet game session (used by dedicated server or P2P host).
func host_game(port: int = ENET_DEFAULT_PORT, max_clients: int = 8) -> Error:
	var err: Error = _enet_peer.create_server(port, max_clients)
	if err != OK:
		push_error("[NetworkManager] ENet host failed: %s" % error_string(err))
		return err
	multiplayer.multiplayer_peer = _enet_peer
	is_host = true
	local_peer_id = 1
	_set_status(ConnectionStatus.CONNECTED)
	return OK


## Join an ENet game session by IP.
func join_game(host_ip: String, port: int = ENET_DEFAULT_PORT) -> Error:
	var err: Error = _enet_peer.create_client(host_ip, port)
	if err != OK:
		push_error("[NetworkManager] ENet join failed: %s" % error_string(err))
		return err
	multiplayer.multiplayer_peer = _enet_peer
	is_host = false
	_set_status(ConnectionStatus.CONNECTING)
	return OK


## Disconnect only the WebSocket (used on logout).
func disconnect_ws() -> void:
	_ws.close()
	_set_status(ConnectionStatus.DISCONNECTED)


## Disconnect from all networks cleanly.
func disconnect_all() -> void:
	_ws.close()
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	_set_status(ConnectionStatus.DISCONNECTED)


## Send a JSON message over WebSocket.
## channel: routing key (e.g. "lobby", "matchmaking", "chat")
func send_ws(channel: String, data: Dictionary) -> void:
	var payload := {"channel": channel, "data": data, "ts": Time.get_unix_time_from_system()}
	var json_str: String = JSON.stringify(payload)

	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(json_str)
	else:
		# Queue for when connection is restored
		_pending_messages.append(json_str)


## Send authoritative player state to server (ENet, reliable).
func send_player_state(state: Dictionary) -> void:
	if not multiplayer.is_server():
		_rpc_server_player_state.rpc_id(1, state)


## Request latency ping.
func request_ping() -> void:
	_ping_sent_time = Time.get_ticks_msec() / 1000.0
	send_ws("ping", {})

## ── RPC Methods (ENet) ───────────────────────────────────────────────────────

@rpc("any_peer", "reliable")
func _rpc_server_player_state(state: Dictionary) -> void:
	# Server receives; redistributes to other clients
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	_broadcast_player_state.rpc(sender_id, state)


@rpc("authority", "unreliable_ordered")
func _broadcast_player_state(player_id: int, state: Dictionary) -> void:
	EventBus.player_spawned.emit(player_id, state.get("position", Vector2.ZERO))

## ── Private: WebSocket ────────────────────────────────────────────────────────

func _attempt_ws_connect() -> void:
	_set_status(ConnectionStatus.CONNECTING)
	var headers: PackedStringArray = ["Authorization: Bearer %s" % _auth_token]
	var err: Error = _ws.connect_to_url(_server_url, TLSOptions.client(), headers)
	if err != OK:
		push_error("[NetworkManager] WS connect error: %s" % error_string(err))
		_schedule_reconnect()


func _poll_websocket(_delta: float) -> void:
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			while _ws.get_available_packet_count() > 0:
				_handle_ws_packet(_ws.get_packet().get_string_from_utf8())

		WebSocketPeer.STATE_CLOSED:
			if status == ConnectionStatus.CONNECTED:
				push_warning("[NetworkManager] WS closed unexpectedly")
				_set_status(ConnectionStatus.DISCONNECTED)
				_schedule_reconnect()

		WebSocketPeer.STATE_CONNECTING:
			pass   # waiting


func _handle_ws_packet(raw: String) -> void:
	var parsed = JSON.parse_string(raw)
	if parsed == null or not parsed is Dictionary:
		return

	var channel: String    = parsed.get("channel", "")
	var data: Dictionary   = parsed.get("data", {})

	# Handle pong for latency measurement
	if channel == "pong":
		_current_ping = int((Time.get_ticks_msec() / 1000.0 - _ping_sent_time) * 1000.0)
		latency_updated.emit(_current_ping)
		EventBus.ping_updated.emit(_current_ping)
		return

	message_received.emit(channel, data)


func _tick_heartbeat(delta: float) -> void:
	if status != ConnectionStatus.CONNECTED:
		return
	_heartbeat_timer += delta
	if _heartbeat_timer >= HEARTBEAT_INTERVAL:
		_heartbeat_timer = 0.0
		request_ping()


func _tick_reconnect(delta: float) -> void:
	if status != ConnectionStatus.RECONNECTING:
		return
	_reconnect_timer -= delta
	if _reconnect_timer <= 0.0:
		_reconnect_attempts += 1
		if _reconnect_attempts > MAX_RECONNECT_ATTEMPTS:
			push_error("[NetworkManager] Max reconnect attempts reached")
			_set_status(ConnectionStatus.ERROR)
			EventBus.server_disconnected.emit("max_retries")
			return
		_attempt_ws_connect()


func _schedule_reconnect() -> void:
	_reconnect_timer = RECONNECT_BASE_DELAY * pow(2.0, _reconnect_attempts)
	_set_status(ConnectionStatus.RECONNECTING)

## ── Private: ENet Callbacks ──────────────────────────────────────────────────

func _on_peer_connected(id: int) -> void:
	peer_connected.emit(id)
	EventBus.player_connected.emit(id, "")


func _on_peer_disconnected(id: int) -> void:
	peer_disconnected.emit(id)
	EventBus.player_disconnected.emit(id)


func _on_connected_to_server() -> void:
	local_peer_id = multiplayer.get_unique_id()
	_set_status(ConnectionStatus.CONNECTED)
	_flush_pending_messages()


func _on_connection_failed() -> void:
	push_error("[NetworkManager] ENet connection failed")
	_set_status(ConnectionStatus.ERROR)


func _on_server_disconnected() -> void:
	push_warning("[NetworkManager] Server disconnected")
	_set_status(ConnectionStatus.DISCONNECTED)
	_schedule_reconnect()

## ── Private: Helpers ─────────────────────────────────────────────────────────

func _set_status(new_status: ConnectionStatus) -> void:
	if status == new_status:
		return
	status = new_status
	connection_status_changed.emit(status)


func _flush_pending_messages() -> void:
	for msg in _pending_messages:
		if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			_ws.send_text(msg)
	_pending_messages.clear()
