extends RefCounted

## Domain service governing Act I-IV narrative orders, Tuan Darmawan's moral dilemma,
## regular tag-based commissions, and sales pricing evaluation.

const RARITY_ORDER := ["COMMON", "UNCOMMON", "RARE", "EPIC", "MYTHIC"]
const RARITY_PRICE_MULTIPLIER := {
	"COMMON": 1.0,
	"UNCOMMON": 1.6,
	"RARE": 3.0,
	"EPIC": 6.5,
	"MYTHIC": 15.0,
}
const BASE_MATCH_MULT: float = 1.0
const TAG_MATCH_MULT: float = 1.25
const EXACT_MATCH_MULT: float = 1.6
const DARMAWAN_COIN_MULT: float = 4.0
const DARMAWAN_GEM_REWARD: int = 5
const DARMAWAN_ALIGNMENT_PENALTY: int = 15
const DARMAWAN_REJECT_BIOME_DELTA: int = 10
const DARMAWAN_REJECT_MIRA_TRUST_BONUS: int = 2
const DARMAWAN_ACCEPT_BIOME_DELTA: int = -5
const MIN_BIOME_VITALITY: int = 0
const MAX_BIOME_VITALITY: int = 100
const CLIMAX_ALIGNMENT_BONUS: int = 10
const CONSERVATION_ALIGNMENT_BONUS: int = 5
const PURITY_DIVISOR: float = 200.0
const DEFAULT_CAPACITY_SLOTS: int = 4
const MAX_REGULAR_ORDERS: int = 2
const UNCOMMON_ORDER_ROLL_CUTOFF: float = 0.65
const REGULAR_CUSTOMER_NAMES := [
	"Rani (Warga Lembah)",
	"Pak Adi (Guru SD)",
	"Dina (Kolektor Daun)",
	"Tono (Penjaga Kebun)",
]
const REGULAR_ORDER_TAGS := [
	"POLLINATOR",
	"DECOMPOSER",
	"PREDATOR",
	"CAMOUFLAGE",
	"BIOLUMINESCENT",
	"FOLIAGE",
]


## Returns the currently unlocked story chapter matching day and completion state.
func get_active_story_chapter(state: Dictionary, story_script: Dictionary) -> Dictionary:
	var progress: Dictionary = state.get("storyProgress", {})
	var cur_day: int = int(progress.get("currentDay", 1))
	var completed: Array = progress.get("completedChapterIds", [])
	for ch_raw in story_script.get("chapters", []):
		var ch: Dictionary = ch_raw as Dictionary
		var ch_id: String = str(ch.get("chapterId", ""))
		if not completed.has(ch_id) and cur_day >= int(ch.get("dayRequired", 1)):
			return ch
	return {}


## Returns Tuan Darmawan's dilemma descriptor if unlocked and unresolved.
func get_active_darmawan_dilemma(state: Dictionary, story_script: Dictionary) -> Dictionary:
	var progress: Dictionary = state.get("storyProgress", {})
	if bool(progress.get("darmawanUnlocked", false)) and progress.get("darmawanResolvedChoice", null) == null:
		return story_script.get("darmawanDilemma", {})
	return {}


## Ensures regular customer commissions are populated up to MAX_REGULAR_ORDERS.
func ensure_regular_orders(state: Dictionary) -> Dictionary:
	var existing: Array = state.get("regularOrders", [])
	if existing.size() >= MAX_REGULAR_ORDERS:
		return {"changed": false, "orders": existing}

	while existing.size() < MAX_REGULAR_ORDERS:
		var cust: String = REGULAR_CUSTOMER_NAMES[randi() % REGULAR_CUSTOMER_NAMES.size()]
		var tag: String = REGULAR_ORDER_TAGS[randi() % REGULAR_ORDER_TAGS.size()]
		var min_rarity: String = "UNCOMMON" if randf() > UNCOMMON_ORDER_ROLL_CUTOFF else "COMMON"
		existing.append({
			"orderId": "reg-%d-%d" % [int(Time.get_unix_time_from_system()), randi() % 99999],
			"customerName": cust,
			"isNarrativeVip": false,
			"isDarmawanOffer": false,
			"requiredTags": [tag],
			"minRarity": min_rarity,
			"exactSpeciesId": null,
		})
	state["regularOrders"] = existing
	return {"changed": true, "orders": existing}


