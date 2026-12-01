class_name BreedingShopController
extends Control

## Sprint 5 Scene: Genetics Breeding Lab, Diet Morph Nutrition & Story/Order Shop Counter.
## Connects GameStateService's BreedingResolver, Warmth Lamp boost, Act I NPC Story chapters,
## Tuan Darmawan's moral dilemma, and regular ecology-tag customer orders.

const TERRARIUM_SCENE_PATH := "res://scenes/TerrariumMain.tscn"
const EXPEDITION_SCENE_PATH := "res://scenes/FieldExpedition.tscn"
const CATALOG_SCENE_PATH := "res://scenes/CollectionCatalog.tscn"
const OVERWORLD_SCENE_PATH := "res://scenes/OverworldWorld.tscn"
const UiNavStyleHelper = preload("res://scripts/ui/UiNavStyleHelper.gd")
const NPC_PORTRAITS := {
	"NPC_sekar": "res://assets/sprites/characters/NPC_sekar_cutout.webp",
	"NPC_bram": "res://assets/sprites/characters/NPC_bram_cutout.webp",
	"NPC_mira": "res://assets/sprites/characters/NPC_mira_cutout.webp"
}

var active_tab: String = "LAB" # "LAB" | "SHOP"
var parent_a_id: String = ""
var parent_b_id: String = ""
var focus_instance_id: String = ""

@onready var lab_tab_btn: Button = %LabTabBtn
@onready var shop_tab_btn: Button = %ShopTabBtn
@onready var day_label: Label = %DayLabel
@onready var conservation_label: Label = %ConservationLabel
@onready var coins_label: Label = %CoinsLabel

@onready var lab_pane: HBoxContainer = %LabPane
@onready var specimen_list_vbox: VBoxContainer = %SpecimenListVBox
@onready var parents_summary_label: Label = %ParentsSummaryLabel
@onready var odds_summary_label: Label = %OddsSummaryLabel
@onready var breed_btn: Button = %BreedBtn
@onready var focus_specimen_label: Label = %FocusSpecimenLabel
@onready var diet_buttons_box: HBoxContainer = %DietButtonsBox
@onready var warmth_lamp_btn: Button = %WarmthLampBtn
@onready var lab_status_label: Label = %LabStatusLabel

@onready var shop_pane: ScrollContainer = %ShopPane
@onready var npc_portrait: TextureRect = %NpcPortrait
@onready var story_headline_label: Label = %StoryHeadlineLabel
@onready var story_dialogue_label: Label = %StoryDialogueLabel
@onready var story_req_label: Label = %StoryReqLabel
@onready var story_action_row: HBoxContainer = %StoryActionRow
@onready var story_specimen_select: OptionButton = %StorySpecimenSelect
@onready var story_deliver_btn: Button = %StoryDeliverBtn

@onready var darmawan_panel: PanelContainer = %DarmawanPanel
@onready var darmawan_prompt_label: Label = %DarmawanPromptLabel
@onready var darmawan_specimen_select: OptionButton = %DarmawanSpecimenSelect
@onready var regular_orders_vbox: VBoxContainer = %RegularOrdersVBox
@onready var shop_status_label: Label = %ShopStatusLabel


func _ready() -> void:
	var gs := _get_game_state()
	if gs:
		gs.state_changed.connect(_refresh_all)
	_apply_nav_bar_styles()
	_apply_tab_styles()
	_refresh_all()


func _get_game_state() -> Node:
	return get_node_or_null("/root/GameStateService")


func _apply_nav_bar_styles() -> void:
	UiNavStyleHelper.style_back_button(get_node_or_null("%BackBtn") as Button)
	UiNavStyleHelper.style_global_destination(get_node_or_null("%OverworldBtn") as Button)
	UiNavStyleHelper.style_global_destination(get_node_or_null("%TerrariumBtn") as Button)
	UiNavStyleHelper.style_active_location(get_node_or_null("%LabLocationPill") as Button)
	UiNavStyleHelper.style_global_destination(get_node_or_null("%CatalogBtn") as Button)


