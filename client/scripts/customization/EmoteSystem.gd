## EmoteSystem — In-Game Emote Wheel & Broadcasting
##
## Handles showing the radial emote picker (hold Z),
## playing the selected emote animation, and broadcasting to other players.
## Works in both lobby and in-game contexts.

class_name EmoteSystem
extends Node

# ── Constants ──────────────────────────────────────────────────────────────────

const EMOTE_HOLD_TIME: float = 0.18   ## Hold Z this long to open wheel

const EMOTES: Array[Dictionary] = [
	{ "id":"wave",      "icon":"👋", "label":"Wave"      },
	{ "id":"dance",     "icon":"💃", "label":"Dance"     },
	{ "id":"heart",     "icon":"❤️", "label":"Heart"     },
	{ "id":"gg",        "icon":"🤝", "label":"GG"        },
	{ "id":"thumbs_up", "icon":"👍", "label":"Thumbs Up" },
	{ "id":"laugh",     "icon":"😂", "label":"Laugh"     },
	{ "id":"angry",     "icon":"😡", "label":"Angry"     },
	{ "id":"sleep",     "icon":"😴", "label":"Sleep"     },
	{ "id":"celebrate", "icon":"🎉", "label":"Celebrate" },
]

# ── Signals ────────────────────────────────────────────────────────────────────

signal emote_selected(emote_id: String)

# ── Node References ────────────────────────────────────────────────────────────

@onready var emote_wheel: Control = $EmoteWheel

# ── State ──────────────────────────────────────────────────────────────────────

var _hold_timer:      float = 0.0
var _wheel_open:      bool  = false
var _hovered_index:   int   = -1
var _locked_emotes:   Array[String] = []   ## IDs of unlocked emotes from inventory

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	emote_wheel.visible = false
	_build_wheel()
	## Load unlocked emotes from inventory
	_refresh_unlocked_emotes()
	EventBus.cosmetic_equipped.connect(func(_pid, slot, _id): 
		if slot == "emotes": _refresh_unlocked_emotes()
	)


func _process(delta: float) -> void:
	if Input.is_action_pressed("emote"):
		_hold_timer += delta
		if _hold_timer >= EMOTE_HOLD_TIME and not _wheel_open:
			_open_wheel()
	else:
		if _wheel_open:
			_close_wheel_and_select()
		_hold_timer = 0.0


# ── Private ────────────────────────────────────────────────────────────────────

func _build_wheel() -> void:
	## Arrange emote buttons in a circle of radius 100
	for child in emote_wheel.get_children():
		child.queue_free()

	var count: int    = EMOTES.size()
	var radius: float = 100.0
	for i in range(count):
		var angle: float = (TAU / count) * i - PI / 2.0
		var x: float = cos(angle) * radius
		var y: float = sin(angle) * radius

		var btn := Button.new()
		btn.text              = EMOTES[i].icon
		btn.tooltip_text      = EMOTES[i].label
		btn.custom_minimum_size = Vector2(52, 52)
		btn.position          = Vector2(x - 26.0, y - 26.0)
		btn.flat              = false

		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.08, 0.10, 0.22, 0.90)
		style.corner_radius_top_left     = 26
		style.corner_radius_top_right    = 26
		style.corner_radius_bottom_left  = 26
		style.corner_radius_bottom_right = 26
		btn.add_theme_stylebox_override("normal", style)
		btn.add_theme_font_size_override("font_size", 20)

		var emote_id: String = EMOTES[i].id
		btn.pressed.connect(func(): _select_emote(emote_id))
		emote_wheel.add_child(btn)


func _open_wheel() -> void:
	_wheel_open     = true
	emote_wheel.visible = true
	emote_wheel.position = Vector2(-120, -140)

	if not SettingsManager.reduce_motion:
		emote_wheel.scale = Vector2(0.5, 0.5)
		emote_wheel.modulate.a = 0.0
		var t := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		t.set_parallel(true)
		t.tween_property(emote_wheel, "scale", Vector2.ONE, 0.18)
		t.tween_property(emote_wheel, "modulate:a", 1.0, 0.18)
	AudioManager.play_ui_sfx("sfx_btn_click")


func _close_wheel_and_select() -> void:
	_wheel_open = false
	emote_wheel.visible = false
	_hold_timer = 0.0


func _select_emote(emote_id: String) -> void:
	_close_wheel_and_select()
	emote_selected.emit(emote_id)
	LobbyPresenceManager.broadcast_emote(emote_id)


func _refresh_unlocked_emotes() -> void:
	_locked_emotes = []
	var equipped_emotes: Array = PlayerData.equipped_cosmetics.get("emotes", [])
	## Always unlocked base emotes
	_locked_emotes = ["wave","heart","gg"] + equipped_emotes
