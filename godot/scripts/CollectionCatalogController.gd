class_name CollectionCatalogController
extends Control

## Separate Collector Book & Interactive Entomology Field Atlas Scene.
## Mode 1 ("Koleksi Saya"): Live player-owned specimens from GameStateService.
## Mode 2 ("Atlas & Lensa Anatomi"): Educational taxonomy, UV clickable anatomy pins, & Quiz.

const MANIFEST_JSON_PATH := "res://assets/sprites/manifest.json"
const RIG_SHADER: Shader = preload("res://shaders/wingspan_creature_rig.gdshader")
const UiNavStyleHelper = preload("res://scripts/ui/UiNavStyleHelper.gd")
const CARD_IDLE_SWAY_AMP: float = 0.010
const CARD_IDLE_SPEED_HZ: float = 0.42
const CARD_PHASE_STAGGER_RAD: float = 1.15
const INSPECTOR_SWAY_AMP: float = 0.020
const INSPECTOR_SPEED_HZ: float = 0.52
const TERRARIUM_SCENE_PATH := "res://scenes/TerrariumMain.tscn"
const EXPEDITION_SCENE_PATH := "res://scenes/FieldExpedition.tscn"
const BREEDING_SHOP_SCENE_PATH := "res://scenes/BreedingShop.tscn"
const OVERWORLD_SCENE_PATH := "res://scenes/OverworldWorld.tscn"

const RARITY_NAMES := ["COMMON", "UNCOMMON", "RARE", "EPIC", "MYTHIC"]
const RARITY_COLORS := [
	Color(0.40, 0.36, 0.31, 1.0),
	Color(0.14, 0.48, 0.32, 1.0),
	Color(0.75, 0.22, 0.36, 1.0),
	Color(0.44, 0.28, 0.65, 1.0),
	Color(0.80, 0.48, 0.06, 1.0)
]

var active_tab: String = "COLLECTION" # "COLLECTION" | "ATLAS"
var manifest_species: Dictionary = {}
var selected_key: String = "" # instanceId in COLLECTION, speciesId in ATLAS
var card_buttons: Dictionary = {}
var insp_shader_mat: ShaderMaterial

@onready var collection_tab_btn: Button = %CollectionTabBtn
@onready var atlas_tab_btn: Button = %AtlasTabBtn
@onready var count_label: Label = %CollectionCountLabel
@onready var badges_label: Label = %BadgesLabel
@onready var coins_label: Label = %CoinsLabel
@onready var search_input: LineEdit = %SearchInput
@onready var rarity_filter: OptionButton = %RarityFilter
@onready var stage_filter: OptionButton = %StageFilter
@onready var biome_filter: OptionButton = %BiomeFilter
@onready var sort_select: OptionButton = %SortSelect
@onready var card_grid: GridContainer = %CardGrid

@onready var insp_rarity_pill: Label = %InspectorRarityPill
@onready var insp_sprite: TextureRect = %InspectorSprite
@onready var hotspot_overlay: Control = %HotspotOverlay
@onready var hotspot_card: PanelContainer = %HotspotCard
@onready var hotspot_title: Label = %HotspotTitle
@onready var hotspot_body: Label = %HotspotBody

@onready var insp_name: Label = %InspectorName
@onready var insp_latin: Label = %InspectorLatin
@onready var insp_meta: Label = %InspectorMeta
@onready var insp_growth_bar: ProgressBar = %GrowthBar

@onready var care_stats_group: VBoxContainer = %CareStatsGroup
@onready var insp_embun_val: Label = %EmbunValue
@onready var insp_kenyang_val: Label = %KenyangValue
@onready var insp_temp_val: Label = %TempValue
@onready var insp_diet_val: Label = %DietValue
@onready var release_btn: Button = %ReleaseBtn

@onready var atlas_details_group: VBoxContainer = %AtlasDetailsGroup
@onready var taxonomy_label: Label = %TaxonomyLabel
@onready var ecology_label: Label = %EcologyLabel
@onready var lifecycle_label: Label = %LifecycleLabel
@onready var microclimate_label: Label = %MicroclimateLabel
@onready var habitat_guide_label: Label = %HabitatGuideLabel
@onready var conservation_label: Label = %ConservationLabel
@onready var fun_fact_label: Label = %FunFactLabel
@onready var quiz_box: VBoxContainer = %QuizBox
@onready var insp_status_note: Label = %InspectorStatusNote


