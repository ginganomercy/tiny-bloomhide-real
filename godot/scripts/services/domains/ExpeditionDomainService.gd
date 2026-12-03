extends RefCounted

## Domain service handling biome vitality tiers, weighted encounter previews,
## wild specimen captures, and adult conservation releases.

const EXPEDITION_BAIT_COST: int = 40
const DEFAULT_CAPACITY_SLOTS: int = 4
const DEFAULT_BIOME_VITALITY: int = 50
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
	"MYTHIC": 20,
}


## Returns rarity drop weights and ecological status label for a biome vitality score.
func get_vitality_drop_info(vitality_score: int) -> Dictionary:
	if vitality_score <= DEPLETED_MAX:
		return {
			"tier": "DEPLETED",
			"label": "Tertekan (0–29%)",
			"weights": {"COMMON": 82.0, "UNCOMMON": 15.0, "RARE": 3.0, "EPIC": 0.0, "MYTHIC": 0.0},
		}
	if vitality_score <= RECOVERING_MAX:
		return {
			"tier": "RECOVERING",
			"label": "Pulih (30–69%)",
			"weights": {"COMMON": 62.0, "UNCOMMON": 24.0, "RARE": 11.0, "EPIC": 2.8, "MYTHIC": 0.2},
		}
	return {
		"tier": "FLOURISHING",
		"label": "Lestari (70–100%)",
		"weights": {"COMMON": 45.0, "UNCOMMON": 28.0, "RARE": 18.0, "EPIC": 7.5, "MYTHIC": 1.5},
	}


## Previews a field expedition encounter with circadian weighting and quiz clue options.
func preview_expedition_encounter(
	state: Dictionary,
	species_list: Array,
	balance: Dictionary,
	biome_id: String,
	preferred_tag: String,
	time_of_day: String
) -> Dictionary:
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

	var cur_vit: int = int(state.get("biomeVitality", {}).get(biome_id, DEFAULT_BIOME_VITALITY))
	var restored_thresh: int = int(balance.get("VITALITY_THRESHOLD_RESTORED", 80.0))
	var weighted: Array = _build_weighted_pool(candidates, cur_vit, restored_thresh, preferred_tag, time_of_day)
	var chosen: Dictionary = weighted[randi() % weighted.size()] as Dictionary
	var sp_id: String = str(chosen.get("id", ""))

	return {
		"ok": true,
		"biomeId": biome_id,
		"speciesId": sp_id,
		"speciesDef": chosen,
		"clueText": _build_clue_text(chosen),
		"clueOptions": _build_clue_options(chosen, species_list),
		"currentVitality": cur_vit,
	}


## Commits a captured wild specimen to terrarium storage and adjusts biome vitality.
func commit_expedition_capture(
	state: Dictionary,
	def: Dictionary,
	balance: Dictionary,
	biome_id: String,
	species_id: String,
	clue_correct: bool,
	sweet_spot_hit: bool
) -> Dictionary:
	var env: Dictionary = state.get("terrarium", {})
	var cap: int = int(env.get("capacitySlots", DEFAULT_CAPACITY_SLOTS))
	var owned: Array = state.get("insects", [])
	if owned.size() >= cap:
		return {"ok": false, "message": "Terarium penuh (%d/%d)." % [owned.size(), cap]}
	var cur_coins: int = int(state.get("coins", 0))
	if cur_coins < EXPEDITION_BAIT_COST:
		return {"ok": false, "message": "Koin tidak cukup (%d Koin)." % EXPEDITION_BAIT_COST}
	if def.is_empty():
		return {"ok": false, "message": "Spesies %s tidak ditemukan." % species_id}

	var vit_map: Dictionary = state.get("biomeVitality", {})
	var cur_vit: int = int(vit_map.get(biome_id, DEFAULT_BIOME_VITALITY))
	var rolled_rarity: String = _roll_wild_rarity(cur_vit)
	var purity: int = _compute_wild_purity(clue_correct, sweet_spot_hit)
	var new_specimen := _create_wild_specimen(species_id, biome_id, def, rolled_rarity, purity)

	var cap_cost: int = int(balance.get("VITALITY_CAPTURE_COST", 2.0))
	var vit_min: int = int(balance.get("VITALITY_MIN", 0.0))
	var next_vit: int = maxi(vit_min, cur_vit - cap_cost)
	vit_map[biome_id] = next_vit
	state["biomeVitality"] = vit_map
	state["coins"] = cur_coins - EXPEDITION_BAIT_COST
	owned.append(new_specimen)
	state["insects"] = owned
	_mark_species_discovered(state, species_id)

	return {
		"ok": true,
		"specimen": new_specimen,
		"nextVitality": next_vit,
		"message": "Berhasil mengamati & menangkap %s [%s] (Purity %d)! Vitality %s kini %d%%." % [
			str(def.get("commonName", species_id)), rolled_rarity, purity, biome_id, next_vit
		],
	}


