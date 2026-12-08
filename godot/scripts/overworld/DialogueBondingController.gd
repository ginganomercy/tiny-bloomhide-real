class_name DialogueBondingController
extends RefCounted

## Handles NPC narrative depth interactions inside InkDialogueBox:
## - Rotating Daily Chatter (Obrolan Warga) reflecting backstory & valley atmosphere
## - Multi-page Heart Events (Kisah Hati) unlocked by npcTrust tiers
## - Show Specimen (Tunjukkan Serangga) delighting villagers with their favorite insect

const UiNavStyleHelper = preload("res://scripts/ui/UiNavStyleHelper.gd")


## Refreshes the SocialRow action bar visibility and Show Specimen dropdown options.
static func refresh_social_row(
	social_row: HBoxContainer,
	chatter_btn: Button,
	heart_btn: Button,
	show_select: OptionButton,
	show_btn: Button,
	gs: Node,
	npc_id: String,
	npc_spec: Dictionary
) -> Dictionary:
	if not is_instance_valid(social_row):
		return {}
	if npc_id.is_empty() or npc_spec.is_empty() or gs == null:
		social_row.visible = false
		return {}

	var deep: Dictionary = npc_spec.get("deepProfile", {}) as Dictionary
	var chatter_list: Array = deep.get("dailyChatter", [])
	var heart_ev: Dictionary = gs.get_next_unseen_heart_event(npc_id, npc_spec) if gs.has_method("get_next_unseen_heart_event") else {}

	if is_instance_valid(chatter_btn):
		chatter_btn.visible = not chatter_list.is_empty()
		UiNavStyleHelper.style_back_button(chatter_btn)
	if is_instance_valid(heart_btn):
		heart_btn.visible = not heart_ev.is_empty()
		if heart_btn.visible:
			heart_btn.text = "♥ Kisah Hati: %s" % str(heart_ev.get("title", "Cerita Warga"))
			UiNavStyleHelper.style_active_location(heart_btn)

	if is_instance_valid(show_select) and is_instance_valid(show_btn):
		show_select.clear()
		for inst_raw in gs.get_owned_insects():
			var inst: Dictionary = inst_raw as Dictionary
			var sp_id: String = str(inst.get("speciesId", ""))
			var def: Dictionary = gs.get_species_def(sp_id)
			var idx: int = show_select.item_count
			show_select.add_item("%s (%s)" % [str(def.get("commonName", sp_id)), str(inst.get("lifecycleStage", "IMAGO"))])
			show_select.set_item_metadata(idx, sp_id)
		var has_bugs: bool = show_select.item_count > 0
		show_select.visible = has_bugs
		show_btn.visible = has_bugs
		UiNavStyleHelper.style_back_button(show_btn)

	social_row.visible = (
		(is_instance_valid(chatter_btn) and chatter_btn.visible)
		or (is_instance_valid(heart_btn) and heart_btn.visible)
		or (is_instance_valid(show_btn) and show_btn.visible)
	)
	return heart_ev


## Builds pages and moods for an NPC Heart Event sequence and returns completion metadata.
static func build_heart_event_sequence(ev: Dictionary) -> Dictionary:
	var pages: Array[String] = []
	var moods: Array = []
	var title: String = str(ev.get("title", "Kisah Hati"))
	var raw_pages: Array = ev.get("pages", [])
	for idx in range(raw_pages.size()):
		var p: Dictionary = raw_pages[idx] as Dictionary
		var prefix := "[♥ Kisah Hati: %s]\n" % title if idx == 0 else ""
		pages.append("%s\"%s\"" % [prefix, str(p.get("text", ""))])
		moods.append({
			"emotion": str(p.get("emotion", "WARM")),
			"emote": str(p.get("emote", "HEART")),
			"posture": str(p.get("posture", "IDLE_BREATH")),
		})
	return {"pages": pages, "moods": moods, "event": ev}
