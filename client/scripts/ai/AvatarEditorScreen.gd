## AvatarEditorScreen — Phase 6 Avatar Customization UI
##
## Full avatar creation & editing screen.
##
## Workflow:
##   Step 1: Upload Selfie (or skip to manual editor)
##   Step 2: AI detects features → populates sliders
##   Step 3: Player fine-tunes every visual attribute
##   Step 4: Save → server generates final image → applies to PlayerData
##
## All sliders map to PlayerData.avatar_data dictionary keys.

class_name AvatarEditorScreen
extends Control

# ── Constants ──────────────────────────────────────────────────────────────────

const FACE_SHAPES:  Array[String] = ["Round","Oval","Square","Heart","Diamond","Long"]
const EYE_SHAPES:   Array[String] = ["Almond","Round","Upturned","Downturned","Monolid","Wide"]
const EYE_COLORS:   Array[String] = ["Brown","Blue","Green","Hazel","Grey","Purple","Red","Gold","Cyan","Pink"]
const HAIR_STYLES:  Array[String] = ["Short Spiky","Long Straight","Medium Wavy","Bun","Ponytail",
                                      "Braided","Bob","Undercut","Wild","Ahoge","Twin Tails","Side Part"]
const HAIR_COLORS:  Array[String] = ["Black","Dark Brown","Brown","Blonde","Auburn","Red","White",
                                      "Silver","Blue","Purple","Pink","Green","Orange","Gradient"]
const SKIN_TONES:   Array[String] = ["Fair","Light","Medium Light","Medium","Medium Dark","Dark","Deep"]
const EYEBROW_STYLES: Array[String] = ["Natural","Thin","Thick","Arched","Straight","Furrowed"]

# ── Node References ────────────────────────────────────────────────────────────

@onready var step_container:      Control      = $Panel/StepContainer
@onready var step_upload:         Control      = $Panel/StepContainer/StepUpload
@onready var step_edit:           Control      = $Panel/StepContainer/StepEdit
@onready var avatar_preview:      TextureRect  = $Panel/PreviewPanel/AvatarPreview
@onready var status_label:        Label        = $Panel/StatusLabel
@onready var progress_bar:        ProgressBar  = $Panel/ProgressBar
@onready var upload_btn:          Button       = $Panel/StepContainer/StepUpload/UploadBtn
@onready var skip_btn:            Button       = $Panel/StepContainer/StepUpload/SkipBtn
@onready var face_select:         OptionButton = $Panel/StepContainer/StepEdit/Grid/FaceSelect
@onready var eye_shape_select:    OptionButton = $Panel/StepContainer/StepEdit/Grid/EyeShapeSelect
@onready var eye_color_select:    OptionButton = $Panel/StepContainer/StepEdit/Grid/EyeColorSelect
@onready var eyebrow_select:      OptionButton = $Panel/StepContainer/StepEdit/Grid/EyebrowSelect
@onready var hair_style_select:   OptionButton = $Panel/StepContainer/StepEdit/Grid/HairStyleSelect
@onready var hair_color_select:   OptionButton = $Panel/StepContainer/StepEdit/Grid/HairColorSelect
@onready var skin_tone_select:    OptionButton = $Panel/StepContainer/StepEdit/Grid/SkinToneSelect
@onready var glasses_check:       CheckBox     = $Panel/StepContainer/StepEdit/Grid/GlassesCheck
@onready var facial_hair_check:   CheckBox     = $Panel/StepContainer/StepEdit/Grid/FacialHairCheck
@onready var save_btn:            Button       = $Panel/SaveBtn
@onready var back_btn:            Button       = $Panel/BackBtn
@onready var regen_btn:           Button       = $Panel/StepContainer/StepEdit/RegenBtn

# ── State ──────────────────────────────────────────────────────────────────────

var _current_features: Dictionary = {}

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	back_btn.pressed.connect(UIManager.pop)
	save_btn.pressed.connect(_on_save)
	upload_btn.pressed.connect(_on_upload_selfie)
	skip_btn.pressed.connect(_show_edit_step)
	regen_btn.pressed.connect(_on_regenerate)

	_populate_dropdowns()
	_load_current_avatar_data()
	_connect_generator()

	## Start at upload step if no avatar yet
	if PlayerData.avatar_url.is_empty():
		step_upload.visible = true
		step_edit.visible   = false
	else:
		_show_edit_step()


