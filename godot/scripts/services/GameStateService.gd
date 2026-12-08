extends Node

## Autoload Facade managing persistent player conservatory state, OS lifecycle
## resilience, and scene routing while delegating domain rules to services/domains/.

signal state_changed
signal game_saved(summary: Dictionary)
signal specimen_evolved(instance_id: String, species_id: String, new_stage: String)
signal badge_unlocked(badge_id: String)

const DEFAULT_SAVE_PATH := "user://player_save.json"

const _RepositoryScript = preload("res://scripts/services/domains/GameStateRepository.gd")
const _LifecycleScript = preload("res://scripts/services/domains/SpecimenLifecycleService.gd")
const _QuizScript = preload("res://scripts/services/domains/CatalogQuizService.gd")
const _ExpeditionScript = preload("res://scripts/services/domains/ExpeditionDomainService.gd")
const _BreedingScript = preload("res://scripts/services/domains/BreedingDomainService.gd")
const _EconomyScript = preload("res://scripts/services/domains/EconomyOrderService.gd")
const _StoryCampaignScript = preload("res://scripts/services/domains/StoryCampaignService.gd")

var _repo: RefCounted
var _lifecycle: RefCounted
var _quiz: RefCounted
var _expedition: RefCounted
var _breeding: RefCounted
var _economy: RefCounted
var _story: RefCounted

var save_file_path: String = DEFAULT_SAVE_PATH
var _save_file_existed: bool = false
var balance_constants: Dictionary = {}
var species_list: Array = []
var species_by_id: Dictionary = {}
var story_script: Dictionary = {}
var state: Dictionary = {}
var pending_atlas_species_id: String = ""
var pending_catalog_return_scene: String = ""
var pending_prologue_autoplay: bool = false

## Pre-initializes domain collaborators so headless tests work even prior to _ready().
func _init() -> void:
	_repo = _RepositoryScript.new()
	_lifecycle = _LifecycleScript.new()
	_quiz = _QuizScript.new()
	_expedition = _ExpeditionScript.new()
	_breeding = _BreedingScript.new()
	_economy = _EconomyScript.new()
	_story = _StoryCampaignScript.new()

## Stores a species ID to highlight upon opening CollectionCatalog.
func request_atlas_species(species_id: String) -> void:
	pending_atlas_species_id = species_id

## Consumes and clears any pending Atlas deep-link species ID.
func consume_pending_atlas_species() -> String:
	var out: String = pending_atlas_species_id
	pending_atlas_species_id = ""
	return out

## Stores the scene path to return to after closing CollectionCatalog.
func set_catalog_return_scene(scene_path: String) -> void:
	pending_catalog_return_scene = scene_path

## Consumes and clears the pending CollectionCatalog return scene path.
func consume_catalog_return_scene() -> String:
	var out: String = pending_catalog_return_scene
	pending_catalog_return_scene = ""
	return out

## Schedules the opening Prologue cutscene to autoplay upon entering OverworldWorld.
func request_prologue_autoplay() -> void:
	pending_prologue_autoplay = true

## Consumes the pending Prologue autoplay flag so test scenes are unaffected.
func consume_prologue_autoplay() -> bool:
	var out: bool = pending_prologue_autoplay
	pending_prologue_autoplay = false
	return out

## Loads static registries and bootstraps or restores persistent save state on startup.
func _ready() -> void:
	load_static_configs()
	load_or_bootstrap_save(save_file_path)

## Handles mobile pause, focus loss/gain offline catchup, and hardware back requests.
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
	return get_tree().root.get_node_or_null("AudioFeedbackService") if is_inside_tree() else null

## Flushes the current save state timestamped to disk atomically.
func save_current_state() -> void:
	if not state.is_empty():
		state["lastActiveEpochSec"] = int(Time.get_unix_time_from_system())
		_repo.write_atomic_save(save_file_path, state)
		_save_file_existed = true

