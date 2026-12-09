class_name PortraitChoreographer
extends RefCounted

## Shared Citampi Portrait Stage helper for multi-expression textures, live breathing/blinking
## shader parameters, floating emote speech bubbles, and per-emotion posture choreography.

const LIVE_PORTRAIT_SHADER: Shader = preload("res://shaders/character_portrait_live.gdshader")

const MOOD_TO_FILE_KEY: Dictionary = {
	"NEUTRAL": "",
	"HAPPY": "happy",
	"EXCITED": "happy",
	"WARM": "happy",
	"PROUD": "happy",
	"WORRIED": "worried",
	"SERIOUS": "serious",
	"SURPRISED": "surprised",
	"SAD": "sad",
}

const MOOD_WARMTH_MAP: Dictionary = {
	"NEUTRAL": 0.0,
	"HAPPY": 0.85,
	"EXCITED": 0.95,
	"WARM": 0.70,
	"PROUD": 0.55,
	"WORRIED": -0.55,
	"SERIOUS": -0.25,
	"SURPRISED": 0.25,
	"SAD": -0.85,
}

const EMOTE_ICON_PATHS: Dictionary = {
	"HEART": "res://assets/sprites/ui/emotes/emote_heart.webp",
	"SPARKLE": "res://assets/sprites/ui/emotes/emote_sparkle.webp",
	"SWEAT": "res://assets/sprites/ui/emotes/emote_sweat.webp",
	"EXCLAIM": "res://assets/sprites/ui/emotes/emote_exclaim.webp",
	"QUESTION": "res://assets/sprites/ui/emotes/emote_question.webp",
	"IDEA": "res://assets/sprites/ui/emotes/emote_idea.webp",
	"MUSIC": "res://assets/sprites/ui/emotes/emote_music.webp",
}

const BLINK_MIN_INTERVAL_SEC: float = 2.6
const BLINK_MAX_INTERVAL_SEC: float = 4.9
const BLINK_DURATION_SEC: float = 0.16


