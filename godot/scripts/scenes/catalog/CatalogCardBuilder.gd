class_name CatalogCardBuilder
extends RefCounted

## Static UI card and parchment filter styling helpers for CollectionCatalogController.

const BotanicalTheme = preload("res://scripts/ui/BotanicalTheme.gd")
const UiNavStyleHelper = preload("res://scripts/ui/UiNavStyleHelper.gd")

const CARD_IDLE_SWAY_AMP: float = 0.010
const CARD_IDLE_SPEED_HZ: float = 0.42
const CARD_PHASE_STAGGER_RAD: float = 1.15
const DORMANT_MIX_ACTIVE: float = 0.70
const MASCOT_SPECIES_ID: String = "ORC_01"
const MASCOT_SEAL_SIZE_PX: int = 16
const MASCOT_BADGE_TEXT: String = "★ MASKOT"


## Styles the catalog search box and filter dropdowns with shared parchment BotanicalTheme tokens.
static func apply_parchment_control_styles(search_input: LineEdit, option_buttons: Array) -> void:
	var box: StyleBoxFlat = BotanicalTheme.make_input_style()
	search_input.add_theme_stylebox_override("normal", box)
	search_input.add_theme_color_override("font_color", BotanicalTheme.COLOR_INK_DARK)
	search_input.add_theme_color_override("font_placeholder_color", BotanicalTheme.COLOR_INK_PLACEHOLDER)

	for opt_raw in option_buttons:
		var opt: OptionButton = opt_raw as OptionButton
		opt.add_theme_stylebox_override("normal", box)
		opt.add_theme_stylebox_override("hover", box)
		opt.add_theme_color_override("font_color", BotanicalTheme.COLOR_INK_DARK)
		opt.add_theme_color_override("font_hover_color", BotanicalTheme.COLOR_BORDER_SELECTED)


## Builds a specimen collection grid card displaying stage, morph, generation, and purity.
static func create_collection_card(
	inst: Dictionary,
	def: Dictionary,
	manifest_species: Dictionary,
	rig_shader: Shader,
	active_tab: String,
	card_index: int,
	on_select: Callable
) -> PanelContainer:
	var inst_id: String = str(inst.get("instanceId", ""))
	var sp_id: String = str(inst.get("speciesId", ""))
	var r_str: String = str(inst.get("rarity", "COMMON"))
	var r_idx: int = maxi(0, BotanicalTheme.RARITY_NAMES.find(r_str))
	var stage_str: String = str(inst.get("lifecycleStage", "IMAGO"))
	var dormant: bool = bool(inst.get("isDormant", false))
	return _build_base_card(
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
		dormant,
		manifest_species,
		rig_shader,
		active_tab,
		card_index,
		on_select
	)


## Builds a botanical field-atlas card displaying badge status, order, and base species value.
static func create_atlas_card(
	def: Dictionary,
	has_badge: bool,
	manifest_species: Dictionary,
	rig_shader: Shader,
	active_tab: String,
	card_index: int,
	on_select: Callable
) -> PanelContainer:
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
		false,
		manifest_species,
		rig_shader,
		active_tab,
		card_index,
		on_select
	)


static func _build_base_card(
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
	is_dormant: bool,
	manifest_species: Dictionary,
	rig_shader: Shader,
	active_tab: String,
	card_index: int,
	on_select: Callable
) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(228, 214)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			on_select.call(item_key)
	)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	card.add_child(vbox)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 4)
	vbox.add_child(top_row)
	top_row.add_child(BotanicalTheme.make_label(top_left_txt, 11, BotanicalTheme.get_rarity_color(color_idx)))
	if sp_id == MASCOT_SPECIES_ID:
		var mascot_seal: TextureRect = UiNavStyleHelper.create_brand_seal(MASCOT_SEAL_SIZE_PX, false)
		mascot_seal.name = "MascotSeal"
		top_row.add_child(mascot_seal)
		top_row.add_child(BotanicalTheme.make_label(MASCOT_BADGE_TEXT, 10, BotanicalTheme.COLOR_BRAND_ORCHID_PINK))

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)

	top_row.add_child(BotanicalTheme.make_label(top_right_txt, 10, BotanicalTheme.COLOR_INK_SUBTLE))

	var stage := PanelContainer.new()
	stage.custom_minimum_size = Vector2(0, 110)
	stage.add_theme_stylebox_override("panel", BotanicalTheme.make_surface_box(BotanicalTheme.COLOR_STAGE_MINT_BG, Color.TRANSPARENT, 0, 8, 0, 0))
	stage.mouse_filter = Control.MOUSE_FILTER_PASS
	vbox.add_child(stage)

	var tex_rect := TextureRect.new()
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.custom_minimum_size = Vector2(170, 96)
	tex_rect.mouse_filter = Control.MOUSE_FILTER_PASS
	var tex: Texture2D = resolve_stage_texture(manifest_species, sp_id, stage_str)
	if tex:
		tex_rect.texture = tex
	var card_mat := ShaderMaterial.new()
	card_mat.shader = rig_shader
	card_mat.set_shader_parameter("rarity_mode", color_idx if active_tab == "COLLECTION" else 0)
	card_mat.set_shader_parameter("motion_profile", 1 if (stage_str == "IMAGO" and sp_id in ["MDW_01", "MRS_01"]) else (2 if sp_id == "ORC_01" and stage_str == "IMAGO" else 3))
	card_mat.set_shader_parameter("sway_amp_rad", CARD_IDLE_SWAY_AMP)
	card_mat.set_shader_parameter("speed_hz", CARD_IDLE_SPEED_HZ)
	card_mat.set_shader_parameter("phase_offset", fmod(float(card_index) * CARD_PHASE_STAGGER_RAD, TAU))
	card_mat.set_shader_parameter("dormant_mix", DORMANT_MIX_ACTIVE if is_dormant else 0.0)
	card_mat.set_shader_parameter("glow_pulse", 0.65 if (sp_id == "MRS_01" and stage_str == "IMAGO") else 0.0)
	tex_rect.material = card_mat
	stage.add_child(tex_rect)

	var name_lbl: Label = BotanicalTheme.make_label(title_txt, 14, BotanicalTheme.COLOR_INK_DARK)
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vbox.add_child(name_lbl)

	vbox.add_child(BotanicalTheme.make_label(latin_txt, 11, BotanicalTheme.COLOR_INK_LATIN))

	var foot := HBoxContainer.new()
	vbox.add_child(foot)
	var fl: Label = BotanicalTheme.make_label(foot_left_txt, 11, BotanicalTheme.COLOR_INK_TEAL)
	fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	foot.add_child(fl)
	foot.add_child(BotanicalTheme.make_label(foot_right_txt, 11, BotanicalTheme.COLOR_INK_GOLD))

	return card


## Highlights the currently selected catalog card border and resets unselected cards.
static func refresh_card_selection_borders(card_buttons: Dictionary, selected_key: String) -> void:
	for k in card_buttons.keys():
		var card: PanelContainer = card_buttons[k] as PanelContainer
		card.add_theme_stylebox_override("panel", BotanicalTheme.make_card_style(str(k) == selected_key, 12, 8, 8))


## Resolves the sprite texture for a species and lifecycle stage from manifest data.
static func resolve_stage_texture(manifest_species: Dictionary, sp_id: String, stage_str: String) -> Texture2D:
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
