extends SceneTree

## Headless verification suite for Sprint 4 FieldExpedition, BiomeVitality drop tiers,
## field-clue Purity bonus, ReleaseToWild ecology restoration, and 720p/mobile layout safety.

func _fail(msg: String) -> void:
	push_error("VERIFY_SPRINT4_FAIL: " + msg)
	quit(1)


func _init() -> void:
	var svc_script := load("res://scripts/services/GameStateService.gd")
	var svc: Node = svc_script.new()
	svc.name = "GameStateService"
	svc.load_static_configs()
	svc.load_or_bootstrap_save("user://sprint4_test_save.json")
	svc.reset_save()
	root.add_child(svc)

	# 1. Verify FieldExpedition.tscn UI fits cleanly within 720p viewport
	var exp_res := load("res://scenes/screens/FieldExpedition.tscn") as PackedScene
	var exp_ui := exp_res.instantiate() as Control
	root.add_child(exp_ui)
	await process_frame
	await process_frame

	var top_nav := exp_ui.find_child("TopNavRow", true, false) as Control
	var root_vbox := exp_ui.find_child("RootVBox", true, false) as Control
	if top_nav.global_position.y < 8.0 or root_vbox.get_minimum_size().y > 700.0:
		_fail("FieldExpedition layout bounds failed! top_y=%f min_y=%f" % [top_nav.global_position.y, root_vbox.get_minimum_size().y])
		return

	# 2. Verify Expedition encounter + capture lowers BiomeVitality & deducts 40 coins
	var pre_coins: int = int(svc.state.get("coins", 0))
	var pre_vit: int = int(svc.state.get("biomeVitality", {}).get("MOSSY_HOLLOW", 48))
	var enc: Dictionary = svc.preview_expedition_encounter("MOSSY_HOLLOW", "DECOMPOSER", "NIGHT")
	if not bool(enc.get("ok", false)):
		_fail("preview_expedition_encounter failed: " + str(enc.get("message", "")))
		return

	var cap: Dictionary = svc.commit_expedition_capture("MOSSY_HOLLOW", str(enc.get("speciesId", "MSH_03")), true, true)
	if not bool(cap.get("ok", false)):
		_fail("commit_expedition_capture failed: " + str(cap.get("message", "")))
		return
	if int(svc.state.get("coins", 0)) != pre_coins - 40:
		_fail("Expedition did not deduct 40 coins")
		return
	if int(svc.state.get("biomeVitality", {}).get("MOSSY_HOLLOW", -1)) != pre_vit - 2:
		_fail("Wild capture did not reduce BiomeVitality by 2")
		return
	var caught: Dictionary = cap.get("specimen", {})
	if int(caught.get("purityScore", 0)) < 72:
		_fail("Expected clue (+12) & sweet-spot (+8) bonus Purity >= 72, got %d" % int(caught.get("purityScore", 0)))
		return

	# 3. Verify release_to_wild blocks JUVENILE, succeeds on IMAGO & restores Flourishing tier
	var rej: Dictionary = svc.release_to_wild(str(caught.get("instanceId", "")))
	if bool(rej.get("ok", true)):
		_fail("Should block releasing juvenile specimen")
		return

	var adult_id: String = str((svc.get_owned_insects()[0] as Dictionary).get("instanceId", ""))
	svc.state["biomeVitality"]["SUNLIT_MEADOW"] = 78
	var rel: Dictionary = svc.release_to_wild(adult_id)
	if not bool(rel.get("ok", false)) or not bool(rel.get("isBiomeRestored", false)):
		_fail("Releasing adult should restore SUNLIT_MEADOW vitality >= 80")
		return
	if str(svc.get_vitality_drop_info(int(rel.get("nextVitality", 0))).get("tier", "")) != "FLOURISHING":
		_fail("Drop tier did not become FLOURISHING")
		return

	var dir := DirAccess.open("user://")
	for f in ["sprint4_test_save.json", "sprint4_test_save.json.bak", "sprint4_test_save.json.tmp"]:
		if dir and dir.file_exists(f):
			dir.remove(f)

	print("SPRINT_4_EXPEDITION_AND_VITALITY_OK")
	quit(0)
