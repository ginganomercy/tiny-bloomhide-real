shader_type canvas_item;

// TARGET RENDERER: gl_compatibility
// Mobile-safe single-pass animated water sparkle & ripple strip for VALLEY_HUB stream tiles.
// Zero dynamic for() loops to preserve consistent 60 FPS on Android GLES3/GLES2 devices.

uniform float speed : hint_range(0.1, 3.0) = 0.75;
uniform vec4 shimmer_color : source_color = vec4(0.88, 0.98, 1.0, 0.42);
uniform vec4 deep_tint : source_color = vec4(0.28, 0.58, 0.72, 0.14);

void fragment() {
	vec2 uv = UV;
	float t = TIME * speed;

	// Layered sine wavelets without branching loops
	float wave_a = sin(uv.x * 38.0 + t * 2.2 + sin(uv.y * 12.0 + t) * 1.4);
	float wave_b = sin(uv.x * 22.0 - t * 1.6 + uv.y * 18.0);
	float sparkle_band = smoothstep(0.84, 0.98, wave_a * 0.55 + wave_b * 0.45);

	// Soft vertical fade near top/bottom stream banks
	float bank_mask = smoothstep(0.0, 0.18, uv.y) * smoothstep(1.0, 0.82, uv.y);

	vec4 col = mix(deep_tint, shimmer_color, sparkle_band);
	col.a *= bank_mask;
	COLOR = col;
}
