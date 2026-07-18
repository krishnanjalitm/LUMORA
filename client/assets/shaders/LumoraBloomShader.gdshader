## LumoraBloomShader — Soft Anime Bloom / Glow Effect
##
## Screen-space bloom pass intended for use on a CanvasLayer overlay
## or as a post-process on a SubViewport.
## Implements a simple 2-pass Gaussian blur + additive blend.

shader_type canvas_item;
render_mode unshaded, blend_add;

/// Bloom intensity (how bright the glow is)
uniform float bloom_intensity : hint_range(0.0, 3.0) = 0.8;

/// Threshold — only pixels brighter than this bloom
uniform float threshold       : hint_range(0.0, 1.0) = 0.6;

/// Blur radius in pixels
uniform float blur_radius     : hint_range(1.0, 16.0) = 6.0;

/// Tint color for the bloom (white = neutral)
uniform vec4  bloom_tint      : source_color = vec4(1.0, 0.95, 0.85, 1.0);

void fragment() {
	vec2 ps     = TEXTURE_PIXEL_SIZE;
	vec3 color  = vec3(0.0);
	float total = 0.0;

	// 9-tap Gaussian blur kernel
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			vec2 offset    = vec2(float(x), float(y)) * ps * blur_radius;
			vec4 sample    = texture(TEXTURE, UV + offset);
			float weight   = exp(-float(x*x + y*y) * 0.5);
			color         += sample.rgb * weight;
			total         += weight;
		}
	}
	color /= total;

	// Extract bright areas
	float brightness = dot(color, vec3(0.2126, 0.7152, 0.0722));
	float extract    = smoothstep(threshold, threshold + 0.1, brightness);
	color           *= extract;

	COLOR = vec4(color * bloom_tint.rgb * bloom_intensity, extract * bloom_intensity * 0.5);
}
