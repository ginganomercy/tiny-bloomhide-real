extends RefCounted

## Presenter helper building Story Chapter cards, Darmawan Dilemma panel, and regular commission rows.

const BotanicalTheme = preload("res://scripts/ui/BotanicalTheme.gd")
const NPC_PORTRAITS := {
	"NPC_sekar": "res://assets/sprites/characters/NPC_sekar_cutout.webp",
	"NPC_bram": "res://assets/sprites/characters/NPC_bram_cutout.webp",
	"NPC_mira": "res://assets/sprites/characters/NPC_mira_cutout.webp",
	"NPC_laksmi": "res://assets/sprites/characters/NPC_laksmi_cutout.webp",
	"NPC_raka": "res://assets/sprites/characters/NPC_raka_cutout.webp",
	"NPC_darmawan": "res://assets/sprites/characters/NPC_darmawan_cutout.webp",
	"Player_naturalist": "res://assets/sprites/characters/Player_naturalist_cutout.webp",
}
const NPC_BUST_PORTRAITS := {
	"NPC_sekar": "res://assets/sprites/characters/NPC_sekar_bust.webp",
	"NPC_bram": "res://assets/sprites/characters/NPC_bram_bust.webp",
	"NPC_mira": "res://assets/sprites/characters/NPC_mira_bust.webp",
	"NPC_laksmi": "res://assets/sprites/characters/NPC_laksmi_bust.webp",
	"NPC_raka": "res://assets/sprites/characters/NPC_raka_bust.webp",
	"NPC_darmawan": "res://assets/sprites/characters/NPC_darmawan_bust.webp",
	"Player_naturalist": "res://assets/sprites/characters/Player_naturalist_bust.webp",
}


## Resolves crisp Bust-Up portrait texture first, falling back cleanly to cutout when bust is absent.
static func resolve_portrait_texture(npc_id: String) -> Texture2D:
	for map_dict in [NPC_BUST_PORTRAITS, NPC_PORTRAITS]:
		var p_path: String = str((map_dict as Dictionary).get(npc_id, ""))
		if not p_path.is_empty() and ResourceLoader.exists(p_path):
			return load(p_path) as Texture2D
	return null


## Refreshes Story Chapter (Acts I-IV) order UI, Tuan Darmawan panel, and regular order rows.
func refresh_shop(
	gs: Node,
	npc_portrait: TextureRect,
	story_headline_label: Label,
	story_dialogue_label: Label,
	story_req_label: Label,
	story_action_row: HBoxContainer,
	story_specimen_select: OptionButton,
	story_deliver_btn: Button,
	darmawan_panel: PanelContainer,
	darmawan_prompt_label: Label,
	darmawan_specimen_select: OptionButton,
	regular_orders_vbox: VBoxContainer,
	on_regular_sold: Callable
) -> void:
	var regular_orders: Array = gs.ensure_regular_orders()
	var ch: Dictionary = gs.get_active_story_chapter()
	_render_story_chapter(
		gs, ch, npc_portrait, story_headline_label, story_dialogue_label,
		story_req_label, story_action_row, story_specimen_select, story_deliver_btn
	)

	var dilemma: Dictionary = gs.get_active_darmawan_dilemma()
	darmawan_panel.visible = not dilemma.is_empty()
	if not dilemma.is_empty():
		darmawan_prompt_label.text = "\"%s\"" % str(dilemma.get("prompt", ""))
		var d_portrait := darmawan_panel.find_child("DarmawanPortrait", true, false) as TextureRect
		if is_instance_valid(d_portrait):
			d_portrait.texture = resolve_portrait_texture("NPC_darmawan")
		var d_ord := {"minRarity": "RARE", "requiredTags": [], "exactSpeciesId": null, "isNarrativeVip": true, "isDarmawanOffer": true}
		populate_eligible_option_button(gs, darmawan_specimen_select, d_ord)

	for child in regular_orders_vbox.get_children():
		child.queue_free()
	for o_raw in regular_orders:
		regular_orders_vbox.add_child(_build_regular_order_card(gs, o_raw as Dictionary, on_regular_sold))


## Populates an OptionButton with player-owned Imago specimens matching order criteria.
func populate_eligible_option_button(gs: Node, opt: OptionButton, order: Dictionary) -> void:
	opt.clear()
	for inst_raw in gs.get_owned_insects():
		var inst: Dictionary = inst_raw as Dictionary
		var sp_id: String = str(inst.get("speciesId", ""))
		var def: Dictionary = gs.get_species_def(sp_id)
		var ev: Dictionary = gs.evaluate_order_sale(order, inst, def)
		if bool(ev.get("isEligible", false)):
			var idx: int = opt.item_count
			opt.add_item("%s [%s] (+%d Koin)" % [str(def.get("commonName", sp_id)), str(inst.get("rarity", "COMMON")), int(ev.get("coinsEarned", 0))])
			opt.set_item_metadata(idx, str(inst.get("instanceId", "")))
	if opt.item_count == 0:
		opt.add_item("Belum ada Imago yang memenuhi syarat")
		opt.set_item_metadata(0, null)


