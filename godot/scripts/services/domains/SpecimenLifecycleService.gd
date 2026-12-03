extends RefCounted

## Domain service governing terrarium micro-climate, specimen care (mist/feed),
## non-lethal dormancy, metamorphosis progression, and Warmth Lamp boosts.

const HYDRATION_DRAIN_PER_HOUR: float = 6.0
const SATIETY_DRAIN_PER_HOUR: float = 5.0
const OPTIMAL_CARE_STAT_MIN: float = 50.0
const MAX_CARE_STAT: float = 100.0
const SECONDS_PER_HOUR: float = 3600.0
const MIST_HYDRATION_GAIN: float = 35.0
const FEED_NUTRITION_GAIN: float = 40.0
const SPECIAL_DIET_COIN_COST: int = 35
const WARMTH_LAMP_REDUCTION_RATIO: float = 0.5
const MIN_WARMTH_BOOST_SEC: int = 30
const DEFAULT_TEMP_C: int = 25
const DEFAULT_HUMIDITY_PCT: int = 72
const MIN_TEMP_C: int = 16
const MAX_TEMP_C: int = 34
const MIN_HUMIDITY_PCT: int = 35
const MAX_HUMIDITY_PCT: int = 98


## Finds a mutable specimen dictionary by instanceId or returns an empty dictionary.
func find_insect_mut(state: Dictionary, instance_id: String) -> Dictionary:
	for inst_raw in state.get("insects", []):
		var inst: Dictionary = inst_raw as Dictionary
		if str(inst.get("instanceId", "")) == instance_id:
			return inst
	return {}


## Advances biological growth and stat drain across all active terrarium specimens.
func advance_time(
	state: Dictionary,
	raw_elapsed_sec: float,
	species_by_id: Dictionary,
	balance: Dictionary,
	on_evolved: Callable
) -> Dictionary:
	if raw_elapsed_sec <= 0.0:
		return {"changed": false, "evolved": 0, "dormantCount": 0}

	var max_offline: float = float(balance.get("MAX_OFFLINE_GROWTH_SEC", 28800.0))
	var clamped_sec: float = minf(raw_elapsed_sec, max_offline)
	var hours: float = clamped_sec / SECONDS_PER_HOUR
	var env: Dictionary = state.get("terrarium", {})
	var insects: Array = state.get("insects", [])

	var evolved_count: int = 0
	var dormant_count: int = 0

	for item_raw in insects:
		var inst: Dictionary = item_raw as Dictionary
		var stage: String = str(inst.get("lifecycleStage", "IMAGO"))
		if stage == "IMAGO" or stage == "ELDER":
			continue

		var sp_id: String = str(inst.get("speciesId", ""))
		var def: Dictionary = species_by_id.get(sp_id, {})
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

		var mult: float = compute_care_rate_multiplier(inst, def, env, balance)
		var next_prog: float = float(inst.get("stageProgressSec", 0.0)) + clamped_sec * mult
		evolved_count += _advance_specimen_stages(inst, def, next_prog, on_evolved)

	state["lastActiveEpochSec"] = int(state.get("lastActiveEpochSec", 0)) + int(round(clamped_sec))
	return {"changed": true, "evolved": evolved_count, "dormantCount": dormant_count}


## Restores hydration via mist spray and clears dormancy when needs are met.
func care_mist(state: Dictionary, instance_id: String) -> Dictionary:
	var inst: Dictionary = find_insect_mut(state, instance_id)
	if inst.is_empty():
		return {"ok": false, "message": "Spesimen tidak ditemukan."}
	var next_hyd: float = minf(MAX_CARE_STAT, float(inst.get("hydration", 0.0)) + MIST_HYDRATION_GAIN)
	inst["hydration"] = next_hyd
	inst["isDormant"] = next_hyd <= 0.0 or float(inst.get("satiety", 0.0)) <= 0.0
	return {"ok": true, "insect": inst, "message": "Embun disemprotkan: hidrasi %.0f%%." % next_hyd}


## Feeds standard food (free) or special diet food (costs coins and builds juvenile morph stacks).
func care_feed(state: Dictionary, instance_id: String, diet_morph_tag: String = "") -> Dictionary:
	var inst: Dictionary = find_insect_mut(state, instance_id)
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
	return {"ok": true, "insect": inst, "message": "Pakan diberikan: kenyang %.0f%%." % next_sat}


## Adjusts terrarium temperature and humidity clamped within safe conservatory limits.
func adjust_environment(state: Dictionary, delta_temp_c: int, delta_humidity_pct: int) -> Dictionary:
	var env: Dictionary = state.get("terrarium", {})
	env["tempC"] = clampi(int(env.get("tempC", DEFAULT_TEMP_C)) + delta_temp_c, MIN_TEMP_C, MAX_TEMP_C)
	env["humidityPct"] = clampi(
		int(env.get("humidityPct", DEFAULT_HUMIDITY_PCT)) + delta_humidity_pct,
		MIN_HUMIDITY_PCT,
		MAX_HUMIDITY_PCT
	)
	state["terrarium"] = env
	return env


