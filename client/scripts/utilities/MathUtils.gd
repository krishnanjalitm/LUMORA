## MathUtils — Shared Math Helpers
##
## Static utility functions used throughout the codebase.
## No state, no dependencies.

extends RefCounted

## Smoothly remap a value from one range to another.
static func remap(value: float, from_min: float, from_max: float, to_min: float, to_max: float) -> float:
	return to_min + (value - from_min) / (from_max - from_min) * (to_max - to_min)


## Lerp an angle in radians (handles wrap-around correctly).
static func lerp_angle_smooth(current: float, target: float, weight: float) -> float:
	return lerp_angle(current, target, weight)


## Return the sign of a float (-1, 0, or 1) as an integer.
static func sign_int(value: float) -> int:
	if value > 0.0:
		return 1
	elif value < 0.0:
		return -1
	return 0


## Clamp a Vector2's magnitude.
static func clamp_magnitude(v: Vector2, max_length: float) -> Vector2:
	if v.length_squared() > max_length * max_length:
		return v.normalized() * max_length
	return v


## Spring-damper interpolation for smooth camera follow (critically damped).
## source: https://theorangeduck.com/page/spring-roll-call
static func spring_damp(current: float, target: float, velocity: float, stiffness: float, delta: float) -> Array:
	var diff: float     = target - current
	var spring_force    = diff * stiffness
	var damping_force   = -velocity * 2.0 * sqrt(stiffness)
	velocity           += (spring_force + damping_force) * delta
	current            += velocity * delta
	return [current, velocity]


## Vector2 spring-damper.
static func spring_damp_v2(current: Vector2, target: Vector2, velocity: Vector2, stiffness: float, delta: float) -> Array:
	var rx: Array = spring_damp(current.x, target.x, velocity.x, stiffness, delta)
	var ry: Array = spring_damp(current.y, target.y, velocity.y, stiffness, delta)
	return [Vector2(rx[0], ry[0]), Vector2(rx[1], ry[1])]


## Returns a random point inside a rectangle (used for spawn scatter).
static func random_point_in_rect(rect: Rect2) -> Vector2:
	return Vector2(
		randf_range(rect.position.x, rect.end.x),
		randf_range(rect.position.y, rect.end.y)
	)


## Simple hash for generating a consistent color from a string (team colors, etc.)
static func color_from_string(s: String) -> Color:
	var h: int = s.hash()
	return Color.from_hsv(
		(h & 0xFF) / 255.0,
		0.6,
		0.9
	)


## Format seconds as MM:SS string.
static func format_time(seconds: float) -> String:
	var m: int = int(seconds) / 60
	var s: int = int(seconds) % 60
	return "%02d:%02d" % [m, s]


## Format large numbers with K/M suffix (e.g. 1500 → "1.5K").
static func format_number(n: int) -> String:
	if n >= 1_000_000:
		return "%.1fM" % (n / 1_000_000.0)
	elif n >= 1_000:
		return "%.1fK" % (n / 1_000.0)
	return str(n)
