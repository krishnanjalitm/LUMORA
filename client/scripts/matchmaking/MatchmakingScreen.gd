## MatchmakingScreen — Queue UI & Match Found Dialog
##
## Pushed when the player clicks "Quick Match" from RoomBrowserScreen.
## Shows:
##   - Mode selector
##   - Queue timer
##   - Estimated wait time
##   - Cancel button
##   - Match found animation → transitions to party screen

class_name MatchmakingScreen
extends Control

# ── Constants ──────────────────────────────────────────────────────────────────

const MODES: Array[String] = ["1v1","2v2","4v4","FFA","CTF","KOTH","Crystal Rush"]

# ── Node References ────────────────────────────────────────────────────────────

@onready var mode_select:    OptionButton  = $Panel/ModeRow/ModeSelect
@onready var queue_label:    Label         = $Panel/QueueLabel
@onready var timer_label:    Label         = $Panel/TimerLabel
@onready var wait_label:     Label         = $Panel/WaitLabel
@onready var queue_btn:      AnimatedButton = $Panel/QueueBtn
@onready var cancel_btn:     AnimatedButton = $Panel/CancelBtn
@onready var spinner:        Control       = $Panel/Spinner
@onready var found_panel:    Control       = $FoundPanel
@onready var found_label:    Label         = $FoundPanel/FoundLabel
@onready var confirm_btn:    AnimatedButton = $FoundPanel/ConfirmBtn
@onready var back_btn:       AnimatedButton = $Panel/BackBtn

# ── State ──────────────────────────────────────────────────────────────────────

var _in_queue:       bool   = false
var _queue_time:     float  = 0.0
var _match_data:     Dictionary = {}

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	for mode in MODES:
		mode_select.add_item(mode)

	queue_btn.pressed.connect(_on_queue)
	cancel_btn.pressed.connect(_on_cancel)
	confirm_btn.pressed.connect(_on_confirm_match)
	back_btn.pressed.connect(UIManager.pop)

	found_panel.visible   = false
	cancel_btn.visible    = false
	spinner.visible       = false

	NetworkManager.message_received.connect(_on_ws)


func _setup(_data: Dictionary = {}) -> void:
	_reset_ui()


func _process(delta: float) -> void:
	if not _in_queue:
		return
	_queue_time += delta
	var mins: int = int(_queue_time) / 60
	var secs: int = int(_queue_time) % 60
	timer_label.text = "%02d:%02d" % [mins, secs]


# ── Private ────────────────────────────────────────────────────────────────────

func _on_queue() -> void:
	_in_queue     = true
	_queue_time   = 0.0

	var mode: String = MODES[mode_select.selected]
	NetworkManager.send_ws("matchmaking", {
		"action":    "queue",
		"mode":      mode,
		"rank_tier": PlayerData.stats.get("rank_tier", "bronze"),
	})

	queue_label.text   = "Searching for a match in %s…" % mode
	queue_btn.visible  = false
	cancel_btn.visible = true
	spinner.visible    = true
	mode_select.disabled = true

	## Animate spinner
	if not SettingsManager.reduce_motion:
		var t := create_tween().set_loops()
		t.tween_property(spinner, "rotation", TAU, 2.0)


func _on_cancel() -> void:
	_in_queue = false
	NetworkManager.send_ws("matchmaking", { "action": "dequeue" })
	_reset_ui()
	UIManager.show_toast("Left matchmaking queue.")


func _on_confirm_match() -> void:
	found_panel.visible = false
	_in_queue = false
	RoomManager.join_room(_match_data.get("room_code",""))
	UIManager.replace("party")


func _reset_ui() -> void:
	_in_queue     = false
	_queue_time   = 0.0
	queue_label.text     = "Select a mode and find a match."
	timer_label.text     = "00:00"
	wait_label.text      = ""
	queue_btn.visible    = true
	cancel_btn.visible   = false
	spinner.visible      = false
	found_panel.visible  = false
	mode_select.disabled = false


func _on_ws(channel: String, data: Dictionary) -> void:
	match channel:
		"matchmaking":
			var action: String = data.get("action", data.get("type",""))
			match action:
				"status":
					var est: int = data.get("estimated_wait", 0)
					if est > 0:
						wait_label.text = "Est. wait: ~%ds" % est
				"match_found":
					_on_match_found(data)
				"timeout":
					_in_queue = false
					_reset_ui()
					UIManager.show_toast("Match not found. Try again!")


func _on_match_found(data: Dictionary) -> void:
	_match_data = data
	_in_queue   = false
	spinner.visible = false

	found_panel.visible   = true
	var mode: String      = data.get("mode","?")
	var map_name: String  = data.get("map","?")
	found_label.text = "Match Found!\n%s on %s\n%d players" % [mode, map_name, data.get("player_count",0)]

	AudioManager.play_ui_sfx("sfx_match_found")

	if not SettingsManager.reduce_motion:
		found_panel.scale   = Vector2(0.8, 0.8)
		found_panel.modulate.a = 0.0
		var t := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		t.set_parallel(true)
		t.tween_property(found_panel, "scale", Vector2.ONE, 0.3)
		t.tween_property(found_panel, "modulate:a", 1.0, 0.25)
