extends SceneTree

## Headless End-to-End Verification Suite for Sprint 12:
## 1. Acoustic AudioFeedbackService pool, step cooldown (0.24s), & persistent audioSettings.
## 2. Mobile 44px touch targets & 12px safe-area margins across core HUDs.
## 3. Full player journey: Overworld Walk -> Grass Encounter -> Capture -> Terrarium Care & Evolve
##    -> Atlas Deep-Link & Quiz (+Coins/Badge) -> Genetics Breeding -> NPC Story Delivery
##    -> Atomic Save Corruption Recovery & Export Presets Resource Verification.

const TEST_SAVE_PATH := "user://sprint12_e2e_save.json"
const TOUCH_TARGET_MIN_PX: float = 44.0
const SAFE_AREA_EDGE_MARGIN_PX: float = 12.0


func _fail(msg: String) -> void:
	push_error("VERIFY_SPRINT12_FAIL: " + msg)
	quit(1)


func _assert_min_touch(ctrl: Control, label: String) -> bool:
	if ctrl == null:
		_fail("Missing control for touch check: " + label)
		return false
	var sz: Vector2 = ctrl.size
	if sz.x < TOUCH_TARGET_MIN_PX - 0.5 or sz.y < TOUCH_TARGET_MIN_PX - 0.5:
		_fail("Touch target too small (<44px) for %s: %s (min=%s)" % [label, str(sz), str(ctrl.custom_minimum_size)])
		return false
	return true


func _verify_export_presets() -> bool:
	if not FileAccess.file_exists("res://export_presets.cfg"):
		_fail("Missing res://export_presets.cfg")
		return false
	var cfg := ConfigFile.new()
	if cfg.load("res://export_presets.cfg") != OK:
		_fail("Invalid INI syntax in res://export_presets.cfg")
		return false
	if str(cfg.get_value("preset.0", "platform", "")) != "Windows Desktop":
		_fail("Preset 0 must target Windows Desktop")
		return false
	if str(cfg.get_value("preset.1", "platform", "")) != "Android":
		_fail("Preset 1 must target Android")
		return false
	if not bool(cfg.get_value("preset.1.options", "architectures/arm64-v8a", false)):
		_fail("Android preset must enable arm64-v8a")
		return false
	if not bool(cfg.get_value("preset.1.options", "vram_texture_compression/for_mobile", false)):
		_fail("Android preset must enable mobile VRAM compression (ETC2/ASTC)")
		return false
	return true


