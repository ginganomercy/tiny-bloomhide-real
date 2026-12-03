extends SceneTree

## Headless GDScript verification suite for Sprint 1 GameStateService foundation.
## Invoked via: Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://scripts/tests/unit/test_game_state_service.gd

const TEST_SAVE_PATH := "user://sprint1_test_save.json"

func _init() -> void:
	var svc_script := load("res://scripts/services/GameStateService.gd")
	var svc: Node = svc_script.new()
	svc.load_static_configs()
	svc.load_or_bootstrap_save(TEST_SAVE_PATH)

	# 1. Verify XML balanceConstants + compiled education atlas loaded
	assert(svc.get_all_species().size() >= 12, "Expected >= 12 compiled species in species_catalog.json")
	assert(is_equal_approx(svc.get_balance("PITY_HARD_CAP_MYTHIC", -1.0), 50.0), "Balance PITY_HARD_CAP_MYTHIC mismatch")
	var orc_def: Dictionary = svc.get_species_def("ORC_01")
	assert(orc_def.get("education", {}).get("fieldQuiz", []).size() >= 2, "ORC_01 missing compiled quiz")

	# 2. Verify Hemimetabola skips PUPA (ORC_01 starter JUVENILE at 120s -> IMAGO)
	svc.reset_save()
	var pre_coins: int = int(svc.state.get("coins", 0))
	var evo_res: Dictionary = svc.advance_time(300.0)
	assert(int(evo_res.get("evolved", 0)) >= 1, "Expected starter ORC_01 JUVENILE to reach IMAGO")
	var owned: Array = svc.get_owned_insects()
	assert(str((owned[1] as Dictionary).get("lifecycleStage", "")) == "IMAGO", "Hemimetabola must skip PUPA directly to IMAGO")

	# 3. Verify Zero Permadeath dormancy and mist/feed wake
	(owned[0] as Dictionary)["lifecycleStage"] = "EGG"
	(owned[0] as Dictionary)["hydration"] = 2.0
	(owned[0] as Dictionary)["satiety"] = 50.0
	var dorm_res: Dictionary = svc.advance_time(3600.0)
	assert(int(dorm_res.get("dormantCount", 0)) >= 1, "Zero hydration should trigger safe dormancy")
	assert(bool((owned[0] as Dictionary).get("isDormant", false)) == true, "Insect should be dormant, not deleted")
	svc.care_mist(str((owned[0] as Dictionary).get("instanceId", "")))
	assert(bool((owned[0] as Dictionary).get("isDormant", true)) == false, "Mist spray must wake hydrated fed insect")

	# 4. Verify educational quiz rewards coin & badge once
	var q_ok: Dictionary = svc.submit_quiz_answer("ORC_01", 0, 0)
	assert(bool(q_ok.get("correct", false)) == true, "Expected correct ORC_01 quiz #0")
	assert(int(svc.state.get("coins", 0)) == pre_coins + 45, "First correct quiz must award 45 coins")
	var q_dup: Dictionary = svc.submit_quiz_answer("ORC_01", 0, 0)
	assert(int(q_dup.get("rewardCoins", -1)) == 0, "Duplicate quiz answer must not double-award coins")
	svc.submit_quiz_answer("ORC_01", 1, 0)
	assert(svc.state.get("unlockedBadges", []).has("ATLAS_ORC_01"), "Completing all species quiz items must unlock ATLAS badge")

	# 5. Verify AtomicSave backup recovery when primary file is corrupted
	var corrupt := FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	corrupt.store_string("{corrupted_json")
	corrupt.close()
	var svc_recover: Node = svc_script.new()
	svc_recover.load_static_configs()
	svc_recover.load_or_bootstrap_save(TEST_SAVE_PATH)
	assert(svc_recover.state.get("unlockedBadges", []).has("ATLAS_ORC_01"), "Backup save recovery must preserve unlocked badge")

	# Cleanup temporary test save files
	var dir := DirAccess.open("user://")
	for suffix in ["sprint1_test_save.json", "sprint1_test_save.json.bak", "sprint1_test_save.json.tmp"]:
		if dir and dir.file_exists(suffix):
			dir.remove(suffix)

	print("SPRINT_1_GODOT_VERIFY_OK")
	quit(0)
