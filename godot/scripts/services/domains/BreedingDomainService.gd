extends RefCounted

## Domain service handling genetic breeding eligibility, rarity upgrade odds,
## pity hard caps, diet-influenced color morph resolution, and offspring creation.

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
const DEFAULT_TEMP_C: int = 25
const DEFAULT_HUMIDITY_PCT: int = 72
const DEFAULT_CAPACITY_SLOTS: int = 4
const RARITY_ORDER := ["COMMON", "UNCOMMON", "RARE", "EPIC", "MYTHIC"]


## Validates whether two specimens can mate (same species, distinct IDs, adult IMAGO, active, breeds remaining).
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


## Calculates genetic upgrade probability, diet morph prediction, and pity progress for a pair.
func preview_breeding_odds(
	parent_a: Dictionary,
	parent_b: Dictionary,
	state: Dictionary,
	species_by_id: Dictionary,
	balance: Dictionary
) -> Dictionary:
	if not can_breed(parent_a, parent_b):
		return {
			"eligible": false,
			"reason": "Pilih 2 induk berbeda dari spesies sama, fase IMAGO, aktif (tidak dorman), & sisa breed > 0.",
		}

	var sp_id: String = str(parent_a.get("speciesId", ""))
	var def: Dictionary = species_by_id.get(sp_id, {})
	var env: Dictionary = state.get("terrarium", {})
	var base_idx: int = _compute_base_rarity_idx(parent_a, parent_b)
	var avg_purity: float = float(int(parent_a.get("purityScore", 70)) + int(parent_b.get("purityScore", 70))) / 2.0
	var ideal_env: bool = _is_ideal_env(def, env)
	var upgrade_chance: float = _compute_upgrade_chance(avg_purity, ideal_env, balance)

	var combined_diets: Dictionary = _combine_diet_stacks(parent_a, parent_b)
	var min_stacks: int = int(balance.get("DIET_MORPH_MIN_STACKS", 3.0))
	var pity: Dictionary = state.get("pityCounters", {"rareFailures": 0, "epicFailures": 0, "mythicFailures": 0})

	return {
		"eligible": true,
		"speciesId": sp_id,
		"baseRarity": RARITY_ORDER[base_idx],
		"upgradeChancePct": int(round(upgrade_chance * 100.0)),
		"avgPurity": int(round(avg_purity)),
		"isIdealEnv": ideal_env,
		"combinedDietStacks": combined_diets,
		"dominantDietTag": _find_dominant_diet_tag(combined_diets, min_stacks),
		"dietMinStacks": min_stacks,
		"pity": pity,
		"rareThresh": int(balance.get("PITY_THRESHOLD_RARE", 8.0)),
		"epicThresh": int(balance.get("PITY_THRESHOLD_EPIC", 18.0)),
		"mythicThresh": int(balance.get("PITY_THRESHOLD_MYTHIC", 40.0)),
		"mythicHardCap": int(balance.get("PITY_HARD_CAP_MYTHIC", 50.0)),
	}


