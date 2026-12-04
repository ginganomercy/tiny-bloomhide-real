class_name StoryJournalModalController
extends PanelContainer

## Botanical field journal modal presenting active story missions, Act I-IV timeline,
## 6-NPC trust profiles, and Grandpa Ardi's 7 collectible diary fragments.

signal journal_closed
signal replay_prologue_requested

const BotanicalTheme = preload("res://scripts/ui/BotanicalTheme.gd")
const UiNavStyleHelper = preload("res://scripts/ui/UiNavStyleHelper.gd")
const DIALOGUES_JSON_PATH := "res://data/overworld_dialogues.json"
const NPC_DISPLAY_ORDER := ["NPC_sekar", "NPC_bram", "NPC_mira", "NPC_laksmi", "NPC_raka", "NPC_darmawan"]

var _gs: Node = null
var _active_tab: String = "MISSION"
var _npc_specs: Dictionary = {}

@onready var tab_mission_btn: Button = %TabMissionBtn
@onready var tab_acts_btn: Button = %TabActsBtn
@onready var tab_npcs_btn: Button = %TabNpcsBtn
@onready var tab_diary_btn: Button = %TabDiaryBtn
@onready var body_vbox: VBoxContainer = %JournalBodyVBox
@onready var replay_btn: Button = %ReplayPrologueBtn
@onready var close_btn: Button = %JournalCloseBtn


