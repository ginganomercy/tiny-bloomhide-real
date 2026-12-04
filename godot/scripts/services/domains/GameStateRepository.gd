extends RefCounted

## Atomic JSON save repository, static XML-compiled catalog loader,
## and Day 1 starter conservatory state factory.

const CATALOG_JSON_PATH := "res://data/species_catalog.json"
const CAMPAIGN_STORY_JSON_PATH := "res://data/campaign_story.json"
const STORY_JSON_PATH := "res://data/act1_vertical_slice.json"
const _StoryCampaignScript = preload("res://scripts/services/domains/StoryCampaignService.gd")
const DEFAULT_SAVE_PATH := "user://player_save.json"
const CURRENT_SAVE_SCHEMA_VERSION: int = 1

const INITIAL_COINS: int = 350
const STARTER_HYDRATION: float = 88.0
const STARTER_SATIETY: float = 86.0
const STARTER_PURITY: int = 72
const DEFAULT_TEMP_C: int = 25
const DEFAULT_HUMIDITY_PCT: int = 72
const DEFAULT_CAPACITY_SLOTS: int = 4


## Loads species catalog, balance constants, and Act I story JSON from res://data/.
func load_static_configs() -> Dictionary:
	var balance_constants: Dictionary = {}
	var species_list: Array = []
	var species_by_id: Dictionary = {}
	var story_script: Dictionary = {}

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
		push_warning("GameStateRepository: missing " + CATALOG_JSON_PATH)

	var story_path: String = CAMPAIGN_STORY_JSON_PATH if FileAccess.file_exists(CAMPAIGN_STORY_JSON_PATH) else STORY_JSON_PATH
	if FileAccess.file_exists(story_path):
		var s_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(story_path))
		if typeof(s_parsed) == TYPE_DICTIONARY:
			story_script = s_parsed as Dictionary

	return {
		"balanceConstants": balance_constants,
		"speciesList": species_list,
		"speciesById": species_by_id,
		"storyScript": story_script,
	}


## Loads save JSON (with .bak recovery) or bootstraps a fresh Day 1 state dictionary.
func load_or_bootstrap(target_path: String) -> Dictionary:
	var existed_on_disk: bool = FileAccess.file_exists(target_path) or FileAccess.file_exists(target_path + ".bak")
	var loaded: Variant = read_json_safe(target_path)
	if loaded == null:
		loaded = read_json_safe(target_path + ".bak")
		if loaded != null:
			push_warning("GameStateRepository: primary save unreadable; restored from backup.")

	if typeof(loaded) == TYPE_DICTIONARY and int((loaded as Dictionary).get("schemaVersion", 0)) > 0:
		var loaded_dict: Dictionary = loaded as Dictionary
		_StoryCampaignScript.new().ensure_story_progress_v2(loaded_dict)
		return {"state": loaded_dict, "existed": true}

	var initial: Dictionary = create_initial_state()
	write_atomic_save(target_path, initial)
	return {"state": initial, "existed": existed_on_disk}


## Constructs the canonical Day 1 starter conservatory save dictionary.
func create_initial_state() -> Dictionary:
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
			"AMBER_CANOPY": 15,
		},
		"terrarium": {
			"terrariumId": "CONSERVATORY_MAIN",
			"tempC": DEFAULT_TEMP_C,
			"humidityPct": DEFAULT_HUMIDITY_PCT,
			"capacitySlots": DEFAULT_CAPACITY_SLOTS,
		},
		"insects": _build_starter_insects(),
		"unlockedDiets": ["STANDARD_NECTAR"],
		"discoveredSpecies": ["MDW_01", "ORC_01"],
		"quizCompletedIds": [],
		"unlockedBadges": [],
		"adsWatchedToday": 0,
		"regularOrders": [],
		"overworldPosition": {"mapId": "VALLEY_HUB", "x": 624.0, "y": 432.0, "facing": "DOWN"},
		"audioSettings": {"isMuted": false, "sfxVolumePct": 85, "bgmVolumePct": 60},
		"controlSettings": {"joystickMode": "DPAD_FIXED"},
		"performanceSettings": {"targetFps": 60, "powerSaver": false},
		"storyProgress": {
			"currentDay": 1,
			"completedChapterIds": [],
			"npcTrust": {},
			"darmawanResolvedChoice": null,
			"darmawanUnlocked": false,
			"prologueCompleted": false,
			"prologueFocusChoice": "",
			"unlockedDiaryIds": ["DIARY_PAGE_1"],
			"dialogueChoices": {},
			"epilogueUnlocked": false,
			"epilogueCompleted": false,
		},
	}


## Reads and parses a JSON file safely, returning null when missing or malformed.
func read_json_safe(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var raw: String = FileAccess.get_file_as_string(path)
	if raw.strip_edges().is_empty():
		return null
	var parser := JSON.new()
	if parser.parse(raw) != OK:
		return null
	return parser.data


## Atomically writes payload via .tmp staging and preserves an N-1 / N .bak mirror.
func write_atomic_save(save_file_path: String, payload: Dictionary) -> void:
	var tmp_path: String = save_file_path + ".tmp"
	var bak_path: String = save_file_path + ".bak"
	var serialized: String = JSON.stringify(payload, "\t")

	if FileAccess.file_exists(save_file_path):
		var old_raw: String = FileAccess.get_file_as_string(save_file_path)
		if not old_raw.strip_edges().is_empty():
			var bak_prev := FileAccess.open(bak_path, FileAccess.WRITE)
			if bak_prev:
				bak_prev.store_string(old_raw)
				bak_prev.close()

	var tmp_file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if tmp_file == null:
		push_error("GameStateRepository: failed opening temp save at " + tmp_path)
		return
	tmp_file.store_string(serialized)
	tmp_file.flush()
	tmp_file.close()

	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_primary: String = ProjectSettings.globalize_path(save_file_path)
	if DirAccess.rename_absolute(abs_tmp, abs_primary) != OK:
		var primary := FileAccess.open(save_file_path, FileAccess.WRITE)
		if primary:
			primary.store_string(serialized)
			primary.close()

	var bak_curr := FileAccess.open(bak_path, FileAccess.WRITE)
	if bak_curr:
		bak_curr.store_string(serialized)
		bak_curr.close()


func _build_starter_insects() -> Array:
	return [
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
			"isWildCaught": false,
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
			"isWildCaught": false,
		},
	]
