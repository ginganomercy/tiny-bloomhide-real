class_name InkDialogueBoxController
extends PanelContainer

## Pokémon-style × Bold-Ink Chibi dialogue box overlay for Overworld NPCs & route signposts.
## Supports multi-page story dialogues, branching choice responses, inline quest delivery, and Darmawan dilemma.

signal dialogue_closed

const DIALOGUES_JSON_PATH := "res://data/overworld_dialogues.json"
const UiNavStyleHelper = preload("res://scripts/ui/UiNavStyleHelper.gd")

var dialogues_by_npc: Dictionary = {}
var current_npc_id: String = ""
var active_order_id: String = ""
var is_darmawan_active: bool = false
var _pages: Array[String] = []
var _page_idx: int = 0
var _active_chapter_id: String = ""
var _active_choices: Array = []

@onready var portrait_rect: TextureRect = %PortraitRect
@onready var speaker_label: Label = %SpeakerLabel
@onready var page_counter_label: Label = get_node_or_null("%PageCounterLabel") as Label
@onready var next_page_btn: Button = get_node_or_null("%NextPageBtn") as Button
@onready var body_label: Label = %BodyLabel
@onready var choices_box: VBoxContainer = get_node_or_null("%ChoicesBox") as VBoxContainer
@onready var quest_row: HBoxContainer = %QuestRow
@onready var specimen_select: OptionButton = %SpecimenSelect
@onready var deliver_btn: Button = %DeliverBtn
@onready var reject_btn: Button = %RejectBtn


## Loads localized NPC greeting and role definitions from JSON on startup.
func _ready() -> void:
	if FileAccess.file_exists(DIALOGUES_JSON_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIALOGUES_JSON_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			dialogues_by_npc = (parsed as Dictionary).get("npcs", {})


## Displays a concise field signpost or ecological notice overlay without NPC portrait controls.
func open_signpost(title: String, text: String) -> void:
	current_npc_id = ""
	active_order_id = ""
	_active_chapter_id = ""
	_active_choices = []
	_pages = [text]
	_page_idx = 0
	is_darmawan_active = false
	portrait_rect.visible = false
	quest_row.visible = false
	_clear_choices_box()
	speaker_label.text = title
	_render_current_page()
	visible = true


## Opens dialogue for an Overworld NPC, attaching multi-page story orders or Darmawan's dilemma if eligible.
func open_npc_dialogue(gs: Node, npc_id: String, time_of_day: String) -> void:
	current_npc_id = npc_id
	active_order_id = ""
	_active_chapter_id = ""
	_active_choices = []
	is_darmawan_active = false

	var spec: Dictionary = dialogues_by_npc.get(npc_id, {})
	var disp_name: String = str(spec.get("displayName", npc_id))
	var role: String = str(spec.get("role", "Warga Lembah"))
	speaker_label.text = "%s · %s" % [disp_name, role]

	var p_path: String = str(spec.get("portraitPath", ""))
	if not p_path.is_empty() and ResourceLoader.exists(p_path):
		portrait_rect.texture = load(p_path) as Texture2D
		portrait_rect.visible = true
	else:
		portrait_rect.visible = false

	var greeting: String = str(spec.get("greetingsByTime", {}).get(time_of_day, "Halo penjelajah Lembah Kabut!"))
	var darmawan_choice: Variant = gs.state.get("storyProgress", {}).get("darmawanResolvedChoice", null) if gs else null
	var reaction_text: String = str(spec.get("darmawanReactions", {}).get(str(darmawan_choice), "")) if darmawan_choice != null else ""
	_pages.clear()
	_pages.append(greeting)
	if not reaction_text.is_empty():
		_pages.append(reaction_text)
	_page_idx = 0
	quest_row.visible = false
	reject_btn.visible = false
	_clear_choices_box()

	if gs:
		var ch: Dictionary = gs.get_active_story_chapter()
		if not ch.is_empty() and str(ch.get("npcId", "")) == npc_id:
			var ord: Dictionary = ch.get("order", {})
			active_order_id = str(ord.get("orderId", ""))
			_active_chapter_id = str(ch.get("chapterId", ""))
			_active_choices = ch.get("choices", [])
			var day_num: int = int(ch.get("dayRequired", 1))
			var headline: String = str(ch.get("headline", ""))
			var raw_pages: Array = ch.get("dialoguePages", [])
			_pages = []
			if raw_pages.is_empty():
				_pages.append("[Misi Hari %d: %s]\n\"%s\"" % [day_num, headline, str(ch.get("dialogueIntro", greeting))])
			else:
				for p_idx in range(raw_pages.size()):
					var prefix: String = "[Misi Hari %d: %s]\n" % [day_num, headline] if p_idx == 0 else ""
					_pages.append("%s\"%s\"" % [prefix, str(raw_pages[p_idx])])
			if not reaction_text.is_empty():
				_pages[_pages.size() - 1] += "\n\n[Gema Pilihan Balai Kota]: \"%s\"" % reaction_text
			_populate_eligible(gs, ord)
			deliver_btn.text = "Serahkan Misi"
			deliver_btn.disabled = (specimen_select.item_count == 0 or specimen_select.get_item_metadata(0) == null)
			quest_row.visible = true
		elif npc_id == "NPC_darmawan":
			var dilemma: Dictionary = gs.get_active_darmawan_dilemma()
			if not dilemma.is_empty():
				is_darmawan_active = true
				active_order_id = str(dilemma.get("eventId", ""))
				_pages = ["\"%s\"" % str(dilemma.get("prompt", greeting))]
				var d_ord := {"minRarity": "RARE", "requiredTags": [], "exactSpeciesId": null, "isNarrativeVip": true, "isDarmawanOffer": true}
				_populate_eligible(gs, d_ord)
				deliver_btn.text = "Terima (4x Koin)"
				deliver_btn.disabled = (specimen_select.item_count == 0 or specimen_select.get_item_metadata(0) == null)
				reject_btn.visible = true
				quest_row.visible = true

	_render_current_page()
	visible = true


func _render_current_page() -> void:
	var total: int = maxi(1, _pages.size())
	_page_idx = clampi(_page_idx, 0, total - 1)
	body_label.text = _pages[_page_idx]
	var has_more_pages: bool = (_page_idx < total - 1)
	if is_instance_valid(page_counter_label):
		page_counter_label.visible = (total > 1)
		page_counter_label.text = "Hal %d/%d" % [_page_idx + 1, total]
	if is_instance_valid(next_page_btn):
		next_page_btn.visible = has_more_pages
	_refresh_choices_for_page(not has_more_pages)


func _refresh_choices_for_page(is_last_page: bool) -> void:
	_clear_choices_box()
	if not is_instance_valid(choices_box) or not is_last_page or _active_choices.is_empty():
		return
	var gs := get_node_or_null("/root/GameStateService")
	var chosen_map: Dictionary = gs.state.get("storyProgress", {}).get("dialogueChoices", {}) if gs else {}
	if not _active_chapter_id.is_empty() and chosen_map.has(_active_chapter_id):
		return
	for c_raw in _active_choices:
		var c: Dictionary = c_raw as Dictionary
		var c_id: String = str(c.get("choiceId", ""))
		var c_label: String = str(c.get("label", c_id))
		var t_delta: int = int(c.get("trustDelta", 1))
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 36)
		btn.text = "💬 " + c_label
		UiNavStyleHelper.style_back_button(btn)
		btn.pressed.connect(func() -> void: _on_branch_choice_selected(c_id, c_label, t_delta))
		choices_box.add_child(btn)
	choices_box.visible = (choices_box.get_child_count() > 0)