## Performs an explicit manual save initiated by the player and emits game_saved with summary metadata.
func manual_save_game() -> Dictionary:
	save_current_state()
	var summary: Dictionary = get_save_summary()
	summary["ok"] = true
	game_saved.emit(summary)
	return summary

## Returns human-readable save slot summary metrics for HUD toasts, Settings, and TitleScreen.
func get_save_summary() -> Dictionary:
	var progress: Dictionary = state.get("storyProgress", {})
	var epoch_sec: int = int(state.get("lastActiveEpochSec", 0))
	var hh_mm: String = Time.get_time_string_from_system(false).substr(0, 5)
	if epoch_sec > 0:
		var tz_bias_sec: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
		var dt: Dictionary = Time.get_datetime_dict_from_unix_time(epoch_sec + tz_bias_sec)
		hh_mm = "%02d:%02d" % [int(dt.get("hour", 0)), int(dt.get("minute", 0))]
	return {
		"hasSave": has_saved_game(),
		"day": int(progress.get("currentDay", 1)),
		"actTitle": get_active_act_title(),
		"coins": int(state.get("coins", 0)),
		"insectsCount": get_owned_insects().size(),
		"lastSavedEpochSec": epoch_sec,
		"formattedTime": hh_mm,
	}

func _recalculate_offline_progress() -> void:
	var now_sec: int = int(Time.get_unix_time_from_system())
	var last_sec: int = int(state.get("lastActiveEpochSec", 0))
	if last_sec > 0 and now_sec > last_sec:
		advance_time(float(now_sec - last_sec))
		save_current_state()
		state_changed.emit()

func _handle_hardware_back_request() -> void:
	var tree := get_tree()
	if not tree:
		return
	var cur_scene := tree.current_scene
	if cur_scene and cur_scene.has_method("handle_back_request") and bool(cur_scene.handle_back_request()):
		return
	if cur_scene and cur_scene.name != "OverworldWorld":
		tree.call_deferred("change_scene_to_file", "res://scenes/screens/OverworldWorld.tscn")

## Loads XML-compiled species definitions, balance constants, and Act I story scripts.
func load_static_configs() -> void:
	var loaded: Dictionary = _repo.load_static_configs()
	balance_constants = loaded["balanceConstants"]
	species_list = loaded["speciesList"]
	species_by_id = loaded["speciesById"]
	story_script = loaded["storyScript"]

## Returns a named XML balance constant or fallback when undefined.
func get_balance(key: String, fallback: float) -> float:
	return float(balance_constants[key]) if balance_constants.has(key) else fallback

## Looks up a species definition dictionary by species ID.
func get_species_def(species_id: String) -> Dictionary:
	return species_by_id.get(species_id, {})

## Returns the ordered array of all registered species definitions.
func get_all_species() -> Array:
	return species_list

## Returns persisted Overworld player map coordinates and facing direction.
func get_overworld_position() -> Dictionary:
	var pos: Dictionary = state.get("overworldPosition", {})
	return {"mapId": "VALLEY_HUB", "x": 624.0, "y": 432.0, "facing": "DOWN"} if pos.is_empty() else pos

## Persists Overworld map ID, snapped coordinates, and facing direction.
func save_overworld_position(map_id: String, world_pos: Vector2, facing: String) -> void:
	state["overworldPosition"] = {
		"mapId": map_id,
		"x": snappedf(world_pos.x, 0.5),
		"y": snappedf(world_pos.y, 0.5),
		"facing": facing,
	}
	_repo.write_atomic_save(save_file_path, state)

## Returns persisted audio mute state and volume percentages.
func get_audio_settings() -> Dictionary:
	var raw: Dictionary = state.get("audioSettings", {})
	if raw.is_empty():
		return {"isMuted": false, "sfxVolumePct": 85, "bgmVolumePct": 60}
	return {
		"isMuted": bool(raw.get("isMuted", false)),
		"sfxVolumePct": clampi(int(raw.get("sfxVolumePct", 85)), 0, 100),
		"bgmVolumePct": clampi(int(raw.get("bgmVolumePct", 60)), 0, 100),
	}

