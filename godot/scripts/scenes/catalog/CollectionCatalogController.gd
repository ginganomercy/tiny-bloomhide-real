class_name CollectionCatalogController
extends Control

## Separate Collector Book & Interactive Entomology Field Atlas Scene.
## Delegates parchment card rendering to CatalogCardBuilder and inspector/quiz logic to CatalogInspectorPresenter.

const RIG_SHADER: Shader = preload("res://shaders/wingspan_creature_rig.gdshader")
const UiNavStyleHelper = preload("res://scripts/ui/UiNavStyleHelper.gd")
const BotanicalTheme = preload("res://scripts/ui/BotanicalTheme.gd")
const CardBuilder = preload("res://scripts/scenes/catalog/CatalogCardBuilder.gd")
const InspectorPresenter = preload("res://scripts/scenes/catalog/CatalogInspectorPresenter.gd")

const MANIFEST_JSON_PATH := "res://assets/sprites/manifest.json"
const INSPECTOR_SWAY_AMP: float = 0.020
const INSPECTOR_SPEED_HZ: float = 0.52
const TERRARIUM_SCENE_PATH := "res://scenes/screens/TerrariumMain.tscn"
const EXPEDITION_SCENE_PATH := "res://scenes/screens/FieldExpedition.tscn"
const BREEDING_SHOP_SCENE_PATH := "res://scenes/screens/BreedingShop.tscn"
const VisualRouter = preload("res://scripts/diorama/SceneVisualRouter.gd")
const OVERWORLD_SCENE_PATH := "res://scenes/screens/OverworldWorld.tscn"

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


## Initializes sprite manifest, filter controls, pending atlas deep-link, and card grid.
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


## Switches directly to the Field Atlas tab and inspects the specified species ID.
func open_species_in_atlas(sp_id: String) -> void:
	active_tab = "ATLAS"
	selected_key = sp_id
	_apply_nav_bar_styles()
	_apply_tab_styles()
	_rebuild_grid()


func _update_responsive_columns() -> void:
	var scroll := card_grid.get_parent() as Control
	if scroll:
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
	CardBuilder.apply_parchment_control_styles(search_input, [rarity_filter, stage_filter, biome_filter, sort_select])
	rarity_filter.clear()
	rarity_filter.add_item("Semua Rarity")
	for r_name in BotanicalTheme.RARITY_NAMES:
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
		_populate_collection_grid(gs, q, r_filter_text, st_filter_text, b_filter_text)
	else:
		_populate_atlas_grid(all_sp, badges, q, b_filter_text)

	CardBuilder.refresh_card_selection_borders(card_buttons, selected_key)
	if not selected_key.is_empty():
		_select_item(selected_key)


func _populate_collection_grid(gs: Node, q: String, r_filter: String, st_filter: String, b_filter: String) -> void:
	rarity_filter.visible = true
	stage_filter.visible = true
	var rows: Array = []
	for inst_raw in gs.get_owned_insects():
		var inst: Dictionary = inst_raw as Dictionary
		var sp_id: String = str(inst.get("speciesId", ""))
		var def: Dictionary = gs.get_species_def(sp_id)
		var cname: String = str(def.get("commonName", sp_id))
		var sname: String = str(def.get("scientificName", ""))
		if not q.is_empty() and cname.to_lower().find(q) == -1 and sname.to_lower().find(q) == -1:
			continue
		if not r_filter.is_empty() and str(inst.get("rarity", "COMMON")) != r_filter:
			continue
		if not st_filter.is_empty() and str(inst.get("lifecycleStage", "IMAGO")) != st_filter:
			continue
		if not b_filter.is_empty() and str(def.get("biomeId", "")) != b_filter:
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
		var key: String = str(inst.get("instanceId", ""))
		var card: PanelContainer = CardBuilder.create_collection_card(
			inst, row["def"] as Dictionary, manifest_species, RIG_SHADER, active_tab, card_buttons.size(), _select_item
		)
		card_grid.add_child(card)
		card_buttons[key] = card
	if not card_buttons.has(selected_key) and rows.size() > 0:
		selected_key = str(((rows[0] as Dictionary)["inst"] as Dictionary).get("instanceId", ""))


func _populate_atlas_grid(all_sp: Array, badges: Array, q: String, b_filter: String) -> void:
	rarity_filter.visible = false
	stage_filter.visible = false
	var sp_rows: Array = []
	for item_raw in all_sp:
		var item: Dictionary = item_raw as Dictionary
		var cname: String = str(item.get("commonName", ""))
		var sname: String = str(item.get("scientificName", ""))
		if not q.is_empty() and cname.to_lower().find(q) == -1 and sname.to_lower().find(q) == -1:
			continue
		if not b_filter.is_empty() and str(item.get("biomeId", "")) != b_filter:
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
		var card: PanelContainer = CardBuilder.create_atlas_card(
			item, badges.has("ATLAS_" + sp_id), manifest_species, RIG_SHADER, active_tab, card_buttons.size(), _select_item
		)
		card_grid.add_child(card)
		card_buttons[sp_id] = card
	if not card_buttons.has(selected_key) and sp_rows.size() > 0:
		selected_key = str((sp_rows[0] as Dictionary).get("id", ""))


func _select_item(item_key: String) -> void:
	selected_key = item_key
	CardBuilder.refresh_card_selection_borders(card_buttons, selected_key)
	var ui := {
		"care_stats_group": care_stats_group, "atlas_details_group": atlas_details_group,
		"hotspot_card": hotspot_card, "hotspot_overlay": hotspot_overlay,
		"hotspot_title": hotspot_title, "hotspot_body": hotspot_body,
		"insp_rarity_pill": insp_rarity_pill, "insp_name": insp_name, "insp_latin": insp_latin,
		"insp_meta": insp_meta, "insp_growth_bar": insp_growth_bar, "insp_embun_val": insp_embun_val,
		"insp_kenyang_val": insp_kenyang_val, "insp_temp_val": insp_temp_val, "insp_diet_val": insp_diet_val,
		"release_btn": release_btn, "insp_status_note": insp_status_note, "insp_sprite": insp_sprite,
		"insp_shader_mat": insp_shader_mat, "taxonomy_label": taxonomy_label, "ecology_label": ecology_label,
		"lifecycle_label": lifecycle_label, "microclimate_label": microclimate_label,
		"habitat_guide_label": habitat_guide_label, "conservation_label": conservation_label,
		"fun_fact_label": fun_fact_label, "quiz_box": quiz_box
	}
	if active_tab == "COLLECTION":
		InspectorPresenter.populate_collection_inspector(ui, _get_game_state(), item_key, manifest_species)
	else:
		InspectorPresenter.populate_atlas_inspector(ui, _get_game_state(), item_key, manifest_species, _pulse_inspector_sprite, _rebuild_grid)


func _on_game_state_changed() -> void:
	_rebuild_grid()


func _on_back_to_terrarium_pressed() -> void:
	get_tree().change_scene_to_file(VisualRouter.resolve_terrarium_scene(_get_game_state()))


func _on_terrarium_pressed() -> void:
	get_tree().change_scene_to_file(VisualRouter.resolve_terrarium_scene(_get_game_state()))


func _on_expedition_pressed() -> void:
	get_tree().change_scene_to_file(EXPEDITION_SCENE_PATH)


func _on_overworld_pressed() -> void:
	get_tree().change_scene_to_file(VisualRouter.resolve_overworld_scene(_get_game_state()))


## Returns to the recorded caller scene or falls back to the overworld map.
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
