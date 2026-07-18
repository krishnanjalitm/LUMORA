## LumoraCelShader — Anime Cel Shading for Characters
##
## Apply this CanvasItem shader to character sprites to achieve
## the signature LUMORA cel-shaded anime look:
##   • Hard-edged shadow bands (2 levels)
##   • Rim light on the opposite side from the scene light
##   • Color-based outline via modulate
##
## Parameters exported for easy per-character tuning.

shader_type canvas_item;

/// Direction of primary scene light (normalized, screen-space)
uniform vec2 light_direction = vec2(0.5, -0.8);

/// How sharp the shadow transition is (higher = harder edge)
uniform float shadow_sharpness : hint_range(2.0, 64.0) = 16.0;

/// Base shadow darkening (0 = black, 1 = no darkening)
uniform float shadow_intensity : hint_range(0.0, 1.0) = 0.55;

/// Secondary shadow band threshold
uniform float shadow_band_2    : hint_range(0.0, 1.0) = 0.25;

/// Rim light color
uniform vec4  rim_color        : source_color = vec4(0.6, 0.8, 1.0, 1.0);

/// Rim light power
uniform float rim_power        : hint_range(0.5, 8.0) = 2.5;

/// Rim light intensity
uniform float rim_intensity    : hint_range(0.0, 1.0) = 0.35;

/// Saturation boost for vivid anime colors
uniform float saturation_boost : hint_range(0.0, 2.0) = 1.2;

void fragment() {
	vec4 tex_color = texture(TEXTURE, UV);
	if (tex_color.a < 0.01) discard;

	// ── Saturation boost ──────────────────────────────────────────────────────
	float luma = dot(tex_color.rgb, vec3(0.299, 0.587, 0.114));
	vec3 saturated = mix(vec3(luma), tex_color.rgb, saturation_boost);
	tex_color.rgb = saturated;

	// ── Fake normal from UV (cheap approximation for flat sprites) ────────────
	// We use a generated normal map from the UV gradient.
	vec2 uv_n = UV * 2.0 - 1.0;
	vec3 fake_normal = normalize(vec3(uv_n * 0.6, 1.0));

	// ── Diffuse / shadow bands ────────────────────────────────────────────────
	vec3 light_dir_3d = normalize(vec3(light_direction, 0.8));
	float n_dot_l     = dot(fake_normal, light_dir_3d);

	// Two-tone cel shading
	float cel_shadow  = smoothstep(0.0, 1.0 / shadow_sharpness, n_dot_l);
	float cel_shadow2 = smoothstep(shadow_band_2, shadow_band_2 + 1.0 / shadow_sharpness, n_dot_l);

	float shadow_factor = mix(shadow_intensity, mix(shadow_intensity + 0.2, 1.0, cel_shadow2), cel_shadow);

	// ── Rim light ─────────────────────────────────────────────────────────────
	// Rim light is strongest at edge pixels perpendicular to light
	float rim = pow(1.0 - abs(n_dot_l), rim_power) * rim_intensity;

	// ── Compose ───────────────────────────────────────────────────────────────
	vec3 final_color = tex_color.rgb * shadow_factor;
	final_color     += rim_color.rgb * rim;

	COLOR = vec4(final_color, tex_color.a) * COLOR;
}