static func _load_texture_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	if FileAccess.file_exists(res_path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


## Resolves an expression bust texture for char_id and emotion with graceful fallback to bust/cutout.
static func resolve_expression_texture(char_id: String, emotion: String = "NEUTRAL", spec: Dictionary = {}) -> Texture2D:
	var norm_emotion: String = emotion.strip_edges().to_upper()
	var file_key: String = str(MOOD_TO_FILE_KEY.get(norm_emotion, ""))
	if not char_id.is_empty() and not file_key.is_empty():
		var expr_path := "res://assets/sprites/characters/%s_expr_%s.webp" % [char_id, file_key]
		var expr_tex := _load_texture_safe(expr_path)
		if expr_tex != null:
			return expr_tex

	for key in ["bustPortraitPath", "portraitPath"]:
		var spec_path: String = str(spec.get(key, ""))
		if not spec_path.is_empty():
			var spec_tex := _load_texture_safe(spec_path)
			if spec_tex != null:
				return spec_tex

	if not char_id.is_empty():
		for suffix in ["_bust.webp", "_cutout.webp"]:
			var direct_path := "res://assets/sprites/characters/%s%s" % [char_id, suffix]
			var direct_tex := _load_texture_safe(direct_path)
			if direct_tex != null:
				return direct_tex
	return null


## Attaches or updates the gl_compatibility live breathing + blinking ShaderMaterial on target portrait.
static func apply_live_portrait_shader(
	target: TextureRect,
	emotion: String,
	accent_hex: String,
	is_passive: bool,
	phase_offset: float
) -> ShaderMaterial:
	if not is_instance_valid(target):
		return null
	var mat := target.material as ShaderMaterial
	if mat == null or mat.shader != LIVE_PORTRAIT_SHADER:
		mat = ShaderMaterial.new()
		mat.shader = LIVE_PORTRAIT_SHADER
		target.material = mat
	var norm_emotion: String = emotion.strip_edges().to_upper()
	var warmth: float = float(MOOD_WARMTH_MAP.get(norm_emotion, 0.0))
	var tint: Color = Color.from_string(accent_hex, Color(0.95, 0.85, 0.72, 1.0))
	mat.set_shader_parameter("breath_hz", 2.05 if norm_emotion == "EXCITED" else (1.35 if norm_emotion == "SAD" else 1.65))
	mat.set_shader_parameter("breath_amp", 0.011 if norm_emotion in ["EXCITED", "WORRIED"] else 0.008)
	mat.set_shader_parameter("phase_offset", phase_offset)
	mat.set_shader_parameter("mood_warmth", warmth)
	mat.set_shader_parameter("accent_tint", Vector3(tint.r, tint.g, tint.b))
	mat.set_shader_parameter("is_passive", 1.0 if is_passive else 0.0)
	return mat


## Steps natural periodic blinking on a ShaderMaterial using mutable timer state {timer, blinking}.
static func step_blink(mat: ShaderMaterial, blink_state: Dictionary, delta: float) -> void:
	if mat == null:
		return
	var is_blinking: bool = bool(blink_state.get("blinking", false))
	var t: float = float(blink_state.get("timer", 2.8)) - delta
	if not is_blinking:
		if t <= 0.0:
			blink_state["blinking"] = true
			blink_state["timer"] = BLINK_DURATION_SEC
			mat.set_shader_parameter("blink_mix", 0.0)
		else:
			blink_state["timer"] = t
		return

	if t <= 0.0:
		blink_state["blinking"] = false
		blink_state["timer"] = lerpf(BLINK_MIN_INTERVAL_SEC, BLINK_MAX_INTERVAL_SEC, randf())
		mat.set_shader_parameter("blink_mix", 0.0)
	else:
		blink_state["timer"] = t
		var progress: float = 1.0 - (t / BLINK_DURATION_SEC)
		var mix_val: float = sin(progress * PI)
		mat.set_shader_parameter("blink_mix", mix_val)


## Spawns a floating Citampi speech-bubble emote icon above target portrait shoulder.
static func spawn_emote_bubble(host: Node, portrait_rect: Control, emote_id: String, align_left_side: bool = false) -> void:
	if not is_instance_valid(host) or not is_instance_valid(portrait_rect) or not portrait_rect.visible:
		return
	var norm_emote: String = emote_id.strip_edges().to_upper()
	if norm_emote.is_empty() or norm_emote == "NONE":
		return
	var icon_path: String = str(EMOTE_ICON_PATHS.get(norm_emote, ""))
	var icon_tex := _load_texture_safe(icon_path) if not icon_path.is_empty() else null
	if icon_tex == null:
		return

	var old_badge := portrait_rect.get_node_or_null("CitampiEmoteBadge")
	if is_instance_valid(old_badge):
		old_badge.queue_free()

	var badge := TextureRect.new()
	badge.name = "CitampiEmoteBadge"
	badge.texture = icon_tex
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.custom_minimum_size = Vector2(56, 56)
	badge.size = Vector2(56, 56)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.pivot_offset = Vector2(28, 48)
	var base_w: float = maxf(180.0, portrait_rect.size.x)
	var anchor_x: float = 12.0 if align_left_side else (base_w - 64.0)
	var start_pos := Vector2(anchor_x, 12.0)
	badge.position = start_pos
	badge.scale = Vector2(0.25, 0.25)
	badge.modulate.a = 0.0
	portrait_rect.add_child(badge)

	var tw := host.create_tween()
	tw.set_parallel(true)
	tw.tween_property(badge, "scale", Vector2(1.06, 1.06), 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(badge, "modulate:a", 1.0, 0.14)
	tw.tween_property(badge, "position:y", start_pos.y - 12.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.set_parallel(false)
	tw.tween_property(badge, "scale", Vector2.ONE, 0.10)
	tw.tween_interval(1.05)
	tw.set_parallel(true)
	tw.tween_property(badge, "position:y", start_pos.y - 24.0, 0.35)
	tw.tween_property(badge, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(badge):
			badge.queue_free()
	)


## Applies Citampi posture choreography on portrait_rect while preserving bottom-edge anchor.
static func play_posture(host: Node, portrait_rect: Control, posture_id: String, base_y: float = 0.0) -> void:
	if not is_instance_valid(host) or not is_instance_valid(portrait_rect) or not portrait_rect.visible:
		return
	if portrait_rect.has_meta("active_posture_tween"):
		var old_tw: Variant = portrait_rect.get_meta("active_posture_tween")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
			if portrait_rect.has_meta("hop_base_pos"):
				portrait_rect.position = portrait_rect.get_meta("hop_base_pos") as Vector2
	var rest_pos: Vector2 = portrait_rect.position
	portrait_rect.set_meta("hop_base_pos", rest_pos)
	var start_x: float = rest_pos.x
	var target_y: float = base_y if absf(base_y) > 0.01 else rest_pos.y
	portrait_rect.scale = Vector2.ONE
	portrait_rect.rotation_degrees = 0.0

	var norm_posture: String = posture_id.strip_edges().to_upper()
	var w: float = maxf(180.0, portrait_rect.size.x)
	var h: float = maxf(200.0, portrait_rect.size.y)
	portrait_rect.pivot_offset = Vector2(w * 0.5, h)

	var tw := host.create_tween()
	portrait_rect.set_meta("active_posture_tween", tw)
	tw.finished.connect(func() -> void:
		if is_instance_valid(portrait_rect):
			portrait_rect.remove_meta("hop_base_pos")
	)
	if norm_posture == "JOY_HOP":
		tw.tween_property(portrait_rect, "position:y", target_y - 10.0, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(portrait_rect, "position:y", target_y, 0.13).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	elif norm_posture == "EXCITED_DOUBLE_HOP":
		tw.tween_property(portrait_rect, "position:y", target_y - 11.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(portrait_rect, "position:y", target_y, 0.09)
		tw.tween_property(portrait_rect, "position:y", target_y - 9.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(portrait_rect, "position:y", target_y, 0.11)
	elif norm_posture == "TREMBLE_DROOP":
		tw.tween_property(portrait_rect, "position:x", start_x - 4.0, 0.05)
		tw.tween_property(portrait_rect, "position:x", start_x + 4.0, 0.05)
		tw.tween_property(portrait_rect, "position:x", start_x - 2.0, 0.05)
		tw.tween_property(portrait_rect, "position:x", start_x, 0.06)
		tw.parallel().tween_property(portrait_rect, "scale", Vector2(0.985, 0.975), 0.16)
	elif norm_posture == "LEAN_SERIOUS":
		tw.tween_property(portrait_rect, "scale", Vector2(1.055, 1.055), 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	elif norm_posture == "RECOIL_SHOCK":
		tw.tween_property(portrait_rect, "scale", Vector2(1.08, 0.94), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(portrait_rect, "position:x", start_x - 5.0, 0.06)
		tw.tween_property(portrait_rect, "scale", Vector2(1.0, 1.0), 0.16).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(portrait_rect, "position:x", start_x, 0.12)
	elif norm_posture == "PROUD_SWELL":
		tw.tween_property(portrait_rect, "scale", Vector2(1.045, 1.045), 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		tw.tween_property(portrait_rect, "scale", Vector2.ONE, 0.16)
		tw.parallel().tween_property(portrait_rect, "position:y", target_y, 0.14)


## Applies Citampi parchment drop-shadow & caramel bevel trim to dialogue stage & speaker nameplate.
static func style_dialogue_stage_card(dialogue_panel: PanelContainer, speaker_badge: PanelContainer, accent_hex: String) -> void:
	if is_instance_valid(dialogue_panel):
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.996, 0.984, 0.949, 0.97)
		sb.border_color = Color(0.451, 0.306, 0.173, 1.0)
		sb.set_border_width_all(2)
		sb.border_width_bottom = 5
		sb.set_corner_radius_all(14)
		sb.shadow_color = Color(0.14, 0.10, 0.06, 0.24)
		sb.shadow_size = 7
		sb.shadow_offset = Vector2(0, 4)
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 14
		sb.content_margin_bottom = 14
		dialogue_panel.add_theme_stylebox_override("panel", sb)
	if is_instance_valid(speaker_badge):
		var badge_sb := StyleBoxFlat.new()
		badge_sb.bg_color = Color.from_string(accent_hex, Color(0.549, 0.247, 0.145, 1.0))
		badge_sb.border_color = Color(0.24, 0.16, 0.10, 0.85)
		badge_sb.set_border_width_all(1)
		badge_sb.border_width_bottom = 3
		badge_sb.set_corner_radius_all(8)
		badge_sb.shadow_color = Color(0.14, 0.10, 0.06, 0.20)
		badge_sb.shadow_size = 3
		badge_sb.shadow_offset = Vector2(0, 2)
		badge_sb.content_margin_left = 12
		badge_sb.content_margin_right = 12
		badge_sb.content_margin_top = 5
		badge_sb.content_margin_bottom = 5
		speaker_badge.add_theme_stylebox_override("panel", badge_sb)


## Animates subtle Citampi typewriter text reveal on body_label via visible_ratio.
static func start_typewriter_reveal(host: Node, body_label: Label, full_text: String) -> void:
	if not is_instance_valid(body_label):
		return
	if body_label.has_meta("typewriter_tween"):
		var old_tw: Variant = body_label.get_meta("typewriter_tween")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	body_label.text = full_text
	if not is_instance_valid(host) or not host.is_inside_tree() or full_text.is_empty():
		body_label.visible_ratio = 1.0
		return
	body_label.visible_ratio = 0.0
	var dur: float = clampf(float(full_text.length()) / 54.0, 0.22, 1.0)
	var tw := host.create_tween()
	body_label.set_meta("typewriter_tween", tw)
	tw.tween_property(body_label, "visible_ratio", 1.0, dur)


## If typewriter reveal is still animating, completes it immediately and returns true.
static func finish_typewriter_if_active(body_label: Label) -> bool:
	if not is_instance_valid(body_label):
		return false
	if body_label.has_meta("typewriter_tween"):
		var old_tw: Variant = body_label.get_meta("typewriter_tween")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
			body_label.visible_ratio = 1.0
			return true
	if body_label.visible_ratio < 0.99:
		body_label.visible_ratio = 1.0
		return true
	return false
