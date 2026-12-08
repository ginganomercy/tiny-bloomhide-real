shader_type canvas_item;

// =============================================================================
// wingspan_creature_rig.gdshader
// Unified Vertex Biomechanical Secondary-Motion + Fragment Rarity Morph Shader
// =============================================================================
// TARGET RENDERER: gl_compatibility (OpenGL ES 3.0 / ANGLE on Windows/Android)
// WHY gl_compatibility: Vulkan causes TDR crashes on Intel HD 620 and similar
//   low-end mobile GPUs. All fragment ops use static if-else chains — NO dynamic
//   loop counts, NO texture arrays, NO compute shaders.
//
// MOBILE OPTIMIZATION NOTES:
// - All arithmetic uses float (32-bit). GLSL ES 3.0 (gl_compatibility) does NOT
//   support mediump on canvas_item uniforms, but Godot's compiler may lower
//   precision internally on mobile. No manual precision qualifiers needed.
// - Fragment: static if-else rarity chain (rarity_mode 0-4). Max 2 branches
//   taken per fragment. No loops with dynamic bounds.
// - Mythic iridescent (rarity_mode==4): one sin() call with TIME * 1.4 — the
//   most expensive op in this shader. Already minimal; no further reduction
//   possible without losing the iridescence effect. Document and accept.
// - Vertex: one sin() or pow() call per motion profile branch. Static dispatch.
// - Early discard (tex.a < 0.02) avoids fragment work on transparent regions.
//
// Motion Profiles: 0=FoliageWind, 1=FlyerWingFlap, 2=MantisSwayAndLunge, 3=CrawlerStepBob
// =============================================================================
uniform int motion_profile : hint_range(0, 3) = 1;
uniform float foot_pin_v : hint_range(0.5, 1.0) = 0.96;
uniform float sway_amp_rad : hint_range(0.0, 0.35) = 0.028;
uniform float speed_hz : hint_range(0.1, 12.0) = 0.55;
uniform float phase_offset : hint_range(0.0, 6.283185) = 0.0;
uniform float tap_spring : hint_range(0.0, 1.5) = 0.0;
uniform float flip_dir : hint_range(-1.0, 1.0) = 1.0;
uniform float wing_beat_hz : hint_range(0.0, 24.0) = 0.0;
uniform float peristalsis_mix : hint_range(0.0, 1.0) = 0.0;
uniform float reaction_shake : hint_range(0.0, 1.5) = 0.0;