## Releases an adult IMAGO/ELDER back to its native biome, restoring ecological vitality.
func release_to_wild(
	state: Dictionary,
	species_by_id: Dictionary,
	balance: Dictionary,
	instance_id: String
) -> Dictionary:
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
	var def: Dictionary = species_by_id.get(sp_id, {})
	var biome_id: String = str(def.get("biomeId", "SUNLIT_MEADOW"))
	var gain: int = int(VITALITY_GAIN_BY_RARITY.get(str(target.get("rarity", "COMMON")), 2))
	var vit_max: int = int(balance.get("VITALITY_MAX", 100.0))
	var restored_thresh: int = int(balance.get("VITALITY_THRESHOLD_RESTORED", 80.0))

	var vit_map: Dictionary = state.get("biomeVitality", {})
	var next_vit: int = mini(vit_max, int(vit_map.get(biome_id, DEFAULT_BIOME_VITALITY)) + gain)
	vit_map[biome_id] = next_vit
	state["biomeVitality"] = vit_map
	state["conservationAlignment"] = int(state.get("conservationAlignment", 10)) + RELEASE_ALIGNMENT_BONUS
	insects.remove_at(found_idx)
	state["insects"] = insects

	var common_name: String = str(def.get("commonName", sp_id))
	var msg: String = "%s dilepasliarkan! Vitality %s pulih ke %d%% (+%d%%)." % [common_name, biome_id, next_vit, gain]
	if next_vit >= restored_thresh:
		msg = "%s dilepasliarkan! Bioma %s LESTARI (%d%%) — Spesies Indikator terbuka penuh!" % [common_name, biome_id, next_vit]

	return {
		"ok": true,
		"biomeId": biome_id,
		"nextVitality": next_vit,
		"isBiomeRestored": next_vit >= restored_thresh,
		"message": msg,
	}


func _build_weighted_pool(
	candidates: Array,
	cur_vit: int,
	restored_thresh: int,
	preferred_tag: String,
	time_of_day: String
) -> Array:
	var has_nocturnal_pool := false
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
		if not (is_ind and cur_vit < restored_thresh and candidates.size() > 1 and not (time_of_day == "NIGHT" and tags.has("NOCTURNAL"))):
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
	return candidates.duplicate() if weighted.is_empty() else weighted


func _build_clue_text(chosen: Dictionary) -> String:
	var edu: Dictionary = chosen.get("education", {})
	var quiz_arr: Array = edu.get("fieldQuiz", [])
	var clue_text: String = str(edu.get("ecologicalRoleSummary", "Amati ciri tubuh serangga ini di habitat aslinya."))
	if quiz_arr.size() > 0:
		return "%s\nPetunjuk Lapangan: %s" % [clue_text, str(edu.get("funFact", ""))]
	return clue_text


func _build_clue_options(chosen: Dictionary, species_list: Array) -> Array:
	var sp_id: String = str(chosen.get("id", ""))
	var distractors: Array = []
	for other_raw in species_list:
		var other: Dictionary = other_raw as Dictionary
		if str(other.get("id", "")) != sp_id:
			distractors.append(other)
	distractors.shuffle()

	var options: Array = [
		{"speciesId": sp_id, "label": "%s (%s)" % [str(chosen.get("commonName", sp_id)), str(chosen.get("scientificName", ""))]}
	]
	for d_i in range(mini(2, distractors.size())):
		var d_sp: Dictionary = distractors[d_i] as Dictionary
		options.append({
			"speciesId": str(d_sp.get("id", "")),
			"label": "%s (%s)" % [str(d_sp.get("commonName", "")), str(d_sp.get("scientificName", ""))],
		})
	options.shuffle()
	return options


func _roll_wild_rarity(vitality_score: int) -> String:
	var table: Dictionary = get_vitality_drop_info(vitality_score).get("weights", {})
	var roll: float = randf() * 100.0
	var acc: float = 0.0
	for tier in RARITY_ORDER:
		acc += float(table.get(tier, 0.0))
		if roll <= acc:
			return tier
	return "COMMON"


func _compute_wild_purity(clue_correct: bool, sweet_spot_hit: bool) -> int:
	var purity: int = WILD_PURITY_BASE + randi_range(0, WILD_PURITY_SPAN)
	if clue_correct:
		purity = mini(100, purity + CLUE_ACCURACY_PURITY_BONUS)
	if sweet_spot_hit:
		purity = mini(100, purity + NET_TIMING_PURITY_BONUS)
	return purity


func _create_wild_specimen(species_id: String, biome_id: String, def: Dictionary, rarity: String, purity: int) -> Dictionary:
	var morph_label: String = rarity
	for m_raw in def.get("morphs", []):
		var m: Dictionary = m_raw as Dictionary
		if str(m.get("rarity", "")) == rarity:
			morph_label = str(m.get("label", rarity))
			break
	return {
		"instanceId": "wild-%s-%d-%d" % [species_id.to_lower(), int(Time.get_unix_time_from_system()), randi() % 9999],
		"speciesId": species_id,
		"rarity": rarity,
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
		"isWildCaught": true,
	}


func _mark_species_discovered(state: Dictionary, species_id: String) -> void:
	var discovered: Array = state.get("discoveredSpecies", [])
	if not discovered.has(species_id):
		discovered.append(species_id)
		state["discoveredSpecies"] = discovered
