extends RefCounted

## Presenter helper building Breeding Lab specimen cards, odds readout, and diet buttons.

const BotanicalTheme = preload("res://scripts/ui/BotanicalTheme.gd")
const DIET_LABELS := {
	"ORCHID_PINK_MORPH": "Nektar Anggrek Pink",
	"AMBER_GOLD_MORPH": "Nektar Damar Emas",
	"AZURE_MIST_MORPH": "Nektar Embun Biru",
}


## Rebuilds the Breeding Lab specimen selector cards, odds summary, and diet action bar.
func refresh_lab(
	gs: Node,
	specimen_list_vbox: VBoxContainer,
	parents_summary_label: Label,
	odds_summary_label: Label,
	breed_btn: Button,
	focus_specimen_label: Label,
	warmth_lamp_btn: Button,
	diet_buttons_box: HBoxContainer,
	parent_a_id: String,
	parent_b_id: String,
	focus_instance_id: String,
	on_select_parent_a: Callable,
	on_select_parent_b: Callable,
	on_select_focus: Callable,
	on_feed_focus: Callable
) -> Dictionary:
	var owned: Array = gs.get_owned_insects()
	var resolved_focus_id: String = focus_instance_id
	if resolved_focus_id.is_empty() and owned.size() > 0:
		resolved_focus_id = str((owned[0] as Dictionary).get("instanceId", ""))

	for child in specimen_list_vbox.get_children():
		child.queue_free()

	var focus_inst: Dictionary = {}
	for inst_raw in owned:
		var inst: Dictionary = inst_raw as Dictionary
		var inst_id: String = str(inst.get("instanceId", ""))
		if inst_id == resolved_focus_id:
			focus_inst = inst
		specimen_list_vbox.add_child(_build_specimen_card(
			gs, inst, parent_a_id, parent_b_id, resolved_focus_id,
			on_select_parent_a, on_select_parent_b, on_select_focus
		))

	_update_odds_panel(gs, parents_summary_label, odds_summary_label, breed_btn, parent_a_id, parent_b_id)
	_update_focus_panel(gs, focus_inst, focus_specimen_label, warmth_lamp_btn, diet_buttons_box, on_feed_focus)
	return {"focusInstanceId": resolved_focus_id}


func _build_specimen_card(
	gs: Node,
	inst: Dictionary,
	parent_a_id: String,
	parent_b_id: String,
	focus_instance_id: String,
	on_select_parent_a: Callable,
	on_select_parent_b: Callable,
	on_select_focus: Callable
) -> PanelContainer:
	var inst_id: String = str(inst.get("instanceId", ""))
	var sp_id: String = str(inst.get("speciesId", ""))
	var def: Dictionary = gs.get_species_def(sp_id)
	var stage: String = str(inst.get("lifecycleStage", "IMAGO"))
	var is_imago: bool = (stage == "IMAGO")
	var is_highlighted: bool = (inst_id == parent_a_id or inst_id == parent_b_id or inst_id == focus_instance_id)

	var card := PanelContainer.new()
	var border := BotanicalTheme.COLOR_BORDER_TERRA if is_highlighted else BotanicalTheme.COLOR_BORDER_MUTED
	var border_w: int = 2 if (inst_id == parent_a_id or inst_id == parent_b_id) else 1
	card.add_theme_stylebox_override("panel", BotanicalTheme.make_surface_box(BotanicalTheme.COLOR_PARCHMENT_CARD, border, border_w, 8, 10, 8))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)

	var diet_stacks: Dictionary = inst.get("dietMorphAccumulation", {})
	var info := BotanicalTheme.make_label(
		"%s [%s · %s] Gen-%d\nPurity %d · Breed Sisa %d · Diet Stack %s" % [
			str(def.get("commonName", sp_id)), str(inst.get("rarity", "COMMON")), stage,
			int(inst.get("generation", 1)), int(inst.get("purityScore", 70)),
			int(inst.get("breedCountRemaining", 0)), str(diet_stacks) if not diet_stacks.is_empty() else "-"
		],
		12, BotanicalTheme.COLOR_INK_DARK, true
	)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)

	var btn_a := Button.new()
	btn_a.text = "Induk A" if parent_a_id != inst_id else "[A]"
	btn_a.disabled = not is_imago
	btn_a.pressed.connect(func() -> void: on_select_parent_a.call(inst_id))
	row.add_child(btn_a)

	var btn_b := Button.new()
	btn_b.text = "Induk B" if parent_b_id != inst_id else "[B]"
	btn_b.disabled = not is_imago
	btn_b.pressed.connect(func() -> void: on_select_parent_b.call(inst_id))
	row.add_child(btn_b)

	var btn_focus := Button.new()
	btn_focus.text = "Rawat"
	btn_focus.pressed.connect(func() -> void: on_select_focus.call(inst_id))
	row.add_child(btn_focus)
	return card


