extends SceneTree

## Integration suite for Sprints 50-51: Citampi-Style Large Dialogue Portrait Stage,
## dual-speaker highlights, multi-viewport bounds (1280x720 & 2400x1080), and large busts
## across BreedingShop, StoryJournalModal, PrologueModal, and EpilogueModal.

const MIN_CITAMPI_PORTRAIT_HEIGHT_PX: float = 240.0
const VIEWPORT_CASES := [Vector2i(1280, 720), Vector2i(2400, 1080)]

var _pass: int = 0
var _fail: int = 0


func _init() -> void:
	var svc_script := load("res://scripts/services/GameStateService.gd")
	var gs: Node = svc_script.new()
	gs.name = "GameStateService"
	gs.load_static_configs()
	gs.load_or_bootstrap_save("user://citampi_stage_test_save.json")
	gs.reset_save()
	root.add_child(gs)
	await process_frame
	gs.state["storyProgress"]["darmawanUnlocked"] = true

	for vp_size in VIEWPORT_CASES:
		root.size = vp_size
		var ow_packed := load("res://scenes/screens/OverworldWorld.tscn") as PackedScene
		var ow := ow_packed.instantiate()
		root.add_child(ow)
		await process_frame
		await process_frame

		var dlg := ow.find_child("InkDialogueBox", true, false) as PanelContainer
		_assert_true(dlg != null, "Overworld embeds InkDialogueBox @ %s" % str(vp_size))
		if dlg:
			for npc_id in ["NPC_sekar", "NPC_bram", "NPC_mira", "NPC_darmawan", "NPC_laksmi", "NPC_raka"]:
				dlg.open_npc_dialogue(gs, npc_id, "DAY")
				await process_frame
				var stage := dlg.find_child("PortraitStage", true, false) as Control
				var p_rect := dlg.find_child("PortraitRect", true, false) as TextureRect
				var hero_rect := dlg.find_child("PlayerPortraitRect", true, false) as TextureRect
				_assert_true(
					stage != null and stage.visible and p_rect != null and p_rect.visible and p_rect.texture != null,
					"%s portrait renders cleanly @ %s" % [npc_id, str(vp_size)]
				)
				_assert_true(
					p_rect != null and p_rect.custom_minimum_size.y >= MIN_CITAMPI_PORTRAIT_HEIGHT_PX,
					"%s portrait height >= %.0fpx (Citampi size) @ %s" % [npc_id, MIN_CITAMPI_PORTRAIT_HEIGHT_PX, str(vp_size)]
				)
				_assert_true(
					hero_rect != null and hero_rect.visible and hero_rect.texture != null,
					"%s dual-speaker Protagonist bust visible @ %s" % [npc_id, str(vp_size)]
				)
				if npc_id == "NPC_sekar":
					dlg._on_branch_choice_selected("SEKAR_PROMISE", "Aku berjanji", 2)
					_assert_true(
						hero_rect.modulate.r > 0.95 and p_rect.modulate.r < 0.85,
						"Branch reply shifts active spotlight to Protagonist @ %s" % str(vp_size)
					)
				var align_box := dlg.find_child("AlignBox", true, false) as Control
				_assert_true(
					align_box != null and align_box.global_position.x >= -0.5 and align_box.global_position.x + align_box.size.x <= float(vp_size.x) + 0.5,
					"%s dialogue stage fits cleanly inside %s bounds" % [npc_id, str(vp_size)]
				)

			dlg.open_signpost("Papan", "Tes tanpa potret")
			_assert_true(not dlg.portrait_rect.visible, "Signpost hides NPC portrait cleanly @ %s" % str(vp_size))
			dlg._on_close_pressed()

		ow.queue_free()
		await process_frame

	# Verify BreedingShop enlarged NpcPortrait & DarmawanPortrait
	root.size = Vector2i(1280, 720)
	var shop_packed := load("res://scenes/screens/BreedingShop.tscn") as PackedScene
	var shop := shop_packed.instantiate()
	root.add_child(shop)
	await process_frame
	var shop_npc := shop.find_child("NpcPortrait", true, false) as TextureRect
	var shop_darm := shop.find_child("DarmawanPortrait", true, false) as TextureRect
	_assert_true(shop_npc != null and shop_npc.custom_minimum_size.y >= 180.0 and shop_npc.texture != null, "BreedingShop NpcPortrait displays enlarged bust portrait")
	_assert_true(
		shop_darm != null and shop_darm.texture != null,
		"BreedingShop DarmawanPortrait resolves cleanly when dilemma unlocked (node=%s dilemma=%s tex=%s)" % [
			str(shop_darm != null), str(not gs.get_active_darmawan_dilemma().is_empty()),
			str(shop_darm.texture if shop_darm else null)
		]
	)
	shop.queue_free()

	# Verify Prologue & Epilogue speaker/celebration busts
	var prol := (load("res://scenes/ui/PrologueModal.tscn") as PackedScene).instantiate() as PanelContainer
	root.add_child(prol)
	await process_frame
	prol.open_modal(gs, false)
	var p_speaker := prol.find_child("PrologueSpeakerPortrait", true, false) as TextureRect
	_assert_true(p_speaker != null and p_speaker.texture != null and p_speaker.custom_minimum_size.y >= 140.0, "PrologueModal renders large dynamic speaker portrait")
	prol.queue_free()

	var epi := (load("res://scenes/ui/EpilogueModal.tscn") as PackedScene).instantiate() as PanelContainer
	root.add_child(epi)
	await process_frame
	epi.open_modal(gs, true)
	var e_hero := epi.find_child("HeroBust", true, false) as TextureRect
	var e_mira := epi.find_child("MiraBust", true, false) as TextureRect
	_assert_true(e_hero != null and e_hero.texture != null and e_mira != null and e_mira.texture != null, "EpilogueModal displays celebration hero & Mira bust portraits")
	epi.queue_free()

	gs.queue_free()
	var dir := DirAccess.open("user://")
	for f in ["citampi_stage_test_save.json", "citampi_stage_test_save.json.bak", "citampi_stage_test_save.json.tmp"]:
		if dir and dir.file_exists(f):
			dir.remove(f)

	print("TOTAL: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
		print("  PASS: " + msg)
	else:
		_fail += 1
		printerr("  FAIL: " + msg)
