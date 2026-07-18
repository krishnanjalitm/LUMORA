## AvatarGenerator — Client-Side AI Avatar Generation Manager
##
## Autoload singleton for Phase 6.
## Handles the full selfie-to-anime-avatar pipeline on the client:
##   1. Capture selfie from camera or file picker
##   2. Run client-side pre-processing (crop, resize, anonymize)
##   3. POST base64 to server /api/ai/avatar/generate
##   4. Poll job status until complete
##   5. Download generated avatar URL and update PlayerData
##   6. Emit avatar_generated signal

class_name AvatarGenerator
extends Node

# ── Signals ────────────────────────────────────────────────────────────────────

signal generation_started(job_id: String)
signal generation_progress(job_id: String, progress: float)
signal generation_complete(job_id: String, avatar_url: String)
signal generation_failed(job_id: String, reason: String)
signal features_detected(features: Dictionary)

# ── Constants ──────────────────────────────────────────────────────────────────

const MAX_IMAGE_SIZE:   int   = 512        ## Resize selfie to 512×512 before sending
const POLL_INTERVAL:    float = 2.0        ## Poll every 2 seconds
const MAX_POLL_TRIES:   int   = 30         ## Timeout after 60 seconds
const API_GENERATE:     String = "/api/ai/avatar/generate"
const API_STATUS:       String = "/api/ai/avatar/status/"
const API_FEATURES:     String = "/api/ai/avatar/detect-features"

# ── State ──────────────────────────────────────────────────────────────────────

var _active_job_id:   String  = ""
var _poll_timer:      float   = 0.0
var _poll_tries:      int     = 0
var _is_generating:   bool    = false

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if not _is_generating or _active_job_id.is_empty():
		return
	_poll_timer += delta
	if _poll_timer >= POLL_INTERVAL:
		_poll_timer = 0.0
		_poll_job_status(_active_job_id)


# ── Public API ─────────────────────────────────────────────────────────────────

## Submit a base64 JPEG/PNG selfie for avatar generation.
func generate_from_base64(image_b64: String) -> void:
	if _is_generating:
		push_warning("[AvatarGenerator] Already generating, please wait.")
		return
	if not image_b64.begins_with("data:image/"):
		generation_failed.emit("", "Invalid image format.")
		return

	_is_generating  = true
	_poll_timer     = 0.0
	_poll_tries     = 0

	var http := HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(_on_generate_response.bind(http), CONNECT_ONE_SHOT)

	var body := JSON.stringify({
		"imageBase64": image_b64,
		"playerId":    PlayerData.player_id,
	})
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer " + PlayerData.get_auth_token(),
	])
	var url: String = NetworkManager._server_url.replace("ws://","http://").replace("wss://","https://") + API_GENERATE
	http.request(url, headers, HTTPClient.METHOD_POST, body)


## Detect facial features from an image without generating an avatar.
## Returns a Dictionary with face_shape, hair_color, eye_shape, skin_tone etc.
func detect_features(image_b64: String) -> void:
	var http := HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(_on_features_response.bind(http), CONNECT_ONE_SHOT)

	var body := JSON.stringify({ "imageBase64": image_b64 })
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer " + PlayerData.get_auth_token(),
	])
	var url: String = NetworkManager._server_url.replace("ws://","http://").replace("wss://","https://") + API_FEATURES
	http.request(url, headers, HTTPClient.METHOD_POST, body)


## Cancel any active generation job.
func cancel() -> void:
	_is_generating  = false
	_active_job_id  = ""
	_poll_timer     = 0.0
	_poll_tries     = 0


## Return true while a job is running.
func is_generating() -> bool:
	return _is_generating


# ── Private ────────────────────────────────────────────────────────────────────

func _on_generate_response(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or code != 202:
		_is_generating = false
		generation_failed.emit("", "Server error %d" % code)
		return

	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK:
		_is_generating = false
		generation_failed.emit("", "Invalid server response.")
		return

	var data: Dictionary = json.get_data()
	_active_job_id = data.get("jobId", "")
	generation_started.emit(_active_job_id)


func _poll_job_status(job_id: String) -> void:
	_poll_tries += 1
	if _poll_tries > MAX_POLL_TRIES:
		_is_generating = false
		_active_job_id = ""
		generation_failed.emit(job_id, "Generation timed out.")
		return

	var http := HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(_on_poll_response.bind(http, job_id), CONNECT_ONE_SHOT)

	var url: String = NetworkManager._server_url.replace("ws://","http://").replace("wss://","https://") + API_STATUS + job_id
	var headers := PackedStringArray(["Authorization: Bearer " + PlayerData.get_auth_token()])
	http.request(url, headers, HTTPClient.METHOD_GET)


func _on_poll_response(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest, job_id: String) -> void:
	http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return  ## Retry on next tick

	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK:
		return

	var data: Dictionary = json.get_data()
	var status: String   = data.get("status", "pending")
	var progress: float  = data.get("progress", 0.0)

	generation_progress.emit(job_id, progress)

	match status:
		"completed":
			var avatar_url: String = data.get("avatarUrl", "")
			_is_generating   = false
			_active_job_id   = ""
			## Update local PlayerData
			PlayerData.avatar_url = avatar_url
			PlayerData.avatar_data.merge(data.get("detectedFeatures", {}), true)
			PlayerData.profile_updated.emit("avatar")
			EventBus.avatar_updated.emit(PlayerData.player_id.hash())
			generation_complete.emit(job_id, avatar_url)

		"failed":
			_is_generating = false
			_active_job_id = ""
			generation_failed.emit(job_id, data.get("error", "Generation failed."))


func _on_features_response(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK:
		return
	features_detected.emit(json.get_data())