## Validates specimen eligibility against an order and calculates coin/gem/alignment payouts.
func evaluate_order_sale(order: Dictionary, inst: Dictionary, def: Dictionary) -> Dictionary:
	var stage: String = str(inst.get("lifecycleStage", ""))
	if stage != "IMAGO" and stage != "ELDER":
		return {"isEligible": false, "rejectionReason": "Hanya serangga fase dewasa (IMAGO) yang dapat dijual."}

	var r_inst: int = RARITY_ORDER.find(str(inst.get("rarity", "COMMON")))
	var min_r_str: String = str(order.get("minRarity", "COMMON"))
	if r_inst < RARITY_ORDER.find(min_r_str):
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

	var coins_earned: int = int(round(
		float(def.get("basePriceCoins", 180)) * rarity_mult * float(inst.get("sizeFactor", 1.0)) * purity_mult * match_mult
	))
	return {
		"isEligible": true,
		"rejectionReason": "",
		"coinsEarned": coins_earned,
		"amberGemsEarned": gems,
		"conservationAlignmentDelta": align_delta,
	}


## Fulfills an active story order, Tuan Darmawan offer, or regular customer commission.
func fulfill_order(
	state: Dictionary,
	story_script: Dictionary,
	species_by_id: Dictionary,
	order_id: String,
	instance_id: String
) -> Dictionary:
	var insects: Array = state.get("insects", [])
	var found_idx: int = _find_insect_index(insects, instance_id)
	if found_idx == -1:
		return {"ok": false, "message": "Spesimen %s tidak ditemukan." % instance_id}

	var inst: Dictionary = insects[found_idx] as Dictionary
	var sp_id: String = str(inst.get("speciesId", ""))
	var def: Dictionary = species_by_id.get(sp_id, {})
	if def.is_empty():
		return {"ok": false, "message": "Definisi spesies %s tidak ditemukan." % sp_id}

	var ch: Dictionary = get_active_story_chapter(state, story_script)
	if not ch.is_empty() and str(ch.get("order", {}).get("orderId", "")) == order_id:
		return _settle_chapter_order(state, insects, found_idx, inst, def, ch)

	var dilemma: Dictionary = get_active_darmawan_dilemma(state, story_script)
	if not dilemma.is_empty() and str(dilemma.get("eventId", "")) == order_id:
		return _settle_darmawan_order(state, insects, found_idx, inst, def, dilemma)

	return _settle_regular_order(state, insects, found_idx, inst, def, order_id)


## Rejects Tuan Darmawan's buyout offer to earn conservation alignment and unlock the True Ending path.
func reject_darmawan_offer(state: Dictionary, story_script: Dictionary) -> Dictionary:
	var dilemma: Dictionary = get_active_darmawan_dilemma(state, story_script)
	if dilemma.is_empty():
		return {"ok": false, "message": "Tawaran Tuan Darmawan belum aktif atau sudah diselesaikan."}

	var progress: Dictionary = state.get("storyProgress", {})
	var bonus: int = int(dilemma.get("rejectAlignmentBonus", 15))
	state["conservationAlignment"] = int(state.get("conservationAlignment", 10)) + bonus
	progress["darmawanResolvedChoice"] = "REJECTED"
	var trust: Dictionary = progress.get("npcTrust", {})
	trust["NPC_mira"] = int(trust.get("NPC_mira", 0)) + DARMAWAN_REJECT_MIRA_TRUST_BONUS
	progress["npcTrust"] = trust
	state["storyProgress"] = progress
	_shift_all_biomes(state, DARMAWAN_REJECT_BIOME_DELTA)

	return {
		"ok": true,
		"conservationAlignment": state["conservationAlignment"],
		"message": "Kamu menolak Tuan Darmawan! (+%d Konservasi, seluruh bioma +%d%%, Trust Dr. Mira +%d — jalur True Ending terbuka.)" % [bonus, DARMAWAN_REJECT_BIOME_DELTA, DARMAWAN_REJECT_MIRA_TRUST_BONUS],
	}


func _find_insect_index(insects: Array, instance_id: String) -> int:
	for i in range(insects.size()):
		if str((insects[i] as Dictionary).get("instanceId", "")) == instance_id:
			return i
	return -1


