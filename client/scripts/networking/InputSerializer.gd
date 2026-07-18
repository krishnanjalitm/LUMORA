## InputSerializer — Compact Binary Input Encoding
##
## Converts a player's _input dict (from PlayerController) into a compact
## Dictionary/PackedByteArray for network transport, and decodes it on receipt.
##
## Wire format (1 byte flags + 4 bytes tick = 5 bytes per frame):
##   Byte 0  bit-field:
##     bit 0 = move_left
##     bit 1 = move_right
##     bit 2 = jump
##     bit 3 = dash
##     bit 4 = sprint
##     bit 5 = fire_primary
##     bit 6 = fire_secondary
##     bit 7 = fire_ultimate
##   Bytes 1–2  int16 analog_x   (-32768 .. 32767, mapped from -1.0..1.0)
##   Bytes 3–4  int16 analog_y
##   Bytes 5–8  uint32 tick
##   Bytes 9–16 float32 aim_x, float32 aim_y  (world-space mouse/stick)
## Total: 17 bytes per input frame

class_name InputSerializer
extends RefCounted

# ── Constants ──────────────────────────────────────────────────────────────────

const FRAME_BYTES: int = 17

# ── Bit flags ─────────────────────────────────────────────────────────────────

const BIT_LEFT:      int = 1 << 0
const BIT_RIGHT:     int = 1 << 1
const BIT_JUMP:      int = 1 << 2
const BIT_DASH:      int = 1 << 3
const BIT_SPRINT:    int = 1 << 4
const BIT_FIRE_PRI:  int = 1 << 5
const BIT_FIRE_SEC:  int = 1 << 6
const BIT_FIRE_ULT:  int = 1 << 7

# ── Public API ─────────────────────────────────────────────────────────────────

## Encode a single input frame to PackedByteArray.
## input_dict: the _input dict from PlayerController
## tick:       NetworkClock.tick at sample time
## aim_pos:    world-space aim position (mouse / right-stick projected)
static func encode(input_dict: Dictionary, tick: int, aim_pos: Vector2) -> PackedByteArray:
	var buf := PackedByteArray()
	buf.resize(FRAME_BYTES)

	# Byte 0: flags
	var flags: int = 0
	if input_dict.get("left",     false): flags |= BIT_LEFT
	if input_dict.get("right",    false): flags |= BIT_RIGHT
	if input_dict.get("jump",     false): flags |= BIT_JUMP
	if input_dict.get("dash",     false): flags |= BIT_DASH
	if input_dict.get("sprint",   false): flags |= BIT_SPRINT
	if input_dict.get("fire_pri", false): flags |= BIT_FIRE_PRI
	if input_dict.get("fire_sec", false): flags |= BIT_FIRE_SEC
	if input_dict.get("fire_ult", false): flags |= BIT_FIRE_ULT
	buf.encode_u8(0, flags)

	# Bytes 1–2: analog_x, bytes 3–4: analog_y
	var ax: float = clamp(input_dict.get("analog_x", 0.0), -1.0, 1.0)
	var ay: float = clamp(input_dict.get("analog_y", 0.0), -1.0, 1.0)
	buf.encode_s16(1, int(ax * 32767.0))
	buf.encode_s16(3, int(ay * 32767.0))

	# Bytes 5–8: tick (uint32)
	buf.encode_u32(5, tick)

	# Bytes 9–12: aim_x (float32), Bytes 13–16: aim_y (float32)
	buf.encode_float(9,  aim_pos.x)
	buf.encode_float(13, aim_pos.y)

	return buf


## Decode a PackedByteArray back to an input dict.
static func decode(buf: PackedByteArray) -> Dictionary:
	if buf.size() < FRAME_BYTES:
		push_warning("[InputSerializer] Buffer too short (%d bytes)" % buf.size())
		return {}

	var flags: int = buf.decode_u8(0)
	var ax: float  = float(buf.decode_s16(1)) / 32767.0
	var ay: float  = float(buf.decode_s16(3)) / 32767.0
	var t:  int    = buf.decode_u32(5)
	var aimx: float = buf.decode_float(9)
	var aimy: float = buf.decode_float(13)

	return {
		"left":      bool(flags & BIT_LEFT),
		"right":     bool(flags & BIT_RIGHT),
		"jump":      bool(flags & BIT_JUMP),
		"dash":      bool(flags & BIT_DASH),
		"sprint":    bool(flags & BIT_SPRINT),
		"fire_pri":  bool(flags & BIT_FIRE_PRI),
		"fire_sec":  bool(flags & BIT_FIRE_SEC),
		"fire_ult":  bool(flags & BIT_FIRE_ULT),
		"analog_x":  ax,
		"analog_y":  ay,
		"fire_primary":   bool(flags & BIT_FIRE_PRI),
		"fire_secondary": bool(flags & BIT_FIRE_SEC),
		"fire_ultimate":  bool(flags & BIT_FIRE_ULT),
		"grapple":   false,
		"jetpack":   false,
		"tick":      t,
		"aim":       Vector2(aimx, aimy),
	}


## Encode an entire ring buffer of input frames (for redundant send).
## Returns one flat buffer: [count u8][frame0][frame1]...[frameN]
static func encode_batch(frames: Array[PackedByteArray]) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(1 + frames.size() * FRAME_BYTES)
	out.encode_u8(0, mini(frames.size(), 255))
	var offset: int = 1
	for f in frames:
		for i in range(FRAME_BYTES):
			out[offset + i] = f[i]
		offset += FRAME_BYTES
	return out


## Decode a batch back to Array[Dictionary].
static func decode_batch(buf: PackedByteArray) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if buf.size() < 1:
		return result
	var count: int = buf.decode_u8(0)
	var offset: int = 1
	for i in range(count):
		if offset + FRAME_BYTES > buf.size():
			break
		var frame_buf := buf.slice(offset, offset + FRAME_BYTES)
		result.append(decode(frame_buf))
		offset += FRAME_BYTES
	return result
