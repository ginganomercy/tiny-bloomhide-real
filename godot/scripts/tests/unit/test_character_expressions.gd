extends SceneTree

## Unit suite for Sprints 53-54: Character multi-expression resolution,
## floating Citampi emote badges, live breathing/blinking portrait shader,
## and per-page mood updates inside InkDialogueBox.

const PortraitChoreographer = preload("res://scripts/ui/PortraitChoreographer.gd")

const CAST_IDS: Array[String] = [
	"NPC_sekar",
	"NPC_bram",
	"NPC_mira",
	"NPC_laksmi",
	"NPC_raka",
	"Player_naturalist",
	"NPC_darmawan",
	"NPC_ardi",
]
const CORE_MOODS: Array[String] = ["HAPPY", "WORRIED", "SERIOUS", "SURPRISED", "SAD"]

var _pass: int = 0
var _fail: int = 0


func _init() -> void:
	await process_frame
	print("=== unit/test_character_expressions.gd ===")

	# 1. Verify expression bust variants resolve across all 8 cast members & 5 moods
	for cast_id in CAST_IDS:
		var neutral_tex := PortraitChoreographer.resolve_expression_texture(cast_id, "NEUTRAL")
		_assert_true(neutral_tex != null, "%s neutral bust resolves non-null" % cast_id)
		for mood in CORE_MOODS:
			var expr_tex := PortraitChoreographer.resolve_expression_texture(cast_id, mood)
			_assert_true(
				expr_tex != null and expr_tex != neutral_tex,
				"%s mood '%s' resolves distinct expression texture" % [cast_id, mood]
			)
		var fallback_tex := PortraitChoreographer.resolve_expression_texture(cast_id, "UNKNOWN_EMOTION")
		_assert_true(fallback_tex != null, "%s unknown mood safely falls back to base bust" % cast_id)

	# 2. Verify all 7 Citampi emote icon badges exist and load cleanly
	for emote_id in PortraitChoreographer.EMOTE_ICON_PATHS.keys():
		var path: String = str(PortraitChoreographer.EMOTE_ICON_PATHS[emote_id])
		var icon_tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
		_assert_true(icon_tex != null, "Emote icon '%s' exists and loads (%s)" % [emote_id, path])

	# 3. Verify character_portrait_live.gdshader complies with gl_compatibility & no dynamic loops
	var shader_path := "res://shaders/character_portrait_live.gdshader"
	_assert_true(FileAccess.file_exists(shader_path), "character_portrait_live.gdshader exists")
	if FileAccess.file_exists(shader_path):
		var src := FileAccess.get_file_as_string(shader_path)
		_assert_true(src.contains("TARGET RENDERER: gl_compatibility"), "Live portrait shader declares gl_compatibility target")
		_assert_true(not src.contains("for ("), "Live portrait shader has zero dynamic for() loops")

	# 4. Verify InkDialogueBox applies live ShaderMaterial, emote badge, & switches mood per page
	var dlg_packed := load("res://scenes/ui/InkDialogueBox.tscn") as PackedScene
	var dlg := dlg_packed.instantiate() as InkDialogueBoxController
	root.add_child(dlg)
	await process_frame

	var gs_script := load("res://scripts/services/GameStateService.gd")
	var gs: Node = gs_script.new()
	gs.name = "GameStateService"
	gs.load_static_configs()
	gs.load_or_bootstrap_save("user://expr_test_save.json")
	gs.reset_save()
	root.add_child(gs)
	await process_frame

	dlg.open_npc_dialogue(gs, "NPC_sekar", "DAY")
	await process_frame
	var p1_tex := dlg.portrait_rect.texture
	var mat := dlg.portrait_rect.material as ShaderMaterial
	_assert_true(mat != null and mat.shader != null, "InkDialogueBox attaches live portrait ShaderMaterial")
	var badge := dlg.portrait_rect.get_node_or_null("CitampiEmoteBadge")
	_assert_true(badge != null, "InkDialogueBox spawns CitampiEmoteBadge for mood page")

	# Advance page: Day 1 chapter goes page 0 (WORRIED) -> page 1 (HAPPY)
	if is_instance_valid(dlg.next_page_btn) and dlg.next_page_btn.visible:
		dlg._on_next_page_pressed()
		await process_frame
		_assert_true(dlg.portrait_rect.texture != p1_tex, "Page advance swaps NPC portrait expression texture (WORRIED -> HAPPY)")

	print("CHARACTER_EXPRESSIONS_OK: passed=%d, failed=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  [PASS] " + label)
	else:
		_fail += 1
		print("  [FAIL] " + label)