func _ready() -> void:
	_load_manifest()
	_setup_filters()
	_setup_inspector_shader()

	var gs := _get_game_state()
	if gs:
		gs.state_changed.connect(_on_game_state_changed)
		var pending_sp: String = gs.consume_pending_atlas_species()
		if not pending_sp.is_empty():
			active_tab = "ATLAS"
			selected_key = pending_sp

	var scroll := card_grid.get_parent() as Control
	if scroll:
		scroll.resized.connect(_update_responsive_columns)
	_update_responsive_columns()

	_apply_nav_bar_styles()
	_apply_tab_styles()
	_rebuild_grid()


func open_species_in_atlas(sp_id: String) -> void:
	active_tab = "ATLAS"
	selected_key = sp_id
	_apply_nav_bar_styles()
	_apply_tab_styles()
	_rebuild_grid()


func _update_responsive_columns() -> void:
	var scroll := card_grid.get_parent() as Control
	if not scroll:
		return
	var avail: float = scroll.size.x
	card_grid.columns = 2 if avail > 10.0 and avail < 720.0 else 3


func _get_game_state() -> Node:
	return get_node_or_null("/root/GameStateService")


func _load_manifest() -> void:
	if FileAccess.file_exists(MANIFEST_JSON_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_JSON_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			manifest_species = (parsed as Dictionary).get("speciesSprites", {})


func _setup_filters() -> void:
	_apply_parchment_control_styles()
	rarity_filter.clear()
	rarity_filter.add_item("Semua Rarity")
	for r_name in RARITY_NAMES:
		rarity_filter.add_item(r_name)

	stage_filter.clear()
	for st_name in ["Semua Tahap", "EGG", "JUVENILE", "PUPA", "IMAGO"]:
		stage_filter.add_item(st_name)

	biome_filter.clear()
	for b_name in ["Semua Bioma", "SUNLIT_MEADOW", "MOSSY_HOLLOW", "ORCHID_MIST_RIDGE", "LANTERN_MARSH", "AMBER_CANOPY"]:
		biome_filter.add_item(b_name)

	sort_select.clear()
	sort_select.add_item("Urut: Nilai / Harga")
	sort_select.add_item("Urut: Nama A-Z")

	search_input.text_changed.connect(func(_txt: String) -> void: _rebuild_grid())
	rarity_filter.item_selected.connect(func(_idx: int) -> void: _rebuild_grid())
	stage_filter.item_selected.connect(func(_idx: int) -> void: _rebuild_grid())
	biome_filter.item_selected.connect(func(_idx: int) -> void: _rebuild_grid())
	sort_select.item_selected.connect(func(_idx: int) -> void: _rebuild_grid())


func _apply_parchment_control_styles() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.996, 0.984, 0.949, 1.0)
	box.border_color = Color(0.678, 0.592, 0.467, 1.0)
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 6
	box.content_margin_bottom = 6

	search_input.add_theme_stylebox_override("normal", box)
	search_input.add_theme_color_override("font_color", Color(0.20, 0.14, 0.09, 1.0))
	search_input.add_theme_color_override("font_placeholder_color", Color(0.55, 0.47, 0.37, 1.0))

	for opt in [rarity_filter, stage_filter, biome_filter, sort_select]:
		opt.add_theme_stylebox_override("normal", box)
		opt.add_theme_stylebox_override("hover", box)
		opt.add_theme_color_override("font_color", Color(0.20, 0.14, 0.09, 1.0))
		opt.add_theme_color_override("font_hover_color", Color(0.35, 0.18, 0.08, 1.0))


func _setup_inspector_shader() -> void:
	insp_shader_mat = ShaderMaterial.new()
	insp_shader_mat.shader = RIG_SHADER
	insp_shader_mat.set_shader_parameter("motion_profile", 3)
	insp_shader_mat.set_shader_parameter("sway_amp_rad", INSPECTOR_SWAY_AMP)
	insp_shader_mat.set_shader_parameter("speed_hz", INSPECTOR_SPEED_HZ)
	insp_sprite.material = insp_shader_mat


func _apply_nav_bar_styles() -> void:
	UiNavStyleHelper.style_back_button(get_node_or_null("%BackBtn") as Button)
	UiNavStyleHelper.style_global_destination(get_node_or_null("%OverworldBtn") as Button)
	UiNavStyleHelper.style_global_destination(get_node_or_null("%TerrariumBtn") as Button)
	UiNavStyleHelper.style_global_destination(get_node_or_null("%LabShopBtn") as Button)
	UiNavStyleHelper.style_active_location(get_node_or_null("%AtlasLocationPill") as Button)


func _apply_tab_styles() -> void:
	var is_collection: bool = (active_tab == "COLLECTION")
	UiNavStyleHelper.style_segmented_tab(collection_tab_btn, is_collection)
	UiNavStyleHelper.style_segmented_tab(atlas_tab_btn, not is_collection)