uniform int rarity_mode : hint_range(0, 4) = 0; // 0=Common, 1=Uncommon, 2=Rare, 3=EpicPearl, 4=MythicIridescent
uniform float light_angle : hint_range(0.0, 1.0) = 0.38;
uniform vec3 ambient_tint : source_color = vec3(0.95, 0.94, 0.88);
uniform float glow_pulse : hint_range(0.0, 1.5) = 0.0;
uniform float dormant_mix : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	float t = (TIME * speed_hz * 6.283185) + phase_offset;
	// Pin tarsus/stem roots near foot_pin_v so grounded bugs lock cleanly onto wood/moss
	float root_weight = smoothstep(foot_pin_v, max(0.05, foot_pin_v - 0.62), UV.y);

	vec2 offset = vec2(0.0);
	if (motion_profile == 0) {
		// Gentle botanical foliage breeze
		float gust = sin(t) * 0.65 + sin(t * 0.43 + 1.2) * 0.25;
		offset.x += gust * sway_amp_rad * 22.0 * root_weight;
	} else if (motion_profile == 1) {
		// Smooth wing breath + optional rapid hover flutter when wing_beat_hz > 0
		float smooth_flap = sin(t);
		float wing_zone = smoothstep(0.75, 0.12, UV.y);
		float flutter = sin((TIME * max(wing_beat_hz, 0.5) * 6.283185) + phase_offset) * clamp(wing_beat_hz * 0.05, 0.0, 0.85);
		offset.y -= (smooth_flap * sway_amp_rad * 14.0 + flutter * 4.5) * wing_zone * (1.0 + tap_spring * 0.50);
		offset.x -= flip_dir * (0.5 + 0.5 * smooth_flap) * sway_amp_rad * 6.0 * wing_zone;
	} else if (motion_profile == 2) {
		// Orchid Mantis calm leaf-mimic sway (pure continuous sine, no sharp spikes)
		float stalk_sway = sin(t * 0.55);
		float lunge = tap_spring * smoothstep(0.55, 0.16, UV.y);
		offset.x += stalk_sway * sway_amp_rad * 14.0 * root_weight - flip_dir * lunge * 10.0;
		offset.y -= lunge * 5.0;
	} else {
		// Symmetric serene breathing + optional juvenile inchworm peristalsis wave along body X
		float breath = sin(t * 0.65) * 0.5 + 0.5;
		offset.y -= breath * sway_amp_rad * 7.0 * root_weight;
		offset.x += flip_dir * sin(t * 0.65 + 0.8) * sway_amp_rad * 4.0 * root_weight;
		if (peristalsis_mix > 0.01) {
			float arch = sin(UV.x * 7.5 - t * 2.2 * flip_dir);
			offset.y -= max(0.0, arch) * 3.4 * peristalsis_mix * smoothstep(0.95, 0.30, UV.y);
			offset.x += cos(UV.x * 7.5 - t * 2.2 * flip_dir) * 1.8 * peristalsis_mix;
		}
	}

	if (reaction_shake > 0.01) {
		offset.x += sin(TIME * 46.0 + UV.y * 8.0) * reaction_shake * 2.4;
		offset.y += cos(TIME * 38.0) * reaction_shake * 1.2;
	}

	VERTEX += offset;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.02) {
		discard;
	}

	vec3 col = tex.rgb;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	bool is_foliage_green = (col.g > col.r + 0.032) && (col.g > col.b + 0.015);

	if (rarity_mode == 1) {
		col = pow(col, vec3(1.06));
	} else if (rarity_mode == 2 && !is_foliage_green) {
		col = vec3(
			clamp(col.r * 1.13 + 0.04, 0.0, 1.0),
			col.g * 0.78,
			clamp(col.b * 1.18 + 0.06, 0.0, 1.0)
		);
	} else if (rarity_mode == 3 && !is_foliage_green) {
		vec3 pearl = mix(vec3(0.26, 0.23, 0.22), vec3(0.98, 0.96, 0.93), smoothstep(0.18, 0.85, luma));
		col = mix(col, pearl, 0.82);
	} else if (rarity_mode == 4 && !is_foliage_green) {
		float wave = 0.5 + 0.5 * sin(UV.x * 13.0 + UV.y * 9.0 - light_angle * 6.283 + TIME * 1.4);
		vec3 prism = mix(vec3(0.15, 0.78, 0.95), vec3(0.92, 0.35, 0.85), wave);
		float spec_mask = smoothstep(0.25, 0.85, 1.0 - luma) * 0.45;
		col = mix(col, prism * 1.15, spec_mask);
		col += vec3(0.12, 0.10, 0.04) * pow(wave, 3.0);
	}

	if (glow_pulse > 0.01) {
		float warm_gold = smoothstep(0.14, 0.45, col.r - col.b) * smoothstep(0.42, 0.92, luma);
		col += vec3(0.35, 0.25, 0.05) * warm_gold * glow_pulse;
	}

	if (dormant_mix > 0.01) {
		col = mix(col, vec3(luma) * 0.86, dormant_mix);
	}

	float light_dir_dot = clamp((1.0 - UV.y) * 0.65 + (UV.x - 0.5) * (light_angle - 0.5) * 1.05, 0.0, 1.0);
	col = mix(col, col * ambient_tint * 1.02, 0.15);
	col += ambient_tint * light_dir_dot * 0.035;

	float final_alpha = tex.a;
	if (motion_profile == 0) {
		// Softly tuck cut host-plant stem behind mossy limestone crest
		final_alpha *= smoothstep(0.98, 0.84, UV.y);
	}

	COLOR = vec4(clamp(col, 0.0, 1.0), final_alpha);
}