func _settle_chapter_order(
	state: Dictionary,
	insects: Array,
	found_idx: int,
	inst: Dictionary,
	def: Dictionary,
	ch: Dictionary
) -> Dictionary:
	var eval_ch: Dictionary = evaluate_order_sale(ch.get("order", {}), inst, def)
	if not bool(eval_ch.get("isEligible", false)):
		return {"ok": false, "message": str(eval_ch.get("rejectionReason", "Spesimen belum sesuai pesanan cerita."))}

	var total_coins: int = int(eval_ch.get("coinsEarned", 0)) + int(ch.get("rewardBonusCoins", 0))
	var env: Dictionary = state.get("terrarium", {})
	env["capacitySlots"] = int(env.get("capacitySlots", DEFAULT_CAPACITY_SLOTS)) + int(ch.get("terrariumSlotUpgrade", 0))
	state["terrarium"] = env

	var diet_unlock: String = str(ch.get("rewardDietTag", ""))
	if not diet_unlock.is_empty():
		var unlocked_diets: Array = state.get("unlockedDiets", [])
		if not unlocked_diets.has(diet_unlock):
			unlocked_diets.append(diet_unlock)
			state["unlockedDiets"] = unlocked_diets

	var progress: Dictionary = state.get("storyProgress", {})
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
	var diary_id: String = str(ch.get("rewardDiaryId", ""))
	if not diary_id.is_empty():
		var unlocked_diaries: Array = progress.get("unlockedDiaryIds", [])
		if not unlocked_diaries.has(diary_id):
			unlocked_diaries.append(diary_id)
			progress["unlockedDiaryIds"] = unlocked_diaries
	var is_climax: bool = bool(ch.get("triggersEpilogue", false))
	if is_climax:
		progress["epilogueUnlocked"] = true
		if progress.get("darmawanResolvedChoice", null) == null:
			progress["darmawanResolvedChoice"] = "REJECTED"
	state["storyProgress"] = progress

	state["coins"] = int(state.get("coins", 0)) + total_coins
	state["amberGems"] = int(state.get("amberGems", 0)) + int(eval_ch.get("amberGemsEarned", 0))
	var climax_bonus: int = CLIMAX_ALIGNMENT_BONUS if is_climax else 0
	state["conservationAlignment"] = int(state.get("conservationAlignment", 10)) + int(eval_ch.get("conservationAlignmentDelta", 0)) + climax_bonus
	insects.remove_at(found_idx)
	state["insects"] = insects
	return {"ok": true, "coinsEarned": total_coins, "message": "%s (+%d Koin)" % [str(ch.get("dialogueComplete", "Pesanan selesai!")), total_coins]}


func _settle_darmawan_order(
	state: Dictionary,
	insects: Array,
	found_idx: int,
	inst: Dictionary,
	def: Dictionary,
	dilemma: Dictionary
) -> Dictionary:
	var darmawan_order := {
		"orderId": str(dilemma.get("eventId", "")),
		"customerName": str(dilemma.get("speakerName", "Tuan Darmawan")),
		"isNarrativeVip": true,
		"isDarmawanOffer": true,
		"requiredTags": [],
		"minRarity": "RARE",
		"exactSpeciesId": null,
	}
	var eval_d: Dictionary = evaluate_order_sale(darmawan_order, inst, def)
	if not bool(eval_d.get("isEligible", false)):
		return {"ok": false, "message": str(eval_d.get("rejectionReason", "Tuan Darmawan hanya menerima spesimen Rare+."))}

	var earned_c: int = int(eval_d.get("coinsEarned", 0))
	var earned_g: int = int(eval_d.get("amberGemsEarned", 0))
	var progress: Dictionary = state.get("storyProgress", {})
	progress["darmawanResolvedChoice"] = "ACCEPTED"
	var trust: Dictionary = progress.get("npcTrust", {})
	trust["NPC_mira"] = maxi(0, int(trust.get("NPC_mira", 0)) - 1)
	progress["npcTrust"] = trust
	state["storyProgress"] = progress
	_shift_all_biomes(state, DARMAWAN_ACCEPT_BIOME_DELTA)
	state["coins"] = int(state.get("coins", 0)) + earned_c
	state["amberGems"] = int(state.get("amberGems", 0)) + earned_g
	state["conservationAlignment"] = int(state.get("conservationAlignment", 10)) + int(eval_d.get("conservationAlignmentDelta", 0))
	insects.remove_at(found_idx)
	state["insects"] = insects
	return {
		"ok": true,
		"coinsEarned": earned_c,
		"amberGemsEarned": earned_g,
		"message": "Tuan Darmawan membeli spesimenmu (+%d Koin, +%d Permata Amber), namun reputasi konservasi & vitalitas bioma menurun." % [earned_c, earned_g],
	}


func _shift_all_biomes(state: Dictionary, delta: int) -> void:
	var biomes: Dictionary = state.get("biomeVitality", {})
	for key in biomes.keys():
		biomes[key] = clampi(int(biomes.get(key, 50)) + delta, MIN_BIOME_VITALITY, MAX_BIOME_VITALITY)
	state["biomeVitality"] = biomes


func _settle_regular_order(
	state: Dictionary,
	insects: Array,
	found_idx: int,
	inst: Dictionary,
	def: Dictionary,
	order_id: String
) -> Dictionary:
	var regular_orders: Array = ensure_regular_orders(state).get("orders", [])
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
	ensure_regular_orders(state)
	return {"ok": true, "coinsEarned": earned_reg, "message": "Terjual ke %s seharga %d Koin!" % [str(reg_order.get("customerName", "Pelanggan")), earned_reg]}