func _rebuild_grid() -> void:
	var gs := _get_game_state()
	if not gs:
		return
	var st: Dictionary = gs.state
	var badges: Array = st.get("unlockedBadges", [])
	var all_sp: Array = gs.get_all_species()
	badges_label.text = "Lencana Atlas: %d/%d" % [badges.size(), all_sp.size()]
	coins_label.text = "%d Koin" % int(st.get("coins", 0))

	for child in card_grid.get_children():
		child.queue_free()
	card_buttons.clear()

	var q: String = search_input.text.strip_edges().to_lower()
	var r_filter_text: String = "" if rarity_filter.selected <= 0 else rarity_filter.get_item_text(rarity_filter.selected)
	var st_filter_text: String = "" if stage_filter.selected <= 0 else stage_filter.get_item_text(stage_filter.selected)
	var b_filter_text: String = "" if biome_filter.selected <= 0 else biome_filter.get_item_text(biome_filter.selected)

	if active_tab == "COLLECTION":
		rarity_filter.visible = true
		stage_filter.visible = true
		var owned: Array = gs.get_owned_insects()
		var rows: Array = []
		for inst_raw in owned:
			var inst: Dictionary = inst_raw as Dictionary
			var sp_id: String = str(inst.get("speciesId", ""))
			var def: Dictionary = gs.get_species_def(sp_id)
			var cname: String = str(def.get("commonName", sp_id))
			var sname: String = str(def.get("scientificName", ""))
			var r_str: String = str(inst.get("rarity", "COMMON"))
			var stage_str: String = str(inst.get("lifecycleStage", "IMAGO"))
			var biome_str: String = str(def.get("biomeId", ""))

			if not q.is_empty() and cname.to_lower().find(q) == -1 and sname.to_lower().find(q) == -1:
				continue
			if not r_filter_text.is_empty() and r_str != r_filter_text:
				continue
			if not st_filter_text.is_empty() and stage_str != st_filter_text:
				continue
			if not b_filter_text.is_empty() and biome_str != b_filter_text:
				continue
			rows.append({"inst": inst, "def": def})

		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if sort_select.selected == 1:
				return str((a["def"] as Dictionary).get("commonName", "")) < str((b["def"] as Dictionary).get("commonName", ""))
			return int((a["inst"] as Dictionary).get("purityScore", 0)) > int((b["inst"] as Dictionary).get("purityScore", 0))
		)

		count_label.text = "Koleksi Saya (%d)" % rows.size()
		for row_raw in rows:
			var row: Dictionary = row_raw as Dictionary
			var inst: Dictionary = row["inst"] as Dictionary
			var def: Dictionary = row["def"] as Dictionary
			var key: String = str(inst.get("instanceId", ""))
			var card: PanelContainer = _create_collection_card(inst, def)
			card_grid.add_child(card)
			card_buttons[key] = card
		if not card_buttons.has(selected_key) and rows.size() > 0:
			selected_key = str(((rows[0] as Dictionary)["inst"] as Dictionary).get("instanceId", ""))
	else:
		rarity_filter.visible = false
		stage_filter.visible = false
		var sp_rows: Array = []
		for item_raw in all_sp:
			var item: Dictionary = item_raw as Dictionary
			var cname: String = str(item.get("commonName", ""))
			var sname: String = str(item.get("scientificName", ""))
			var biome_str: String = str(item.get("biomeId", ""))
			if not q.is_empty() and cname.to_lower().find(q) == -1 and sname.to_lower().find(q) == -1:
				continue
			if not b_filter_text.is_empty() and biome_str != b_filter_text:
				continue
			sp_rows.append(item)

		sp_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if sort_select.selected == 1:
				return str(a.get("commonName", "")) < str(b.get("commonName", ""))
			return int(a.get("basePriceCoins", 0)) > int(b.get("basePriceCoins", 0))
		)

		count_label.text = "Atlas Alam (%d/%d Spesies)" % [sp_rows.size(), all_sp.size()]
		for item_raw in sp_rows:
			var item: Dictionary = item_raw as Dictionary
			var sp_id: String = str(item.get("id", ""))
			var card: PanelContainer = _create_atlas_card(item, badges.has("ATLAS_" + sp_id))
			card_grid.add_child(card)
			card_buttons[sp_id] = card
		if not card_buttons.has(selected_key) and sp_rows.size() > 0:
			selected_key = str((sp_rows[0] as Dictionary).get("id", ""))

	_refresh_card_selection_borders()
	if not selected_key.is_empty():
		_select_item(selected_key)


