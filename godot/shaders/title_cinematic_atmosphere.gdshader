shader_type canvas_item;

// TARGET RENDERER: gl_compatibility
// Single-pass Title Screen cinematic god-rays, botanical vignette & right-column contrast scrim.
// Zero dynamic for() loops for rock-solid Android GLES3/GLES2 & Desktop OpenGL3 execution.

uniform float time_mood : hint_range(0.0, 1.0) = 0.5;
uniform float ray_intensity : hint_range(0.0, 1.0) = 0.42;

void fragment() {
	vec2 uv = UV;
	float t = TIME * 0.35;

	// Three gentle diagonal god-ray shafts slanted from upper-left canopy sky
	float diag = uv.x * 1.15 + uv.y * 0.55;
	float ray_a = pow(max(0.0, sin((diag - 0.32) * 8.5 + sin(t) * 0.35)), 4.0);
	float ray_b = pow(max(0.0, sin((diag - 0.72) * 6.0 - cos(t * 0.8) * 0.3)), 4.0);
	float ray_c = pow(max(0.0, sin((diag - 1.18) * 7.2 + sin(t * 1.1) * 0.25)), 5.0);
	float rays = (ray_a * 0.55 + ray_b * 0.35 + ray_c * 0.30) * smoothstep(1.0, 0.05, uv.y) * smoothstep(0.92, 0.15, uv.x);

	vec3 ray_day = vec3(1.0, 0.96, 0.78);
	vec3 ray_dusk = vec3(1.0, 0.72, 0.42);
	vec3 ray_night = vec3(0.46, 0.86, 0.76);
	vec3 ray_col = mix(mix(ray_day, ray_dusk, clamp(time_mood * 2.0, 0.0, 1.0)), ray_night, clamp((time_mood - 0.5) * 2.0, 0.0, 1.0));

	// Soft edge vignette & gentle right-side scrim so FrostedMenuCard pops crisply
	vec2 centered = (uv - vec2(0.5)) * vec2(1.15, 1.35);
	float edge_dist = smoothstep(0.38, 1.08, length(centered));
	vec3 vig_col = mix(vec3(0.14, 0.20, 0.13), vec3(0.07, 0.09, 0.18), time_mood);

	float right_scrim = smoothstep(0.42, 0.92, uv.x) * 0.14;
	float out_alpha = clamp(rays * ray_intensity + edge_dist * 0.38 + right_scrim, 0.0, 0.72);
	vec3 out_rgb = mix(vig_col, ray_col, clamp(rays * 1.4, 0.0, 1.0));
	COLOR = vec4(out_rgb, out_alpha);
}
