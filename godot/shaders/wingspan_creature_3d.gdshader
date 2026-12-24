shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

// TARGET RENDERER: gl_compatibility
// 3D cutout creature & botanical shader for TerrariumMain3D Glass-Box Aquarium.
// Supports foot-pinned breeze sway, wingbeat flutter, dormancy desaturation, & iridescent morph sheen.

uniform sampler2D albedo_tex : source_color, filter_linear;
uniform float alpha_cutoff : hint_range(0.1, 0.9) = 0.45;
uniform float foot_pin_v : hint_range(0.5, 1.0) = 0.94;
uniform float sway_amp : hint_range(0.0, 0.20) = 0.045;
uniform float wing_beat_hz : hint_range(0.0, 18.0) = 2.6;
uniform float wing_beat_amp : hint_range(0.0, 0.14) = 0.03;
uniform float dormant_mix : hint_range(0.0, 1.0) = 0.0;
uniform float rare_glow : hint_range(0.0, 1.0) = 0.0;
uniform vec3 rarity_tint : source_color = vec3(1.0, 0.86, 0.36);

void vertex() {
	float v_anchor = clamp(1.0 - UV.y, 0.0, 1.0);
	float sway = sin(TIME * 2.1 + VERTEX.x * 3.0) * sway_amp * v_anchor;
	VERTEX.x += sway;
	VERTEX.z += cos(TIME * wing_beat_hz) * wing_beat_amp * abs(VERTEX.x);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a < alpha_cutoff) {
		discard;
	}
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 dormant_col = mix(vec3(lum), vec3(0.76, 0.68, 0.52), 0.35);
	vec3 final_col = mix(tex.rgb, dormant_col, dormant_mix);

	float shimmer = 0.5 + 0.5 * sin(TIME * 2.8 + UV.x * 12.0 + UV.y * 8.0);
	ALBEDO = mix(final_col, rarity_tint, rare_glow * shimmer * 0.25);
	ROUGHNESS = mix(0.68, 0.25, rare_glow);
	EMISSION = rarity_tint * (rare_glow * shimmer * 0.22);
}