func _create_collection_card(inst: Dictionary, def: Dictionary) -> PanelContainer:
	var inst_id: String = str(inst.get("instanceId", ""))
	var sp_id: String = str(inst.get("speciesId", ""))
	var r_str: String = str(inst.get("rarity", "COMMON"))
	var r_idx: int = maxi(0, RARITY_NAMES.find(r_str))
	var stage_str: String = str(inst.get("lifecycleStage", "IMAGO"))
	var dormant: bool = bool(inst.get("isDormant", false))
	var card := _build_base_card(
		inst_id,
		r_str,
		r_idx,
		stage_str + (" · DORMAN" if dormant else ""),
		sp_id,
		stage_str,
		str(def.get("commonName", sp_id)),
		str(def.get("scientificName", "")),
		"Gen %d · %s" % [int(inst.get("generation", 1)), str(inst.get("morphId", ""))],
		"Purity %d" % int(inst.get("purityScore", 72)),
		dormant
	)
	return card


func _create_atlas_card(def: Dictionary, has_badge: bool) -> PanelContainer:
	var sp_id: String = str(def.get("id", ""))
	var tax: Dictionary = def.get("education", {}).get("taxonomy", {})
	var badge_text: String = "LENCANA" if has_badge else "BELUM KUIS"
	return _build_base_card(
		sp_id,
		badge_text,
		1 if has_badge else 0,
		str(def.get("metamorphosis", "")),
		sp_id,
		"IMAGO",
		str(def.get("commonName", sp_id)),
		str(def.get("scientificName", "")),
		str(tax.get("order", "")),
		"%d Koin" % int(def.get("basePriceCoins", 100)),
		false
	)


func _build_base_card(
	item_key: String,
	top_left_txt: String,
	color_idx: int,
	top_right_txt: String,
	sp_id: String,
	stage_str: String,
	title_txt: String,
	latin_txt: String,
	foot_left_txt: String,
	foot_right_txt: String,
	is_dormant: bool
) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(228, 214)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_select_item(item_key)
	)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	card.add_child(vbox)

	var top_row := HBoxContainer.new()
	vbox.add_child(top_row)
	var l_lbl := Label.new()
	l_lbl.text = top_left_txt
	l_lbl.add_theme_font_size_override("font_size", 11)
	l_lbl.add_theme_color_override("font_color", RARITY_COLORS[clampi(color_idx, 0, RARITY_COLORS.size() - 1)])
	top_row.add_child(l_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)

	var r_lbl := Label.new()
	r_lbl.text = top_right_txt
	r_lbl.add_theme_font_size_override("font_size", 10)
	r_lbl.add_theme_color_override("font_color", Color(0.45, 0.37, 0.28, 1.0))
	top_row.add_child(r_lbl)

	var stage := PanelContainer.new()
	stage.custom_minimum_size = Vector2(0, 110)
	var stage_style := StyleBoxFlat.new()
	stage_style.bg_color = Color(0.81, 0.89, 0.85, 1.0)
	stage_style.set_corner_radius_all(8)
	stage.add_theme_stylebox_override("panel", stage_style)
	stage.mouse_filter = Control.MOUSE_FILTER_PASS
	vbox.add_child(stage)

	var tex_rect := TextureRect.new()
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.custom_minimum_size = Vector2(170, 96)
	tex_rect.mouse_filter = Control.MOUSE_FILTER_PASS
	var tex: Texture2D = _resolve_stage_texture(sp_id, stage_str)
	if tex:
		tex_rect.texture = tex
	var card_mat := ShaderMaterial.new()
	card_mat.shader = RIG_SHADER
	card_mat.set_shader_parameter("rarity_mode", color_idx if active_tab == "COLLECTION" else 0)
	card_mat.set_shader_parameter("motion_profile", 1 if (stage_str == "IMAGO" and sp_id in ["MDW_01", "MRS_01"]) else (2 if sp_id == "ORC_01" and stage_str == "IMAGO" else 3))
	card_mat.set_shader_parameter("sway_amp_rad", CARD_IDLE_SWAY_AMP)
	card_mat.set_shader_parameter("speed_hz", CARD_IDLE_SPEED_HZ)
	card_mat.set_shader_parameter("phase_offset", fmod(float(card_buttons.size()) * CARD_PHASE_STAGGER_RAD, TAU))
	card_mat.set_shader_parameter("dormant_mix", 0.70 if is_dormant else 0.0)
	card_mat.set_shader_parameter("glow_pulse", 0.65 if (sp_id == "MRS_01" and stage_str == "IMAGO") else 0.0)
	tex_rect.material = card_mat
	stage.add_child(tex_rect)

	var name_lbl := Label.new()
	name_lbl.text = title_txt
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", Color(0.20, 0.14, 0.09, 1.0))
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vbox.add_child(name_lbl)

	var sci_lbl := Label.new()
	sci_lbl.text = latin_txt
	sci_lbl.add_theme_font_size_override("font_size", 11)
	sci_lbl.add_theme_color_override("font_color", Color(0.47, 0.39, 0.30, 1.0))
	vbox.add_child(sci_lbl)

	var foot := HBoxContainer.new()
	vbox.add_child(foot)
	var fl := Label.new()
	fl.text = foot_left_txt
	fl.add_theme_font_size_override("font_size", 11)
	fl.add_theme_color_override("font_color", Color(0.29, 0.45, 0.35, 1.0))
	fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	foot.add_child(fl)

	var fr := Label.new()
	fr.text = foot_right_txt
	fr.add_theme_font_size_override("font_size", 11)
	fr.add_theme_color_override("font_color", Color(0.55, 0.36, 0.12, 1.0))
	foot.add_child(fr)

	return card