func _apply_tab_styles() -> void:
	var is_lab: bool = (active_tab == "LAB")
	lab_pane.visible = is_lab
	shop_pane.visible = not is_lab
	UiNavStyleHelper.style_segmented_tab(lab_tab_btn, is_lab)
	UiNavStyleHelper.style_segmented_tab(shop_tab_btn, not is_lab)


func _refresh_all() -> void:
	var gs := _get_game_state()
	if not gs:
		return
	var st: Dictionary = gs.state
	var progress: Dictionary = st.get("storyProgress", {})
	day_label.text = "Hari %d" % int(progress.get("currentDay", 1))
	conservation_label.text = "Alam: %d" % int(st.get("conservationAlignment", 10))
	coins_label.text = "%d K · %d A" % [int(st.get("coins", 0)), int(st.get("amberGems", 0))]

	_refresh_lab_pane(gs)
	_refresh_shop_pane(gs)


func _refresh_lab_pane(gs: Node) -> void:
	var owned: Array = gs.get_owned_insects()
	if focus_instance_id.is_empty() and owned.size() > 0:
		focus_instance_id = str((owned[0] as Dictionary).get("instanceId", ""))

	for child in specimen_list_vbox.get_children():
		child.queue_free()

	var focus_inst: Dictionary = {}
	for inst_raw in owned:
		var inst: Dictionary = inst_raw as Dictionary
		var inst_id: String = str(inst.get("instanceId", ""))
		if inst_id == focus_instance_id:
			focus_inst = inst
		var sp_id: String = str(inst.get("speciesId", ""))
		var def: Dictionary = gs.get_species_def(sp_id)
		var stage: String = str(inst.get("lifecycleStage", "IMAGO"))
		var is_imago: bool = (stage == "IMAGO")

		var card := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.996, 0.984, 0.949, 1.0)
		sb.border_color = Color(0.55, 0.25, 0.14, 1.0) if (inst_id == parent_a_id or inst_id == parent_b_id or inst_id == focus_instance_id) else Color(0.796, 0.729, 0.616, 1.0)
		sb.set_border_width_all(2 if (inst_id == parent_a_id or inst_id == parent_b_id) else 1)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		card.add_theme_stylebox_override("panel", sb)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_theme_color_override("font_color", Color(0.20, 0.14, 0.08, 1.0))
		info.add_theme_font_size_override("font_size", 12)
		var diet_stacks: Dictionary = inst.get("dietMorphAccumulation", {})
		info.text = "%s [%s · %s] Gen-%d\nPurity %d · Breed Sisa %d · Diet Stack %s" % [
			str(def.get("commonName", sp_id)),
			str(inst.get("rarity", "COMMON")),
			stage,
			int(inst.get("generation", 1)),
			int(inst.get("purityScore", 70)),
			int(inst.get("breedCountRemaining", 0)),
			str(diet_stacks) if not diet_stacks.is_empty() else "-"
		]
		row.add_child(info)

		var btn_a := Button.new()
		btn_a.text = "Induk A" if parent_a_id != inst_id else "[A]"
		btn_a.disabled = not is_imago
		btn_a.pressed.connect(func() -> void:
			parent_a_id = inst_id
			focus_instance_id = inst_id
			_refresh_all()
		)
		row.add_child(btn_a)

		var btn_b := Button.new()
		btn_b.text = "Induk B" if parent_b_id != inst_id else "[B]"
		btn_b.disabled = not is_imago
		btn_b.pressed.connect(func() -> void:
			parent_b_id = inst_id
			focus_instance_id = inst_id
			_refresh_all()
		)
		row.add_child(btn_b)

		var btn_focus := Button.new()
		btn_focus.text = "Rawat"
		btn_focus.pressed.connect(func() -> void:
			focus_instance_id = inst_id
			_refresh_all()
		)
		row.add_child(btn_focus)

		specimen_list_vbox.add_child(card)

	var a_txt: String = "-" if parent_a_id.is_empty() else parent_a_id
	var b_txt: String = "-" if parent_b_id.is_empty() else parent_b_id
	parents_summary_label.text = "Induk A: %s  |  Induk B: %s" % [a_txt, b_txt]

	var preview: Dictionary = gs.preview_breeding_odds(parent_a_id, parent_b_id)
	if bool(preview.get("eligible", false)):
		var pity: Dictionary = preview.get("pity", {})
		var dom_diet: String = str(preview.get("dominantDietTag", ""))
		odds_summary_label.text = "Target Dasar: %s | Peluang Naik Tier: %d%% (Purity %d, Iklim %s)\nPity: Rare %d/%d · Epic %d/%d · Mythic %d/%d (Hard Cap %d)\nDiet Morph Terkunci (≥%d stack): %s" % [
			str(preview.get("baseRarity", "COMMON")),
			int(preview.get("upgradeChancePct", 14)),
			int(preview.get("avgPurity", 70)),
			"Ideal" if bool(preview.get("isIdealEnv", false)) else "Kurang Ideal",
			int(pity.get("rareFailures", 0)), int(preview.get("rareThresh", 8)),
			int(pity.get("epicFailures", 0)), int(preview.get("epicThresh", 18)),
			int(pity.get("mythicFailures", 0)), int(preview.get("mythicThresh", 40)), int(preview.get("mythicHardCap", 50)),
			int(preview.get("dietMinStacks", 3)),
			dom_diet if not dom_diet.is_empty() else "Default Morph"
		]
		breed_btn.disabled = false
	else:
		odds_summary_label.text = str(preview.get("reason", "Pilih pasangan IMAGO kompatibel."))
		breed_btn.disabled = true

	if focus_inst.is_empty():
		focus_specimen_label.text = "Belum ada spesimen fokus."
		warmth_lamp_btn.disabled = true
	else:
		var f_def: Dictionary = gs.get_species_def(str(focus_inst.get("speciesId", "")))
		var f_stage: String = str(focus_inst.get("lifecycleStage", "IMAGO"))
		focus_specimen_label.text = "Fokus: %s [%s · Kenyang %.0f%%] · Stack Diet: %s" % [
			str(f_def.get("commonName", "")),
			f_stage,
			float(focus_inst.get("satiety", 0.0)),
			str(focus_inst.get("dietMorphAccumulation", {}))
		]
		warmth_lamp_btn.disabled = (f_stage == "IMAGO" or f_stage == "ELDER")

	for btn_child in diet_buttons_box.get_children():
		btn_child.queue_free()
	var unlocked_diets: Array = gs.state.get("unlockedDiets", ["STANDARD_NECTAR"])
	var std_btn := Button.new()
	std_btn.text = "Pakan Standar (Gratis)"
	std_btn.disabled = focus_inst.is_empty()
	std_btn.pressed.connect(func() -> void: _feed_focus(""))
	diet_buttons_box.add_child(std_btn)

	for d_raw in unlocked_diets:
		var tag: String = str(d_raw)
		if tag == "STANDARD_NECTAR" or tag.is_empty():
			continue
		var d_btn := Button.new()
		d_btn.text = "%s (-35)" % tag.replace("_MORPH", "").capitalize()
		d_btn.disabled = focus_inst.is_empty()
		d_btn.pressed.connect(func() -> void: _feed_focus(tag))
		diet_buttons_box.add_child(d_btn)


