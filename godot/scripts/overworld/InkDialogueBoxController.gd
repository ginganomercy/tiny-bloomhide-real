class_name InkDialogueBoxController
extends PanelContainer

## Pokémon-style × Bold-Ink Chibi dialogue box overlay for Overworld NPCs & route signposts.
## Supports inline delivery for active Act I Story Chapters and Tuan Darmawan's moral dilemma.

signal dialogue_closed

const DIALOGUES_JSON_PATH := "res://data/overworld_dialogues.json"

var dialogues_by_npc: Dictionary = {}
var current_npc_id: String = ""
var active_order_id: String = ""
var is_darmawan_active: bool = false

@onready var portrait_rect: TextureRect = %PortraitRect
@onready var speaker_label: Label = %SpeakerLabel
@onready var body_label: Label = %BodyLabel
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
	is_darmawan_active = false
	portrait_rect.visible = false
	quest_row.visible = false
	speaker_label.text = title
	body_label.text = text
	visible = true


## Opens dialogue for an Overworld NPC, attaching active story orders or Darmawan's dilemma if eligible.
func open_npc_dialogue(gs: Node, npc_id: String, time_of_day: String) -> void:
	current_npc_id = npc_id
	active_order_id = ""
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
	body_label.text = greeting
	quest_row.visible = false
	reject_btn.visible = false

	if gs:
		var ch: Dictionary = gs.get_active_story_chapter()
		if not ch.is_empty() and str(ch.get("npcId", "")) == npc_id:
			var ord: Dictionary = ch.get("order", {})
			active_order_id = str(ord.get("orderId", ""))
			body_label.text = "[Misi Cerita Hari %d: %s]\n\"%s\"" % [
				int(ch.get("dayRequired", 1)),
				str(ch.get("headline", "")),
				str(ch.get("dialogueIntro", greeting))
			]
			_populate_eligible(gs, ord)
			deliver_btn.text = "Serahkan Misi"
			deliver_btn.disabled = (specimen_select.item_count == 0 or specimen_select.get_item_metadata(0) == null)
			quest_row.visible = true
		elif npc_id == "NPC_darmawan":
			var dilemma: Dictionary = gs.get_active_darmawan_dilemma()
			if not dilemma.is_empty():
				is_darmawan_active = true
				active_order_id = str(dilemma.get("eventId", ""))
				body_label.text = "\"%s\"" % str(dilemma.get("prompt", greeting))
				var d_ord := {"minRarity": "RARE", "requiredTags": [], "exactSpeciesId": null, "isNarrativeVip": true, "isDarmawanOffer": true}
				_populate_eligible(gs, d_ord)
				deliver_btn.text = "Terima (4x Koin)"
				deliver_btn.disabled = (specimen_select.item_count == 0 or specimen_select.get_item_metadata(0) == null)
				reject_btn.visible = true
				quest_row.visible = true

	visible = true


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
	body_label.text = str(res.get("message", ""))
	if bool(res.get("ok", false)):
		quest_row.visible = false


func _on_reject_pressed() -> void:
	var gs := get_node_or_null("/root/GameStateService")
	if not gs:
		return
	var res: Dictionary = gs.reject_darmawan_offer()
	body_label.text = str(res.get("message", ""))
	if bool(res.get("ok", false)):
		quest_row.visible = false


func _on_close_pressed() -> void:
	visible = false
	dialogue_closed.emit()
