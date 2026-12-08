shader_type canvas_item;

// TARGET RENDERER: gl_compatibility (Android OpenGL ES 3 / WebGL2)
// Branching free of dynamic for() loops for thermal & GPU budget compliance.

uniform float breath_hz : hint_range(0.0, 4.0) = 1.65;
uniform float breath_amp : hint_range(0.0, 0.025) = 0.008;
uniform float phase_offset : hint_range(0.0, 6.283) = 0.0;
uniform float blink_mix : hint_range(0.0, 1.0) = 0.0;
uniform float mood_warmth : hint_range(-1.0, 1.0) = 0.0;
uniform vec3 accent_tint : source_color = vec3(0.95, 0.85, 0.72);
uniform float is_passive : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	// Subtle torso/shoulder rise during chest breathing while anchoring base flush to bottom edge
	float torso_weight = smoothstep(0.95, 0.25, UV.y);
	float breath = sin(TIME * breath_hz + phase_offset);
	VERTEX.y += breath * breath_amp * 520.0 * torso_weight;
	// Gentle micro-lean for active speaker
	float active_mult = 1.0 - (is_passive * 0.65);
	VERTEX.x += cos(TIME * breath_hz * 0.5 + phase_offset) * 1.4 * torso_weight * active_mult;
}

void fragment() {
	vec2 uv = UV;
	// Soft micro-blink vertical crease compression centered over upper face eye band (~0.30-0.37)
	if (blink_mix > 0.01) {
		float eye_band = exp(-pow((uv.y - 0.335) / 0.032, 2.0));
		uv.y += (0.335 - uv.y) * eye_band * blink_mix * 0.52;
	}

	vec4 tex = texture(TEXTURE, clamp(uv, vec2(0.002), vec2(0.998)));
	vec3 col = tex.rgb;

	// Warm / gloomy mood rim wash
	if (mood_warmth > 0.01) {
		float rim = smoothstep(0.65, 0.15, uv.y);
		col = mix(col, col + accent_tint * 0.08, mood_warmth * rim);
	} else if (mood_warmth < -0.01) {
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, mix(vec3(luma), vec3(0.55, 0.68, 0.88), 0.18), abs(mood_warmth) * 0.35);
	}

	// Subtle blink eyelid shadow softly visible only on dark iris band during peak blink
	if (blink_mix > 0.45) {
		float eye_line = exp(-pow((uv.y - 0.335) / 0.010, 2.0));
		float center_face = smoothstep(0.25, 0.38, uv.x) * smoothstep(0.75, 0.62, uv.x);
		col = mix(col, col * 0.72, eye_line * center_face * (blink_mix - 0.45) * 1.4);
	}

	COLOR = vec4(clamp(col, 0.0, 1.0), tex.a);
}