func _refresh_card_selection_borders() -> void:
	for k in card_buttons.keys():
		var card: PanelContainer = card_buttons[k] as PanelContainer
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1.0, 0.984, 0.949, 1.0)
		sb.set_corner_radius_all(12)
		sb.set_content_margin_all(8)
		if str(k) == selected_key:
			sb.border_color = Color(0.55, 0.18, 0.10, 1.0)
			sb.set_border_width_all(3)
		else:
			sb.border_color = Color(0.76, 0.69, 0.56, 1.0)
			sb.set_border_width_all(1)
		card.add_theme_stylebox_override("panel", sb)


func _select_item(item_key: String) -> void:
	selected_key = item_key
	_refresh_card_selection_borders()
	if active_tab == "COLLECTION":
		_populate_collection_inspector(item_key)
	else:
		_populate_atlas_inspector(item_key)


func _populate_collection_inspector(instance_id: String) -> void:
	var gs := _get_game_state()
	if not gs:
		return
	var target: Dictionary = {}
	for inst_raw in gs.get_owned_insects():
		var inst: Dictionary = inst_raw as Dictionary
		if str(inst.get("instanceId", "")) == instance_id:
			target = inst
			break
	if target.is_empty():
		return

	care_stats_group.visible = true
	atlas_details_group.visible = false
	hotspot_card.visible = false
	_clear_hotspot_pins()

	var sp_id: String = str(target.get("speciesId", ""))
	var def: Dictionary = gs.get_species_def(sp_id)
	var r_str: String = str(target.get("rarity", "COMMON"))
	var r_idx: int = maxi(0, RARITY_NAMES.find(r_str))
	var stage_str: String = str(target.get("lifecycleStage", "IMAGO"))
	var dormant: bool = bool(target.get("isDormant", false))

	insp_rarity_pill.text = "%s · %s" % [r_str, str(target.get("morphId", ""))]
	insp_rarity_pill.add_theme_color_override("font_color", RARITY_COLORS[r_idx])
	insp_name.text = str(def.get("commonName", sp_id))
	insp_latin.text = str(def.get("scientificName", ""))
	insp_meta.text = "Siklus %s · %s · Gen %d" % [
		str(def.get("metamorphosis", "")),
		stage_str,
		int(target.get("generation", 1))
	]

	var g: Dictionary = def.get("growthSeconds", {})
	var dur: float = 1.0
	if stage_str == "EGG": dur = float(g.get("egg", 90))
	elif stage_str == "JUVENILE": dur = float(g.get("juvenile", 200))
	elif stage_str == "PUPA": dur = float(g.get("pupa", 180))
	insp_growth_bar.value = 100.0 if stage_str in ["IMAGO", "ELDER"] else clampf((float(target.get("stageProgressSec", 0.0)) / maxf(1.0, dur)) * 100.0, 0.0, 100.0)

	insp_embun_val.text = "%.0f%%" % float(target.get("hydration", 0.0))
	insp_kenyang_val.text = "%.0f%%" % float(target.get("satiety", 0.0))
	insp_temp_val.text = "%d–%d°C / %d–%d%%" % [
		int(def.get("idealTempMinC", 22)),
		int(def.get("idealTempMaxC", 28)),
		int(def.get("idealHumidityMinPct", 60)),
		int(def.get("idealHumidityMaxPct", 80))
	]
	var diets: Array = def.get("preferredDiets", [])
	insp_diet_val.text = ", ".join(diets).replace("_", " ").capitalize()
	release_btn.disabled = (stage_str != "IMAGO" and stage_str != "ELDER")
	release_btn.text = "Lepas Liar (+Vitality)" if not release_btn.disabled else "Lepas (Perlu IMAGO)"
	insp_status_note.text = "DORMAN: Semprot embun & beri pakan untuk membangunkan!" if dormant else "Terhubung langsung ke save terarium."

	var tex: Texture2D = _resolve_stage_texture(sp_id, stage_str)
	if tex:
		insp_sprite.texture = tex
	insp_shader_mat.set_shader_parameter("rarity_mode", r_idx)
	insp_shader_mat.set_shader_parameter("dormant_mix", 0.70 if dormant else 0.0)
	insp_shader_mat.set_shader_parameter("motion_profile", 1 if (stage_str == "IMAGO" and sp_id in ["MDW_01", "MRS_01"]) else (2 if sp_id == "ORC_01" and stage_str == "IMAGO" else 3))
	insp_shader_mat.set_shader_parameter("glow_pulse", 0.75 if (sp_id == "MRS_01" and stage_str == "IMAGO") else 0.0)


