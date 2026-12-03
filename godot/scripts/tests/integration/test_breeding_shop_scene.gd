extends SceneTree

## Headless verification suite for Sprint 5 BreedingShop:
## - BreedingShop.tscn 720p layout bounds & tab switching
## - Genetics breeding, diet-morph locking, Pity Counter Mythic hard cap
## - Warmth Lamp daily cap (6/day)
## - Act I Story progression (Day 1 -> 3 upgrades) + Tuan Darmawan dilemma + regular orders

func _fail(msg: String) -> void:
	push_error("VERIFY_SPRINT5_FAIL: " + msg)
	quit(1)


func _init() -> void:
	var svc_script := load("res://scripts/services/GameStateService.gd")
	var svc: Node = svc_script.new()
	svc.name = "GameStateService"
	svc.load_static_configs()
	svc.load_or_bootstrap_save("user://sprint5_test_save.json")
	svc.reset_save()
	root.add_child(svc)

	# 1. Verify BreedingShop.tscn mounts cleanly and fits within 720p height
	var bshop_res := load("res://scenes/screens/BreedingShop.tscn") as PackedScene
	var bshop_ui := bshop_res.instantiate() as Control
	root.add_child(bshop_ui)
	await process_frame
	await process_frame

	var top_nav := bshop_ui.find_child("TopNavRow", true, false) as Control
	var root_vbox := bshop_ui.find_child("RootVBox", true, false) as Control
	if top_nav.global_position.y < 8.0 or root_vbox.get_minimum_size().y > 700.0:
		_fail("BreedingShop 720p layout bounds failed! top_y=%f min_y=%f" % [top_nav.global_position.y, root_vbox.get_minimum_size().y])
		return

	bshop_ui.call("_on_shop_tab_pressed")
	await process_frame
	bshop_ui.call("_on_lab_tab_pressed")
	await process_frame

	# 2. Verify Day 1 Story Fulfillment (Starter MDW_01 fulfills Bu Sekar POLLINATOR)
	var ch1: Dictionary = svc.get_active_story_chapter()
	if str(ch1.get("chapterId", "")) != "DAY_1_SEKAR_POLLINATORS":
		_fail("Expected Day 1 chapter DAY_1_SEKAR_POLLINATORS")
		return
	var day1_res: Dictionary = svc.fulfill_order(str(ch1["order"]["orderId"]), "starter-mdw01-01")
	if not bool(day1_res.get("ok", false)):
		_fail("Day 1 story fulfill failed: " + str(day1_res.get("message", "")))
		return
	if int(svc.state["storyProgress"]["currentDay"]) != 2:
		_fail("Story day did not advance to 2")
		return
	if not (svc.state["unlockedDiets"] as Array).has("ORCHID_PINK_MORPH"):
		_fail("ORCHID_PINK_MORPH should unlock after Day 1")
		return

	# 3. Verify Diet Morph stacking on Juvenile ORC_01 + Growth to IMAGO + Breeding & Mythic Pity Hard Cap
	for _k in range(3):
		var feed_res: Dictionary = svc.care_feed("starter-orc01-02", "ORCHID_PINK_MORPH")
		if not bool(feed_res.get("ok", false)):
			_fail("Special diet feed failed: " + str(feed_res.get("message", "")))
			return

	# Advance time to mature ORC_01 JUVENILE -> IMAGO
	svc.advance_time(1200.0)
	var orc1 := _find_by_id(svc.get_owned_insects(), "starter-orc01-02")
	if str(orc1.get("lifecycleStage", "")) != "IMAGO":
		_fail("Expected ORC_01 starter to mature to IMAGO, got " + str(orc1.get("lifecycleStage", "")))
		return

	# Add second adult ORC_01 UNCOMMON parent so breeding works & forces RARE upgrade -> diet morph lock
	var orc2 := {
		"instanceId": "mate-orc01-02",
		"speciesId": "ORC_01",
		"rarity": "UNCOMMON",
		"morphId": "Sculpted Petal",
		"sizeFactor": 1.10,
		"purityScore": 86,
		"lifecycleStage": "IMAGO",
		"stageProgressSec": 0,
		"hydration": 90.0,
		"satiety": 90.0,
		"isDormant": false,
		"dietMorphAccumulation": {},
		"breedCountRemaining": 3,
		"generation": 1,
		"lineageLabel": "Partner Uji",
		"isWildCaught": false
	}
	(svc.state["insects"] as Array).append(orc2)

	var odds: Dictionary = svc.preview_breeding_odds("starter-orc01-02", "mate-orc01-02")
	if not bool(odds.get("eligible", false)) or str(odds.get("dominantDietTag", "")) != "ORCHID_PINK_MORPH":
		_fail("Expected breeding preview eligible with dominantDietTag ORCHID_PINK_MORPH")
		return

	var breed_res: Dictionary = svc.breed_pair("starter-orc01-02", "mate-orc01-02", {"upgrade": 0.0, "mythic": 0.99, "purity": 0.8, "size": 0.9})
	if not bool(breed_res.get("ok", false)):
		_fail("Breed pair failed: " + str(breed_res.get("message", "")))
		return
	var baby: Dictionary = breed_res.get("offspring", {})
	if str(baby.get("lifecycleStage", "")) != "EGG" or str(baby.get("rarity", "")) != "RARE" or str(baby.get("morphId", "")) != "ORCHID_PINK_MORPH":
		_fail("Expected EGG RARE ORCHID_PINK_MORPH, got %s %s %s" % [str(baby.get("lifecycleStage", "")), str(baby.get("rarity", "")), str(baby.get("morphId", ""))])
		return
	if int(baby.get("generation", 0)) != 2:
		_fail("Expected generation 2 offspring")
		return

	# Test Warmth Lamp cap (6x allowed, 7th blocked)
	var baby_id: String = str(baby.get("instanceId", ""))
	for i in range(6):
		var wl_res: Dictionary = svc.boost_warmth_lamp(baby_id)
		if not bool(wl_res.get("ok", false)):
			# If baby matured before 6 uses, test on another fresh egg
			if str(wl_res.get("message", "")).find("sudah dewasa") != -1:
				var dummy_egg := {
					"instanceId": "egg-lamp-test",
					"speciesId": "MDW_01",
					"rarity": "COMMON",
					"morphId": "Charcoal Velvet",
					"sizeFactor": 1.0,
					"purityScore": 70,
					"lifecycleStage": "EGG",
					"stageProgressSec": 0,
					"hydration": 90.0,
					"satiety": 90.0,
					"isDormant": false,
					"dietMorphAccumulation": {},
					"breedCountRemaining": 3,
					"generation": 1,
					"lineageLabel": "Uji",
					"isWildCaught": false
				}
				(svc.state["insects"] as Array).append(dummy_egg)
				baby_id = "egg-lamp-test"
				var wl_retry: Dictionary = svc.boost_warmth_lamp(baby_id)
				if not bool(wl_retry.get("ok", false)):
					_fail("Warmth lamp retry failed: " + str(wl_retry.get("message", "")))
					return
			else:
				_fail("Warmth lamp #%d failed unexpectedly: %s" % [i + 1, str(wl_res.get("message", ""))])
				return
	var wl_cap: Dictionary = svc.boost_warmth_lamp(baby_id)
	if bool(wl_cap.get("ok", true)):
		_fail("Warmth lamp 7th boost should be blocked by AD_SKIP_DAILY_CAP")
		return

	# Test Mythic Hard Cap at PITY_HARD_CAP_MYTHIC (50th attempt)
	svc.state["terrarium"]["capacitySlots"] = 8
	svc.state["pityCounters"] = {"rareFailures": 49, "epicFailures": 49, "mythicFailures": 49}
	var mythic_res: Dictionary = svc.breed_pair("starter-orc01-02", "mate-orc01-02", {"upgrade": 0.99, "mythic": 0.99})
	if not bool(mythic_res.get("ok", false)) or str(mythic_res["offspring"]["rarity"]) != "MYTHIC":
		_fail("Mythic hard cap at attempt 50 failed!")
		return
	if int(svc.state["pityCounters"]["mythicFailures"]) != 0:
		_fail("Mythic pity counter should reset to 0 after Mythic")
		return

	# 4. Verify Day 2 -> Day 3 Story Progression + Darmawan Rejection + Regular Order sale
	var decomp_adult := {
		"instanceId": "adult-msh01-01",
		"speciesId": "MSH_01",
		"rarity": "UNCOMMON",
		"morphId": "Moss Speckle",
		"sizeFactor": 1.0,
		"purityScore": 80,
		"lifecycleStage": "IMAGO",
		"stageProgressSec": 0,
		"hydration": 90.0,
		"satiety": 90.0,
		"isDormant": false,
		"dietMorphAccumulation": {},
		"breedCountRemaining": 2,
		"generation": 1,
		"lineageLabel": "Uji",
		"isWildCaught": true
	}
	(svc.state["insects"] as Array).append(decomp_adult)
	var day2_res: Dictionary = svc.fulfill_order("story-day2-bram", "adult-msh01-01")
	if not bool(day2_res.get("ok", false)) or int(svc.state["terrarium"]["capacitySlots"]) != 10:
		_fail("Day 2 story should add +2 slots (8 -> 10)")
		return

	var rare_adult := {
		"instanceId": "adult-mrs01-01",
		"speciesId": "MRS_01",
		"rarity": "RARE",
		"morphId": "Lantern Spark",
		"sizeFactor": 1.12,
		"purityScore": 88,
		"lifecycleStage": "IMAGO",
		"stageProgressSec": 0,
		"hydration": 90.0,
		"satiety": 90.0,
		"isDormant": false,
		"dietMorphAccumulation": {},
		"breedCountRemaining": 2,
		"generation": 1,
		"lineageLabel": "Uji",
		"isWildCaught": true
	}
	(svc.state["insects"] as Array).append(rare_adult)
	var day3_res: Dictionary = svc.fulfill_order("story-day3-mira", "adult-mrs01-01")
	if not bool(day3_res.get("ok", false)) or not bool(svc.state["storyProgress"]["darmawanUnlocked"]):
		_fail("Day 3 story should unlock Darmawan dilemma")
		return

	var pre_align: int = int(svc.state.get("conservationAlignment", 0))
	var rej_res: Dictionary = svc.reject_darmawan_offer()
	if not bool(rej_res.get("ok", false)) or int(svc.state["conservationAlignment"]) != pre_align + 15:
		_fail("Rejecting Darmawan should add +15 conservation alignment")
		return

	var reg_orders: Array = svc.ensure_regular_orders()
	if reg_orders.size() != 2:
		_fail("Expected 2 regular orders generated, got %d" % reg_orders.size())
		return

	var dir := DirAccess.open("user://")
	for f in ["sprint5_test_save.json", "sprint5_test_save.json.bak", "sprint5_test_save.json.tmp"]:
		if dir and dir.file_exists(f):
			dir.remove(f)

	print("SPRINT_5_LAB_AND_STORY_SHOP_OK")
	quit(0)


func _find_by_id(arr: Array, target_id: String) -> Dictionary:
	for item_raw in arr:
		var item: Dictionary = item_raw as Dictionary
		if str(item.get("instanceId", "")) == target_id:
			return item
	return {}