func _feed_focus(tag: String) -> void:
	var gs := _get_game_state()
	if gs and not focus_instance_id.is_empty():
		var res: Dictionary = gs.care_feed(focus_instance_id, tag)
		lab_status_label.text = str(res.get("message", ""))


func _on_breed_pressed() -> void:
	var gs := _get_game_state()
	if not gs:
		return
	var res: Dictionary = gs.breed_pair(parent_a_id, parent_b_id)
	lab_status_label.text = str(res.get("message", ""))


func _on_warmth_lamp_pressed() -> void:
	var gs := _get_game_state()
	if not gs or focus_instance_id.is_empty():
		return
	var res: Dictionary = gs.boost_warmth_lamp(focus_instance_id)
	lab_status_label.text = str(res.get("message", ""))


func _refresh_shop_pane(gs: Node) -> void:
	var regular_orders: Array = gs.ensure_regular_orders()
	var ch: Dictionary = gs.get_active_story_chapter()

	if ch.is_empty():
		story_headline_label.text = "Babak I — Semua Misi Cerita Awal Selesai!"
		story_dialogue_label.text = "Terima kasih telah membantu Bu Sekar, Pak Bram, dan Dr. Mira Halim membuktikan kebangkitan konservatori Lembah Kabut."
		story_req_label.text = "Terus kembangkan genetika langka, penuhi pesanan reguler, & pulihkan seluruh bioma."
		story_action_row.visible = false
		npc_portrait.texture = null
	else:
		story_action_row.visible = true
		var npc_id: String = str(ch.get("npcId", "NPC_sekar"))
		var p_path: String = str(NPC_PORTRAITS.get(npc_id, ""))
		if not p_path.is_empty() and ResourceLoader.exists(p_path):
			npc_portrait.texture = load(p_path) as Texture2D
		story_headline_label.text = "Misi Cerita Hari %d · %s (%s) — %s" % [
			int(ch.get("dayRequired", 1)),
			str(ch.get("npcName", "")),
			str(ch.get("npcRole", "")),
			str(ch.get("headline", ""))
		]
		story_dialogue_label.text = "\"%s\"" % str(ch.get("dialogueIntro", ""))
		var ord: Dictionary = ch.get("order", {})
		var req_tags: Array = ord.get("requiredTags", [])
		var reward_notes: Array = ["+%d Koin Bonus" % int(ch.get("rewardBonusCoins", 0))]
		if not str(ch.get("rewardDietTag", "")).is_empty():
			reward_notes.append("Buka Diet %s" % str(ch.get("rewardDietTag", "")))
		if int(ch.get("terrariumSlotUpgrade", 0)) > 0:
			reward_notes.append("+%d Slot Terarium" % int(ch.get("terrariumSlotUpgrade", 0)))
		story_req_label.text = "Syarat: Imago · Min Rarity %s · Tag: %s  |  Hadiah: %s" % [
			str(ord.get("minRarity", "COMMON")),
			", ".join(PackedStringArray(req_tags)) if req_tags.size() > 0 else "Bebas",
			", ".join(PackedStringArray(reward_notes))
		]
		_populate_eligible_option_button(gs, story_specimen_select, ord)
		story_deliver_btn.disabled = (story_specimen_select.item_count == 0 or story_specimen_select.get_item_metadata(0) == null)

	var dilemma: Dictionary = gs.get_active_darmawan_dilemma()
	darmawan_panel.visible = not dilemma.is_empty()
	if not dilemma.is_empty():
		darmawan_prompt_label.text = "\"%s\"" % str(dilemma.get("prompt", ""))
		var d_ord := {"minRarity": "RARE", "requiredTags": [], "exactSpeciesId": null, "isNarrativeVip": true, "isDarmawanOffer": true}
		_populate_eligible_option_button(gs, darmawan_specimen_select, d_ord)

	for child in regular_orders_vbox.get_children():
		child.queue_free()
	for o_raw in regular_orders:
		var reg_ord: Dictionary = o_raw as Dictionary
		var card := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.996, 0.984, 0.949, 1.0)
		sb.border_color = Color(0.796, 0.729, 0.616, 1.0)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		card.add_theme_stylebox_override("panel", sb)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var desc := Label.new()
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_color_override("font_color", Color(0.20, 0.14, 0.08, 1.0))
		desc.add_theme_font_size_override("font_size", 12)
		var tags: Array = reg_ord.get("requiredTags", [])
		desc.text = "%s\nMencari: Imago · Tag %s · Min Rarity %s" % [
			str(reg_ord.get("customerName", "Pelanggan")),
			", ".join(PackedStringArray(tags)),
			str(reg_ord.get("minRarity", "COMMON"))
		]
		row.add_child(desc)

		var sel := OptionButton.new()
		sel.custom_minimum_size = Vector2(220, 36)
		_populate_eligible_option_button(gs, sel, reg_ord)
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
				shop_status_label.text = str(res.get("message", ""))
		)
		row.add_child(sell_btn)
		regular_orders_vbox.add_child(card)


