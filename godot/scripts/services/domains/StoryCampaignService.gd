extends RefCounted

## Domain service managing multi-act campaign progression (Prologue -> Acts I-IV -> Epilogue),
## grandfather Ardi's collectible diary pages, branching NPC dialogue choices, and v1->v2 migration.

const DEFAULT_FIRST_DIARY_ID: String = "DIARY_PAGE_1"


## Ensures legacy v1 storyProgress saves carry all v2 campaign fields without losing progress.
func ensure_story_progress_v2(state: Dictionary) -> Dictionary:
	var progress: Dictionary = state.get("storyProgress", {})
	if not progress.has("currentDay"):
		progress["currentDay"] = 1
	if not progress.has("completedChapterIds"):
		progress["completedChapterIds"] = []
	if not progress.has("npcTrust"):
		progress["npcTrust"] = {}
	if not progress.has("darmawanResolvedChoice"):
		progress["darmawanResolvedChoice"] = null
	if not progress.has("darmawanUnlocked"):
		progress["darmawanUnlocked"] = false
	if not progress.has("prologueCompleted"):
		progress["prologueCompleted"] = false
	if not progress.has("prologueFocusChoice"):
		progress["prologueFocusChoice"] = ""
	if not progress.has("unlockedDiaryIds"):
		progress["unlockedDiaryIds"] = [DEFAULT_FIRST_DIARY_ID]
	if not progress.has("dialogueChoices"):
		progress["dialogueChoices"] = {}
	if not progress.has("epilogueUnlocked"):
		progress["epilogueUnlocked"] = false
	if not progress.has("epilogueCompleted"):
		progress["epilogueCompleted"] = false
	if not progress.has("unlockedBadges"):
		progress["unlockedBadges"] = []
	state["storyProgress"] = progress
	return progress


## Completes the opening Prologue, applying starter focus rewards and unlocking Diary Page 1.
func complete_prologue(state: Dictionary, story_script: Dictionary, choice_id: String = "") -> Dictionary:
	var progress: Dictionary = ensure_story_progress_v2(state)
	if bool(progress.get("prologueCompleted", false)):
		return {"ok": true, "alreadyCompleted": true}

	var coins_bonus: int = 0
	var align_bonus: int = 0
	var diet_unlock: String = ""
	for c_raw in story_script.get("prologueChoices", []):
		var c: Dictionary = c_raw as Dictionary
		if str(c.get("choiceId", "")) == choice_id:
			coins_bonus = int(c.get("coinsBonus", 0))
			align_bonus = int(c.get("alignmentBonus", 0))
			diet_unlock = str(c.get("unlockDietTag", ""))
			break

	state["coins"] = int(state.get("coins", 0)) + coins_bonus
	state["conservationAlignment"] = int(state.get("conservationAlignment", 10)) + align_bonus
	if not diet_unlock.is_empty():
		var diets: Array = state.get("unlockedDiets", [])
		if not diets.has(diet_unlock):
			diets.append(diet_unlock)
			state["unlockedDiets"] = diets

	progress["prologueCompleted"] = true
	progress["prologueFocusChoice"] = choice_id
	unlock_diary_entry(state, DEFAULT_FIRST_DIARY_ID)
	return {"ok": true, "coinsBonus": coins_bonus, "alignmentBonus": align_bonus, "choiceId": choice_id}


## Unlocks a grandfather diary entry idempotently and returns true when newly added.
func unlock_diary_entry(state: Dictionary, diary_id: String) -> bool:
	if diary_id.is_empty():
		return false
	var progress: Dictionary = ensure_story_progress_v2(state)
	var unlocked: Array = progress.get("unlockedDiaryIds", [])
	if unlocked.has(diary_id):
		return false
	unlocked.append(diary_id)
	progress["unlockedDiaryIds"] = unlocked
	return true


## Records a dialogue branch selection and applies optional NPC trust delta idempotently per choice.
func record_dialogue_choice(state: Dictionary, chapter_or_key: String, npc_id: String, choice_id: String, trust_delta: int = 1) -> Dictionary:
	var progress: Dictionary = ensure_story_progress_v2(state)
	var choices_map: Dictionary = progress.get("dialogueChoices", {})
	var already_chosen: bool = choices_map.has(chapter_or_key)
	choices_map[chapter_or_key] = choice_id
	progress["dialogueChoices"] = choices_map

	var trust: Dictionary = progress.get("npcTrust", {})
	if not already_chosen and not npc_id.is_empty() and trust_delta != 0:
		trust[npc_id] = maxi(0, int(trust.get(npc_id, 0)) + trust_delta)
		progress["npcTrust"] = trust
	return {"ok": true, "choiceId": choice_id, "trustScore": int(trust.get(npc_id, 0))}


## Marks the Epilogue celebration as viewed, awards MASTER_GUARDIAN badge, and transitions into Endless Sanctuary mode.
func mark_epilogue_completed(state: Dictionary) -> Dictionary:
	var progress: Dictionary = ensure_story_progress_v2(state)
	progress["epilogueUnlocked"] = true
	progress["epilogueCompleted"] = true
	var badges: Array = progress.get("unlockedBadges", [])
	if not badges.has("MASTER_GUARDIAN"):
		badges.append("MASTER_GUARDIAN")
		progress["unlockedBadges"] = badges
	return {"ok": true, "epilogueCompleted": true, "badgeId": "MASTER_GUARDIAN"}


