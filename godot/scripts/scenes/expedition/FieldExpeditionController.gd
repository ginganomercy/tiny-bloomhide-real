class_name FieldExpeditionController
extends Control

## Sprint 4 Field Expedition & Ecological Vitality Scene.
## Teaches Biome Vitality (Depleted -> Flourishing), Circadian Activity
## (Diurnal vs Nocturnal), Botanical Bait Affinity, & Field Clue Identification.

const BotanicalTheme = preload("res://scripts/ui/BotanicalTheme.gd")

const MANIFEST_JSON_PATH := "res://assets/sprites/manifest.json"
const TERRARIUM_SCENE_PATH := "res://scenes/screens/TerrariumMain.tscn"
const CATALOG_SCENE_PATH := "res://scenes/screens/CollectionCatalog.tscn"
const BREEDING_SHOP_SCENE_PATH := "res://scenes/screens/BreedingShop.tscn"
const VisualRouter = preload("res://scripts/diorama/SceneVisualRouter.gd")
const SWEET_SPOT_MIN_U: float = 0.35
const SWEET_SPOT_MAX_U: float = 0.65
const FLOURISHING_VITALITY_MIN: int = 70

const BIOMES := [
	{"id": "SUNLIT_MEADOW", "title": "Padang Semanggi", "desc": "Kebun bunga hangat penyerbuk & kumbang daun."},
	{"id": "MOSSY_HOLLOW", "title": "Relung Lumut", "desc": "Kayu lapuk & lumut lembap habitat pengurai."},
	{"id": "ORCHID_MIST_RIDGE", "title": "Punggung Anggrek", "desc": "Lereng kabut habitat indikator Belalang Anggrek."},
	{"id": "LANTERN_MARSH", "title": "Rawa Lentera", "desc": "Rawa malam bioluminesen Kunang-kunang & Capung."},
	{"id": "AMBER_CANOPY", "title": "Kanopi Damar Tua", "desc": "Tajuk pohon resin habitat Kumbang Permata & Belalang Ranting."}
]
const TIMES_OF_DAY := [
	{"id": "DAY", "label": "Siang (Diurnal)"},
	{"id": "DUSK", "label": "Senja"},
	{"id": "NIGHT", "label": "Malam (Nokturnal)"}
]
const BAITS := [
	{"tag": "", "label": "Umum"},
	{"tag": "POLLINATOR", "label": "Nektar"},
	{"tag": "DECOMPOSER", "label": "Kayu/Lumut"},
	{"tag": "CAMOUFLAGE", "label": "Anggrek"},
	{"tag": "BIOLUMINESCENT", "label": "Teratai Malam"}
]

var manifest_species: Dictionary = {}
var selected_biome: String = "SUNLIT_MEADOW"
var selected_time: String = "DAY"
var selected_bait_tag: String = ""

var active_encounter: Dictionary = {}
var clue_answered: bool = false
var clue_was_correct: bool = false
var needle_t: float = 0.0
var needle_u: float = 0.5

@onready var conservation_label: Label = %ConservationLabel
@onready var coins_label: Label = %CoinsLabel
@onready var biome_grid: GridContainer = %BiomeCardsGrid
@onready var time_row: HBoxContainer = %TimeRow
@onready var bait_row: HBoxContainer = %BaitRow

@onready var biome_header_label: Label = %BiomeHeaderLabel
@onready var vitality_bar: ProgressBar = %VitalityBar
@onready var drop_table_label: Label = %DropTableLabel
@onready var start_btn: Button = %StartExpeditionBtn
@onready var encounter_panel: PanelContainer = %EncounterPanel
@onready var clue_text_label: Label = %ClueTextLabel
@onready var clue_options_box: VBoxContainer = %ClueOptionsBox
@onready var net_needle: ColorRect = %NetNeedle
@onready var swing_net_btn: Button = %SwingNetBtn
@onready var result_stage_panel: PanelContainer = %ResultStagePanel
@onready var result_sprite: TextureRect = %ResultSprite
@onready var status_note_label: Label = %StatusNoteLabel


