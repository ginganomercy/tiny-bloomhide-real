extends Node

## Autoload singleton managing persistent player conservatory state,
## XML-compiled balance constants, biological metamorphosis progression,
## zero-permadeath dormancy, educational quiz rewards, and atomic JSON saves.

signal state_changed
signal specimen_evolved(instance_id: String, species_id: String, new_stage: String)
signal badge_unlocked(badge_id: String)

const CATALOG_JSON_PATH := "res://data/species_catalog.json"
const STORY_JSON_PATH := "res://data/act1_vertical_slice.json"
const DEFAULT_SAVE_PATH := "user://player_save.json"
const CURRENT_SAVE_SCHEMA_VERSION: int = 1

# Biological simulation rates mirroring src/application/TerrariumSimulationService.ts
const HYDRATION_DRAIN_PER_HOUR: float = 6.0
const SATIETY_DRAIN_PER_HOUR: float = 5.0
const OPTIMAL_CARE_STAT_MIN: float = 50.0
const MAX_CARE_STAT: float = 100.0
const SECONDS_PER_HOUR: float = 3600.0
const MIST_HYDRATION_GAIN: float = 35.0
const FEED_NUTRITION_GAIN: float = 40.0
const SPECIAL_DIET_COIN_COST: int = 35
const QUIZ_FIRST_REWARD_COINS: int = 45

const INITIAL_COINS: int = 350
const STARTER_HYDRATION: float = 88.0
const STARTER_SATIETY: float = 86.0
const STARTER_PURITY: int = 72
const DEFAULT_TEMP_C: int = 25
const DEFAULT_HUMIDITY_PCT: int = 72
const DEFAULT_CAPACITY_SLOTS: int = 4

# Field expedition & ecological vitality constants mirroring ShopLoopController.ts & ExpeditionService.ts
const EXPEDITION_BAIT_COST: int = 40
const WILD_PURITY_BASE: int = 52
const WILD_PURITY_SPAN: int = 28
const WILD_BREED_COUNT: int = 2
const WILD_STAT_INITIAL: float = 82.0
const CLUE_ACCURACY_PURITY_BONUS: int = 12
const NET_TIMING_PURITY_BONUS: int = 8
const DEPLETED_MAX: int = 29
const RECOVERING_MAX: int = 69
const RELEASE_ALIGNMENT_BONUS: int = 3
const RARITY_ORDER := ["COMMON", "UNCOMMON", "RARE", "EPIC", "MYTHIC"]
const VITALITY_GAIN_BY_RARITY := {
	"COMMON": 2,
	"UNCOMMON": 4,
	"RARE": 7,
	"EPIC": 12,
	"MYTHIC": 20
}

# Breeding genetics, Warmth Lamp & Story Shop constants mirroring BreedingResolver.ts & OrderMatchingService.ts
const BASE_UPGRADE_CHANCE: float = 0.14
const HIGH_PURITY_UPGRADE_BONUS: float = 0.08
const IDEAL_ENV_UPGRADE_BONUS: float = 0.05
const MIN_PURITY: int = 10
const MAX_PURITY: int = 100
const PURITY_JITTER_SPAN: int = 14
const MIN_SIZE_FACTOR: float = 0.85
const SIZE_FACTOR_SPAN: float = 0.45
const DEFAULT_BREED_COUNT: int = 3
const INITIAL_CARE_STAT: float = 85.0
const WARMTH_LAMP_REDUCTION_RATIO: float = 0.5

const RARITY_PRICE_MULTIPLIER := {
	"COMMON": 1.0,
	"UNCOMMON": 1.6,
	"RARE": 3.0,
	"EPIC": 6.5,
	"MYTHIC": 15.0
}
const BASE_MATCH_MULT: float = 1.0
const TAG_MATCH_MULT: float = 1.25
const EXACT_MATCH_MULT: float = 1.6
const DARMAWAN_COIN_MULT: float = 4.0
const DARMAWAN_GEM_REWARD: int = 5
const DARMAWAN_ALIGNMENT_PENALTY: int = 15
const CONSERVATION_ALIGNMENT_BONUS: int = 5
const PURITY_DIVISOR: float = 200.0
const MAX_REGULAR_ORDERS: int = 2
const REGULAR_CUSTOMER_NAMES := [
	"Rani (Warga Lembah)",
	"Pak Adi (Guru SD)",
	"Dina (Kolektor Daun)",
	"Tono (Penjaga Kebun)"
]
const REGULAR_ORDER_TAGS := [
	"POLLINATOR",
	"DECOMPOSER",
	"PREDATOR",
	"CAMOUFLAGE",
	"BIOLUMINESCENT",
	"FOLIAGE"
]

var save_file_path: String = DEFAULT_SAVE_PATH
var _save_file_existed: bool = false
var balance_constants: Dictionary = {}
var species_list: Array = []
var species_by_id: Dictionary = {}
var story_script: Dictionary = {}
var state: Dictionary = {}
var pending_atlas_species_id: String = ""
var pending_catalog_return_scene: String = ""


func request_atlas_species(species_id: String) -> void:
	pending_atlas_species_id = species_id


func consume_pending_atlas_species() -> String:
	var out: String = pending_atlas_species_id
	pending_atlas_species_id = ""
	return out


func set_catalog_return_scene(scene_path: String) -> void:
	pending_catalog_return_scene = scene_path


func consume_catalog_return_scene() -> String:
	var out: String = pending_catalog_return_scene
	pending_catalog_return_scene = ""
	return out


