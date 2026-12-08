class_name InkDialogueBoxController
extends PanelContainer

## Citampi-style Visual Novel × Bold-Ink Chibi dialogue stage overlay for Overworld NPCs & signposts.
## Displays large Bust-Up portraits above the dialogue card with dual-speaker focus, slide-in animation,
## multi-page navigation, branching choices, inline quest delivery, and Darmawan dilemma controls.

signal dialogue_closed

const DIALOGUES_JSON_PATH := "res://data/overworld_dialogues.json"
const PLAYER_CAST_KEY := "Player_naturalist"
const DEFAULT_ACCENT_HEX := "#8C4025"
const ACTIVE_PORTRAIT_MODULATE := Color(1.0, 1.0, 1.0, 1.0)
const PASSIVE_PORTRAIT_MODULATE := Color(0.72, 0.70, 0.68, 0.92)
const ENTRANCE_OFFSET_Y_PX: float = 24.0
const ENTRANCE_DURATION_SEC: float = 0.22
const TALK_BOUNCE_PX: float = 6.0
const TALK_BOUNCE_SEC: float = 0.14
const UiNavStyleHelper = preload("res://scripts/ui/UiNavStyleHelper.gd")
const PortraitChoreographer = preload("res://scripts/ui/PortraitChoreographer.gd")
const BondingController = preload("res://scripts/overworld/DialogueBondingController.gd")

var dialogues_by_npc: Dictionary = {}
var cast_profiles: Dictionary = {}
var current_npc_id: String = ""
var active_order_id: String = ""
var is_darmawan_active: bool = false
var _pages: Array[String] = []
var _page_moods: Array = []
var _page_idx: int = 0
var _active_chapter_id: String = ""
var _active_choices: Array = []
var _gs: Node = null
var _current_npc_spec: Dictionary = {}
var _pending_heart_event: Dictionary = {}
var _playing_heart_event: Dictionary = {}
var _npc_shader_mat: ShaderMaterial = null
var _player_shader_mat: ShaderMaterial = null
var _npc_blink_state: Dictionary = {"timer": 2.4, "blinking": false}
var _player_blink_state: Dictionary = {"timer": 3.7, "blinking": false}

@onready var portrait_stage: HBoxContainer = get_node_or_null("%PortraitStage") as HBoxContainer
@onready var portrait_rect: TextureRect = %PortraitRect
@onready var player_portrait_rect: TextureRect = get_node_or_null("%PlayerPortraitRect") as TextureRect
@onready var speaker_badge: PanelContainer = get_node_or_null("%SpeakerBadge") as PanelContainer
@onready var speaker_label: Label = %SpeakerLabel
@onready var role_label: Label = get_node_or_null("%RoleLabel") as Label
@onready var page_counter_label: Label = get_node_or_null("%PageCounterLabel") as Label
@onready var next_page_btn: Button = get_node_or_null("%NextPageBtn") as Button
@onready var body_label: Label = %BodyLabel
@onready var choices_box: VBoxContainer = get_node_or_null("%ChoicesBox") as VBoxContainer
@onready var quest_row: HBoxContainer = %QuestRow
@onready var specimen_select: OptionButton = %SpecimenSelect
@onready var deliver_btn: Button = %DeliverBtn
@onready var reject_btn: Button = %RejectBtn
@onready var social_row: HBoxContainer = get_node_or_null("%SocialRow") as HBoxContainer
@onready var chatter_btn: Button = get_node_or_null("%ChatterBtn") as Button
@onready var heart_event_btn: Button = get_node_or_null("%HeartEventBtn") as Button
@onready var show_specimen_select: OptionButton = get_node_or_null("%ShowSpecimenSelect") as OptionButton
@onready var show_specimen_btn: Button = get_node_or_null("%ShowSpecimenBtn") as Button