## Executes genetic breeding between two parents, resolving rarity pity and creating a new EGG.
func breed_pair(
	parent_a: Dictionary,
	parent_b: Dictionary,
	state: Dictionary,
	species_by_id: Dictionary,
	balance: Dictionary,
	forced_rolls: Dictionary = {}
) -> Dictionary:
	var env: Dictionary = state.get("terrarium", {})
	var cap: int = int(env.get("capacitySlots", DEFAULT_CAPACITY_SLOTS))
	var owned: Array = state.get("insects", [])
	if owned.size() >= cap:
		return {"ok": false, "message": "Terarium penuh (%d/%d slot). Jual ke Konter atau lepas liarkan dulu." % [owned.size(), cap]}
	if not can_breed(parent_a, parent_b):
		return {"ok": false, "message": "Induk tidak memenuhi syarat kawin (harus spesies sama, Imago, aktif, & sisa breed > 0)."}

	var sp_id: String = str(parent_a.get("speciesId", ""))
	var def: Dictionary = species_by_id.get(sp_id, {})
	if def.is_empty():
		return {"ok": false, "message": "Definisi spesies tidak ditemukan."}

	var base_idx: int = _compute_base_rarity_idx(parent_a, parent_b)
	var avg_purity: float = float(int(parent_a.get("purityScore", 70)) + int(parent_b.get("purityScore", 70))) / 2.0
	var upgrade_chance: float = _compute_upgrade_chance(avg_purity, _is_ideal_env(def, env), balance)
	var resolved_idx: int = _resolve_rarity_with_pity(state, base_idx, upgrade_chance, balance, forced_rolls)
	var resolved_rarity: String = RARITY_ORDER[resolved_idx]

	parent_a["breedCountRemaining"] = maxi(0, int(parent_a.get("breedCountRemaining", 1)) - 1)
	parent_b["breedCountRemaining"] = maxi(0, int(parent_b.get("breedCountRemaining", 1)) - 1)

	var offspring := _create_offspring(sp_id, def, parent_a, parent_b, resolved_rarity, avg_purity, balance, forced_rolls)
	owned.append(offspring)
	state["insects"] = owned

	var discovered: Array = state.get("discoveredSpecies", [])
	if not discovered.has(sp_id):
		discovered.append(sp_id)
		state["discoveredSpecies"] = discovered

	var is_trophy: bool = float(offspring.get("sizeFactor", 1.0)) >= float(balance.get("TROPHY_SIZE_THRESHOLD", 1.2))
	return {
		"ok": true,
		"offspring": offspring,
		"isTrophySize": is_trophy,
		"pityCounters": state["pityCounters"],
		"message": "Telur Gen-%d tercipta: %s [%s · %s]%s!" % [
			int(offspring["generation"]),
			str(def.get("commonName", sp_id)),
			resolved_rarity,
			str(offspring["morphId"]),
			" (Ukuran Trofi!)" if is_trophy else "",
		],
	}


func _compute_base_rarity_idx(parent_a: Dictionary, parent_b: Dictionary) -> int:
	var idx_a: int = maxi(0, RARITY_ORDER.find(str(parent_a.get("rarity", "COMMON"))))
	var idx_b: int = maxi(0, RARITY_ORDER.find(str(parent_b.get("rarity", "COMMON"))))
	return mini(RARITY_ORDER.size() - 1, int(round(float(idx_a + idx_b) / 2.0)))


func _compute_upgrade_chance(avg_purity: float, ideal_env: bool, balance: Dictionary) -> float:
	var chance: float = BASE_UPGRADE_CHANCE
	if avg_purity >= float(balance.get("PURITY_HIGH_THRESHOLD", 75.0)):
		chance += HIGH_PURITY_UPGRADE_BONUS
	if ideal_env:
		chance += IDEAL_ENV_UPGRADE_BONUS
	return chance


func _resolve_rarity_with_pity(
	state: Dictionary,
	base_idx: int,
	upgrade_chance: float,
	balance: Dictionary,
	forced_rolls: Dictionary
) -> int:
	var pity: Dictionary = state.get("pityCounters", {"rareFailures": 0, "epicFailures": 0, "mythicFailures": 0})
	var rare_fail: int = int(pity.get("rareFailures", 0))
	var epic_fail: int = int(pity.get("epicFailures", 0))
	var next_mythic: int = int(pity.get("mythicFailures", 0)) + 1

	var thresh_rare: int = int(balance.get("PITY_THRESHOLD_RARE", 8.0))
	var thresh_epic: int = int(balance.get("PITY_THRESHOLD_EPIC", 18.0))
	var thresh_mythic: int = int(balance.get("PITY_THRESHOLD_MYTHIC", 40.0))
	var hard_cap_mythic: int = int(balance.get("PITY_HARD_CAP_MYTHIC", 50.0))

	var mythic_pity_chance: float = 0.0
	if next_mythic >= hard_cap_mythic:
		mythic_pity_chance = 1.0
	elif next_mythic >= thresh_mythic:
		var ramp_span: int = maxi(1, hard_cap_mythic - thresh_mythic + 1)
		mythic_pity_chance = float(next_mythic - thresh_mythic + 1) / float(ramp_span)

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

	state["pityCounters"] = {
		"rareFailures": 0 if resolved_idx >= 2 else rare_fail + 1,
		"epicFailures": 0 if resolved_idx >= 3 else epic_fail + 1,
		"mythicFailures": 0 if resolved_idx >= 4 else next_mythic,
	}
	return resolved_idx