## Updates audio mute and mixer volume settings atomically.
func set_audio_settings(is_muted: bool, sfx_pct: int, bgm_pct: int) -> Dictionary:
	var updated := {"isMuted": is_muted, "sfxVolumePct": clampi(sfx_pct, 0, 100), "bgmVolumePct": clampi(bgm_pct, 0, 100)}
	state["audioSettings"] = updated
	return _commit_and_return(updated)

## Toggles global mute state while retaining configured SFX/BGM percentages.
func toggle_audio_mute() -> Dictionary:
	var cur := get_audio_settings()
	return set_audio_settings(not bool(cur.get("isMuted", false)), int(cur.get("sfxVolumePct", 85)), int(cur.get("bgmVolumePct", 60)))

## Returns persisted mobile touch control settings ("DPAD_FIXED" or "JOYSTICK_FLOATING").
func get_control_settings() -> Dictionary:
	var raw: Dictionary = state.get("controlSettings", {})
	return {"joystickMode": "DPAD_FIXED"} if raw.is_empty() else {"joystickMode": str(raw.get("joystickMode", "DPAD_FIXED"))}

## Updates and persists the mobile touch control mode.
func set_joystick_mode(mode_name: String) -> void:
	if not state.has("controlSettings"):
		state["controlSettings"] = {}
	state["controlSettings"]["joystickMode"] = mode_name
	_commit_state()

## Returns persisted target FPS and power-saver settings.
func get_performance_settings() -> Dictionary:
	var raw: Dictionary = state.get("performanceSettings", {})
	return {"targetFps": 60, "powerSaver": false} if raw.is_empty() else {
		"targetFps": int(raw.get("targetFps", 60)),
		"powerSaver": bool(raw.get("powerSaver", false)),
	}

## Persists target FPS cap (30 or 60) and applies Engine.max_fps immediately.
func set_performance_settings(target_fps: int, power_saver: bool) -> Dictionary:
	var updated := {"targetFps": 30 if target_fps <= 30 else 60, "powerSaver": power_saver}
	state["performanceSettings"] = updated
	Engine.max_fps = updated["targetFps"]
	return _commit_and_return(updated)

## Returns the array of insect dictionaries currently owned by the player.
func get_owned_insects() -> Array:
	return state.get("insects", [])

## Returns whether an existing saved game was detected on disk.
func has_saved_game() -> bool:
	return _save_file_existed

