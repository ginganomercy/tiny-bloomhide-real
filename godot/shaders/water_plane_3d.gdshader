shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

// TARGET RENDERER: gl_compatibility
// Visual-first HD-2D stream water shader for VALLEY_HUB Lantern Marsh river trough.
// Uses analytical wave derivatives without dynamic for() loops for clean OpenGL ES 3 playback.

uniform vec4 shallow_color : source_color = vec4(0.32, 0.68, 0.74, 0.78);
uniform vec4 deep_color : source_color = vec4(0.14, 0.42, 0.54, 0.88);
uniform vec4 foam_color : source_color = vec4(0.90, 0.98, 0.96, 0.85);
uniform float wave_speed : hint_range(0.2, 3.0) = 1.05;

void fragment() {
	float t = TIME * wave_speed;
	vec2 wuv = UV * vec2(14.0, 2.2);

	float w1 = sin(wuv.x * 2.4 + t * 1.9 + cos(wuv.y * 5.0 - t * 1.2));
	float w2 = cos(wuv.x * 4.1 - t * 1.4 + wuv.y * 7.5);
	float ripple = (w1 * 0.55 + w2 * 0.45);

	float bank_dist = min(UV.y, 1.0 - UV.y);
	float edge_foam = smoothstep(0.14, 0.02, bank_dist + ripple * 0.025);
	float sparkle = smoothstep(0.76, 0.95, w1 * 0.5 + w2 * 0.5);

	vec3 base_col = mix(deep_color.rgb, shallow_color.rgb, 0.5 + 0.5 * ripple);
	vec3 final_col = mix(base_col, foam_color.rgb, clamp(edge_foam * 0.75 + sparkle * 0.45, 0.0, 1.0));

	ALBEDO = final_col;
	ROUGHNESS = 0.10;
	SPECULAR = 0.85;
	ALPHA = clamp(mix(deep_color.a, foam_color.a, edge_foam * 0.6), 0.72, 0.95);
	EMISSION = foam_color.rgb * (sparkle * 0.12);
}