func _setup(_data: Dictionary = {}) -> void:
	_load_current_avatar_data()


# ── Private ────────────────────────────────────────────────────────────────────

func _populate_dropdowns() -> void:
	for s in FACE_SHAPES:   face_select.add_item(s)
	for s in EYE_SHAPES:    eye_shape_select.add_item(s)
	for s in EYE_COLORS:    eye_color_select.add_item(s)
	for s in EYEBROW_STYLES: eyebrow_select.add_item(s)
	for s in HAIR_STYLES:   hair_style_select.add_item(s)
	for s in HAIR_COLORS:   hair_color_select.add_item(s)
	for s in SKIN_TONES:    skin_tone_select.add_item(s)


func _load_current_avatar_data() -> void:
	var d := PlayerData.avatar_data
	face_select.selected       = _index_of(FACE_SHAPES,    _title_case(d.get("face_shape","Round")))
	eye_shape_select.selected  = _index_of(EYE_SHAPES,     _title_case(d.get("eye_shape","Almond")))
	eye_color_select.selected  = _index_of(EYE_COLORS,     _title_case(d.get("eye_color","Brown")))
	eyebrow_select.selected    = _index_of(EYEBROW_STYLES, _title_case(d.get("eyebrow_style","Natural")))
	hair_style_select.selected = _index_of(HAIR_STYLES,    _title_case(d.get("hair_style","Short Spiky")))
	hair_color_select.selected = _index_of(HAIR_COLORS,    _title_case(d.get("hair_color","Black")))
	skin_tone_select.selected  = _index_of(SKIN_TONES,     _title_case(d.get("skin_tone","Medium")))
	glasses_check.button_pressed   = d.get("has_glasses",   false)
	facial_hair_check.button_pressed = d.get("facial_hair", "none") != "none"


func _connect_generator() -> void:
	AvatarGenerator.generation_started.connect(_on_gen_started)
	AvatarGenerator.generation_progress.connect(_on_gen_progress)
	AvatarGenerator.generation_complete.connect(_on_gen_complete)
	AvatarGenerator.generation_failed.connect(_on_gen_failed)
	AvatarGenerator.features_detected.connect(_on_features_detected)


func _show_edit_step() -> void:
	step_upload.visible = false
	step_edit.visible   = true


func _on_upload_selfie() -> void:
	## Open native file dialog for image selection
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.filters   = PackedStringArray(["*.jpg,*.jpeg,*.png ; Images"])
	dialog.access    = FileDialog.ACCESS_FILESYSTEM
	add_child(dialog)
	dialog.file_selected.connect(_on_file_selected.bind(dialog))
	dialog.popup_centered(Vector2i(800, 600))


func _on_file_selected(path: String, dialog: FileDialog) -> void:
	dialog.queue_free()
	status_label.text = "Reading image…"
	progress_bar.visible = true

	## Read file and convert to base64
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		status_label.text = "Failed to read file."
		return
	var bytes := file.get_buffer(file.get_length())
	file.close()

	var ext := path.get_extension().to_lower()
	var mime := "image/jpeg" if ext in ["jpg","jpeg"] else "image/png"
	var b64  := Marshalls.raw_to_base64(bytes)
	var data_uri := "data:%s;base64,%s" % [mime, b64]

	status_label.text = "Detecting features…"
	AvatarGenerator.detect_features(data_uri)

	## Queue generation
	status_label.text = "Generating anime avatar…"
	AvatarGenerator.generate_from_base64(data_uri)


func _on_regenerate() -> void:
	if AvatarGenerator.is_generating():
		UIManager.show_toast("Already generating, please wait.")
		return
	_apply_current_selections_to_player_data()
	status_label.text = "Regenerating avatar from current settings…"
	progress_bar.visible = true
	## Generate from saved features dict
	AvatarGenerator.generate_from_base64(_build_feature_image_stub())