## Loads an existing save (recovering via .bak on corruption) or initializes a fresh Day 1 state.
func load_or_bootstrap_save(target_path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	save_file_path = target_path
	var boot: Dictionary = _repo.load_or_bootstrap(save_file_path)
	state = boot["state"]
	_save_file_existed = bool(boot["existed"])
	Engine.max_fps = int(get_performance_settings().get("targetFps", 60))
	state_changed.emit()
	return state

## Resets the active save back to Day 1 defaults and persists immediately.
func reset_save() -> Dictionary:
	state = _repo.create_initial_state()
	_save_file_existed = true
	return _commit_and_return(state)

## Advances metamorphosis and stat drain across all active specimens.
func advance_time(raw_elapsed_sec: float) -> Dictionary:
	var res: Dictionary = _lifecycle.advance_time(state, raw_elapsed_sec, species_by_id, balance_constants, _emit_evolved)
	if bool(res.get("changed", false)):
		_commit_state()
	return {"evolved": int(res.get("evolved", 0)), "dormantCount": int(res.get("dormantCount", 0))}

## Sprays mist on a specimen to restore hydration.
func care_mist(instance_id: String) -> Dictionary:
	return _commit_if_ok(_lifecycle.care_mist(state, instance_id))

## Feeds a specimen standard food or special diet morph food.
func care_feed(instance_id: String, diet_morph_tag: String = "") -> Dictionary:
	return _commit_if_ok(_lifecycle.care_feed(state, instance_id, diet_morph_tag))

## Adjusts terrarium temperature and humidity controls.
func adjust_environment(delta_temp_c: int, delta_humidity_pct: int) -> Dictionary:
	return _commit_and_return(_lifecycle.adjust_environment(state, delta_temp_c, delta_humidity_pct))

## Evaluates an entomology quiz answer and unlocks species badges when mastered.
func submit_quiz_answer(species_id: String, question_idx: int, choice_idx: int) -> Dictionary:
	var res: Dictionary = _quiz.submit_quiz_answer(state, get_species_def(species_id), species_id, question_idx, choice_idx, _emit_badge)
	if bool(res.get("changed", false)):
		_commit_state()
	return {"ok": bool(res.get("ok", false)), "correct": bool(res.get("correct", false)), "rewardCoins": int(res.get("rewardCoins", 0)), "explanation": str(res.get("explanation", ""))}

## Returns drop rate tier and weights for a biome vitality score.
func get_vitality_drop_info(vitality_score: int) -> Dictionary:
	return _expedition.get_vitality_drop_info(vitality_score)

## Previews a field encounter roll and identification clues for a biome.
func preview_expedition_encounter(biome_id: String, preferred_tag: String, time_of_day: String) -> Dictionary:
	return _expedition.preview_expedition_encounter(state, species_list, balance_constants, biome_id, preferred_tag, time_of_day)

## Commits a wild catch into the terrarium and saves state.
func commit_expedition_capture(biome_id: String, species_id: String, clue_correct: bool, sweet_spot_hit: bool) -> Dictionary:
	var res: Dictionary = _expedition.commit_expedition_capture(state, get_species_def(species_id), balance_constants, biome_id, species_id, clue_correct, sweet_spot_hit)
	return _commit_if_ok(res)

## Releases an adult specimen back to its native biome to restore ecological vitality.
func release_to_wild(instance_id: String) -> Dictionary:
	var res: Dictionary = _expedition.release_to_wild(state, species_by_id, balance_constants, instance_id)
	return _commit_if_ok(res)

## Checks whether two specimen dictionaries satisfy genetic breeding prerequisites.
func can_breed(parent_a: Dictionary, parent_b: Dictionary) -> bool:
	return _breeding.can_breed(parent_a, parent_b)

## Calculates genetic upgrade odds, dominant diet morph, and pity counters for a pair.
func preview_breeding_odds(parent_a_id: String, parent_b_id: String) -> Dictionary:
	return _breeding.preview_breeding_odds(_lifecycle.find_insect_mut(state, parent_a_id), _lifecycle.find_insect_mut(state, parent_b_id), state, species_by_id, balance_constants)

## Breeds two adult parents, mutating pity counters and producing a new EGG.
func breed_pair(parent_a_id: String, parent_b_id: String, forced_rolls: Dictionary = {}) -> Dictionary:
	return _commit_if_ok(_breeding.breed_pair(_lifecycle.find_insect_mut(state, parent_a_id), _lifecycle.find_insect_mut(state, parent_b_id), state, species_by_id, balance_constants, forced_rolls))

## Applies Warmth Lamp rewarded boost to accelerate metamorphosis.
func boost_warmth_lamp(instance_id: String) -> Dictionary:
	return _commit_if_ok(_lifecycle.boost_warmth_lamp(state, instance_id, species_by_id, balance_constants, _emit_evolved))

## Returns the active Act I story chapter matching current day/completion progress.
func get_active_story_chapter() -> Dictionary:
	return _economy.get_active_story_chapter(state, story_script)

## Returns Tuan Darmawan's moral dilemma descriptor if unlocked and unresolved.
func get_active_darmawan_dilemma() -> Dictionary:
	return _economy.get_active_darmawan_dilemma(state, story_script)

## Generates regular customer orders up to MAX_REGULAR_ORDERS and persists when newly created.
func ensure_regular_orders() -> Array:
	var res: Dictionary = _economy.ensure_regular_orders(state)
	if bool(res.get("changed", false)):
		_repo.write_atomic_save(save_file_path, state)
	return res.get("orders", [])

## Evaluates whether a specimen satisfies a commission and computes coin/gem rewards.
func evaluate_order_sale(order: Dictionary, inst: Dictionary, def: Dictionary) -> Dictionary:
	return _economy.evaluate_order_sale(order, inst, def)

## Settles a story chapter order, Tuan Darmawan dilemma offer, or regular commission.
func fulfill_order(order_id: String, instance_id: String) -> Dictionary:
	var res: Dictionary = _economy.fulfill_order(state, story_script, species_by_id, order_id, instance_id)
	return _commit_if_ok(res)

## Rejects Tuan Darmawan's buyout offer to gain conservation alignment.
func reject_darmawan_offer() -> Dictionary:
	var res: Dictionary = _economy.reject_darmawan_offer(state, story_script)
	return _commit_if_ok(res)

## Completes the opening Prologue, records focus choice, and saves atomically.
func complete_prologue(choice_id: String = "") -> Dictionary:
	return _commit_if_ok(_story.complete_prologue(state, story_script, choice_id))
func is_prologue_completed() -> bool:
	return bool(state.get("storyProgress", {}).get("prologueCompleted", false))
func record_dialogue_choice(choice_key: String, npc_id: String, choice_id: String, trust_delta: int = 1) -> Dictionary:
	return _commit_if_ok(_story.record_dialogue_choice(state, choice_key, npc_id, choice_id, trust_delta))
func mark_epilogue_completed() -> Dictionary:
	var res: Dictionary = _story.mark_epilogue_completed(state)
	if bool(res.get("ok", false)):
		badge_unlocked.emit("MASTER_GUARDIAN")
	return _commit_if_ok(res)
func get_campaign_acts() -> Array:
	return _story.get_acts_overview(state, story_script)
func get_diary_entries() -> Array:
	return _story.get_diary_entries_with_status(state, story_script)
func get_active_act_title() -> String:
	return _story.get_active_act_title(state, story_script)
func get_next_unseen_heart_event(npc_id: String, npc_spec: Dictionary) -> Dictionary:
	return _story.get_next_unseen_heart_event(state, npc_id, npc_spec)
func complete_heart_event(npc_id: String, ev_spec: Dictionary) -> Dictionary:
	return _commit_if_ok(_story.complete_heart_event(state, npc_id, ev_spec))
func show_specimen_to_npc(npc_id: String, species_id: String, npc_spec: Dictionary) -> Dictionary:
	var res: Dictionary = _story.show_specimen_to_npc(state, npc_id, species_id, npc_spec)
	if bool(res.get("changed", false)):
		_commit_state()
	return res
func next_daily_chatter(npc_id: String, npc_spec: Dictionary) -> Dictionary:
	var out: Dictionary = _story.next_daily_chatter(state, npc_id, npc_spec)
	if not out.is_empty():
		_repo.write_atomic_save(save_file_path, state)
	return out

func _commit_state() -> void:
	_repo.write_atomic_save(save_file_path, state)
	state_changed.emit()

func _commit_and_return(out: Dictionary) -> Dictionary:
	_commit_state()
	return out

func _commit_if_ok(res: Dictionary) -> Dictionary:
	if bool(res.get("ok", false)):
		_commit_state()
	return res

func _emit_evolved(inst_id: String, sp_id: String, stage: String) -> void:
	specimen_evolved.emit(inst_id, sp_id, stage)

func _emit_badge(badge_id: String) -> void:
	badge_unlocked.emit(badge_id)