func _populate_eligible_option_button(gs: Node, opt: OptionButton, order: Dictionary) -> void:
	opt.clear()
	for inst_raw in gs.get_owned_insects():
		var inst: Dictionary = inst_raw as Dictionary
		var sp_id: String = str(inst.get("speciesId", ""))
		var def: Dictionary = gs.get_species_def(sp_id)
		var ev: Dictionary = gs.evaluate_order_sale(order, inst, def)
		if bool(ev.get("isEligible", false)):
			var label: String = "%s [%s] (+%d Koin)" % [
				str(def.get("commonName", sp_id)),
				str(inst.get("rarity", "COMMON")),
				int(ev.get("coinsEarned", 0))
			]
			var idx: int = opt.item_count
			opt.add_item(label)
			opt.set_item_metadata(idx, str(inst.get("instanceId", "")))
	if opt.item_count == 0:
		opt.add_item("Belum ada Imago yang memenuhi syarat")
		opt.set_item_metadata(0, null)


func _on_story_deliver_pressed() -> void:
	var gs := _get_game_state()
	if not gs:
		return
	var ch: Dictionary = gs.get_active_story_chapter()
	if ch.is_empty():
		return
	var meta_id: Variant = story_specimen_select.get_selected_metadata()
	if meta_id == null:
		shop_status_label.text = "Belum ada spesimen Imago yang cocok untuk misi cerita."
		return
	var oid: String = str(ch.get("order", {}).get("orderId", ""))
	var res: Dictionary = gs.fulfill_order(oid, str(meta_id))
	shop_status_label.text = str(res.get("message", ""))