func _on_save() -> void:
	_apply_current_selections_to_player_data()
	NetworkManager.send_ws("profile", {
		"action":      "update_avatar",
		"avatar_data": PlayerData.avatar_data,
	})
	UIManager.show_toast("Avatar saved!")
	UIManager.pop()


func _apply_current_selections_to_player_data() -> void:
	PlayerData.avatar_data["face_shape"]    = FACE_SHAPES[face_select.selected].to_lower().replace(" ","_")
	PlayerData.avatar_data["eye_shape"]     = EYE_SHAPES[eye_shape_select.selected].to_lower().replace(" ","_")
	PlayerData.avatar_data["eye_color"]     = EYE_COLORS[eye_color_select.selected].to_lower()
	PlayerData.avatar_data["eyebrow_style"] = EYEBROW_STYLES[eyebrow_select.selected].to_lower().replace(" ","_")
	PlayerData.avatar_data["hair_style"]    = HAIR_STYLES[hair_style_select.selected].to_lower().replace(" ","_")
	PlayerData.avatar_data["hair_color"]    = HAIR_COLORS[hair_color_select.selected].to_lower().replace(" ","_")
	PlayerData.avatar_data["skin_tone"]     = SKIN_TONES[skin_tone_select.selected].to_lower().replace(" ","_")
	PlayerData.avatar_data["has_glasses"]   = glasses_check.button_pressed
	PlayerData.avatar_data["facial_hair"]   = "light_stubble" if facial_hair_check.button_pressed else "none"
	PlayerData.profile_updated.emit("avatar_data")


func _on_gen_started(job_id: String) -> void:
	status_label.text    = "Generating… (Job: %s)" % job_id.left(8)
	progress_bar.value   = 0.0
	progress_bar.visible = true


func _on_gen_progress(_job_id: String, progress: float) -> void:
	progress_bar.value = progress * 100.0
	status_label.text  = "Generating… %d%%" % int(progress * 100.0)


func _on_gen_complete(_job_id: String, avatar_url: String) -> void:
	status_label.text    = "✓ Avatar ready!"
	progress_bar.visible = false
	_show_edit_step()
	## Load avatar image into preview
	if not avatar_url.is_empty():
		_load_avatar_preview(avatar_url)


func _on_gen_failed(_job_id: String, reason: String) -> void:
	status_label.text    = "Failed: " + reason
	progress_bar.visible = false
	UIManager.show_toast("Avatar generation failed: " + reason)


func _on_features_detected(features: Dictionary) -> void:
	_current_features = features
	## Auto-fill dropdowns with detected values
	if features.has("face_shape"):
		face_select.selected = _index_of(FACE_SHAPES, _title_case(features.face_shape))
	if features.has("eye_shape"):
		eye_shape_select.selected = _index_of(EYE_SHAPES, _title_case(features.eye_shape))
	if features.has("eye_color"):
		eye_color_select.selected = _index_of(EYE_COLORS, _title_case(features.eye_color))
	if features.has("hair_color"):
		hair_color_select.selected = _index_of(HAIR_COLORS, _title_case(features.hair_color))
	if features.has("skin_tone"):
		skin_tone_select.selected = _index_of(SKIN_TONES, _title_case(features.skin_tone))
	if features.has("has_glasses"):
		glasses_check.button_pressed = features.has_glasses
	UIManager.show_toast("Features detected! Review and adjust as needed.")


func _load_avatar_preview(url: String) -> void:
	var http := HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(result, code, _h, body):
		http.queue_free()
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			var img := Image.new()
			if img.load_jpg_from_buffer(body) == OK or img.load_png_from_buffer(body) == OK:
				avatar_preview.texture = ImageTexture.create_from_image(img)
	, CONNECT_ONE_SHOT)
	http.request(url)


func _index_of(arr: Array, value: String) -> int:
	for i in range(arr.size()):
		if arr[i].to_lower() == value.to_lower():
			return i
	return 0


func _title_case(s: String) -> String:
	return s.replace("_"," ").capitalize()


func _build_feature_image_stub() -> String:
	## When re-generating without a selfie, send a placeholder 1x1 pixel
	## The server will use avatar_data to generate via prompt engineering instead
	return "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="
