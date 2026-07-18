## RoomBrowserScreen — Play / Room Browser
##
## Allows players to:
##   - Create a new room (with mode/map selection)
##   - Browse and join public rooms
##   - Join via room code
##   - Start matchmaking

class_name RoomBrowserScreen
extends Control

# ── Constants ──────────────────────────────────────────────────────────────────

const REFRESH_INTERVAL: float = 5.0

const MODES: Array[String]  = ["1v1","2v2","4v4","FFA","CTF","KOTH","Crystal Rush","Coin Rush"]
const MAPS:  Array[String]  = [
	"Sky Temple","Floating Castle","Sakura Garden","Neon Tokyo",
	"Cyber City","Crystal Cave","Moon Station","Cloud Kingdom",
	"Volcano Core","Aurora Forest"
]

# ── Node References ────────────────────────────────────────────────────────────

@onready var tab_bar:        TabContainer  = $Panel/TabContainer
@onready var room_list:      VBoxContainer = $Panel/TabContainer/Browse/ScrollContainer/RoomList
@onready var refresh_btn:    AnimatedButton= $Panel/TabContainer/Browse/Header/RefreshBtn
@onready var join_code_edit: LineEdit      = $Panel/TabContainer/JoinCode/CodeBox/CodeEdit
@onready var join_btn:       AnimatedButton= $Panel/TabContainer/JoinCode/CodeBox/JoinBtn
@onready var create_mode:    OptionButton  = $Panel/TabContainer/Create/Form/ModeSelect
@onready var create_map:     OptionButton  = $Panel/TabContainer/Create/Form/MapSelect
@onready var create_private: CheckBox      = $Panel/TabContainer/Create/Form/PrivateCheck
@onready var create_btn:     AnimatedButton= $Panel/TabContainer/Create/CreateBtn
@onready var mm_btn:         AnimatedButton= $Panel/MatchmakeBtn
@onready var back_btn:       AnimatedButton= $Panel/BackBtn
@onready var status_label:   Label         = $Panel/StatusLabel

# ── State ──────────────────────────────────────────────────────────────────────

var _refresh_timer: float = 0.0
var _current_rooms: Array[Dictionary] = []

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	_populate_mode_map_options()
	_wire_buttons()
	_connect_room_manager()
	_refresh_rooms()


func _setup(_data: Dictionary = {}) -> void:
	_refresh_rooms()
	status_label.text = ""


func _process(delta: float) -> void:
	if not visible:
		return
	_refresh_timer += delta
	if _refresh_timer >= REFRESH_INTERVAL:
		_refresh_timer = 0.0
		_refresh_rooms()


# ── Private ────────────────────────────────────────────────────────────────────

func _populate_mode_map_options() -> void:
	for mode in MODES:
		create_mode.add_item(mode)
	for map_ in MAPS:
		create_map.add_item(map_)


func _wire_buttons() -> void:
	refresh_btn.pressed.connect(_refresh_rooms)
	join_btn.pressed.connect(_on_join_code)
	create_btn.pressed.connect(_on_create_room)
	mm_btn.pressed.connect(_on_matchmake)
	back_btn.pressed.connect(UIManager.pop)


func _connect_room_manager() -> void:
	RoomManager.room_list_updated.connect(_on_room_list)
	RoomManager.room_joined.connect(_on_room_joined)
	RoomManager.room_error.connect(_on_room_error)


func _refresh_rooms() -> void:
	status_label.text = "Refreshing..."
	RoomManager.fetch_room_list()


func _build_room_list(rooms: Array[Dictionary]) -> void:
	for child in room_list.get_children():
		child.queue_free()

	if rooms.is_empty():
		var lbl := Label.new()
		lbl.text = "No rooms found. Create one!"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_color_override("font_color", Color(0.6, 0.65, 0.75))
		room_list.add_child(lbl)
		return

	for room in rooms:
		var row := _make_room_row(room)
		room_list.add_child(row)


func _make_room_row(room: Dictionary) -> HBoxContainer:
	var hbox := HBoxContainer.new()
	hbox.custom_minimum_size = Vector2(0, 52)

	var bg := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.10, 0.20, 0.80)
	style.corner_radius_top_left     = 8
	style.corner_radius_top_right    = 8
	style.corner_radius_bottom_left  = 8
	style.corner_radius_bottom_right = 8
	bg.add_theme_stylebox_override("panel", style)
	bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var info_vbox := VBoxContainer.new()
	var name_lbl := Label.new()
	name_lbl.text = "%s  [%s]" % [room.get("mode","FFA"), room.get("map","Sky Temple")]
	name_lbl.add_theme_font_size_override("font_size", 14)

	var sub_lbl := Label.new()
	sub_lbl.text = "Host: %s  •  %d/%d players  •  %s" % [
		room.get("host_name","?"),
		room.get("player_count",0),
		room.get("max_players",4),
		"Private 🔒" if room.get("private",false) else "Public 🌐"
	]
	sub_lbl.add_theme_font_size_override("font_size", 12)
	sub_lbl.add_theme_color_override("font_color", Color(0.65, 0.7, 0.8))

	info_vbox.add_child(name_lbl)
	info_vbox.add_child(sub_lbl)
	bg.add_child(info_vbox)

	var join_btn := AnimatedButton.new()
	join_btn.text = "JOIN"
	join_btn.custom_minimum_size = Vector2(80, 0)
	join_btn.pressed.connect(func(): RoomManager.join_room(room.get("room_code","")))

	hbox.add_child(bg)
	hbox.add_child(join_btn)
	return hbox


# ── Event Handlers ─────────────────────────────────────────────────────────────

func _on_join_code() -> void:
	var code: String = join_code_edit.text.strip_edges().to_upper()
	if code.length() < 4:
		status_label.text = "Enter a valid room code."
		return
	status_label.text = "Joining room %s …" % code
	RoomManager.join_room(code)


func _on_create_room() -> void:
	var mode: String = MODES[create_mode.selected]
	var map_: String = MAPS[create_map.selected]
	status_label.text = "Creating room …"
	RoomManager.create_room({
		"mode": mode, "map": map_,
		"private": create_private.button_pressed
	})


func _on_matchmake() -> void:
	status_label.text = "Finding a match …"
	# Matchmaking service handles the rest
	NetworkManager.send_ws("matchmaking", { "action": "queue" })


func _on_room_list(rooms: Array[Dictionary]) -> void:
	_current_rooms = rooms
	_build_room_list(rooms)
	status_label.text = "%d room%s available" % [rooms.size(), "" if rooms.size() == 1 else "s"]


func _on_room_joined(_room_data: Dictionary) -> void:
	UIManager.pop()


func _on_room_error(msg: String) -> void:
	status_label.text = "Error: " + msg