## Loads sprite manifest, connects GameStateService signals, and populates expedition UI.
func _ready() -> void:
	if FileAccess.file_exists(MANIFEST_JSON_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_JSON_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			manifest_species = (parsed as Dictionary).get("speciesSprites", {})

	var gs := _get_game_state()
	if gs:
		gs.state_changed.connect(_refresh_all)
	_refresh_all()


func _get_game_state() -> Node:
	return get_node_or_null("/root/GameStateService")


func _process(delta: float) -> void:
	if not active_encounter.is_empty():
		needle_t += delta * 2.4
		needle_u = 0.5 + 0.44 * sin(needle_t)
		net_needle.anchor_left = needle_u
		net_needle.anchor_right = needle_u


func _refresh_all() -> void:
	var gs := _get_game_state()
	if not gs:
		return
	var st: Dictionary = gs.state
	conservation_label.text = "Konservasi: %d" % int(st.get("conservationAlignment", 10))
	coins_label.text = "%d Koin" % int(st.get("coins", 0))

	_rebuild_biome_cards(st.get("biomeVitality", {}))
	_rebuild_prep_buttons()
	_refresh_right_biome_summary(st.get("biomeVitality", {}))


func _rebuild_biome_cards(vit_map: Dictionary) -> void:
	for c in biome_grid.get_children():
		c.queue_free()

	var gs := _get_game_state()
	for b_raw in BIOMES:
		var b: Dictionary = b_raw as Dictionary
		var b_id: String = str(b["id"])
		var vit: int = int(vit_map.get(b_id, 50))
		var drop_info: Dictionary = gs.get_vitality_drop_info(vit)

		var panel := _build_biome_card(b, vit, str(drop_info.get("tier", "RECOVERING")))
		biome_grid.add_child(panel)


## Builds a clickable biome status card styled with shared BotanicalTheme tokens.
func _build_biome_card(biome_def: Dictionary, vit: int, tier_label: String) -> PanelContainer:
	var b_id: String = str(biome_def["id"])
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", BotanicalTheme.make_card_style(b_id == selected_biome, 10, 10, 10))
	panel.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			selected_biome = b_id
			active_encounter = {}
			encounter_panel.visible = false
			_refresh_all()
	)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	vb.add_child(BotanicalTheme.make_label(str(biome_def["title"]), 14, BotanicalTheme.COLOR_INK_DARK))
	vb.add_child(BotanicalTheme.make_label(str(biome_def["desc"]), 11, BotanicalTheme.COLOR_INK_SUBTLE, true))
	var v_color := BotanicalTheme.COLOR_INK_SUCCESS if vit >= FLOURISHING_VITALITY_MIN else BotanicalTheme.COLOR_INK_WARN
	vb.add_child(BotanicalTheme.make_label("Vitality: %d%% (%s)" % [vit, tier_label], 11, v_color))
	return panel


func _rebuild_prep_buttons() -> void:
	for c in time_row.get_children():
		c.queue_free()
	for t_raw in TIMES_OF_DAY:
		var t: Dictionary = t_raw as Dictionary
		var t_id: String = str(t["id"])
		var btn := Button.new()
		btn.text = str(t["label"])
		btn.custom_minimum_size = Vector2(0, 36)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.disabled = (t_id == selected_time)
		btn.pressed.connect(func() -> void:
			selected_time = t_id
			_rebuild_prep_buttons()
		)
		time_row.add_child(btn)

	for c in bait_row.get_children():
		c.queue_free()
	for b_raw in BAITS:
		var b: Dictionary = b_raw as Dictionary
		var tag: String = str(b["tag"])
		var btn := Button.new()
		btn.text = str(b["label"])
		btn.custom_minimum_size = Vector2(0, 36)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.disabled = (tag == selected_bait_tag)
		btn.pressed.connect(func() -> void:
			selected_bait_tag = tag
			_rebuild_prep_buttons()
		)
		bait_row.add_child(btn)


func _refresh_right_biome_summary(vit_map: Dictionary) -> void:
	var gs := _get_game_state()
	if not gs:
		return
	var vit: int = int(vit_map.get(selected_biome, 50))
	var drop_info: Dictionary = gs.get_vitality_drop_info(vit)
	var w: Dictionary = drop_info.get("weights", {})
	var title: String = selected_biome
	for b_raw in BIOMES:
		var b: Dictionary = b_raw as Dictionary
		if str(b["id"]) == selected_biome:
			title = str(b["title"])
			break

	biome_header_label.text = "%s (%d%% Vitality)" % [title, vit]
	vitality_bar.value = vit
	drop_table_label.text = "Status: %s\nPeluang Rarity: Common %.0f%% · Uncommon %.0f%% · Rare %.0f%% · Epic %.1f%% · Mythic %.1f%%\n(Melepasliarkan Imago dari Koleksi memulihkan Vitality bioma ini!)" % [
		str(drop_info.get("label", "")),
		float(w.get("COMMON", 0)),
		float(w.get("UNCOMMON", 0)),
		float(w.get("RARE", 0)),
		float(w.get("EPIC", 0)),
		float(w.get("MYTHIC", 0))
	]