func _ready() -> void:
	if FileAccess.file_exists(DIALOGUES_JSON_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIALOGUES_JSON_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			_npc_specs = (parsed as Dictionary).get("npcs", {})

	if is_instance_valid(tab_mission_btn):
		tab_mission_btn.pressed.connect(func() -> void: switch_tab("MISSION"))
	if is_instance_valid(tab_acts_btn):
		tab_acts_btn.pressed.connect(func() -> void: switch_tab("ACTS"))
	if is_instance_valid(tab_npcs_btn):
		tab_npcs_btn.pressed.connect(func() -> void: switch_tab("NPCS"))
	if is_instance_valid(tab_diary_btn):
		tab_diary_btn.pressed.connect(func() -> void: switch_tab("DIARY"))
	if is_instance_valid(replay_btn):
		UiNavStyleHelper.style_back_button(replay_btn)
		replay_btn.pressed.connect(_on_replay_pressed)
	if is_instance_valid(close_btn):
		close_btn.pressed.connect(close_modal)
	_sync_tab_styles()


## Opens the Story Journal synced with current GameStateService progress on the specified tab.
func open_modal(gs: Node, initial_tab: String = "MISSION") -> void:
	_gs = gs
	_active_tab = initial_tab
	_sync_tab_styles()
	_rebuild_body()
	visible = true


## Closes the Story Journal modal and emits journal_closed.
func close_modal() -> void:
	visible = false
	journal_closed.emit()


## Switches the active journal tab ("MISSION", "ACTS", "NPCS", or "DIARY") and re-renders cards.
func switch_tab(tab_key: String) -> void:
	_active_tab = tab_key
	_sync_tab_styles()
	_rebuild_body()


func _sync_tab_styles() -> void:
	UiNavStyleHelper.style_segmented_tab(tab_mission_btn, _active_tab == "MISSION")
	UiNavStyleHelper.style_segmented_tab(tab_acts_btn, _active_tab == "ACTS")
	UiNavStyleHelper.style_segmented_tab(tab_npcs_btn, _active_tab == "NPCS")
	UiNavStyleHelper.style_segmented_tab(tab_diary_btn, _active_tab == "DIARY")


func _rebuild_body() -> void:
	if not is_instance_valid(body_vbox):
		return
	for c in body_vbox.get_children():
		body_vbox.remove_child(c)
		c.queue_free()

	if not _gs:
		body_vbox.add_child(BotanicalTheme.make_label("Data cerita belum dimuat.", 13, BotanicalTheme.COLOR_INK_SUBTLE))
		return

	match _active_tab:
		"MISSION":
			_render_mission_tab()
		"ACTS":
			_render_acts_tab()
		"NPCS":
			_render_npcs_tab()
		"DIARY":
			_render_diary_tab()


func _render_mission_tab() -> void:
	var progress: Dictionary = _gs.state.get("storyProgress", {})
	var ch: Dictionary = _gs.get_active_story_chapter()
	var act_title: String = _gs.get_active_act_title() if _gs.has_method("get_active_act_title") else "Babak I"
	body_vbox.add_child(BotanicalTheme.make_label("Babak Aktif: %s · Hari %d" % [act_title, int(progress.get("currentDay", 1))], 14, BotanicalTheme.COLOR_BRAND_ORCHID_PURPLE))

	if ch.is_empty():
		var sanctuary_done: bool = bool(progress.get("epilogueCompleted", false))
		var badge_note: String = "Lencana Master Penjaga Lembah Aktif!" if sanctuary_done else "Klimaks Puncak Anggrek selesai! Temui Peta Lembah untuk membuka Festival Epilog."
		_add_card(
			"🌸 Mode Sanctuary Bebas · %s" % ("Penjaga Abadi" if sanctuary_done else "Siap Dirayakan"),
			"%s Nikmati konservatori tanpa batas waktu untuk melengkapi seluruh Atlas, menangkarkan Morph Mythic, dan menjaga harmoni 5 bioma." % badge_note,
			BotanicalTheme.COLOR_INK_SUCCESS
		)
	else:
		var reward_parts: Array[String] = ["+%d Koin" % int(ch.get("rewardBonusCoins", 0))]
		if int(ch.get("terrariumSlotUpgrade", 0)) > 0:
			reward_parts.append("+%d Slot Terarium" % int(ch.get("terrariumSlotUpgrade", 0)))
		if not str(ch.get("rewardDietTag", "")).is_empty():
			reward_parts.append("Resep " + str(ch.get("rewardDietTag", "")))
		if not str(ch.get("rewardDiaryId", "")).is_empty():
			reward_parts.append("Halaman Diari Baru")
		var desc := "Pemberi Misi: %s (%s)\nTujuan: %s\nHadiah: %s" % [
			str(ch.get("npcName", "")),
			str(ch.get("npcRole", "")),
			str(ch.get("objectiveHint", ch.get("dialogueIntro", ""))),
			", ".join(reward_parts)
		]
		_add_card("Misi Hari %d · %s" % [int(ch.get("dayRequired", 1)), str(ch.get("headline", ""))], desc, BotanicalTheme.COLOR_BORDER_TERRA)

	var dilemma: Dictionary = _gs.get_active_darmawan_dilemma()
	var darmawan_choice: Variant = progress.get("darmawanResolvedChoice", null)
	if not dilemma.is_empty():
		_add_card("⚖ Dilema Tuan Darmawan Menunggu!", str(dilemma.get("prompt", "")), BotanicalTheme.COLOR_BRAND_ORCHID_PINK)
	elif str(darmawan_choice) == "REJECTED":
		_add_card("🛡 Sikap Moral: Menolak Tawaran Darmawan", "Seluruh bioma lembah mendapat +10% Vitalitas dan Dr. Mira Halim memercayaimu sepenuhnya (+2 Trust).", BotanicalTheme.COLOR_INK_SUCCESS)
	elif str(darmawan_choice) == "ACCEPTED":
		_add_card("⚖ Sikap Moral: Kompromi Kolektor (Menunggu Tebusan)", "Tekanan kolektor sempat menurunkan vitalitas bioma (-5%). Buktikan dedikasi konservasimu lewat Puncak Anggrek di Babak IV!", BotanicalTheme.COLOR_BRAND_LIP_GOLD)


func _render_acts_tab() -> void:
	var acts: Array = _gs.get_campaign_acts() if _gs.has_method("get_campaign_acts") else []
	for act_raw in acts:
		var act: Dictionary = act_raw as Dictionary
		var status_str: String = "✓ Selesai" if bool(act.get("isCompleted", false)) else ("● Berjalan" if bool(act.get("isUnlocked", false)) else "🔒 Terkunci")
		var title_line := "%s [%s · %d/%d]" % [
			str(act.get("title", "")),
			status_str,
			int(act.get("completedCount", 0)),
			int(act.get("totalCount", 0))
		]
		var desc := "%s\n%s" % [str(act.get("subtitle", "")), str(act.get("summary", ""))]
		var col: Color = BotanicalTheme.COLOR_INK_SUCCESS if bool(act.get("isCompleted", false)) else BotanicalTheme.COLOR_INK_DARK
		_add_card(title_line, desc, col)

	var progress: Dictionary = _gs.state.get("storyProgress", {})
	var ep_done: bool = bool(progress.get("epilogueCompleted", false))
	var ep_open: bool = bool(progress.get("epilogueUnlocked", false))
	var ep_status: String = "✓ Selesai · Sanctuary Aktif" if ep_done else ("✨ Siap Dirayakan di Peta" if ep_open else "🔒 Selesaikan Babak IV")
	_add_card(
		"Epilog — Festival Mekarnya Lembah Kabut [%s]" % ep_status,
		"Pembukaan Lencana Master Penjaga Lembah dan transisi menuju Konservatori Sanctuary Abadi.",
		BotanicalTheme.COLOR_BRAND_LIP_GOLD if (ep_done or ep_open) else BotanicalTheme.COLOR_INK_SUBTLE
	)


func _render_npcs_tab() -> void:
	var trust_map: Dictionary = _gs.state.get("storyProgress", {}).get("npcTrust", {})
	for npc_id in NPC_DISPLAY_ORDER:
		var spec: Dictionary = _npc_specs.get(npc_id, {})
		if spec.is_empty():
			continue
		var trust_pts: int = int(trust_map.get(npc_id, 0))
		var hearts: String = "♥".repeat(clampi(trust_pts + 1, 1, 5))
		var title := "%s · %s" % [str(spec.get("displayName", npc_id)), str(spec.get("role", ""))]
		var body := "Kedekatan: %s (Poin: %d)\nCatatan: \"%s\"" % [hearts, trust_pts, str(spec.get("greetingsByTime", {}).get("DAY", ""))]
		_add_card(title, body, BotanicalTheme.COLOR_BORDER_TERRA, str(spec.get("portraitPath", "")))


func _render_diary_tab() -> void:
	var entries: Array = _gs.get_diary_entries() if _gs.has_method("get_diary_entries") else []
	for d_raw in entries:
		var d: Dictionary = d_raw as Dictionary
		var is_open: bool = bool(d.get("unlocked", false))
		var title: String = str(d.get("title", "Catatan")) if is_open else "Halaman %d · 🔒 Terkunci" % int(d.get("pageNumber", 1))
		var txt: String = str(d.get("text", "")) if is_open else "Selesaikan misi warga Lembah Kabut untuk membuka catatan rahasia Kakek Ardi."
		var col: Color = BotanicalTheme.COLOR_BRAND_ORCHID_PURPLE if is_open else BotanicalTheme.COLOR_INK_SUBTLE
		_add_card(title, txt, col)


func _add_card(title_txt: String, body_txt: String, title_col: Color, icon_path: String = "") -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", BotanicalTheme.make_card_style(false))
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	panel.add_child(hbox)

	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		var tex_rect := TextureRect.new()
		tex_rect.texture = load(icon_path) as Texture2D
		tex_rect.custom_minimum_size = Vector2(48, 48)
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hbox.add_child(tex_rect)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 4)
	hbox.add_child(vbox)

	var lbl_t := BotanicalTheme.make_label(title_txt, 14, title_col)
	lbl_t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(lbl_t)

	var lbl_b := BotanicalTheme.make_label(body_txt, 12, BotanicalTheme.COLOR_INK_DARK)
	lbl_b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(lbl_b)

	body_vbox.add_child(panel)


func _on_replay_pressed() -> void:
	close_modal()
	replay_prologue_requested.emit()