## Loads localized NPC greeting, bust portrait paths, and protagonist cast metadata from JSON.
func _ready() -> void:
	if FileAccess.file_exists(DIALOGUES_JSON_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIALOGUES_JSON_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			var root_dict: Dictionary = parsed as Dictionary
			dialogues_by_npc = root_dict.get("npcs", {})
			cast_profiles = root_dict.get("castProfiles", {})


func _process(delta: float) -> void:
	if not visible:
		return
	PortraitChoreographer.step_blink(_npc_shader_mat, _npc_blink_state, delta)
	PortraitChoreographer.step_blink(_player_shader_mat, _player_blink_state, delta)


## Displays a concise field signpost or ecological notice overlay without character stage portraits.
func open_signpost(title: String, text: String) -> void:
	current_npc_id = ""
	active_order_id = ""
	_active_chapter_id = ""
	_active_choices = []
	_current_npc_spec = {}
	_pages.clear()
	_page_moods.clear()
	_pages.append(text)
	_page_moods.append({"emotion": "NEUTRAL", "emote": "NONE", "posture": "IDLE_BREATH"})
	_page_idx = 0
	is_darmawan_active = false
	if is_instance_valid(portrait_stage):
		portrait_stage.visible = false
	portrait_rect.visible = false
	if is_instance_valid(player_portrait_rect):
		player_portrait_rect.visible = false
	if is_instance_valid(role_label):
		role_label.visible = false
	_apply_speaker_badge_color(DEFAULT_ACCENT_HEX)
	quest_row.visible = false
	if is_instance_valid(social_row):
		social_row.visible = false
	_pending_heart_event = {}
	_playing_heart_event = {}
	_clear_choices_box()
	speaker_label.text = title
	_render_current_page()
	visible = true


## Opens Citampi-style large portrait dialogue for an Overworld NPC with multi-page story or dilemma controls.
func open_npc_dialogue(gs: Node, npc_id: String, time_of_day: String) -> void:
	_gs = gs
	current_npc_id = npc_id
	active_order_id = ""
	_active_chapter_id = ""
	_active_choices = []
	is_darmawan_active = false

	var spec: Dictionary = dialogues_by_npc.get(npc_id, {})
	_current_npc_spec = spec
	var disp_name: String = str(spec.get("displayName", npc_id))
	var role: String = str(spec.get("role", "Warga Lembah"))
	speaker_label.text = disp_name
	if is_instance_valid(role_label):
		role_label.text = role
		role_label.visible = true
	var accent_hex: String = str(spec.get("accentHex", DEFAULT_ACCENT_HEX))
	_apply_speaker_badge_color(accent_hex)

	var npc_tex: Texture2D = PortraitChoreographer.resolve_expression_texture(npc_id, "NEUTRAL", spec)
	if is_instance_valid(portrait_stage):
		portrait_stage.visible = (npc_tex != null)
	if npc_tex != null:
		portrait_rect.texture = npc_tex
		portrait_rect.modulate = ACTIVE_PORTRAIT_MODULATE
		portrait_rect.visible = true
		_npc_shader_mat = PortraitChoreographer.apply_live_portrait_shader(portrait_rect, "NEUTRAL", accent_hex, false, 0.0)
	else:
		portrait_rect.visible = false
		_npc_shader_mat = null

	var player_spec: Dictionary = cast_profiles.get(PLAYER_CAST_KEY, {}) as Dictionary
	var player_tex: Texture2D = PortraitChoreographer.resolve_expression_texture(PLAYER_CAST_KEY, "NEUTRAL", player_spec)
	if is_instance_valid(player_portrait_rect):
		if player_tex != null:
			player_portrait_rect.texture = player_tex
			player_portrait_rect.modulate = PASSIVE_PORTRAIT_MODULATE
			player_portrait_rect.visible = true
			_player_shader_mat = PortraitChoreographer.apply_live_portrait_shader(
				player_portrait_rect,
				"NEUTRAL",
				str(player_spec.get("accentHex", DEFAULT_ACCENT_HEX)),
				true,
				1.9
			)
		else:
			player_portrait_rect.visible = false
			_player_shader_mat = null

	var greeting: String = str(spec.get("greetingsByTime", {}).get(time_of_day, "Halo penjelajah Lembah Kabut!"))
	var greeting_mood: Dictionary = spec.get("greetingsMetaByTime", {}).get(time_of_day, {}) as Dictionary
	var darmawan_choice: Variant = gs.state.get("storyProgress", {}).get("darmawanResolvedChoice", null) if gs else null
	var reaction_text: String = str(spec.get("darmawanReactions", {}).get(str(darmawan_choice), "")) if darmawan_choice != null else ""
	var reaction_mood: Dictionary = spec.get("darmawanReactionsMeta", {}).get(str(darmawan_choice), {}) as Dictionary if darmawan_choice != null else {}
	_pages.clear()
	_page_moods.clear()
	_pages.append(greeting)
	_page_moods.append(greeting_mood)
	if not reaction_text.is_empty():
		_pages.append(reaction_text)
		_page_moods.append(reaction_mood)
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
			var raw_moods: Array = ch.get("dialoguePageMoods", [])
			_pages.clear()
			_page_moods.clear()
			if raw_pages.is_empty():
				_pages.append("[Misi Hari %d: %s]\n\"%s\"" % [day_num, headline, str(ch.get("dialogueIntro", greeting))])
				_page_moods.append(greeting_mood)
			else:
				for p_idx in range(raw_pages.size()):
					var prefix: String = "[Misi Hari %d: %s]\n" % [day_num, headline] if p_idx == 0 else ""
					_pages.append("%s\"%s\"" % [prefix, str(raw_pages[p_idx])])
					var m_entry: Dictionary = (raw_moods[p_idx] as Dictionary) if p_idx < raw_moods.size() else {}
					_page_moods.append(m_entry)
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
				_pages.clear()
				_page_moods.clear()
				_pages.append("\"%s\"" % str(dilemma.get("prompt", greeting)))
				_page_moods.append(dilemma)
				var d_ord := {"minRarity": "RARE", "requiredTags": [], "exactSpeciesId": null, "isNarrativeVip": true, "isDarmawanOffer": true}
				_populate_eligible(gs, d_ord)
				deliver_btn.text = "Terima (4x Koin)"
				deliver_btn.disabled = (specimen_select.item_count == 0 or specimen_select.get_item_metadata(0) == null)
				reject_btn.visible = true
				quest_row.visible = true

	_pending_heart_event = BondingController.refresh_social_row(
		social_row, chatter_btn, heart_event_btn, show_specimen_select, show_specimen_btn, gs, npc_id, spec
	)
	_playing_heart_event = {}
	_render_current_page()
	visible = true
	_animate_stage_entrance()


func _apply_speaker_badge_color(accent_hex: String) -> void:
	if not is_instance_valid(speaker_badge):
		return
	var sb := speaker_badge.get_theme_stylebox("panel") as StyleBoxFlat
	if sb:
		var custom_sb := sb.duplicate() as StyleBoxFlat
		custom_sb.bg_color = Color.from_string(accent_hex, Color(0.549, 0.247, 0.145, 1.0))
		speaker_badge.add_theme_stylebox_override("panel", custom_sb)


func _animate_stage_entrance() -> void:
	if is_instance_valid(portrait_stage) and portrait_stage.visible:
		portrait_stage.modulate.a = 0.0
		var base_y: float = portrait_stage.position.y
		portrait_stage.position.y = base_y + ENTRANCE_OFFSET_Y_PX
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(portrait_stage, "modulate:a", 1.0, ENTRANCE_DURATION_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(portrait_stage, "position:y", base_y, ENTRANCE_DURATION_SEC).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _bounce_portrait(target: TextureRect) -> void:
	if not is_instance_valid(target) or not target.visible:
		return
	var base_y: float = target.position.y
	var tw := create_tween()
	tw.tween_property(target, "position:y", base_y - TALK_BOUNCE_PX, TALK_BOUNCE_SEC * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(target, "position:y", base_y, TALK_BOUNCE_SEC * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _render_current_page() -> void:
	var total: int = maxi(1, _pages.size())
	_page_idx = clampi(_page_idx, 0, total - 1)
	body_label.text = _pages[_page_idx]
	_apply_page_expression()
	var has_more_pages: bool = (_page_idx < total - 1)
	if is_instance_valid(page_counter_label):
		page_counter_label.visible = (total > 1)
		page_counter_label.text = "Hal %d/%d" % [_page_idx + 1, total]
	if is_instance_valid(next_page_btn):
		next_page_btn.visible = has_more_pages
	if not has_more_pages and not _playing_heart_event.is_empty():
		var gs := _resolve_gs()
		if gs and gs.has_method("complete_heart_event"):
			var res: Dictionary = gs.complete_heart_event(current_npc_id, _playing_heart_event)
			if bool(res.get("changed", false)):
				body_label.text += "\n\n[♥ Kisah Hati Selesai · Kedekatan +%d · +%d Koin]" % [
					int(res.get("trustReward", 1)),
					int(res.get("coinsReward", 60))
				]
			_playing_heart_event = {}
			_pending_heart_event = BondingController.refresh_social_row(
				social_row, chatter_btn, heart_event_btn, show_specimen_select, show_specimen_btn, gs, current_npc_id, _current_npc_spec
			)
	_refresh_choices_for_page(not has_more_pages)


func _apply_page_expression() -> void:
	if current_npc_id.is_empty() or not is_instance_valid(portrait_rect) or not portrait_rect.visible:
		return
	var mood: Dictionary = (_page_moods[_page_idx] as Dictionary) if _page_idx < _page_moods.size() else {}
	var emotion: String = str(mood.get("emotion", "NEUTRAL"))
	var emote: String = str(mood.get("emote", "NONE"))
	var posture: String = str(mood.get("posture", "IDLE_BREATH"))
	var expr_tex: Texture2D = PortraitChoreographer.resolve_expression_texture(current_npc_id, emotion, _current_npc_spec)
	if expr_tex != null:
		portrait_rect.texture = expr_tex
	var accent_hex: String = str(_current_npc_spec.get("accentHex", DEFAULT_ACCENT_HEX))
	_npc_shader_mat = PortraitChoreographer.apply_live_portrait_shader(portrait_rect, emotion, accent_hex, false, 0.0)
	PortraitChoreographer.spawn_emote_bubble(self, portrait_rect, emote, false)
	PortraitChoreographer.play_posture(self, portrait_rect, posture)


func _refresh_choices_for_page(is_last_page: bool) -> void:
	_clear_choices_box()
	if not is_instance_valid(choices_box) or not is_last_page or _active_choices.is_empty():
		return
	var gs := _resolve_gs()
	var chosen_map: Dictionary = gs.state.get("storyProgress", {}).get("dialogueChoices", {}) if gs else {}
	if not _active_chapter_id.is_empty() and chosen_map.has(_active_chapter_id):
		return
	for c_raw in _active_choices:
		var c: Dictionary = c_raw as Dictionary
		var c_id: String = str(c.get("choiceId", ""))
		var c_label: String = str(c.get("label", c_id))
		var t_delta: int = int(c.get("trustDelta", 1))
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 38)
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = "💬 " + c_label
		UiNavStyleHelper.style_back_button(btn)
		btn.pressed.connect(func() -> void: _on_branch_choice_selected(c_id, c_label, t_delta))
		choices_box.add_child(btn)
	choices_box.visible = (choices_box.get_child_count() > 0)


func _on_branch_choice_selected(choice_id: String, choice_label: String, trust_delta: int) -> void:
	var gs := _resolve_gs()
	if gs and gs.has_method("record_dialogue_choice"):
		gs.record_dialogue_choice(_active_chapter_id, current_npc_id, choice_id, trust_delta)
	_clear_choices_box()
	body_label.text += "\n\n[Kamu berkata: \"%s\" · Kedekatan +%d]" % [choice_label, trust_delta]
	if is_instance_valid(player_portrait_rect) and player_portrait_rect.visible:
		player_portrait_rect.modulate = ACTIVE_PORTRAIT_MODULATE
		portrait_rect.modulate = PASSIVE_PORTRAIT_MODULATE
		var player_spec: Dictionary = cast_profiles.get(PLAYER_CAST_KEY, {}) as Dictionary
		player_portrait_rect.texture = PortraitChoreographer.resolve_expression_texture(PLAYER_CAST_KEY, "HAPPY", player_spec)
		_player_shader_mat = PortraitChoreographer.apply_live_portrait_shader(
			player_portrait_rect,
			"HAPPY",
			str(player_spec.get("accentHex", DEFAULT_ACCENT_HEX)),
			false,
			1.9
		)
		PortraitChoreographer.spawn_emote_bubble(self, player_portrait_rect, "SPARKLE", true)
		PortraitChoreographer.play_posture(self, player_portrait_rect, "JOY_HOP")


func _clear_choices_box() -> void:
	if is_instance_valid(choices_box):
		for child in choices_box.get_children():
			child.queue_free()
		choices_box.visible = false


func _on_next_page_pressed() -> void:
	if _page_idx < _pages.size() - 1:
		_page_idx += 1
		if is_instance_valid(player_portrait_rect) and player_portrait_rect.visible:
			player_portrait_rect.modulate = PASSIVE_PORTRAIT_MODULATE
		portrait_rect.modulate = ACTIVE_PORTRAIT_MODULATE
		_bounce_portrait(portrait_rect)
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
	var gs := _resolve_gs()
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
		portrait_rect.texture = PortraitChoreographer.resolve_expression_texture(current_npc_id, "HAPPY", _current_npc_spec)
		PortraitChoreographer.spawn_emote_bubble(self, portrait_rect, "HEART", false)
		PortraitChoreographer.play_posture(self, portrait_rect, "EXCITED_DOUBLE_HOP")


func _on_reject_pressed() -> void:
	var gs := _resolve_gs()
	if not gs:
		return
	var res: Dictionary = gs.reject_darmawan_offer()
	_clear_choices_box()
	if is_instance_valid(next_page_btn):
		next_page_btn.visible = false
	body_label.text = str(res.get("message", ""))
	if bool(res.get("ok", false)):
		quest_row.visible = false
		if is_instance_valid(player_portrait_rect) and player_portrait_rect.visible:
			var player_spec: Dictionary = cast_profiles.get(PLAYER_CAST_KEY, {}) as Dictionary
			player_portrait_rect.modulate = ACTIVE_PORTRAIT_MODULATE
			player_portrait_rect.texture = PortraitChoreographer.resolve_expression_texture(PLAYER_CAST_KEY, "PROUD", player_spec)
			PortraitChoreographer.spawn_emote_bubble(self, player_portrait_rect, "EXCLAIM", true)
			PortraitChoreographer.play_posture(self, player_portrait_rect, "PROUD_SWELL")
		portrait_rect.texture = PortraitChoreographer.resolve_expression_texture(current_npc_id, "SURPRISED", _current_npc_spec)
		PortraitChoreographer.spawn_emote_bubble(self, portrait_rect, "EXCLAIM", false)
		PortraitChoreographer.play_posture(self, portrait_rect, "RECOIL_SHOCK")


func _on_chatter_pressed() -> void:
	var gs := _resolve_gs()
	if not gs or current_npc_id.is_empty():
		return
	var line: Dictionary = gs.next_daily_chatter(current_npc_id, _current_npc_spec) if gs.has_method("next_daily_chatter") else {}
	if line.is_empty():
		return
	_playing_heart_event = {}
	_active_choices = []
	_clear_choices_box()
	_pages = [str(line.get("text", ""))]
	_page_moods = [line]
	_page_idx = 0
	_render_current_page()


func _on_heart_event_pressed() -> void:
	if _pending_heart_event.is_empty():
		return
	var seq: Dictionary = BondingController.build_heart_event_sequence(_pending_heart_event)
	_playing_heart_event = _pending_heart_event
	_active_choices = []
	_clear_choices_box()
	_pages = seq.get("pages", [])
	_page_moods = seq.get("moods", [])
	_page_idx = 0
	_render_current_page()


func _on_show_specimen_pressed() -> void:
	var gs := _resolve_gs()
	if not gs or current_npc_id.is_empty() or not is_instance_valid(show_specimen_select):
		return
	var meta_sp: Variant = show_specimen_select.get_selected_metadata()
	if meta_sp == null:
		return
	var res: Dictionary = gs.show_specimen_to_npc(current_npc_id, str(meta_sp), _current_npc_spec) if gs.has_method("show_specimen_to_npc") else {}
	if not bool(res.get("ok", false)):
		return
	var react: Dictionary = res.get("reaction", {}) as Dictionary
	var suffix := ""
	if int(res.get("trustDelta", 0)) > 0:
		suffix = "\n\n[♥ Kedekatan +%d%s! Total: %d]" % [
			int(res.get("trustDelta", 1)),
			" · Spesimen Favorit!" if bool(res.get("isFavorite", false)) else "",
			int(res.get("newTrust", 0))
		]
	_playing_heart_event = {}
	_active_choices = []
	_clear_choices_box()
	_pages = [str(react.get("text", "Menarik sekali!")) + suffix]
	_page_moods = [react]
	_page_idx = 0
	_pending_heart_event = BondingController.refresh_social_row(
		social_row, chatter_btn, heart_event_btn, show_specimen_select, show_specimen_btn, gs, current_npc_id, _current_npc_spec
	)
	_render_current_page()


func _resolve_gs() -> Node:
	return _gs if is_instance_valid(_gs) else get_node_or_null("/root/GameStateService")


func _on_close_pressed() -> void:
	visible = false
	dialogue_closed.emit()