## Builds player legacy metrics and narrative branch copy for EpilogueModal and Journal display.
func build_epilogue_summary(state: Dictionary, story_script: Dictionary) -> Dictionary:
	var progress: Dictionary = ensure_story_progress_v2(state)
	var ep: Dictionary = story_script.get("epilogue", {})
	var darmawan_choice: String = str(progress.get("darmawanResolvedChoice", "REJECTED"))
	var is_redeemed: bool = (darmawan_choice == "ACCEPTED")
	var biomes: Dictionary = state.get("biomeVitality", {})
	var vit_sum: int = 0
	for v in biomes.values():
		vit_sum += int(v)
	var avg_vit: int = int(round(float(vit_sum) / float(maxi(1, biomes.size()))))
	var trust_map: Dictionary = progress.get("npcTrust", {})
	var trust_sum: int = 0
	for t in trust_map.values():
		trust_sum += int(t)
	return {
		"title": str(ep.get("title", "Festival Mekarnya Lembah Kabut")),
		"subtitle": str(ep.get("subtitle", "Rumah Kaca Kakek Ardi Kini Resmi Menjadi Cagar Alam")),
		"body": str(ep.get("bodyRedeemed" if is_redeemed else "bodyConserver", "")),
		"rewardBadgeTitle": str(ep.get("rewardBadgeTitle", "Penjaga Abadi Lembah Kabut")),
		"isRedeemed": is_redeemed,
		"speciesCount": (state.get("discoveredRarityBySpecies", {}) as Dictionary).size(),
		"diaryCount": (progress.get("unlockedDiaryIds", []) as Array).size(),
		"avgBiomeVitality": avg_vit,
		"alignment": int(state.get("conservationAlignment", 10)),
		"totalTrust": trust_sum,
		"currentDay": int(progress.get("currentDay", 1)),
	}


## Computes Act I-IV progress summary cards for StoryJournalModal and Save summary labels.
func get_acts_overview(state: Dictionary, story_script: Dictionary) -> Array:
	var progress: Dictionary = ensure_story_progress_v2(state)
	var completed: Array = progress.get("completedChapterIds", [])
	var chapters: Array = story_script.get("chapters", [])
	var out: Array = []

	var prev_completed: bool = true
	for act_raw in story_script.get("acts", []):
		var act: Dictionary = act_raw as Dictionary
		var act_id: String = str(act.get("actId", ""))
		var total_count: int = 0
		var done_count: int = 0
		for ch_raw in chapters:
			var ch: Dictionary = ch_raw as Dictionary
			if str(ch.get("actId", "ACT_1_ROOTS_UNDER_GLASS")) == act_id:
				total_count += 1
				if completed.has(str(ch.get("chapterId", ""))):
					done_count += 1
		var is_completed: bool = (total_count > 0 and done_count >= total_count)
		out.append({
			"actId": act_id,
			"actNumber": int(act.get("actNumber", 1)),
			"title": str(act.get("title", act_id)),
			"subtitle": str(act.get("subtitle", "")),
			"summary": str(act.get("summary", "")),
			"targetBiomes": act.get("targetBiomes", []),
			"completedCount": done_count,
			"totalCount": total_count,
			"isUnlocked": prev_completed or done_count > 0,
			"isCompleted": is_completed,
		})
		prev_completed = is_completed
	return out


## Returns the human-readable title of the player's currently active Act or Sanctuary Epilogue.
func get_active_act_title(state: Dictionary, story_script: Dictionary) -> String:
	var progress: Dictionary = ensure_story_progress_v2(state)
	if bool(progress.get("epilogueCompleted", false)):
		return "Mode Sanctuary · Penjaga Abadi"
	if bool(progress.get("epilogueUnlocked", false)):
		return "Festival Mekarnya Lembah Kabut"
	var acts: Array = get_acts_overview(state, story_script)
	for act_raw in acts:
		var act: Dictionary = act_raw as Dictionary
		if not bool(act.get("isCompleted", false)):
			return str(act.get("title", "Babak I"))
	if acts.size() > 0:
		return "Epilog · Sanctuary Bebas"
	return str(story_script.get("title", "Babak I"))


## Returns all grandfather diary entries annotated with unlock state for StoryJournalModal.
func get_diary_entries_with_status(state: Dictionary, story_script: Dictionary) -> Array:
	var progress: Dictionary = ensure_story_progress_v2(state)
	var unlocked: Array = progress.get("unlockedDiaryIds", [])
	var out: Array = []
	for d_raw in story_script.get("diaryEntries", []):
		var d: Dictionary = d_raw as Dictionary
		var d_id: String = str(d.get("diaryId", ""))
		out.append({
			"diaryId": d_id,
			"pageNumber": int(d.get("pageNumber", 1)),
			"title": str(d.get("title", "")),
			"biomeTag": str(d.get("biomeTag", "")),
			"text": str(d.get("text", "")),
			"unlocked": unlocked.has(d_id),
		})
	return out
