## CharacterCustomizer — Live Character Appearance Controller
##
## Attaches to a player character node (LobbyPlayer or combat Player).
## Reads PlayerData.equipped_cosmetics and PlayerData.avatar_data to:
##   - Apply avatar data (skin tone, eye color, hair style/color)
##   - Apply equipped cosmetics (aura color, trail emitter, pet)
##   - Instantly update when cosmetics change
##
## Works as a reusable component: attach to any character scene.

class_name CharacterCustomizer
extends Node

# ── Constants ──────────────────────────────────────────────────────────────────

## Colour mappings — anime skin tones
const SKIN_TONE_COLORS: Dictionary = {
	"fair":        Color(1.00, 0.92, 0.86),
	"light":       Color(0.98, 0.87, 0.79),
	"medium_light":Color(0.94, 0.80, 0.68),
	"medium":      Color(0.87, 0.71, 0.55),
	"medium_dark": Color(0.72, 0.55, 0.40),
	"dark":        Color(0.52, 0.35, 0.22),
	"deep":        Color(0.32, 0.20, 0.12),
}

const EYE_COLORS: Dictionary = {
	"brown":  Color(0.40, 0.25, 0.12),
	"blue":   Color(0.25, 0.55, 0.95),
	"green":  Color(0.20, 0.70, 0.35),
	"hazel":  Color(0.55, 0.45, 0.20),
	"grey":   Color(0.60, 0.62, 0.65),
	"purple": Color(0.60, 0.25, 0.90),
	"red":    Color(0.90, 0.15, 0.15),
	"gold":   Color(1.00, 0.78, 0.15),
	"cyan":   Color(0.15, 0.88, 0.95),
	"pink":   Color(0.98, 0.55, 0.75),
}

const HAIR_COLORS: Dictionary = {
	"black":        Color(0.10, 0.10, 0.12),
	"dark_brown":   Color(0.25, 0.15, 0.08),
	"brown":        Color(0.50, 0.30, 0.15),
	"blonde":       Color(0.98, 0.88, 0.45),
	"auburn":       Color(0.65, 0.22, 0.10),
	"red":          Color(0.90, 0.15, 0.10),
	"white":        Color(0.96, 0.96, 0.98),
	"silver":       Color(0.80, 0.82, 0.88),
	"blue":         Color(0.25, 0.50, 0.98),
	"purple":       Color(0.65, 0.20, 0.95),
	"pink":         Color(0.98, 0.55, 0.75),
	"green":        Color(0.25, 0.88, 0.40),
	"orange":       Color(0.98, 0.55, 0.15),
	"gradient":     Color(0.75, 0.50, 0.95),
}

const AURA_COLORS: Dictionary = {
	"default_aura": Color(0.30, 0.65, 1.00, 0.70),
	"aura_fire":    Color(1.00, 0.40, 0.10, 0.80),
	"aura_void":    Color(0.40, 0.05, 0.70, 0.75),
	"aura_lumora":  Color(1.00, 0.85, 0.20, 0.90),
}

# ── Node References (set by parent) ───────────────────────────────────────────

var skin_mesh:    Node2D  = null   ## Polygon2D or Sprite2D for body/face
var hair_mesh:    Node2D  = null   ## Polygon2D for hair
var eye_left:     Node2D  = null
var eye_right:    Node2D  = null
var aura_particles: GPUParticles2D = null
var trail_particles:GPUParticles2D = null

# ── Lifecycle ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	EventBus.cosmetic_equipped.connect(_on_cosmetic_equipped)
	PlayerData.profile_updated.connect(_on_profile_updated)
	## Apply on first frame
	call_deferred("apply_all")


# ── Public API ─────────────────────────────────────────────────────────────────

## Apply all cosmetics and avatar data immediately.
func apply_all() -> void:
	apply_avatar_data(PlayerData.avatar_data)
	apply_equipped_cosmetics(PlayerData.equipped_cosmetics)


## Apply avatar appearance data (face shape, colours).
func apply_avatar_data(data: Dictionary) -> void:
	## Skin tone
	var skin_key: String = data.get("skin_tone", "medium")
	var skin_color: Color = SKIN_TONE_COLORS.get(skin_key, Color(0.87, 0.71, 0.55))
	if skin_mesh and skin_mesh is Polygon2D:
		skin_mesh.color = skin_color

	## Eye colour
	var eye_key: String = data.get("eye_color", "brown")
	var eye_color: Color = EYE_COLORS.get(eye_key, EYE_COLORS.brown)
	if eye_left and eye_left is Polygon2D:
		eye_left.color  = eye_color
	if eye_right and eye_right is Polygon2D:
		eye_right.color = eye_color

	## Hair colour
	var hair_key: String = data.get("hair_color", "black")
	var hair_color: Color = HAIR_COLORS.get(hair_key, HAIR_COLORS.black)
	if hair_mesh and hair_mesh is Polygon2D:
		hair_mesh.color = hair_color


## Apply equipped cosmetics.
func apply_equipped_cosmetics(cosmetics: Dictionary) -> void:
	## Aura
	var aura_id: String = cosmetics.get("aura", "default_aura")
	if aura_particles:
		var aura_color: Color = AURA_COLORS.get(aura_id, AURA_COLORS.get("default_aura"))
		aura_particles.modulate = aura_color
		aura_particles.emitting = true

	## Trail
	var trail_id: String = cosmetics.get("trail", "")
	if trail_particles:
		trail_particles.emitting = not trail_id.is_empty() and trail_id != "trail_none"
		if trail_id == "trail_fire":
			trail_particles.modulate = Color(1.0, 0.4, 0.1, 0.8)
		elif trail_id == "trail_stars":
			trail_particles.modulate = Color(0.8, 0.9, 1.0, 0.7)


# ── Event Handlers ─────────────────────────────────────────────────────────────

func _on_cosmetic_equipped(_player_id: int, slot: String, _item_id: String) -> void:
	match slot:
		"aura":  apply_equipped_cosmetics(PlayerData.equipped_cosmetics)
		"trail": apply_equipped_cosmetics(PlayerData.equipped_cosmetics)


func _on_profile_updated(field: String) -> void:
	if field == "avatar_data":
		apply_avatar_data(PlayerData.avatar_data)
	elif field == "cosmetics":
		apply_equipped_cosmetics(PlayerData.equipped_cosmetics)