## Applies an opt-in Warmth Lamp boost reducing remaining stage growth time by 50%.
func boost_warmth_lamp(
	state: Dictionary,
	instance_id: String,
	species_by_id: Dictionary,
	balance: Dictionary,
	on_evolved: Callable
) -> Dictionary:
	var inst: Dictionary = find_insect_mut(state, instance_id)
	if inst.is_empty():
		return {"ok": false, "message": "Spesimen tidak ditemukan."}
	var stage: String = str(inst.get("lifecycleStage", "IMAGO"))
	if stage == "IMAGO" or stage == "ELDER":
		return {"ok": false, "message": "Spesimen sudah dewasa; tidak memerlukan Warmth Lamp."}

	var cap: int = int(balance.get("AD_SKIP_DAILY_CAP", 6.0))
	var watched: int = int(state.get("adsWatchedToday", 0))
	if watched >= cap:
		return {"ok": false, "message": "Batas harian Warmth Lamp tercapai (%d/%d)." % [watched, cap]}

	var sp_id: String = str(inst.get("speciesId", ""))
	var def: Dictionary = species_by_id.get(sp_id, {})
	if def.is_empty():
		return {"ok": false, "message": "Spesies tidak ditemukan."}

	var dur: float = get_stage_duration_sec(stage, def)
	var prog: float = float(inst.get("stageProgressSec", 0.0))
	var boost_sec: int = maxi(MIN_WARMTH_BOOST_SEC, int(round(maxf(0.0, dur - prog) * WARMTH_LAMP_REDUCTION_RATIO)))

	_advance_specimen_stages(inst, def, prog + float(boost_sec), on_evolved)
	state["adsWatchedToday"] = watched + 1
	var remaining_quota: int = cap - (watched + 1)
	return {
		"ok": true,
		"insect": inst,
		"remainingToday": remaining_quota,
		"message": "Warmth Lamp aktif (-50%% fase): +%dd (%s, sisa kuota %d/%d)." % [
			boost_sec,
			str(inst.get("lifecycleStage", stage)),
			remaining_quota,
			cap,
		],
	}


## Computes environmental + care speed multiplier for specimen growth.
func compute_care_rate_multiplier(
	inst: Dictionary,
	def: Dictionary,
	env: Dictionary,
	balance: Dictionary
) -> float:
	var temp: float = float(env.get("tempC", DEFAULT_TEMP_C))
	var hum: float = float(env.get("humidityPct", DEFAULT_HUMIDITY_PCT))
	var optimal: bool = (
		temp >= float(def.get("idealTempMinC", 22))
		and temp <= float(def.get("idealTempMaxC", 28))
		and hum >= float(def.get("idealHumidityMinPct", 60))
		and hum <= float(def.get("idealHumidityMaxPct", 80))
	)
	var mult: float = 1.0 if optimal else float(balance.get("ENV_PENALTY_FACTOR", 0.60))
	if float(inst.get("hydration", 0.0)) >= OPTIMAL_CARE_STAT_MIN and float(inst.get("satiety", 0.0)) >= OPTIMAL_CARE_STAT_MIN:
		mult *= float(balance.get("CARE_SPEED_MULTIPLIER", 1.35))
	return mult


## Returns target duration in seconds for EGG, JUVENILE, or PUPA stage.
func get_stage_duration_sec(stage: String, def: Dictionary) -> float:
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


## Resolves the next developmental stage according to Holometabola vs Hemimetabola metamorphosis.
func get_next_stage(current: String, metamorphosis_type: String) -> String:
	if current == "EGG":
		return "JUVENILE"
	if current == "JUVENILE":
		return "PUPA" if metamorphosis_type == "HOLOMETABOLA" else "IMAGO"
	if current == "PUPA":
		return "IMAGO"
	return current


func _advance_specimen_stages(
	inst: Dictionary,
	def: Dictionary,
	total_progress: float,
	on_evolved: Callable
) -> int:
	var stage: String = str(inst.get("lifecycleStage", "IMAGO"))
	var sp_id: String = str(inst.get("speciesId", ""))
	var inst_id: String = str(inst.get("instanceId", ""))
	var meta: String = str(def.get("metamorphosis", "HOLOMETABOLA"))
	var remaining: float = total_progress
	var evolved_count: int = 0

	while stage == "EGG" or stage == "JUVENILE" or stage == "PUPA":
		var dur: float = get_stage_duration_sec(stage, def)
		if dur <= 0.0 or remaining >= dur:
			remaining -= maxf(0.0, dur)
			var prev_stage := stage
			stage = get_next_stage(stage, meta)
			if stage != prev_stage:
				evolved_count += 1
				if on_evolved.is_valid():
					on_evolved.call(inst_id, sp_id, stage)
		else:
			break

	inst["lifecycleStage"] = stage
	inst["stageProgressSec"] = 0 if stage == "IMAGO" else int(round(remaining))
	inst["isDormant"] = false
	return evolved_count