## Starts a field encounter preview with ecological clues for the selected biome and bait.
func _on_start_expedition_pressed() -> void:
	var gs := _get_game_state()
	if not gs:
		return
	var res: Dictionary = gs.preview_expedition_encounter(selected_biome, selected_bait_tag, selected_time)
	if not bool(res.get("ok", false)):
		status_note_label.text = str(res.get("message", "Tidak dapat memulai ekspedisi."))
		status_note_label.add_theme_color_override("font_color", BotanicalTheme.COLOR_INK_DANGER)
		return

	active_encounter = res
	clue_answered = false
	clue_was_correct = false
	result_stage_panel.visible = false
	encounter_panel.visible = true
	swing_net_btn.disabled = false
	clue_text_label.text = str(res.get("clueText", ""))
	status_note_label.text = "Ada gerakan di balik dedaunan! Tebak spesies dari jejak ekologisnya lalu ayunkan jaring!"
	status_note_label.add_theme_color_override("font_color", BotanicalTheme.COLOR_INK_SUCCESS)

	for c in clue_options_box.get_children():
		c.queue_free()
	var target_sp_id: String = str(res.get("speciesId", ""))
	for opt_raw in res.get("clueOptions", []):
		var opt: Dictionary = opt_raw as Dictionary
		var opt_id: String = str(opt.get("speciesId", ""))
		var btn := Button.new()
		btn.text = str(opt.get("label", opt_id))
		btn.custom_minimum_size = Vector2(0, 36)
		btn.pressed.connect(func() -> void:
			if clue_answered:
				return
			clue_answered = true
			clue_was_correct = (opt_id == target_sp_id)
			for child_btn in clue_options_box.get_children():
				(child_btn as Button).disabled = true
			status_note_label.text = "Identifikasi Tepat! (+12 Purity bonus saat tertangkap). Ayunkan jaring di zona hijau!" if clue_was_correct else "Kurang tepat, tapi serangga masih di sekitar umpan — ayunkan jaring sekarang!"
		)
		clue_options_box.add_child(btn)


## Resolves net swing timing against the sweet spot and commits expedition capture rewards.
func _on_swing_net_pressed() -> void:
	if active_encounter.is_empty():
		return
	var gs := _get_game_state()
	if not gs:
		return

	var sweet_hit: bool = (needle_u >= SWEET_SPOT_MIN_U and needle_u <= SWEET_SPOT_MAX_U)
	var sp_id: String = str(active_encounter.get("speciesId", ""))
	var biome_id: String = str(active_encounter.get("biomeId", selected_biome))

	var res: Dictionary = gs.commit_expedition_capture(biome_id, sp_id, clue_was_correct, sweet_hit)
	active_encounter = {}
	encounter_panel.visible = false

	if not bool(res.get("ok", false)):
		status_note_label.text = str(res.get("message", ""))
		return

	status_note_label.text = str(res.get("message", "")) + (" [Tepat di Zona Hijau!]" if sweet_hit else "")
	var tex_rel: String = str(manifest_species.get(sp_id, {}).get("stages", {}).get("JUVENILE", ""))
	if not tex_rel.is_empty() and ResourceLoader.exists("res://" + tex_rel):
		result_sprite.texture = load("res://" + tex_rel) as Texture2D
		result_stage_panel.visible = true


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(VisualRouter.resolve_terrarium_scene(_get_game_state()))


func _on_catalog_pressed() -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("set_catalog_return_scene"):
		gs.set_catalog_return_scene("res://scenes/screens/FieldExpedition.tscn")
	get_tree().change_scene_to_file(CATALOG_SCENE_PATH)


func _on_lab_shop_pressed() -> void:
	get_tree().change_scene_to_file(BREEDING_SHOP_SCENE_PATH)


## Handles Android/Escape back navigation to return cleanly to the terrarium scene.
func handle_back_request() -> bool:
	get_tree().change_scene_to_file(VisualRouter.resolve_terrarium_scene(_get_game_state()))
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		handle_back_request()