func _populate_atlas_inspector(sp_id: String) -> void:
	var gs := _get_game_state()
	if not gs:
		return
	var def: Dictionary = gs.get_species_def(sp_id)
	if def.is_empty():
		return

	care_stats_group.visible = false
	atlas_details_group.visible = true
	hotspot_card.visible = true

	var edu: Dictionary = def.get("education", {})
	var tax: Dictionary = edu.get("taxonomy", {})
	var badges: Array = gs.state.get("unlockedBadges", [])
	var has_badge: bool = badges.has("ATLAS_" + sp_id)

	insp_rarity_pill.text = "ATLAS ALAM · %s" % ("LENCANA TERBUKA" if has_badge else "EKSPLORASI")
	insp_rarity_pill.add_theme_color_override("font_color", Color(0.14, 0.48, 0.32, 1.0) if has_badge else Color(0.45, 0.36, 0.24, 1.0))
	insp_name.text = str(def.get("commonName", sp_id))
	insp_latin.text = str(def.get("scientificName", ""))
	insp_meta.text = "%s · Ordo %s · Famili %s" % [
		str(tax.get("className", "Insecta")),
		str(tax.get("order", "")),
		str(tax.get("family", ""))
	]
	insp_growth_bar.value = 100.0

	var tex: Texture2D = _resolve_stage_texture(sp_id, "IMAGO")
	if tex:
		insp_sprite.texture = tex
	insp_shader_mat.set_shader_parameter("rarity_mode", 0)
	insp_shader_mat.set_shader_parameter("dormant_mix", 0.0)
	insp_shader_mat.set_shader_parameter("motion_profile", 1 if sp_id in ["MDW_01", "MRS_01"] else (2 if sp_id == "ORC_01" else 3))
	insp_shader_mat.set_shader_parameter("glow_pulse", 0.75 if sp_id == "MRS_01" else 0.0)

	taxonomy_label.text = "Taksonomi: %s / %s / %s" % [str(tax.get("className", "")), str(tax.get("order", "")), str(tax.get("family", ""))]
	ecology_label.text = "Peran Ekologi: " + str(edu.get("ecologicalRoleSummary", ""))
	lifecycle_label.text = "Metamorfosis (%s): %s" % [str(def.get("metamorphosis", "")), str(edu.get("lifecycleExplanation", ""))]
	microclimate_label.text = "Mikroklimat Ideal (%d–%d°C · %d–%d%% RH): %s" % [
		int(def.get("idealTempMinC", 22)),
		int(def.get("idealTempMaxC", 28)),
		int(def.get("idealHumidityMinPct", 60)),
		int(def.get("idealHumidityMaxPct", 80)),
		str(edu.get("microclimateReason", ""))
	]
	var biome_id: String = str(def.get("biomeId", ""))
	var vit_pct: int = int(gs.state.get("biomeVitality", {}).get(biome_id, 50))
	var diets_arr: Array = def.get("preferredDiets", [])
	var morph_names: Array = []
	for m_raw in def.get("morphs", []):
		var m: Dictionary = m_raw as Dictionary
		morph_names.append("%s (%s)" % [str(m.get("rarity", "")), str(m.get("label", ""))])
	var g_sec: Dictionary = def.get("growthSeconds", {})
	habitat_guide_label.text = "Panduan Habitat & Morf: Bioma %s (Vitality %d%%) · Pakan: %s · Fase (Telur %dd / Muda %dd / Pupa %dd) · Nilai Dasar %d Koin · Varian Morf: %s" % [
		biome_id,
		vit_pct,
		", ".join(PackedStringArray(diets_arr)).replace("_", " ").capitalize(),
		int(g_sec.get("egg", 90)),
		int(g_sec.get("juvenile", 200)),
		int(g_sec.get("pupa", 0)),
		int(def.get("basePriceCoins", 180)),
		" | ".join(PackedStringArray(morph_names))
	]
	conservation_label.text = "Konservasi: " + str(edu.get("conservationNote", ""))
	fun_fact_label.text = "Fakta Lapangan: " + str(edu.get("funFact", ""))

	_build_hotspot_pins(edu.get("anatomyHotspots", []))
	_build_quiz_ui(sp_id, edu.get("fieldQuiz", []))