func _update_odds_panel(
	gs: Node,
	parents_summary_label: Label,
	odds_summary_label: Label,
	breed_btn: Button,
	parent_a_id: String,
	parent_b_id: String
) -> void:
	parents_summary_label.text = "Induk A: %s  |  Induk B: %s" % [
		"-" if parent_a_id.is_empty() else parent_a_id,
		"-" if parent_b_id.is_empty() else parent_b_id
	]
	var preview: Dictionary = gs.preview_breeding_odds(parent_a_id, parent_b_id)
	if not bool(preview.get("eligible", false)):
		odds_summary_label.text = str(preview.get("reason", "Pilih pasangan IMAGO kompatibel."))
		breed_btn.disabled = true
		return

	var pity: Dictionary = preview.get("pity", {})
	var dom_diet: String = str(preview.get("dominantDietTag", ""))
	odds_summary_label.text = "Target Dasar: %s | Peluang Naik Tier: %d%% (Purity %d, Iklim %s)\nPity: Rare %d/%d · Epic %d/%d · Mythic %d/%d (Hard Cap %d)\nDiet Morph Terkunci (≥%d stack): %s" % [
		str(preview.get("baseRarity", "COMMON")), int(preview.get("upgradeChancePct", 14)),
		int(preview.get("avgPurity", 70)), "Ideal" if bool(preview.get("isIdealEnv", false)) else "Kurang Ideal",
		int(pity.get("rareFailures", 0)), int(preview.get("rareThresh", 8)),
		int(pity.get("epicFailures", 0)), int(preview.get("epicThresh", 18)),
		int(pity.get("mythicFailures", 0)), int(preview.get("mythicThresh", 40)), int(preview.get("mythicHardCap", 50)),
		int(preview.get("dietMinStacks", 3)), dom_diet if not dom_diet.is_empty() else "Default Morph"
	]
	breed_btn.disabled = false


func _update_focus_panel(
	gs: Node,
	focus_inst: Dictionary,
	focus_specimen_label: Label,
	warmth_lamp_btn: Button,
	diet_buttons_box: HBoxContainer,
	on_feed_focus: Callable
) -> void:
	if focus_inst.is_empty():
		focus_specimen_label.text = "Belum ada spesimen fokus."
		warmth_lamp_btn.disabled = true
	else:
		var f_def: Dictionary = gs.get_species_def(str(focus_inst.get("speciesId", "")))
		var f_stage: String = str(focus_inst.get("lifecycleStage", "IMAGO"))
		focus_specimen_label.text = "Fokus: %s [%s · Kenyang %.0f%%] · Stack Diet: %s" % [
			str(f_def.get("commonName", "")), f_stage, float(focus_inst.get("satiety", 0.0)),
			str(focus_inst.get("dietMorphAccumulation", {}))
		]
		warmth_lamp_btn.disabled = (f_stage == "IMAGO" or f_stage == "ELDER")

	for btn_child in diet_buttons_box.get_children():
		btn_child.queue_free()

	var std_btn := Button.new()
	std_btn.text = "Pakan Standar (Gratis)"
	std_btn.disabled = focus_inst.is_empty()
	std_btn.pressed.connect(func() -> void: on_feed_focus.call(""))
	diet_buttons_box.add_child(std_btn)

	for d_raw in gs.state.get("unlockedDiets", ["STANDARD_NECTAR"]):
		var tag: String = str(d_raw)
		if tag == "STANDARD_NECTAR" or tag.is_empty():
			continue
		var d_btn := Button.new()
		var d_title: String = str(DIET_LABELS.get(tag, tag.replace("_MORPH", "").capitalize()))
		d_btn.text = "%s (-35)" % d_title
		d_btn.disabled = focus_inst.is_empty()
		d_btn.pressed.connect(func() -> void: on_feed_focus.call(tag))
		diet_buttons_box.add_child(d_btn)