func _render_story_chapter(
	gs: Node,
	ch: Dictionary,
	npc_portrait: TextureRect,
	story_headline_label: Label,
	story_dialogue_label: Label,
	story_req_label: Label,
	story_action_row: HBoxContainer,
	story_specimen_select: OptionButton,
	story_deliver_btn: Button
) -> void:
	if ch.is_empty():
		story_headline_label.text = "Kampanye Lembah Kabut Selesai — Mode Sanctuary Bebas!"
		story_dialogue_label.text = "Terima kasih telah menemani Bu Sekar, Pak Bram, Nenek Laksmi, Raka, dan Dr. Mira Halim membangkitkan kembali konservatori."
		story_req_label.text = "Terus kembangkan genetika langka, penuhi pesanan reguler, & pulihkan seluruh bioma hingga 100%."
		story_action_row.visible = false
		npc_portrait.texture = resolve_portrait_texture("Player_naturalist")
		return

	story_action_row.visible = true
	npc_portrait.texture = resolve_portrait_texture(str(ch.get("npcId", "NPC_sekar")))

	var act_title: String = gs.get_active_act_title() if gs.has_method("get_active_act_title") else "Babak Cerita"
	story_headline_label.text = "%s · Hari %d · %s — %s" % [
		act_title, int(ch.get("dayRequired", 1)), str(ch.get("npcName", "")), str(ch.get("headline", ""))
	]
	var hint: String = str(ch.get("objectiveHint", ""))
	story_dialogue_label.text = "\"%s\"%s" % [
		str(ch.get("dialogueIntro", "")),
		("\nTujuan: " + hint) if not hint.is_empty() else ""
	]
	var ord: Dictionary = ch.get("order", {})
	var req_tags: Array = ord.get("requiredTags", [])
	var rewards: Array = ["+%d Koin Bonus" % int(ch.get("rewardBonusCoins", 0))]
	if not str(ch.get("rewardDietTag", "")).is_empty():
		rewards.append("Buka Pakan %s" % str(ch.get("rewardDietTag", "")))
	if int(ch.get("terrariumSlotUpgrade", 0)) > 0:
		rewards.append("+%d Slot Terarium" % int(ch.get("terrariumSlotUpgrade", 0)))
	if not str(ch.get("rewardDiaryId", "")).is_empty():
		rewards.append("Buka " + str(ch.get("rewardDiaryId", "")))

	story_req_label.text = "Syarat: Imago · Min Rarity %s · Tag: %s  |  Hadiah: %s" % [
		str(ord.get("minRarity", "COMMON")),
		", ".join(PackedStringArray(req_tags)) if req_tags.size() > 0 else "Bebas",
		", ".join(PackedStringArray(rewards)),
	]
	populate_eligible_option_button(gs, story_specimen_select, ord)
	story_deliver_btn.disabled = (story_specimen_select.item_count == 0 or story_specimen_select.get_item_metadata(0) == null)


func _build_regular_order_card(gs: Node, reg_ord: Dictionary, on_regular_sold: Callable) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", BotanicalTheme.make_surface_box(BotanicalTheme.COLOR_PARCHMENT_CARD, BotanicalTheme.COLOR_BORDER_MUTED, 1, 8, 10, 8))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)

	var tags: Array = reg_ord.get("requiredTags", [])
	var desc := BotanicalTheme.make_label(
		"%s\nMencari: Imago · Tag %s · Min Rarity %s" % [
			str(reg_ord.get("customerName", "Pelanggan")), ", ".join(PackedStringArray(tags)), str(reg_ord.get("minRarity", "COMMON"))
		],
		12, BotanicalTheme.COLOR_INK_DARK, true
	)
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(desc)

	var sel := OptionButton.new()
	sel.custom_minimum_size = Vector2(220, 36)
	populate_eligible_option_button(gs, sel, reg_ord)
	row.add_child(sel)

	var sell_btn := Button.new()
	sell_btn.text = "Jual ke Pelanggan"
	sell_btn.custom_minimum_size = Vector2(150, 36)
	sell_btn.disabled = (sel.item_count == 0 or sel.get_item_metadata(0) == null)
	var oid: String = str(reg_ord.get("orderId", ""))
	sell_btn.pressed.connect(func() -> void:
		var meta_id: Variant = sel.get_selected_metadata()
		if meta_id != null:
			var res: Dictionary = gs.fulfill_order(oid, str(meta_id))
			on_regular_sold.call(str(res.get("message", "")))
	)
	row.add_child(sell_btn)
	return card