func _clear_hotspot_pins() -> void:
	for c in hotspot_overlay.get_children():
		c.queue_free()


func _build_hotspot_pins(hotspots: Array) -> void:
	_clear_hotspot_pins()
	hotspot_title.text = "Lensa Anatomi: Pilih Pin [1–%d]" % hotspots.size()
	hotspot_body.text = "Ketuk pin bernomor di atas tubuh spesimen untuk mempelajari fungsi biologisnya."

	for i in range(hotspots.size()):
		var spot: Dictionary = hotspots[i] as Dictionary
		var pin := Button.new()
		pin.text = str(i + 1)
		pin.custom_minimum_size = Vector2(36, 36)
		var u: float = clampf(float(spot.get("u", 0.5)), 0.08, 0.92)
		var v: float = clampf(float(spot.get("v", 0.5)), 0.12, 0.90)
		pin.anchor_left = u
		pin.anchor_right = u
		pin.anchor_top = v
		pin.anchor_bottom = v
		pin.offset_left = -18
		pin.offset_top = -18
		pin.offset_right = 18
		pin.offset_bottom = 18

		var psb := StyleBoxFlat.new()
		psb.bg_color = Color(0.88, 0.56, 0.12, 0.95)
		psb.border_color = Color(1.0, 0.98, 0.92, 1.0)
		psb.set_border_width_all(2)
		psb.set_corner_radius_all(18)
		pin.add_theme_stylebox_override("normal", psb)
		pin.add_theme_color_override("font_color", Color(1, 1, 1, 1))
		pin.pressed.connect(func() -> void:
			hotspot_title.text = "[%d] %s" % [i + 1, str(spot.get("label", ""))]
			hotspot_body.text = str(spot.get("bioFunction", ""))
			_pulse_inspector_sprite()
		)
		hotspot_overlay.add_child(pin)

	if hotspots.size() > 0:
		var first: Dictionary = hotspots[0] as Dictionary
		hotspot_title.text = "[1] %s" % str(first.get("label", ""))
		hotspot_body.text = str(first.get("bioFunction", ""))


func _build_quiz_ui(sp_id: String, quiz_arr: Array) -> void:
	for c in quiz_box.get_children():
		c.queue_free()

	var gs := _get_game_state()
	var completed: Array = gs.state.get("quizCompletedIds", []) if gs else []

	var hdr := Label.new()
	hdr.text = "Kuis Identifikasi Naturalis (+45 Koin / soal)"
	hdr.add_theme_font_size_override("font_size", 13)
	hdr.add_theme_color_override("font_color", Color(0.55, 0.25, 0.14, 1.0))
	quiz_box.add_child(hdr)

	for qi in range(quiz_arr.size()):
		var q: Dictionary = quiz_arr[qi] as Dictionary
		var q_key := "%s#%d" % [sp_id, qi]
		var is_done: bool = completed.has(q_key)

		var q_panel := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.95, 0.92, 0.85, 1.0)
		sb.set_corner_radius_all(8)
		sb.set_content_margin_all(8)
		q_panel.add_theme_stylebox_override("panel", sb)
		quiz_box.add_child(q_panel)

		var q_vbox := VBoxContainer.new()
		q_vbox.add_theme_constant_override("separation", 4)
		q_panel.add_child(q_vbox)

		var q_lbl := Label.new()
		q_lbl.text = "%d. %s %s" % [qi + 1, str(q.get("question", "")), "[LULUS]" if is_done else ""]
		q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		q_lbl.add_theme_font_size_override("font_size", 12)
		q_lbl.add_theme_color_override("font_color", Color(0.20, 0.14, 0.08, 1.0))
		q_vbox.add_child(q_lbl)

		var opts: Array = q.get("options", [])
		for oi in range(opts.size()):
			var opt_btn := Button.new()
			opt_btn.text = str(opts[oi])
			opt_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			opt_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			opt_btn.custom_minimum_size = Vector2(0, 36)
			opt_btn.pressed.connect(func() -> void:
				var cur_gs := _get_game_state()
				if not cur_gs:
					return
				var res: Dictionary = cur_gs.submit_quiz_answer(sp_id, qi, oi)
				var ok_ans: bool = bool(res.get("correct", false))
				var reward: int = int(res.get("rewardCoins", 0))
				if ok_ans:
					insp_status_note.text = "Benar! %s %s" % [str(res.get("explanation", "")), ("(+%d Koin!)" % reward if reward > 0 else "")]
					insp_status_note.add_theme_color_override("font_color", Color(0.14, 0.48, 0.25, 1.0))
					_rebuild_grid()
				else:
					insp_status_note.text = "Belum tepat — baca ringkasan metamorfosis & ekologi di atas lalu coba lagi!"
					insp_status_note.add_theme_color_override("font_color", Color(0.72, 0.22, 0.14, 1.0))
			)
			q_vbox.add_child(opt_btn)