func _ready() -> void:
	load_static_configs()
	load_or_bootstrap_save(save_file_path)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		save_current_state()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_current_state()
		var audio := _get_audio()
		if audio and audio.has_method("mute_on_focus_loss"):
			audio.mute_on_focus_loss(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		var audio := _get_audio()
		if audio and audio.has_method("mute_on_focus_loss"):
			audio.mute_on_focus_loss(false)
		_recalculate_offline_progress()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_hardware_back_request()


func _get_audio() -> Node:
	if is_inside_tree():
		return get_tree().root.get_node_or_null("AudioFeedbackService")
	return null


func save_current_state() -> void:
	if not state.is_empty():
		state["lastActiveEpochSec"] = int(Time.get_unix_time_from_system())
		_write_atomic_save(state)
		_save_file_existed = true


func _recalculate_offline_progress() -> void:
	var now_sec: int = int(Time.get_unix_time_from_system())
	var last_sec: int = int(state.get("lastActiveEpochSec", 0))
	if last_sec > 0 and now_sec > last_sec:
		var delta_sec: float = float(now_sec - last_sec)
		advance_time(delta_sec)
		save_current_state()
		state_changed.emit()


func _handle_hardware_back_request() -> void:
	var tree := get_tree()
	if not tree:
		return
	var cur_scene := tree.current_scene
	if cur_scene and cur_scene.has_method("handle_back_request"):
		var handled: bool = bool(cur_scene.handle_back_request())
		if handled:
			return
	if cur_scene and cur_scene.name != "OverworldWorld":
		tree.call_deferred("change_scene_to_file", "res://scenes/OverworldWorld.tscn")


func load_static_configs() -> void:
	species_list.clear()
	species_by_id.clear()
	balance_constants.clear()

	if FileAccess.file_exists(CATALOG_JSON_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_JSON_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			var cat: Dictionary = parsed as Dictionary
			balance_constants = cat.get("balanceConstants", {})
			species_list = cat.get("species", [])
			for item_raw in species_list:
				var item: Dictionary = item_raw as Dictionary
				var sp_id: String = str(item.get("id", ""))
				if not sp_id.is_empty():
					species_by_id[sp_id] = item
	else:
		push_warning("GameStateService: missing " + CATALOG_JSON_PATH)

	if FileAccess.file_exists(STORY_JSON_PATH):
		var s_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(STORY_JSON_PATH))
		if typeof(s_parsed) == TYPE_DICTIONARY:
			story_script = s_parsed as Dictionary


func get_balance(key: String, fallback: float) -> float:
	if balance_constants.has(key):
		return float(balance_constants[key])
	return fallback


func get_species_def(species_id: String) -> Dictionary:
	return species_by_id.get(species_id, {})


func get_all_species() -> Array:
	return species_list


func get_overworld_position() -> Dictionary:
	var pos: Dictionary = state.get("overworldPosition", {})
	if pos.is_empty():
		return {"mapId": "VALLEY_HUB", "x": 624.0, "y": 432.0, "facing": "DOWN"}
	return pos


func get_audio_settings() -> Dictionary:
	var raw: Dictionary = state.get("audioSettings", {})
	if raw.is_empty():
		return {"isMuted": false, "sfxVolumePct": 85, "bgmVolumePct": 60}
	return {
		"isMuted": bool(raw.get("isMuted", false)),
		"sfxVolumePct": clampi(int(raw.get("sfxVolumePct", 85)), 0, 100),
		"bgmVolumePct": clampi(int(raw.get("bgmVolumePct", 60)), 0, 100)
	}


func set_audio_settings(is_muted: bool, sfx_pct: int, bgm_pct: int) -> Dictionary:
	var updated := {
		"isMuted": is_muted,
		"sfxVolumePct": clampi(sfx_pct, 0, 100),
		"bgmVolumePct": clampi(bgm_pct, 0, 100)
	}
	state["audioSettings"] = updated
	_write_atomic_save(state)
	state_changed.emit()
	return updated


func get_control_settings() -> Dictionary:
	var raw: Dictionary = state.get("controlSettings", {})
	if raw.is_empty():
		return {"joystickMode": "DPAD_FIXED"}
	return {
		"joystickMode": str(raw.get("joystickMode", "DPAD_FIXED"))
	}


func set_joystick_mode(mode_name: String) -> void:
	if not state.has("controlSettings"):
		state["controlSettings"] = {}
	state["controlSettings"]["joystickMode"] = mode_name
	_write_atomic_save(state)
	state_changed.emit()


func get_performance_settings() -> Dictionary:
	var raw: Dictionary = state.get("performanceSettings", {})
	if raw.is_empty():
		return {"targetFps": 60, "powerSaver": false}
	return {
		"targetFps": int(raw.get("targetFps", 60)),
		"powerSaver": bool(raw.get("powerSaver", false))
	}


func set_performance_settings(target_fps: int, power_saver: bool) -> Dictionary:
	var updated := {
		"targetFps": 30 if target_fps <= 30 else 60,
		"powerSaver": power_saver
	}
	state["performanceSettings"] = updated
	Engine.max_fps = updated["targetFps"]
	_write_atomic_save(state)
	state_changed.emit()
	return updated


func toggle_audio_mute() -> Dictionary:
	var cur := get_audio_settings()
	return set_audio_settings(not bool(cur.get("isMuted", false)), int(cur.get("sfxVolumePct", 85)), int(cur.get("bgmVolumePct", 60)))


func save_overworld_position(map_id: String, world_pos: Vector2, facing: String) -> void:
	state["overworldPosition"] = {
		"mapId": map_id,
		"x": snappedf(world_pos.x, 0.5),
		"y": snappedf(world_pos.y, 0.5),
		"facing": facing
	}
	_write_atomic_save(state)


func get_owned_insects() -> Array:
	return state.get("insects", [])


func has_saved_game() -> bool:
	return _save_file_existed


func load_or_bootstrap_save(target_path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	save_file_path = target_path
	var existed_on_disk: bool = FileAccess.file_exists(save_file_path) or FileAccess.file_exists(save_file_path + ".bak")
	var loaded: Variant = _read_json_safe(save_file_path)
	if loaded == null:
		var bak_path := save_file_path + ".bak"
		loaded = _read_json_safe(bak_path)
		if loaded != null:
			push_warning("GameStateService: primary save unreadable; restored from backup.")

	if typeof(loaded) == TYPE_DICTIONARY and int((loaded as Dictionary).get("schemaVersion", 0)) > 0:
		state = loaded as Dictionary
		_save_file_existed = true
	else:
		state = _create_initial_state()
		_write_atomic_save(state)
		_save_file_existed = existed_on_disk

	var perf := get_performance_settings()
	Engine.max_fps = int(perf.get("targetFps", 60))

	state_changed.emit()
	return state


func reset_save() -> Dictionary:
	state = _create_initial_state()
	_write_atomic_save(state)
	_save_file_existed = true
	state_changed.emit()
	return state


func _create_initial_state() -> Dictionary:
	var now_sec: int = int(Time.get_unix_time_from_system())
	return {
		"schemaVersion": CURRENT_SAVE_SCHEMA_VERSION,
		"lastActiveEpochSec": now_sec,
		"coins": INITIAL_COINS,
		"amberGems": 0,
		"conservationAlignment": 10,
		"pityCounters": {"rareFailures": 0, "epicFailures": 0, "mythicFailures": 0},
		"biomeVitality": {
			"SUNLIT_MEADOW": 52,
			"MOSSY_HOLLOW": 48,
			"ORCHID_MIST_RIDGE": 45,
			"LANTERN_MARSH": 35,
			"AMBER_CANOPY": 15
		},
		"terrarium": {
			"terrariumId": "CONSERVATORY_MAIN",
			"tempC": DEFAULT_TEMP_C,
			"humidityPct": DEFAULT_HUMIDITY_PCT,
			"capacitySlots": DEFAULT_CAPACITY_SLOTS
		},
		"insects": [
			{
				"instanceId": "starter-mdw01-01",
				"speciesId": "MDW_01",
				"rarity": "COMMON",
				"morphId": "Charcoal Velvet",
				"sizeFactor": 1.04,
				"purityScore": STARTER_PURITY,
				"lifecycleStage": "IMAGO",
				"stageProgressSec": 0,
				"hydration": STARTER_HYDRATION,
				"satiety": STARTER_SATIETY,
				"isDormant": false,
				"dietMorphAccumulation": {},
				"breedCountRemaining": 3,
				"generation": 1,
				"lineageLabel": "Warisan Kakek Arlo",
				"isWildCaught": false
			},
			{
				"instanceId": "starter-orc01-02",
				"speciesId": "ORC_01",
				"rarity": "UNCOMMON",
				"morphId": "Sculpted Petal",
				"sizeFactor": 1.08,
				"purityScore": STARTER_PURITY,
				"lifecycleStage": "JUVENILE",
				"stageProgressSec": 120,
				"hydration": STARTER_HYDRATION,
				"satiety": STARTER_SATIETY,
				"isDormant": false,
				"dietMorphAccumulation": {},
				"breedCountRemaining": 3,
				"generation": 1,
				"lineageLabel": "Warisan Kakek Arlo",
				"isWildCaught": false
			}
		],
		"unlockedDiets": ["STANDARD_NECTAR"],
		"discoveredSpecies": ["MDW_01", "ORC_01"],
		"quizCompletedIds": [],
		"unlockedBadges": [],
		"adsWatchedToday": 0,
		"regularOrders": [],
		"overworldPosition": {
			"mapId": "VALLEY_HUB",
			"x": 624.0,
			"y": 432.0,
			"facing": "DOWN"
		},
		"audioSettings": {
			"isMuted": false,
			"sfxVolumePct": 85,
			"bgmVolumePct": 60
		},
		"controlSettings": {
			"joystickMode": "DPAD_FIXED"
		},
		"performanceSettings": {
			"targetFps": 60,
			"powerSaver": false
		},
		"storyProgress": {
			"currentDay": 1,
			"completedChapterIds": [],
			"npcTrust": {},
			"darmawanResolvedChoice": null,
			"darmawanUnlocked": false
		}
	}


func advance_time(raw_elapsed_sec: float) -> Dictionary:
	if raw_elapsed_sec <= 0.0:
		return {"evolved": 0, "dormantCount": 0}

	var max_offline: float = get_balance("MAX_OFFLINE_GROWTH_SEC", 28800.0)
	var clamped_sec: float = minf(raw_elapsed_sec, max_offline)
	var hours: float = clamped_sec / SECONDS_PER_HOUR
	var env: Dictionary = state.get("terrarium", {})
	var insects: Array = state.get("insects", [])

	var evolved_count: int = 0
	var dormant_count: int = 0

	for i in range(insects.size()):
		var inst: Dictionary = insects[i] as Dictionary
		var stage: String = str(inst.get("lifecycleStage", "IMAGO"))
		if stage == "IMAGO" or stage == "ELDER":
			continue

		var sp_id: String = str(inst.get("speciesId", ""))
		var def: Dictionary = get_species_def(sp_id)
		if def.is_empty():
			continue

		var next_hyd: float = maxf(0.0, snappedf(float(inst.get("hydration", 0.0)) - HYDRATION_DRAIN_PER_HOUR * hours, 0.01))
		var next_sat: float = maxf(0.0, snappedf(float(inst.get("satiety", 0.0)) - SATIETY_DRAIN_PER_HOUR * hours, 0.01))
		inst["hydration"] = next_hyd
		inst["satiety"] = next_sat

		if next_hyd <= 0.0 or next_sat <= 0.0:
			inst["isDormant"] = true
			dormant_count += 1
			continue

		var mult: float = _compute_care_rate_multiplier(inst, def, env)
		var remaining: float = float(inst.get("stageProgressSec", 0.0)) + clamped_sec * mult
		var meta: String = str(def.get("metamorphosis", "HOLOMETABOLA"))

		while stage == "EGG" or stage == "JUVENILE" or stage == "PUPA":
			var dur: float = _get_stage_duration_sec(stage, def)
			if dur <= 0.0 or remaining >= dur:
				remaining -= maxf(0.0, dur)
				var prev_stage := stage
				stage = _get_next_stage(stage, meta)
				if stage != prev_stage:
					evolved_count += 1
					specimen_evolved.emit(str(inst.get("instanceId", "")), sp_id, stage)
			else:
				break

		inst["lifecycleStage"] = stage
		inst["stageProgressSec"] = 0 if stage == "IMAGO" else int(round(remaining))
		inst["isDormant"] = false

	state["lastActiveEpochSec"] = int(state.get("lastActiveEpochSec", 0)) + int(round(clamped_sec))
	_write_atomic_save(state)
	state_changed.emit()
	return {"evolved": evolved_count, "dormantCount": dormant_count}


func care_mist(instance_id: String) -> Dictionary:
	var inst: Dictionary = _find_insect_mut(instance_id)
	if inst.is_empty():
		return {"ok": false, "message": "Spesimen tidak ditemukan."}
	var next_hyd: float = minf(MAX_CARE_STAT, float(inst.get("hydration", 0.0)) + MIST_HYDRATION_GAIN)
	inst["hydration"] = next_hyd
	inst["isDormant"] = next_hyd <= 0.0 or float(inst.get("satiety", 0.0)) <= 0.0
	_write_atomic_save(state)
	state_changed.emit()
	return {"ok": true, "insect": inst, "message": "Embun disemprotkan: hidrasi %.0f%%." % next_hyd}


func care_feed(instance_id: String, diet_morph_tag: String = "") -> Dictionary:
	var inst: Dictionary = _find_insect_mut(instance_id)
	if inst.is_empty():
		return {"ok": false, "message": "Spesimen tidak ditemukan."}
	var is_special: bool = not diet_morph_tag.is_empty()
	var cost: int = SPECIAL_DIET_COIN_COST if is_special else 0
	var cur_coins: int = int(state.get("coins", 0))
	if cur_coins < cost:
		return {"ok": false, "message": "Koin tidak cukup untuk pakan khusus (%d Koin)." % cost}

	var next_sat: float = minf(MAX_CARE_STAT, float(inst.get("satiety", 0.0)) + FEED_NUTRITION_GAIN)
	inst["satiety"] = next_sat
	inst["isDormant"] = float(inst.get("hydration", 0.0)) <= 0.0 or next_sat <= 0.0

	if is_special and str(inst.get("lifecycleStage", "")) == "JUVENILE":
		var diet_map: Dictionary = inst.get("dietMorphAccumulation", {})
		diet_map[diet_morph_tag] = int(diet_map.get(diet_morph_tag, 0)) + 1
		inst["dietMorphAccumulation"] = diet_map

	state["coins"] = cur_coins - cost
	_write_atomic_save(state)
	state_changed.emit()
	return {"ok": true, "insect": inst, "message": "Pakan diberikan: kenyang %.0f%%." % next_sat}


func adjust_environment(delta_temp_c: int, delta_humidity_pct: int) -> Dictionary:
	var env: Dictionary = state.get("terrarium", {})
	env["tempC"] = clampi(int(env.get("tempC", DEFAULT_TEMP_C)) + delta_temp_c, 16, 34)
	env["humidityPct"] = clampi(int(env.get("humidityPct", DEFAULT_HUMIDITY_PCT)) + delta_humidity_pct, 35, 98)
	state["terrarium"] = env
	_write_atomic_save(state)
	state_changed.emit()
	return env


func submit_quiz_answer(species_id: String, question_idx: int, choice_idx: int) -> Dictionary:
	var def: Dictionary = get_species_def(species_id)
	var edu: Dictionary = def.get("education", {})
	var quiz_arr: Array = edu.get("fieldQuiz", [])
	if question_idx < 0 or question_idx >= quiz_arr.size():
		return {"ok": false, "correct": false, "message": "Soal kuis tidak ditemukan."}

	var q: Dictionary = quiz_arr[question_idx] as Dictionary
	var is_correct: bool = int(q.get("correctIndex", -1)) == choice_idx
	var reward_given: int = 0
	var q_key: String = "%s#%d" % [species_id, question_idx]
	var completed: Array = state.get("quizCompletedIds", [])

	if is_correct and not completed.has(q_key):
		completed.append(q_key)
		state["quizCompletedIds"] = completed
		reward_given = QUIZ_FIRST_REWARD_COINS
		state["coins"] = int(state.get("coins", 0)) + reward_given

		# Unlock Naturalist Badge when both questions of a species are answered accurately
		var all_done: bool = true
		for qi in range(quiz_arr.size()):
			if not completed.has("%s#%d" % [species_id, qi]):
				all_done = false
				break
		if all_done:
			var badge_id: String = "ATLAS_" + species_id
			var badges: Array = state.get("unlockedBadges", [])
			if not badges.has(badge_id):
				badges.append(badge_id)
				state["unlockedBadges"] = badges
				badge_unlocked.emit(badge_id)

		_write_atomic_save(state)
		state_changed.emit()

	return {
		"ok": true,
		"correct": is_correct,
		"rewardCoins": reward_given,
		"explanation": str(q.get("explanation", ""))
	}


func get_vitality_drop_info(vitality_score: int) -> Dictionary:
	if vitality_score <= DEPLETED_MAX:
		return {
			"tier": "DEPLETED",
			"label": "Tertekan (0–29%)",
			"weights": {"COMMON": 82.0, "UNCOMMON": 15.0, "RARE": 3.0, "EPIC": 0.0, "MYTHIC": 0.0}
		}
	if vitality_score <= RECOVERING_MAX:
		return {
			"tier": "RECOVERING",
			"label": "Pulih (30–69%)",
			"weights": {"COMMON": 62.0, "UNCOMMON": 24.0, "RARE": 11.0, "EPIC": 2.8, "MYTHIC": 0.2}
		}
	return {
		"tier": "FLOURISHING",
		"label": "Lestari (70–100%)",
		"weights": {"COMMON": 45.0, "UNCOMMON": 28.0, "RARE": 18.0, "EPIC": 7.5, "MYTHIC": 1.5}
	}


func preview_expedition_encounter(biome_id: String, preferred_tag: String, time_of_day: String) -> Dictionary:
	var env: Dictionary = state.get("terrarium", {})
	var cap: int = int(env.get("capacitySlots", DEFAULT_CAPACITY_SLOTS))
	var owned: Array = state.get("insects", [])
	if owned.size() >= cap:
		return {"ok": false, "message": "Terarium penuh (%d/%d). Lepas liarkan atau sisakan 1 slot dulu." % [owned.size(), cap]}
	if int(state.get("coins", 0)) < EXPEDITION_BAIT_COST:
		return {"ok": false, "message": "Koin tidak cukup untuk umpan ekspedisi (butuh %d Koin)." % EXPEDITION_BAIT_COST}

	var candidates: Array = []
	for sp_raw in species_list:
		var sp: Dictionary = sp_raw as Dictionary
		if str(sp.get("biomeId", "")) == biome_id:
			candidates.append(sp)
	if candidates.is_empty():
		return {"ok": false, "message": "Belum ada spesies terdaftar untuk bioma %s." % biome_id}

	var vit_map: Dictionary = state.get("biomeVitality", {})
	var cur_vit: int = int(vit_map.get(biome_id, 50))
	var restored_thresh: int = int(get_balance("VITALITY_THRESHOLD_RESTORED", 80.0))

	var has_nocturnal_pool: bool = false
	for sp_chk in candidates:
		var chk_tags: Array = (sp_chk as Dictionary).get("ecologyTags", [])
		if chk_tags.has("NOCTURNAL") or not chk_tags.has("DIURNAL"):
			has_nocturnal_pool = true
			break

	var weighted: Array = []
	for sp_raw in candidates:
		var sp: Dictionary = sp_raw as Dictionary
		var tags: Array = sp.get("ecologyTags", [])
		if time_of_day == "NIGHT" and has_nocturnal_pool and tags.has("DIURNAL") and not tags.has("NOCTURNAL"):
			continue
		var is_ind: bool = bool(sp.get("indicator", false))
		var mult: int = 1
		if is_ind and cur_vit < restored_thresh and candidates.size() > 1 and not (time_of_day == "NIGHT" and tags.has("NOCTURNAL")):
			mult = 1
		else:
			if not preferred_tag.is_empty() and tags.has(preferred_tag):
				mult += 2
			if time_of_day == "DAY" and tags.has("DIURNAL"):
				mult += 2
			elif time_of_day == "NIGHT" and tags.has("NOCTURNAL"):
				mult += 2
			elif time_of_day == "DUSK":
				mult += 1
		for _k in range(mult):
			weighted.append(sp)
	if weighted.is_empty():
		weighted = candidates.duplicate()

	var chosen: Dictionary = weighted[randi() % weighted.size()] as Dictionary
	var sp_id: String = str(chosen.get("id", ""))
	var edu: Dictionary = chosen.get("education", {})
	var quiz_arr: Array = edu.get("fieldQuiz", [])
	var clue_text: String = str(edu.get("ecologicalRoleSummary", "Amati ciri tubuh serangga ini di habitat aslinya."))
	if quiz_arr.size() > 0:
		clue_text = "%s\nPetunjuk Lapangan: %s" % [clue_text, str(edu.get("funFact", ""))]

	var distractors: Array = []
	for other_raw in species_list:
		var other: Dictionary = other_raw as Dictionary
		if str(other.get("id", "")) != sp_id:
			distractors.append(other)
	distractors.shuffle()

	var clue_options: Array = [
		{"speciesId": sp_id, "label": "%s (%s)" % [str(chosen.get("commonName", sp_id)), str(chosen.get("scientificName", ""))]}
	]
	for d_i in range(mini(2, distractors.size())):
		var d_sp: Dictionary = distractors[d_i] as Dictionary
		clue_options.append({
			"speciesId": str(d_sp.get("id", "")),
			"label": "%s (%s)" % [str(d_sp.get("commonName", "")), str(d_sp.get("scientificName", ""))]
		})
	clue_options.shuffle()

	return {
		"ok": true,
		"biomeId": biome_id,
		"speciesId": sp_id,
		"speciesDef": chosen,
		"clueText": clue_text,
		"clueOptions": clue_options,
		"currentVitality": cur_vit
	}


func commit_expedition_capture(biome_id: String, species_id: String, clue_correct: bool, sweet_spot_hit: bool) -> Dictionary:
	var env: Dictionary = state.get("terrarium", {})
	var cap: int = int(env.get("capacitySlots", DEFAULT_CAPACITY_SLOTS))
	var owned: Array = state.get("insects", [])
	if owned.size() >= cap:
		return {"ok": false, "message": "Terarium penuh (%d/%d)." % [owned.size(), cap]}
	var cur_coins: int = int(state.get("coins", 0))
	if cur_coins < EXPEDITION_BAIT_COST:
		return {"ok": false, "message": "Koin tidak cukup (%d Koin)." % EXPEDITION_BAIT_COST}

	var def: Dictionary = get_species_def(species_id)
	if def.is_empty():
		return {"ok": false, "message": "Spesies %s tidak ditemukan." % species_id}

	var vit_map: Dictionary = state.get("biomeVitality", {})
	var cur_vit: int = int(vit_map.get(biome_id, 50))
	var rolled_rarity: String = _roll_wild_rarity(cur_vit)
	var morph_label: String = rolled_rarity
	for m_raw in def.get("morphs", []):
		var m: Dictionary = m_raw as Dictionary
		if str(m.get("rarity", "")) == rolled_rarity:
			morph_label = str(m.get("label", rolled_rarity))
			break

	var purity: int = WILD_PURITY_BASE + randi_range(0, WILD_PURITY_SPAN)
	if clue_correct:
		purity = mini(100, purity + CLUE_ACCURACY_PURITY_BONUS)
	if sweet_spot_hit:
		purity = mini(100, purity + NET_TIMING_PURITY_BONUS)

	var inst_id: String = "wild-%s-%d-%d" % [species_id.to_lower(), int(Time.get_unix_time_from_system()), randi() % 9999]
	var new_specimen := {
		"instanceId": inst_id,
		"speciesId": species_id,
		"rarity": rolled_rarity,
		"morphId": morph_label,
		"sizeFactor": snappedf(0.90 + randf() * 0.30, 0.01),
		"purityScore": purity,
		"lifecycleStage": "JUVENILE",
		"stageProgressSec": 0,
		"hydration": WILD_STAT_INITIAL,
		"satiety": WILD_STAT_INITIAL,
		"isDormant": false,
		"dietMorphAccumulation": {},
		"breedCountRemaining": WILD_BREED_COUNT,
		"generation": 1,
		"lineageLabel": "Liar · " + biome_id,
		"isWildCaught": true
	}

	var cap_cost: int = int(get_balance("VITALITY_CAPTURE_COST", 2.0))
	var vit_min: int = int(get_balance("VITALITY_MIN", 0.0))
	var next_vit: int = maxi(vit_min, cur_vit - cap_cost)
	vit_map[biome_id] = next_vit
	state["biomeVitality"] = vit_map
	state["coins"] = cur_coins - EXPEDITION_BAIT_COST

	owned.append(new_specimen)
	state["insects"] = owned

	var discovered: Array = state.get("discoveredSpecies", [])
	if not discovered.has(species_id):
		discovered.append(species_id)
		state["discoveredSpecies"] = discovered

	_write_atomic_save(state)
	state_changed.emit()

	return {
		"ok": true,
		"specimen": new_specimen,
		"nextVitality": next_vit,
		"message": "Berhasil mengamati & menangkap %s [%s] (Purity %d)! Vitality %s kini %d%%." % [
			str(def.get("commonName", species_id)),
			rolled_rarity,
			purity,
			biome_id,
			next_vit
		]
	}


func release_to_wild(instance_id: String) -> Dictionary:
	var insects: Array = state.get("insects", [])
	var found_idx: int = -1
	var target: Dictionary = {}
	for i in range(insects.size()):
		var inst: Dictionary = insects[i] as Dictionary
		if str(inst.get("instanceId", "")) == instance_id:
			found_idx = i
			target = inst
			break
	if found_idx == -1:
		return {"ok": false, "message": "Spesimen tidak ditemukan."}

	var stage: String = str(target.get("lifecycleStage", ""))
	if stage != "IMAGO" and stage != "ELDER":
		return {"ok": false, "message": "Rawat hingga fase dewasa (Imago) sebelum dilepasliarkan agar mampu bertahan di alam."}

	var sp_id: String = str(target.get("speciesId", ""))
	var def: Dictionary = get_species_def(sp_id)
	var biome_id: String = str(def.get("biomeId", "SUNLIT_MEADOW"))
	var rarity_str: String = str(target.get("rarity", "COMMON"))
	var gain: int = int(VITALITY_GAIN_BY_RARITY.get(rarity_str, 2))
	var vit_max: int = int(get_balance("VITALITY_MAX", 100.0))
	var restored_thresh: int = int(get_balance("VITALITY_THRESHOLD_RESTORED", 80.0))

	var vit_map: Dictionary = state.get("biomeVitality", {})
	var next_vit: int = mini(vit_max, int(vit_map.get(biome_id, 50)) + gain)
	vit_map[biome_id] = next_vit
	state["biomeVitality"] = vit_map
	state["conservationAlignment"] = int(state.get("conservationAlignment", 10)) + RELEASE_ALIGNMENT_BONUS

	insects.remove_at(found_idx)
	state["insects"] = insects

	_write_atomic_save(state)
	state_changed.emit()

	var msg: String = "%s dilepasliarkan! Vitality %s pulih ke %d%% (+%d%%)." % [str(def.get("commonName", sp_id)), biome_id, next_vit, gain]
	if next_vit >= restored_thresh:
		msg = "%s dilepasliarkan! Bioma %s LESTARI (%d%%) — Spesies Indikator terbuka penuh!" % [str(def.get("commonName", sp_id)), biome_id, next_vit]

	return {
		"ok": true,
		"biomeId": biome_id,
		"nextVitality": next_vit,
		"isBiomeRestored": next_vit >= restored_thresh,
		"message": msg
	}


func _roll_wild_rarity(vitality_score: int) -> String:
	var table: Dictionary = get_vitality_drop_info(vitality_score).get("weights", {})
	var roll: float = randf() * 100.0
	var acc: float = 0.0
	for tier in RARITY_ORDER:
		acc += float(table.get(tier, 0.0))
		if roll <= acc:
			return tier
	return "COMMON"


func can_breed(parent_a: Dictionary, parent_b: Dictionary) -> bool:
	if parent_a.is_empty() or parent_b.is_empty():
		return false
	if str(parent_a.get("instanceId", "")) == str(parent_b.get("instanceId", "")):
		return false
	if str(parent_a.get("speciesId", "")) != str(parent_b.get("speciesId", "")):
		return false
	if str(parent_a.get("lifecycleStage", "")) != "IMAGO" or str(parent_b.get("lifecycleStage", "")) != "IMAGO":
		return false
	if int(parent_a.get("breedCountRemaining", 0)) <= 0 or int(parent_b.get("breedCountRemaining", 0)) <= 0:
		return false
	return not bool(parent_a.get("isDormant", false)) and not bool(parent_b.get("isDormant", false))


func _combine_diet_stacks(parent_a: Dictionary, parent_b: Dictionary) -> Dictionary:
	var combined: Dictionary = {}
	for src_raw in [parent_a.get("dietMorphAccumulation", {}), parent_b.get("dietMorphAccumulation", {})]:
		var src: Dictionary = src_raw as Dictionary
		for tag_key in src.keys():
			var t: String = str(tag_key)
			combined[t] = int(combined.get(t, 0)) + int(src[tag_key])
	return combined


func _resolve_morph_id(rarity: String, parent_a: Dictionary, parent_b: Dictionary, def: Dictionary) -> String:
	var spec_label: String = "%s_DEFAULT" % rarity
	for m_raw in def.get("morphs", []):
		var m: Dictionary = m_raw as Dictionary
		if str(m.get("rarity", "")) == rarity:
			spec_label = str(m.get("label", spec_label))
			break
	if rarity == "COMMON" or rarity == "UNCOMMON":
		return spec_label

	var min_stacks: int = int(get_balance("DIET_MORPH_MIN_STACKS", 3.0))
	var combined: Dictionary = _combine_diet_stacks(parent_a, parent_b)
	var best_tag: String = ""
	var best_count: int = 0
	for tag_key in combined.keys():
		var cnt: int = int(combined[tag_key])
		if cnt >= min_stacks and cnt > best_count:
			best_tag = str(tag_key)
			best_count = cnt
	if not best_tag.is_empty():
		return best_tag
	return spec_label


func _is_ideal_env(def: Dictionary, env: Dictionary) -> bool:
	var temp: float = float(env.get("tempC", DEFAULT_TEMP_C))
	var hum: float = float(env.get("humidityPct", DEFAULT_HUMIDITY_PCT))
	return (
		temp >= float(def.get("idealTempMinC", 22))
		and temp <= float(def.get("idealTempMaxC", 28))
		and hum >= float(def.get("idealHumidityMinPct", 60))
		and hum <= float(def.get("idealHumidityMaxPct", 80))
	)


func preview_breeding_odds(parent_a_id: String, parent_b_id: String) -> Dictionary:
	var parent_a: Dictionary = _find_insect_mut(parent_a_id)
	var parent_b: Dictionary = _find_insect_mut(parent_b_id)
	if not can_breed(parent_a, parent_b):
		return {
			"eligible": false,
			"reason": "Pilih 2 induk berbeda dari spesies sama, fase IMAGO, aktif (tidak dorman), & sisa breed > 0."
		}

	var sp_id: String = str(parent_a.get("speciesId", ""))
	var def: Dictionary = get_species_def(sp_id)
	var env: Dictionary = state.get("terrarium", {})
	var idx_a: int = maxi(0, RARITY_ORDER.find(str(parent_a.get("rarity", "COMMON"))))
	var idx_b: int = maxi(0, RARITY_ORDER.find(str(parent_b.get("rarity", "COMMON"))))
	var base_idx: int = mini(RARITY_ORDER.size() - 1, int(round(float(idx_a + idx_b) / 2.0)))
	var avg_purity: float = float(int(parent_a.get("purityScore", 70)) + int(parent_b.get("purityScore", 70))) / 2.0
	var purity_thresh: float = get_balance("PURITY_HIGH_THRESHOLD", 75.0)
	var ideal_env: bool = _is_ideal_env(def, env)

	var upgrade_chance: float = BASE_UPGRADE_CHANCE
	if avg_purity >= purity_thresh:
		upgrade_chance += HIGH_PURITY_UPGRADE_BONUS
	if ideal_env:
		upgrade_chance += IDEAL_ENV_UPGRADE_BONUS

	var combined_diets: Dictionary = _combine_diet_stacks(parent_a, parent_b)
	var min_stacks: int = int(get_balance("DIET_MORPH_MIN_STACKS", 3.0))
	var locked_diet: String = ""
	var best_cnt: int = 0
	for t_key in combined_diets.keys():
		var cnt: int = int(combined_diets[t_key])
		if cnt >= min_stacks and cnt > best_cnt:
			best_cnt = cnt
			locked_diet = str(t_key)

	var pity: Dictionary = state.get("pityCounters", {"rareFailures": 0, "epicFailures": 0, "mythicFailures": 0})
	return {
		"eligible": true,
		"speciesId": sp_id,
		"baseRarity": RARITY_ORDER[base_idx],
		"upgradeChancePct": int(round(upgrade_chance * 100.0)),
		"avgPurity": int(round(avg_purity)),
		"isIdealEnv": ideal_env,
		"combinedDietStacks": combined_diets,
		"dominantDietTag": locked_diet,
		"dietMinStacks": min_stacks,
		"pity": pity,
		"rareThresh": int(get_balance("PITY_THRESHOLD_RARE", 8.0)),
		"epicThresh": int(get_balance("PITY_THRESHOLD_EPIC", 18.0)),
		"mythicThresh": int(get_balance("PITY_THRESHOLD_MYTHIC", 40.0)),
		"mythicHardCap": int(get_balance("PITY_HARD_CAP_MYTHIC", 50.0))
	}


func breed_pair(parent_a_id: String, parent_b_id: String, forced_rolls: Dictionary = {}) -> Dictionary:
	var env: Dictionary = state.get("terrarium", {})
	var cap: int = int(env.get("capacitySlots", DEFAULT_CAPACITY_SLOTS))
	var owned: Array = state.get("insects", [])
	if owned.size() >= cap:
		return {"ok": false, "message": "Terarium penuh (%d/%d slot). Jual ke Konter atau lepas liarkan dulu." % [owned.size(), cap]}

	var parent_a: Dictionary = _find_insect_mut(parent_a_id)
	var parent_b: Dictionary = _find_insect_mut(parent_b_id)
	if not can_breed(parent_a, parent_b):
		return {"ok": false, "message": "Induk tidak memenuhi syarat kawin (harus spesies sama, Imago, aktif, & sisa breed > 0)."}

	var sp_id: String = str(parent_a.get("speciesId", ""))
	var def: Dictionary = get_species_def(sp_id)
	if def.is_empty():
		return {"ok": false, "message": "Definisi spesies tidak ditemukan."}

	var idx_a: int = maxi(0, RARITY_ORDER.find(str(parent_a.get("rarity", "COMMON"))))
	var idx_b: int = maxi(0, RARITY_ORDER.find(str(parent_b.get("rarity", "COMMON"))))
	var base_idx: int = mini(RARITY_ORDER.size() - 1, int(round(float(idx_a + idx_b) / 2.0)))
	var avg_purity: float = float(int(parent_a.get("purityScore", 70)) + int(parent_b.get("purityScore", 70))) / 2.0
	var upgrade_chance: float = BASE_UPGRADE_CHANCE
	if avg_purity >= get_balance("PURITY_HIGH_THRESHOLD", 75.0):
		upgrade_chance += HIGH_PURITY_UPGRADE_BONUS
	if _is_ideal_env(def, env):
		upgrade_chance += IDEAL_ENV_UPGRADE_BONUS

	var pity: Dictionary = state.get("pityCounters", {"rareFailures": 0, "epicFailures": 0, "mythicFailures": 0})
	var rare_fail: int = int(pity.get("rareFailures", 0))
	var epic_fail: int = int(pity.get("epicFailures", 0))
	var mythic_fail: int = int(pity.get("mythicFailures", 0))

	var thresh_rare: int = int(get_balance("PITY_THRESHOLD_RARE", 8.0))
	var thresh_epic: int = int(get_balance("PITY_THRESHOLD_EPIC", 18.0))
	var thresh_mythic: int = int(get_balance("PITY_THRESHOLD_MYTHIC", 40.0))
	var hard_cap_mythic: int = int(get_balance("PITY_HARD_CAP_MYTHIC", 50.0))

	var next_mythic_count: int = mythic_fail + 1
	var mythic_ramp_span: int = maxi(1, hard_cap_mythic - thresh_mythic + 1)
	var mythic_pity_chance: float = 0.0
	if next_mythic_count >= hard_cap_mythic:
		mythic_pity_chance = 1.0
	elif next_mythic_count >= thresh_mythic:
		mythic_pity_chance = float(next_mythic_count - thresh_mythic + 1) / float(mythic_ramp_span)

	var roll_up: float = float(forced_rolls.get("upgrade", randf()))
	var roll_my: float = float(forced_rolls.get("mythic", randf()))
	var resolved_idx: int = base_idx

	if mythic_pity_chance > 0.0 and roll_my < mythic_pity_chance:
		resolved_idx = 4
	elif epic_fail + 1 >= thresh_epic and resolved_idx < 3:
		resolved_idx = 3
	elif rare_fail + 1 >= thresh_rare and resolved_idx < 2:
		resolved_idx = 2
	elif roll_up < upgrade_chance and resolved_idx < RARITY_ORDER.size() - 1:
		resolved_idx += 1

	var resolved_rarity: String = RARITY_ORDER[resolved_idx]
	var purity_roll: float = float(forced_rolls.get("purity", randf()))
	var next_purity: int = clampi(int(round(avg_purity + (purity_roll - 0.5) * float(PURITY_JITTER_SPAN))), MIN_PURITY, MAX_PURITY)
	var size_roll: float = float(forced_rolls.get("size", randf()))
	var size_factor: float = snappedf(MIN_SIZE_FACTOR + size_roll * SIZE_FACTOR_SPAN, 0.01)
	var generation: int = maxi(int(parent_a.get("generation", 1)), int(parent_b.get("generation", 1))) + 1
	var morph_id: String = _resolve_morph_id(resolved_rarity, parent_a, parent_b, def)

	state["pityCounters"] = {
		"rareFailures": 0 if resolved_idx >= 2 else rare_fail + 1,
		"epicFailures": 0 if resolved_idx >= 3 else epic_fail + 1,
		"mythicFailures": 0 if resolved_idx >= 4 else next_mythic_count
	}

	parent_a["breedCountRemaining"] = maxi(0, int(parent_a.get("breedCountRemaining", 1)) - 1)
	parent_b["breedCountRemaining"] = maxi(0, int(parent_b.get("breedCountRemaining", 1)) - 1)

	var egg_id: String = "gen%d-%s-%d-%d" % [generation, sp_id.to_lower(), int(Time.get_unix_time_from_system()), randi() % 9999]
	var offspring := {
		"instanceId": egg_id,
		"speciesId": sp_id,
		"rarity": resolved_rarity,
		"morphId": morph_id,
		"sizeFactor": size_factor,
		"purityScore": next_purity,
		"lifecycleStage": "EGG",
		"stageProgressSec": 0,
		"hydration": INITIAL_CARE_STAT,
		"satiety": INITIAL_CARE_STAT,
		"isDormant": false,
		"dietMorphAccumulation": {},
		"breedCountRemaining": DEFAULT_BREED_COUNT,
		"generation": generation,
		"lineageLabel": "Gen-%d %s" % [generation, str(def.get("commonName", sp_id))],
		"isWildCaught": false
	}
	owned.append(offspring)
	state["insects"] = owned

	var discovered: Array = state.get("discoveredSpecies", [])
	if not discovered.has(sp_id):
		discovered.append(sp_id)
		state["discoveredSpecies"] = discovered

	var is_trophy: bool = size_factor >= get_balance("TROPHY_SIZE_THRESHOLD", 1.2)
	_write_atomic_save(state)
	state_changed.emit()

	return {
		"ok": true,
		"offspring": offspring,
		"isTrophySize": is_trophy,
		"pityCounters": state["pityCounters"],
		"message": "Telur Gen-%d tercipta: %s [%s · %s]%s!" % [
			generation,
			str(def.get("commonName", sp_id)),
			resolved_rarity,
			morph_id,
			" (Ukuran Trofi!)" if is_trophy else ""
		]
	}


func boost_warmth_lamp(instance_id: String) -> Dictionary:
	var inst: Dictionary = _find_insect_mut(instance_id)
	if inst.is_empty():
		return {"ok": false, "message": "Spesimen tidak ditemukan."}
	var stage: String = str(inst.get("lifecycleStage", "IMAGO"))
	if stage == "IMAGO" or stage == "ELDER":
		return {"ok": false, "message": "Spesimen sudah dewasa; tidak memerlukan Warmth Lamp."}

	var cap: int = int(get_balance("AD_SKIP_DAILY_CAP", 6.0))
	var watched: int = int(state.get("adsWatchedToday", 0))
	if watched >= cap:
		return {"ok": false, "message": "Batas harian Warmth Lamp tercapai (%d/%d)." % [watched, cap]}

	var sp_id: String = str(inst.get("speciesId", ""))
	var def: Dictionary = get_species_def(sp_id)
	if def.is_empty():
		return {"ok": false, "message": "Spesies tidak ditemukan."}

	var dur: float = _get_stage_duration_sec(stage, def)
	var prog: float = float(inst.get("stageProgressSec", 0.0))
	var remaining: float = maxf(0.0, dur - prog)
	var boost_sec: int = maxi(30, int(round(remaining * WARMTH_LAMP_REDUCTION_RATIO)))
	var next_prog: float = prog + float(boost_sec)
	var meta: String = str(def.get("metamorphosis", "HOLOMETABOLA"))

	while (stage == "EGG" or stage == "JUVENILE" or stage == "PUPA") and next_prog >= _get_stage_duration_sec(stage, def):
		var cur_d: float = _get_stage_duration_sec(stage, def)
		next_prog -= maxf(0.0, cur_d)
		var prev := stage
		stage = _get_next_stage(stage, meta)
		if stage != prev:
			specimen_evolved.emit(instance_id, sp_id, stage)

	inst["lifecycleStage"] = stage
	inst["stageProgressSec"] = 0 if stage == "IMAGO" else int(round(next_prog))
	state["adsWatchedToday"] = watched + 1

	_write_atomic_save(state)
	state_changed.emit()
	return {
		"ok": true,
		"insect": inst,
		"remainingToday": cap - (watched + 1),
		"message": "Warmth Lamp aktif (-50%% fase): +%dd (%s, sisa kuota %d/%d)." % [boost_sec, stage, cap - (watched + 1), cap]
	}


func get_active_story_chapter() -> Dictionary:
	var progress: Dictionary = state.get("storyProgress", {})
	var cur_day: int = int(progress.get("currentDay", 1))
	var completed: Array = progress.get("completedChapterIds", [])
	for ch_raw in story_script.get("chapters", []):
		var ch: Dictionary = ch_raw as Dictionary
		var ch_id: String = str(ch.get("chapterId", ""))
		if not completed.has(ch_id) and cur_day >= int(ch.get("dayRequired", 1)):
			return ch
	return {}


func get_active_darmawan_dilemma() -> Dictionary:
	var progress: Dictionary = state.get("storyProgress", {})
	if bool(progress.get("darmawanUnlocked", false)) and progress.get("darmawanResolvedChoice", null) == null:
		return story_script.get("darmawanDilemma", {})
	return {}


func ensure_regular_orders() -> Array:
	var existing: Array = state.get("regularOrders", [])
	if existing.size() >= MAX_REGULAR_ORDERS:
		return existing
	var changed: bool = false
	while existing.size() < MAX_REGULAR_ORDERS:
		var cust: String = REGULAR_CUSTOMER_NAMES[randi() % REGULAR_CUSTOMER_NAMES.size()]
		var tag: String = REGULAR_ORDER_TAGS[randi() % REGULAR_ORDER_TAGS.size()]
		var min_rarity: String = "UNCOMMON" if randf() > 0.65 else "COMMON"
		existing.append({
			"orderId": "reg-%d-%d" % [int(Time.get_unix_time_from_system()), randi() % 99999],
			"customerName": cust,
			"isNarrativeVip": false,
			"isDarmawanOffer": false,
			"requiredTags": [tag],
			"minRarity": min_rarity,
			"exactSpeciesId": null
		})
		changed = true
	state["regularOrders"] = existing
	if changed:
		_write_atomic_save(state)
	return existing


func evaluate_order_sale(order: Dictionary, inst: Dictionary, def: Dictionary) -> Dictionary:
	var stage: String = str(inst.get("lifecycleStage", ""))
	if stage != "IMAGO" and stage != "ELDER":
		return {"isEligible": false, "rejectionReason": "Hanya serangga fase dewasa (IMAGO) yang dapat dijual."}

	var r_inst: int = RARITY_ORDER.find(str(inst.get("rarity", "COMMON")))
	var min_r_str: String = str(order.get("minRarity", "COMMON"))
	var r_req: int = RARITY_ORDER.find(min_r_str)
	if r_inst < r_req:
		return {"isEligible": false, "rejectionReason": "Minimal Rarity %s diperlukan untuk pesanan ini." % min_r_str}

	var exact_sp: Variant = order.get("exactSpeciesId", null)
	if exact_sp != null and not str(exact_sp).is_empty() and str(exact_sp) != str(def.get("id", "")):
		return {"isEligible": false, "rejectionReason": "Pesanan khusus meminta spesies %s." % str(exact_sp)}

	var sp_tags: Array = def.get("ecologyTags", [])
	for req_tag_raw in order.get("requiredTags", []):
		if not sp_tags.has(str(req_tag_raw)):
			return {"isEligible": false, "rejectionReason": "Tag ekologi %s belum terpenuhi." % str(req_tag_raw)}

	var purity_mult: float = 1.0 + float(inst.get("purityScore", 70)) / PURITY_DIVISOR
	var rarity_mult: float = float(RARITY_PRICE_MULTIPLIER.get(str(inst.get("rarity", "COMMON")), 1.0))
	var match_mult: float = BASE_MATCH_MULT
	var gems: int = 0
	var align_delta: int = CONSERVATION_ALIGNMENT_BONUS if bool(order.get("isNarrativeVip", false)) else 0

	if bool(order.get("isDarmawanOffer", false)):
		match_mult = DARMAWAN_COIN_MULT
		gems = DARMAWAN_GEM_REWARD
		align_delta = -DARMAWAN_ALIGNMENT_PENALTY
	elif exact_sp != null and not str(exact_sp).is_empty():
		match_mult = EXACT_MATCH_MULT
	elif (order.get("requiredTags", []) as Array).size() > 0:
		match_mult = TAG_MATCH_MULT

	var base_price: float = float(def.get("basePriceCoins", 180))
	var size_f: float = float(inst.get("sizeFactor", 1.0))
	var coins_earned: int = int(round(base_price * rarity_mult * size_f * purity_mult * match_mult))

	return {
		"isEligible": true,
		"rejectionReason": "",
		"coinsEarned": coins_earned,
		"amberGemsEarned": gems,
		"conservationAlignmentDelta": align_delta
	}


func fulfill_order(order_id: String, instance_id: String) -> Dictionary:
	var insects: Array = state.get("insects", [])
	var found_idx: int = -1
	var inst: Dictionary = {}
	for i in range(insects.size()):
		var cur: Dictionary = insects[i] as Dictionary
		if str(cur.get("instanceId", "")) == instance_id:
			found_idx = i
			inst = cur
			break
	if found_idx == -1:
		return {"ok": false, "message": "Spesimen %s tidak ditemukan." % instance_id}

	var sp_id: String = str(inst.get("speciesId", ""))
	var def: Dictionary = get_species_def(sp_id)
	if def.is_empty():
		return {"ok": false, "message": "Definisi spesies %s tidak ditemukan." % sp_id}

	var progress: Dictionary = state.get("storyProgress", {})
	var ch: Dictionary = get_active_story_chapter()
	if not ch.is_empty() and str(ch.get("order", {}).get("orderId", "")) == order_id:
		var eval_ch: Dictionary = evaluate_order_sale(ch.get("order", {}), inst, def)
		if not bool(eval_ch.get("isEligible", false)):
			return {"ok": false, "message": str(eval_ch.get("rejectionReason", "Spesimen belum sesuai pesanan cerita."))}

		var bonus_coins: int = int(ch.get("rewardBonusCoins", 0))
		var total_coins: int = int(eval_ch.get("coinsEarned", 0)) + bonus_coins
		var env: Dictionary = state.get("terrarium", {})
		env["capacitySlots"] = int(env.get("capacitySlots", DEFAULT_CAPACITY_SLOTS)) + int(ch.get("terrariumSlotUpgrade", 0))
		state["terrarium"] = env

		var diet_unlock: String = str(ch.get("rewardDietTag", ""))
		if not diet_unlock.is_empty():
			var unlocked_diets: Array = state.get("unlockedDiets", [])
			if not unlocked_diets.has(diet_unlock):
				unlocked_diets.append(diet_unlock)
				state["unlockedDiets"] = unlocked_diets

		var completed: Array = progress.get("completedChapterIds", [])
		completed.append(str(ch.get("chapterId", "")))
		progress["completedChapterIds"] = completed
		progress["currentDay"] = int(progress.get("currentDay", 1)) + 1
		var trust: Dictionary = progress.get("npcTrust", {})
		var npc_id: String = str(ch.get("npcId", ""))
		trust[npc_id] = int(trust.get(npc_id, 0)) + 1
		progress["npcTrust"] = trust
		if bool(ch.get("unlockDarmawanDilemma", false)):
			progress["darmawanUnlocked"] = true
		state["storyProgress"] = progress

		state["coins"] = int(state.get("coins", 0)) + total_coins
		state["amberGems"] = int(state.get("amberGems", 0)) + int(eval_ch.get("amberGemsEarned", 0))
		state["conservationAlignment"] = int(state.get("conservationAlignment", 10)) + int(eval_ch.get("conservationAlignmentDelta", 0))
		insects.remove_at(found_idx)
		state["insects"] = insects

		_write_atomic_save(state)
		state_changed.emit()
		return {"ok": true, "coinsEarned": total_coins, "message": "%s (+%d Koin)" % [str(ch.get("dialogueComplete", "Pesanan selesai!")), total_coins]}

	var dilemma: Dictionary = get_active_darmawan_dilemma()
	if not dilemma.is_empty() and str(dilemma.get("eventId", "")) == order_id:
		var darmawan_order := {
			"orderId": str(dilemma.get("eventId", "")),
			"customerName": str(dilemma.get("speakerName", "Tuan Darmawan")),
			"isNarrativeVip": true,
			"isDarmawanOffer": true,
			"requiredTags": [],
			"minRarity": "RARE",
			"exactSpeciesId": null
		}
		var eval_d: Dictionary = evaluate_order_sale(darmawan_order, inst, def)
		if not bool(eval_d.get("isEligible", false)):
			return {"ok": false, "message": str(eval_d.get("rejectionReason", "Tuan Darmawan hanya menerima spesimen Rare+."))}

		var earned_c: int = int(eval_d.get("coinsEarned", 0))
		var earned_g: int = int(eval_d.get("amberGemsEarned", 0))
		state["coins"] = int(state.get("coins", 0)) + earned_c
		state["amberGems"] = int(state.get("amberGems", 0)) + earned_g
		state["conservationAlignment"] = int(state.get("conservationAlignment", 10)) + int(eval_d.get("conservationAlignmentDelta", 0))
		progress["darmawanResolvedChoice"] = "ACCEPTED"
		state["storyProgress"] = progress
		insects.remove_at(found_idx)
		state["insects"] = insects

		_write_atomic_save(state)
		state_changed.emit()
		return {"ok": true, "coinsEarned": earned_c, "amberGemsEarned": earned_g, "message": "Tuan Darmawan membeli spesimenmu (+%d Koin, +%d Permata Amber), namun reputasi konservasi menurun." % [earned_c, earned_g]}

	var regular_orders: Array = ensure_regular_orders()
	var order_idx: int = -1
	var reg_order: Dictionary = {}
	for oi in range(regular_orders.size()):
		var ro: Dictionary = regular_orders[oi] as Dictionary
		if str(ro.get("orderId", "")) == order_id:
			order_idx = oi
			reg_order = ro
			break
	if order_idx == -1:
		return {"ok": false, "message": "Pesanan %s tidak ditemukan." % order_id}

	var eval_reg: Dictionary = evaluate_order_sale(reg_order, inst, def)
	if not bool(eval_reg.get("isEligible", false)):
		return {"ok": false, "message": str(eval_reg.get("rejectionReason", "Spesimen belum cocok."))}

	var earned_reg: int = int(eval_reg.get("coinsEarned", 0))
	state["coins"] = int(state.get("coins", 0)) + earned_reg
	insects.remove_at(found_idx)
	state["insects"] = insects
	regular_orders.remove_at(order_idx)
	state["regularOrders"] = regular_orders
	ensure_regular_orders()

	_write_atomic_save(state)
	state_changed.emit()
	return {"ok": true, "coinsEarned": earned_reg, "message": "Terjual ke %s seharga %d Koin!" % [str(reg_order.get("customerName", "Pelanggan")), earned_reg]}


func reject_darmawan_offer() -> Dictionary:
	var progress: Dictionary = state.get("storyProgress", {})
	var dilemma: Dictionary = get_active_darmawan_dilemma()
	if dilemma.is_empty():
		return {"ok": false, "message": "Tawaran Tuan Darmawan belum aktif atau sudah diselesaikan."}

	var bonus: int = int(dilemma.get("rejectAlignmentBonus", 15))
	state["conservationAlignment"] = int(state.get("conservationAlignment", 10)) + bonus
	progress["darmawanResolvedChoice"] = "REJECTED"
	state["storyProgress"] = progress

	_write_atomic_save(state)
	state_changed.emit()
	return {"ok": true, "conservationAlignment": state["conservationAlignment"], "message": "Kamu menolak Tuan Darmawan! (+%d Konservasi — jalur True Ending terbuka.)" % bonus}


func _compute_care_rate_multiplier(inst: Dictionary, def: Dictionary, env: Dictionary) -> float:
	var temp: float = float(env.get("tempC", DEFAULT_TEMP_C))
	var hum: float = float(env.get("humidityPct", DEFAULT_HUMIDITY_PCT))
	var optimal: bool = (
		temp >= float(def.get("idealTempMinC", 22))
		and temp <= float(def.get("idealTempMaxC", 28))
		and hum >= float(def.get("idealHumidityMinPct", 60))
		and hum <= float(def.get("idealHumidityMaxPct", 80))
	)
	var mult: float = 1.0 if optimal else get_balance("ENV_PENALTY_FACTOR", 0.60)
	if float(inst.get("hydration", 0.0)) >= OPTIMAL_CARE_STAT_MIN and float(inst.get("satiety", 0.0)) >= OPTIMAL_CARE_STAT_MIN:
		mult *= get_balance("CARE_SPEED_MULTIPLIER", 1.35)
	return mult


func _get_stage_duration_sec(stage: String, def: Dictionary) -> float:
	var growth: Dictionary = def.get("growthSeconds", {})
	match stage:
		"EGG":
			return float(growth.get("egg", 90))
		"JUVENILE":
			return float(growth.get("juvenile", 200))
		"PUPA":
			return float(growth.get("pupa", 0))
		_:
			return 0.0


func _get_next_stage(current: String, metamorphosis_type: String) -> String:
	if current == "EGG":
		return "JUVENILE"
	if current == "JUVENILE":
		return "PUPA" if metamorphosis_type == "HOLOMETABOLA" else "IMAGO"
	if current == "PUPA":
		return "IMAGO"
	return current


func _find_insect_mut(instance_id: String) -> Dictionary:
	for inst_raw in state.get("insects", []):
		var inst: Dictionary = inst_raw as Dictionary
		if str(inst.get("instanceId", "")) == instance_id:
			return inst
	return {}


func _read_json_safe(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var raw: String = FileAccess.get_file_as_string(path)
	if raw.strip_edges().is_empty():
		return null
	var parser := JSON.new()
	if parser.parse(raw) != OK:
		return null
	return parser.data


func _write_atomic_save(payload: Dictionary) -> void:
	var tmp_path: String = save_file_path + ".tmp"
	var bak_path: String = save_file_path + ".bak"
	var serialized: String = JSON.stringify(payload, "\t")

	# 1. Preserve last known good save (N-1) before replacing primary
	if FileAccess.file_exists(save_file_path):
		var old_raw: String = FileAccess.get_file_as_string(save_file_path)
		if not old_raw.strip_edges().is_empty():
			var bak_prev := FileAccess.open(bak_path, FileAccess.WRITE)
			if bak_prev:
				bak_prev.store_string(old_raw)
				bak_prev.close()

	# 2. Write payload to temporary staging file and flush
	var tmp_file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if tmp_file == null:
		push_error("GameStateService: failed opening temp save at " + tmp_path)
		return
	tmp_file.store_string(serialized)
	tmp_file.flush()
	tmp_file.close()

	# 3. Atomically promote staging file to primary save, then sync N backup mirror
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_primary: String = ProjectSettings.globalize_path(save_file_path)
	var rename_err: Error = DirAccess.rename_absolute(abs_tmp, abs_primary)
	if rename_err != OK:
		var primary := FileAccess.open(save_file_path, FileAccess.WRITE)
		if primary:
			primary.store_string(serialized)
			primary.close()

	var bak_curr := FileAccess.open(bak_path, FileAccess.WRITE)
	if bak_curr:
		bak_curr.store_string(serialized)
		bak_curr.close()