func _on_accept_darmawan_pressed() -> void:
	var gs := _get_game_state()
	if not gs:
		return
	var dilemma: Dictionary = gs.get_active_darmawan_dilemma()
	var meta_id: Variant = darmawan_specimen_select.get_selected_metadata()
	if dilemma.is_empty() or meta_id == null:
		shop_status_label.text = "Butuh spesimen Imago Rare ke atas untuk tawaran Tuan Darmawan."
		return
	var res: Dictionary = gs.fulfill_order(str(dilemma.get("eventId", "")), str(meta_id))
	shop_status_label.text = str(res.get("message", ""))


func _on_reject_darmawan_pressed() -> void:
	var gs := _get_game_state()
	if not gs:
		return
	var res: Dictionary = gs.reject_darmawan_offer()
	shop_status_label.text = str(res.get("message", ""))


func _on_lab_tab_pressed() -> void:
	active_tab = "LAB"
	_apply_tab_styles()
	_refresh_all()


func _on_shop_tab_pressed() -> void:
	active_tab = "SHOP"
	_apply_tab_styles()
	_refresh_all()


func _on_back_pressed() -> void:
	handle_back_request()


func _on_terrarium_pressed() -> void:
	get_tree().change_scene_to_file(TERRARIUM_SCENE_PATH)


func _on_expedition_pressed() -> void:
	get_tree().change_scene_to_file(EXPEDITION_SCENE_PATH)


func _on_overworld_pressed() -> void:
	get_tree().change_scene_to_file(OVERWORLD_SCENE_PATH)


func handle_back_request() -> bool:
	_on_overworld_pressed()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		handle_back_request()


func _on_catalog_pressed() -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("set_catalog_return_scene"):
		gs.set_catalog_return_scene("res://scenes/BreedingShop.tscn")
	get_tree().change_scene_to_file(CATALOG_SCENE_PATH)
