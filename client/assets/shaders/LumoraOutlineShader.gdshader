## LumoraOutlineShader — Animated Anime Character Outline
##
## 8-tap offset outline shader with animated thickness pulse.
## Apply to a second Sprite2D positioned below the character sprite,
## using the same texture — it renders only the outline color.

shader_type canvas_item;
render_mode unshaded;

/// Outline color (supports transparency for soft glow edge)
uniform vec4  outline_color : source_color = vec4(0.1, 0.1, 0.2, 1.0);

/// Outline thickness in pixels
uniform float outline_width : hint_range(0.5, 8.0) = 2.0;

/// Enable animated width pulse (1.0 = on)
uniform float pulse_enabled : hint_range(0.0, 1.0) = 0.0;

/// Pulse speed
uniform float pulse_speed   : hint_range(0.1, 5.0) = 2.0;

/// Pulse amplitude (fraction of outline_width)
uniform float pulse_amp     : hint_range(0.0, 1.0) = 0.3;

void fragment() {
	vec2 pixel_size = TEXTURE_PIXEL_SIZE;

	float pulse = 1.0 + pulse_enabled * pulse_amp * sin(TIME * pulse_speed);
	float w     = outline_width * pulse;

	// 8-tap circle sample
	float a = 0.0;
	for (int i = 0; i < 8; i++) {
		float angle  = float(i) * 3.14159265 * 0.25;
		vec2  offset = vec2(cos(angle), sin(angle)) * pixel_size * w;
		a            = max(a, texture(TEXTURE, UV + offset).a);
	}

	// Only show outline where the original texture is transparent
	float src_alpha = texture(TEXTURE, UV).a;
	float outline_a = clamp(a - src_alpha, 0.0, 1.0);

	COLOR = vec4(outline_color.rgb, outline_color.a * outline_a);
}