func _resolve_stage_texture(sp_id: String, stage_str: String) -> Texture2D:
	var entry: Dictionary = manifest_species.get(sp_id, {})
	if stage_str in ["IMAGO", "ELDER"]:
		var def_pose: String = str(entry.get("defaultPose", ""))
		var poses: Dictionary = entry.get("imagoPoses", {})
		var rel: String = str(poses.get(def_pose, ""))
		if rel.is_empty() and poses.size() > 0:
			rel = str(poses.values()[0])
		if not rel.is_empty() and ResourceLoader.exists("res://" + rel):
			return load("res://" + rel) as Texture2D
		return null

	var stages: Dictionary = entry.get("stages", {})
	var st_rel: String = str(stages.get(stage_str, stages.get("EGG", "")))
	if not st_rel.is_empty() and ResourceLoader.exists("res://" + st_rel):
		return load("res://" + st_rel) as Texture2D
	return null


func _on_game_state_changed() -> void:
	_rebuild_grid()


func _on_back_to_terrarium_pressed() -> void:
	get_tree().change_scene_to_file(TERRARIUM_SCENE_PATH)


func _on_terrarium_pressed() -> void:
	get_tree().change_scene_to_file(TERRARIUM_SCENE_PATH)


func _on_expedition_pressed() -> void:
	get_tree().change_scene_to_file(EXPEDITION_SCENE_PATH)


func _on_overworld_pressed() -> void:
	get_tree().change_scene_to_file(OVERWORLD_SCENE_PATH)


func handle_back_request() -> bool:
	var gs := _get_game_state()
	if gs and gs.has_method("consume_catalog_return_scene"):
		var ret: String = gs.consume_catalog_return_scene()
		if not ret.is_empty():
			get_tree().change_scene_to_file(ret)
			return true
	_on_overworld_pressed()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		handle_back_request()


func _on_lab_shop_pressed() -> void:
	get_tree().change_scene_to_file(BREEDING_SHOP_SCENE_PATH)


func _on_release_pressed() -> void:
	var gs := _get_game_state()
	if gs and not selected_key.is_empty():
		var res: Dictionary = gs.release_to_wild(selected_key)
		insp_status_note.text = str(res.get("message", ""))
		selected_key = ""
		_rebuild_grid()


func _on_open_selected_species_atlas_pressed() -> void:
	var gs := _get_game_state()
	if not gs or selected_key.is_empty():
		return
	for inst_raw in gs.get_owned_insects():
		var inst: Dictionary = inst_raw as Dictionary
		if str(inst.get("instanceId", "")) == selected_key:
			open_species_in_atlas(str(inst.get("speciesId", "")))
			return


func _on_tab_collection_pressed() -> void:
	active_tab = "COLLECTION"
	selected_key = ""
	_apply_nav_bar_styles()
	_apply_tab_styles()
	_rebuild_grid()


func _on_tab_atlas_pressed() -> void:
	active_tab = "ATLAS"
	selected_key = ""
	_apply_nav_bar_styles()
	_apply_tab_styles()
	_rebuild_grid()


func _on_mist_pressed() -> void:
	var gs := _get_game_state()
	if gs and not selected_key.is_empty():
		var res: Dictionary = gs.care_mist(selected_key)
		insp_status_note.text = str(res.get("message", ""))
		_pulse_inspector_sprite()


func _on_feed_pressed() -> void:
	var gs := _get_game_state()
	if gs and not selected_key.is_empty():
		var res: Dictionary = gs.care_feed(selected_key, "")
		insp_status_note.text = str(res.get("message", ""))
		_pulse_inspector_sprite()


func _pulse_inspector_sprite() -> void:
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(insp_sprite, "scale", Vector2(1.06, 0.94), 0.10)
	tw.tween_property(insp_sprite, "scale", Vector2.ONE, 0.16)
