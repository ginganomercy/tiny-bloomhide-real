extends RefCounted

## Domain service managing educational entomology quiz scoring, coin rewards,
## and Naturalist Atlas badge unlocks.

const QUIZ_FIRST_REWARD_COINS: int = 45


## Evaluates a player's quiz answer, awarding first-time coins and unlocking species badges.
func submit_quiz_answer(
	state: Dictionary,
	def: Dictionary,
	species_id: String,
	question_idx: int,
	choice_idx: int,
	on_badge_unlocked: Callable
) -> Dictionary:
	var edu: Dictionary = def.get("education", {})
	var quiz_arr: Array = edu.get("fieldQuiz", [])
	if question_idx < 0 or question_idx >= quiz_arr.size():
		return {"ok": false, "correct": false, "changed": false, "message": "Soal kuis tidak ditemukan."}

	var q: Dictionary = quiz_arr[question_idx] as Dictionary
	var is_correct: bool = int(q.get("correctIndex", -1)) == choice_idx
	var reward_given: int = 0
	var changed: bool = false
	var q_key: String = "%s#%d" % [species_id, question_idx]
	var completed: Array = state.get("quizCompletedIds", [])

	if is_correct and not completed.has(q_key):
		completed.append(q_key)
		state["quizCompletedIds"] = completed
		reward_given = QUIZ_FIRST_REWARD_COINS
		state["coins"] = int(state.get("coins", 0)) + reward_given
		changed = true
		_try_unlock_species_badge(state, species_id, quiz_arr.size(), completed, on_badge_unlocked)

	return {
		"ok": true,
		"correct": is_correct,
		"rewardCoins": reward_given,
		"changed": changed,
		"explanation": str(q.get("explanation", "")),
	}


func _try_unlock_species_badge(
	state: Dictionary,
	species_id: String,
	quiz_count: int,
	completed: Array,
	on_badge_unlocked: Callable
) -> void:
	for qi in range(quiz_count):
		if not completed.has("%s#%d" % [species_id, qi]):
			return

	var badge_id: String = "ATLAS_" + species_id
	var badges: Array = state.get("unlockedBadges", [])
	if not badges.has(badge_id):
		badges.append(badge_id)
		state["unlockedBadges"] = badges
		if on_badge_unlocked.is_valid():
			on_badge_unlocked.call(badge_id)
