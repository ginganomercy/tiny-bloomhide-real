shader_type canvas_item;

// =============================================================================
// wingspan_rarity.gdshader
// Fragment-Only Rarity Morph Shader — Standalone (no vertex motion)
// =============================================================================
// TARGET RENDERER: gl_compatibility (OpenGL ES 3.0 / ANGLE on Windows/Android)
// WHY gl_compatibility: Vulkan causes TDR crashes on Intel HD 620 and similar
//   low-end mobile GPUs. All fragment ops use static if-else chains — NO dynamic
//   loop counts, NO texture arrays, NO compute shaders.
//
// MOBILE OPTIMIZATION NOTES:
// - Fragment: static if-else rarity chain (rarity_mode 0-4). Max 2 branches
//   taken per fragment. No loops with dynamic bounds.
// - Mythic iridescent (rarity_mode==4): one sin() call with TIME * 1.4 — the
//   most expensive op in this shader. Already minimal; this produces the
//   iridescent shimmer effect and cannot be simplified further without losing
//   the visual quality that defines Mythic rarity. Document and accept.
// - Early discard (tex.a < 0.02) avoids fragment work on transparent regions.
// - No vertex shader override — this shader is used on Sprite2D / Skeleton2D
//   nodes that use Godot's default canvas_item vertex transform.
//
// Ported directly from The Amber Terrarium WebGL2 pipeline for Spine 2D / Skeleton2D / Sprite2D nodes.
// =============================================================================
uniform int rarity_mode : hint_range(0, 4) = 0; // 0=Common, 1=Uncommon, 2=Rare, 3=EpicPearl, 4=MythicIridescent
uniform float light_angle : hint_range(0.0, 1.0) = 0.38;
uniform vec3 ambient_tint : source_color = vec3(0.98, 0.95, 0.89);
uniform float glow_pulse : hint_range(0.0, 1.5) = 0.0;
uniform float dormant_mix : hint_range(0.0, 1.0) = 0.0;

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
		float warm_gold = smoothstep(0.15, 0.45, col.r - col.b) * smoothstep(0.42, 0.92, luma);
		col += vec3(0.32, 0.24, 0.04) * warm_gold * glow_pulse;
	}

	if (dormant_mix > 0.01) {
		col = mix(col, vec3(luma) * 0.86, dormant_mix);
	}

	float light_dir_dot = clamp((1.0 - UV.y) * 0.65 + (UV.x - 0.5) * (light_angle - 0.5) * 1.1, 0.0, 1.0);
	col = mix(col, col * ambient_tint * 1.06, 0.18);
	col += ambient_tint * light_dir_dot * 0.055;

	COLOR = vec4(clamp(col, 0.0, 1.0), tex.a);
}