func _init() -> void:
	root.size = Vector2i(1280, 720)
	if not _verify_export_presets():
		return

	var gs_script := load("res://scripts/services/GameStateService.gd")
	var svc: Node = gs_script.new()
	svc.name = "GameStateService"
	svc.load_static_configs()
	svc.load_or_bootstrap_save(TEST_SAVE_PATH)
	svc.reset_save()
	root.add_child(svc)

	var audio_script := load("res://scripts/services/AudioFeedbackService.gd")
	var audio: Node = audio_script.new()
	audio.name = "AudioFeedbackService"
	root.add_child(audio)
	await process_frame

	# 1. Verify AudioFeedbackService cooldown & persistent mute toggle
	var s1: bool = audio.play_step(true)
	var s2: bool = audio.play_step(true)
	if not s1 or s2:
		_fail("Step SFX cooldown (0.24s) failed: s1=%s s2=%s" % [str(s1), str(s2)])
		return

	audio.toggle_mute()
	if not bool(svc.get_audio_settings().get("isMuted", false)):
		_fail("toggle_mute did not persist isMuted=true in GameStateService")
		return
	audio.toggle_mute()
	if bool(svc.get_audio_settings().get("isMuted", true)):
		_fail("Second toggle_mute should restore isMuted=false")
		return

	# 2. Step Overworld -> Encounter -> Capture
	var ow_ui := (load("res://scenes/screens/OverworldWorld.tscn") as PackedScene).instantiate()
	root.add_child(ow_ui)
	await process_frame
	await process_frame

	var ow_margin := ow_ui.find_child("TopMargin", true, false) as MarginContainer
	if ow_margin.get_theme_constant("margin_top") < int(SAFE_AREA_EDGE_MARGIN_PX) or ow_margin.get_theme_constant("margin_left") < int(SAFE_AREA_EDGE_MARGIN_PX):
		_fail("Overworld TopMargin violates 12px safe-area")
		return
	if not _assert_min_touch(ow_ui.find_child("MuteAudioBtn", true, false) as Control, "Overworld.MuteAudioBtn"):
		return
	if not _assert_min_touch(ow_ui.find_child("TerrariumBtn", true, false) as Control, "Overworld.TerrariumBtn"):
		return
	if not _assert_min_touch(ow_ui.find_child("InteractBtn", true, false) as Control, "Overworld.InteractBtn"):
		return

	ow_ui.player.position = Vector2(30 * 32 + 16, 10 * 32 + 16)
	ow_ui._on_player_stepped_on_tile(Vector2i(30, 10))
	var enc_res: Dictionary = ow_ui.trigger_zone_encounter("SUNLIT_MEADOW", "POLLINATOR", true)
	if not bool(enc_res.get("ok", false)):
		_fail("E2E Overworld encounter failed to open")
		return
	var modal := ow_ui.find_child("OverworldEncounterModal", true, false)
	var sp_target: String = str(modal.active_encounter.get("speciesId", "MDW_01"))
	modal.select_clue_species(sp_target, sp_target)
	var cap_res: Dictionary = modal.swing_with_needle(0.5)
	if not bool(cap_res.get("ok", false)) or svc.get_owned_insects().size() != 3:
		_fail("E2E capture failed! owned=%d" % svc.get_owned_insects().size())
		return
	if int(audio.sfx_play_counts.get("CAPTURE_SUCCESS", 0)) < 1:
		_fail("CAPTURE_SUCCESS audio cue did not trigger on E2E capture")
		return
	var caught_id: String = str((cap_res["specimen"] as Dictionary)["instanceId"])
	ow_ui.queue_free()
	await process_frame

	# 3. Terrarium Care & Evolution
	var ter_ui := (load("res://scenes/screens/TerrariumMain.tscn") as PackedScene).instantiate()
	root.add_child(ter_ui)
	await process_frame
	await process_frame

	var dock := ter_ui.find_child("BottomDock", true, false) as Control
	if dock == null or dock.size.y > 78.0:
		_fail("Terrarium BottomDock exceeded 78px after Sprint 12 touch sizing! size.y=%.1f" % (dock.size.y if dock else -1.0))
		return
	if not _assert_min_touch(ter_ui.find_child("MistBtn", true, false) as Control, "Terrarium.MistBtn"):
		return
	if not _assert_min_touch(ter_ui.find_child("FeedBtn", true, false) as Control, "Terrarium.FeedBtn"):
		return
	if not _assert_min_touch(ter_ui.find_child("MuteAudioBtn", true, false) as Control, "Terrarium.MuteAudioBtn"):
		return

	ter_ui._on_creature_selected(caught_id)
	ter_ui._on_mist_selected_pressed()
	ter_ui._on_feed_selected_pressed()
	if int(audio.sfx_play_counts.get("MIST_SPRAY", 0)) < 1 or int(audio.sfx_play_counts.get("FEED_CRUNCH", 0)) < 1:
		_fail("Terrarium Mist/Feed SFX did not trigger")
		return

	var pre_evo_count: int = int(audio.sfx_play_counts.get("JINGLE_EVOLVE", 0))
	svc.advance_time(3600.0)
	await process_frame
	if int(audio.sfx_play_counts.get("JINGLE_EVOLVE", 0)) <= pre_evo_count:
		_fail("Evolution did not trigger JINGLE_EVOLVE SFX")
		return
	ter_ui.queue_free()
	await process_frame

	# 4. Atlas Deep-Link & Quiz (+Badge & Jingle)
	svc.request_atlas_species("ORC_01")
	var cat_ui := (load("res://scenes/screens/CollectionCatalog.tscn") as PackedScene).instantiate()
	root.add_child(cat_ui)
	await process_frame
	await process_frame

	if not _assert_min_touch(cat_ui.find_child("BackBtn", true, false) as Control, "Collection.BackBtn"):
		return
	if str(cat_ui.get("active_tab")) != "ATLAS" or str(cat_ui.get("selected_key")) != "ORC_01":
		_fail("E2E deep-link to Atlas failed")
		return
	svc.submit_quiz_answer("ORC_01", 0, 0)
	svc.submit_quiz_answer("ORC_01", 1, 0)
	if not svc.state.get("unlockedBadges", []).has("ATLAS_ORC_01") or int(audio.sfx_play_counts.get("JINGLE_BADGE", 0)) < 1:
		_fail("Atlas quiz completion did not unlock badge + JINGLE_BADGE")
		return
	cat_ui.queue_free()
	await process_frame

	# 5. Lab Genetics Breeding & NPC Story Delivery
	var shop_ui := (load("res://scenes/screens/BreedingShop.tscn") as PackedScene).instantiate()
	root.add_child(shop_ui)
	await process_frame
	await process_frame

	if not _assert_min_touch(shop_ui.find_child("BackBtn", true, false) as Control, "BreedingShop.BackBtn"):
		return

	# Ensure a same-species IMAGO pair exists for deterministic breeding verification
	var owned_list: Array = svc.get_owned_insects()
	var mate_res: Dictionary = svc.commit_expedition_capture("SUNLIT_MEADOW", "MDW_01", true, true)
	if bool(mate_res.get("ok", false)):
		(mate_res["specimen"] as Dictionary)["lifecycleStage"] = "IMAGO"
	var mdw_imago_ids: Array = []
	for inst_raw in svc.get_owned_insects():
		var inst: Dictionary = inst_raw as Dictionary
		if str(inst.get("speciesId", "")) == "MDW_01" and str(inst.get("lifecycleStage", "")) == "IMAGO":
			mdw_imago_ids.append(str(inst.get("instanceId", "")))
	if mdw_imago_ids.size() < 2:
		_fail("Expected 2 MDW_01 IMAGO specimens for breeding verification")
		return
	# Free a slot if full by completing Chapter 1 first or keeping slot < capacity
	if svc.get_owned_insects().size() >= int(svc.state.get("terrarium", {}).get("capacitySlots", 4)):
		svc.state["terrarium"]["capacitySlots"] = svc.get_owned_insects().size() + 1

	var pre_breed_count: int = svc.get_owned_insects().size()
	var breed_res: Dictionary = svc.breed_pair(str(mdw_imago_ids[0]), str(mdw_imago_ids[1]))
	if not bool(breed_res.get("ok", false)) or svc.get_owned_insects().size() != pre_breed_count + 1:
		_fail("E2E breeding failed! msg=%s" % str(breed_res.get("message", "")))
		return

	# Deliver Bu Sekar Chapter 1 POLLINATOR order using one of the MDW_01 IMAGOs
	var ch1: Dictionary = svc.get_active_story_chapter()
	var ch1_order_id: String = str(ch1.get("order", {}).get("orderId", "story-day1-sekar"))
	var story_res: Dictionary = svc.fulfill_order(ch1_order_id, str(mdw_imago_ids[0]))
	if not bool(story_res.get("ok", false)):
		_fail("E2E story chapter delivery failed: %s" % str(story_res.get("message", "")))
		return
	shop_ui.queue_free()
	await process_frame

	# 6. Atomic Save Corruption Recovery
	var corrupt := FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	corrupt.store_string("{e2e_corrupted_primary")
	corrupt.close()

	var recovered: Node = gs_script.new()
	recovered.load_static_configs()
	recovered.load_or_bootstrap_save(TEST_SAVE_PATH)
	if not recovered.state.get("unlockedBadges", []).has("ATLAS_ORC_01"):
		_fail("Atomic save backup recovery lost ATLAS_ORC_01 badge")
		return
	if (recovered.state.get("storyProgress", {}).get("completedChapterIds", []) as Array).is_empty():
		_fail("Atomic save backup recovery lost story progress")
		return

	# Clean up test instances & save files cleanly
	recovered.queue_free()
	audio.queue_free()
	svc.queue_free()
	await process_frame

	var dir := DirAccess.open("user://")
	for f in ["sprint12_e2e_save.json", "sprint12_e2e_save.json.bak", "sprint12_e2e_save.json.tmp"]:
		if dir and dir.file_exists(f):
			dir.remove(f)

	print("SPRINT_12_E2E_POLISH_AND_EXPORT_OK")
	quit(0)