func _create_offspring(
	sp_id: String,
	def: Dictionary,
	parent_a: Dictionary,
	parent_b: Dictionary,
	resolved_rarity: String,
	avg_purity: float,
	balance: Dictionary,
	forced_rolls: Dictionary
) -> Dictionary:
	var purity_roll: float = float(forced_rolls.get("purity", randf()))
	var next_purity: int = clampi(int(round(avg_purity + (purity_roll - 0.5) * float(PURITY_JITTER_SPAN))), MIN_PURITY, MAX_PURITY)
	var size_roll: float = float(forced_rolls.get("size", randf()))
	var size_factor: float = snappedf(MIN_SIZE_FACTOR + size_roll * SIZE_FACTOR_SPAN, 0.01)
	var generation: int = maxi(int(parent_a.get("generation", 1)), int(parent_b.get("generation", 1))) + 1
	var morph_id: String = _resolve_morph_id(resolved_rarity, parent_a, parent_b, def, balance)

	return {
		"instanceId": "gen%d-%s-%d-%d" % [generation, sp_id.to_lower(), int(Time.get_unix_time_from_system()), randi() % 9999],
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
		"isWildCaught": false,
	}


func _combine_diet_stacks(parent_a: Dictionary, parent_b: Dictionary) -> Dictionary:
	var combined: Dictionary = {}
	for src_raw in [parent_a.get("dietMorphAccumulation", {}), parent_b.get("dietMorphAccumulation", {})]:
		var src: Dictionary = src_raw as Dictionary
		for tag_key in src.keys():
			var t: String = str(tag_key)
			combined[t] = int(combined.get(t, 0)) + int(src[tag_key])
	return combined


func _find_dominant_diet_tag(combined_diets: Dictionary, min_stacks: int) -> String:
	var best_tag: String = ""
	var best_cnt: int = 0
	for t_key in combined_diets.keys():
		var cnt: int = int(combined_diets[t_key])
		if cnt >= min_stacks and cnt > best_cnt:
			best_cnt = cnt
			best_tag = str(t_key)
	return best_tag


func _resolve_morph_id(
	rarity: String,
	parent_a: Dictionary,
	parent_b: Dictionary,
	def: Dictionary,
	balance: Dictionary
) -> String:
	var spec_label: String = "%s_DEFAULT" % rarity
	for m_raw in def.get("morphs", []):
		var m: Dictionary = m_raw as Dictionary
		if str(m.get("rarity", "")) == rarity:
			spec_label = str(m.get("label", spec_label))
			break
	if rarity == "COMMON" or rarity == "UNCOMMON":
		return spec_label

	var min_stacks: int = int(balance.get("DIET_MORPH_MIN_STACKS", 3.0))
	var dominant: String = _find_dominant_diet_tag(_combine_diet_stacks(parent_a, parent_b), min_stacks)
	return spec_label if dominant.is_empty() else dominant


func _is_ideal_env(def: Dictionary, env: Dictionary) -> bool:
	var temp: float = float(env.get("tempC", DEFAULT_TEMP_C))
	var hum: float = float(env.get("humidityPct", DEFAULT_HUMIDITY_PCT))
	return (
		temp >= float(def.get("idealTempMinC", 22))
		and temp <= float(def.get("idealTempMaxC", 28))
		and hum >= float(def.get("idealHumidityMinPct", 60))
		and hum <= float(def.get("idealHumidityMaxPct", 80))
	)