func _on_branch_choice_selected(choice_id: String, choice_label: String, trust_delta: int) -> void:
	var gs := get_node_or_null("/root/GameStateService")
	if gs and gs.has_method("record_dialogue_choice"):
		gs.record_dialogue_choice(_active_chapter_id, current_npc_id, choice_id, trust_delta)
	_clear_choices_box()
	body_label.text += "\n\n[Kamu berkata: \"%s\" · Kedekatan +%d]" % [choice_label, trust_delta]


func _clear_choices_box() -> void:
	if is_instance_valid(choices_box):
		for child in choices_box.get_children():
			child.queue_free()
		choices_box.visible = false


func _on_next_page_pressed() -> void:
	if _page_idx < _pages.size() - 1:
		_page_idx += 1
		_render_current_page()


func _populate_eligible(gs: Node, order: Dictionary) -> void:
	specimen_select.clear()
	for inst_raw in gs.get_owned_insects():
		var inst: Dictionary = inst_raw as Dictionary
		var sp_id: String = str(inst.get("speciesId", ""))
		var def: Dictionary = gs.get_species_def(sp_id)
		var ev: Dictionary = gs.evaluate_order_sale(order, inst, def)
		if bool(ev.get("isEligible", false)):
			var idx: int = specimen_select.item_count
			specimen_select.add_item("%s [%s] (+%d K)" % [str(def.get("commonName", sp_id)), str(inst.get("rarity", "")), int(ev.get("coinsEarned", 0))])
			specimen_select.set_item_metadata(idx, str(inst.get("instanceId", "")))
	if specimen_select.item_count == 0:
		specimen_select.add_item("Belum ada Imago sesuai syarat")
		specimen_select.set_item_metadata(0, null)


func _on_deliver_pressed() -> void:
	var gs := get_node_or_null("/root/GameStateService")
	if not gs or active_order_id.is_empty():
		return
	var meta_id: Variant = specimen_select.get_selected_metadata()
	if meta_id == null:
		return
	var res: Dictionary = gs.fulfill_order(active_order_id, str(meta_id))
	_clear_choices_box()
	if is_instance_valid(next_page_btn):
		next_page_btn.visible = false
	body_label.text = str(res.get("message", ""))
	if bool(res.get("ok", false)):
		quest_row.visible = false


func _on_reject_pressed() -> void:
	var gs := get_node_or_null("/root/GameStateService")
	if not gs:
		return
	var res: Dictionary = gs.reject_darmawan_offer()
	_clear_choices_box()
	if is_instance_valid(next_page_btn):
		next_page_btn.visible = false
	body_label.text = str(res.get("message", ""))
	if bool(res.get("ok", false)):
		quest_row.visible = false


func _on_close_pressed() -> void:
	visible = false
	dialogue_closed.emit()
