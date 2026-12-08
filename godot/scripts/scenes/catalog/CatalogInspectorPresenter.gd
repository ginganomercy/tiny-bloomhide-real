class_name CatalogInspectorPresenter
extends RefCounted

## Side-panel inspector presenter for owned specimen stats, anatomy hotspot pins, and naturalist quizzes.

const BotanicalTheme = preload("res://scripts/ui/BotanicalTheme.gd")
const CardBuilder = preload("res://scripts/scenes/catalog/CatalogCardBuilder.gd")

const DORMANT_MIX_ACTIVE: float = 0.70


## Populates the right-hand inspector panel with live care stats for an owned specimen.
static func populate_collection_inspector(
	ui: Dictionary,
	gs: Node,
	instance_id: String,
	manifest_species: Dictionary
) -> void:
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

	(ui["care_stats_group"] as VBoxContainer).visible = true
	(ui["atlas_details_group"] as VBoxContainer).visible = false
	(ui["hotspot_card"] as PanelContainer).visible = false
	_clear_children(ui["hotspot_overlay"] as Control)

	var sp_id: String = str(target.get("speciesId", ""))
	var def: Dictionary = gs.get_species_def(sp_id)
	var r_str: String = str(target.get("rarity", "COMMON"))
	var r_idx: int = maxi(0, BotanicalTheme.RARITY_NAMES.find(r_str))
	var stage_str: String = str(target.get("lifecycleStage", "IMAGO"))
	var dormant: bool = bool(target.get("isDormant", false))

	var insp_rarity_pill: Label = ui["insp_rarity_pill"]
	insp_rarity_pill.text = "%s · %s" % [r_str, str(target.get("morphId", ""))]
	insp_rarity_pill.add_theme_color_override("font_color", BotanicalTheme.get_rarity_color(r_idx))
	(ui["insp_name"] as Label).text = str(def.get("commonName", sp_id))
	(ui["insp_latin"] as Label).text = str(def.get("scientificName", ""))
	(ui["insp_meta"] as Label).text = "Siklus %s · %s · Gen %d" % [
		str(def.get("metamorphosis", "")),
		stage_str,
		int(target.get("generation", 1))
	]

	var g: Dictionary = def.get("growthSeconds", {})
	var dur: float = 1.0
	if stage_str == "EGG":
		dur = float(g.get("egg", 90))
	elif stage_str == "JUVENILE":
		dur = float(g.get("juvenile", 200))
	elif stage_str == "PUPA":
		dur = float(g.get("pupa", 180))
	(ui["insp_growth_bar"] as ProgressBar).value = (
		100.0 if stage_str in ["IMAGO", "ELDER"]
		else clampf((float(target.get("stageProgressSec", 0.0)) / maxf(1.0, dur)) * 100.0, 0.0, 100.0)
	)

	(ui["insp_embun_val"] as Label).text = "%.0f%%" % float(target.get("hydration", 0.0))
	(ui["insp_kenyang_val"] as Label).text = "%.0f%%" % float(target.get("satiety", 0.0))
	(ui["insp_temp_val"] as Label).text = "%d–%d°C / %d–%d%%" % [
		int(def.get("idealTempMinC", 22)),
		int(def.get("idealTempMaxC", 28)),
		int(def.get("idealHumidityMinPct", 60)),
		int(def.get("idealHumidityMaxPct", 80))
	]
	var diets: Array = def.get("preferredDiets", [])
	(ui["insp_diet_val"] as Label).text = ", ".join(diets).replace("_", " ").capitalize()

	var release_btn: Button = ui["release_btn"]
	release_btn.disabled = (stage_str != "IMAGO" and stage_str != "ELDER")
	release_btn.text = "Lepas Liar (+Vitality)" if not release_btn.disabled else "Lepas (Perlu IMAGO)"
	(ui["insp_status_note"] as Label).text = (
		"DORMAN: Semprot embun & beri pakan untuk membangunkan!" if dormant
		else "Terhubung langsung ke save terarium."
	)

	var insp_sprite: TextureRect = ui["insp_sprite"]
	var tex: Texture2D = CardBuilder.resolve_stage_texture(manifest_species, sp_id, stage_str)
	if tex:
		insp_sprite.texture = tex
	var mat: ShaderMaterial = ui["insp_shader_mat"]
	_apply_inspector_shader_motion(mat, manifest_species, sp_id, stage_str, r_idx, dormant)


## Configures species-aware shader motion parameters cleanly across all 12 species & stages.
static func _apply_inspector_shader_motion(
	mat: ShaderMaterial,
	manifest_species: Dictionary,
	sp_id: String,
	stage_str: String,
	rarity_idx: int,
	is_dormant: bool
) -> void:
	mat.set_shader_parameter("rarity_mode", rarity_idx)
	mat.set_shader_parameter("dormant_mix", DORMANT_MIX_ACTIVE if is_dormant else 0.0)
	var entry: Dictionary = manifest_species.get(sp_id, {}) as Dictionary
	var adult_behavior: String = str(entry.get("behavior", "PATROL_CRAWLER"))
	var profile: int = 3
	var wing_hz: float = 0.0
	var peristalsis: float = 0.0

	if stage_str == "EGG" or stage_str == "PUPA":
		profile = 0
	elif stage_str == "JUVENILE":
		profile = 2 if adult_behavior == "AMBUSH_STALKER" else 3
		peristalsis = 0.85 if profile == 3 else 0.0
	elif adult_behavior == "FLYER_GLIDE":
		profile = 1
		wing_hz = 14.0 if sp_id in ["MRS_02", "MDW_03"] else 4.5
	elif adult_behavior == "AMBUSH_STALKER":
		profile = 2
	else:
		profile = 3

	mat.set_shader_parameter("motion_profile", profile)
	mat.set_shader_parameter("wing_beat_hz", wing_hz)
	mat.set_shader_parameter("peristalsis_mix", peristalsis)
	mat.set_shader_parameter("glow_pulse", 0.78 if (sp_id == "MRS_01" and stage_str in ["IMAGO", "ELDER"]) else 0.0)


## Populates the right-hand inspector panel with taxonomy, anatomy pins, and naturalist quiz UI.
static func populate_atlas_inspector(
	ui: Dictionary,
	gs: Node,
	sp_id: String,
	manifest_species: Dictionary,
	on_pulse: Callable,
	on_rebuild_grid: Callable
) -> void:
	if not gs:
		return
	var def: Dictionary = gs.get_species_def(sp_id)
	if def.is_empty():
		return

	(ui["care_stats_group"] as VBoxContainer).visible = false
	(ui["atlas_details_group"] as VBoxContainer).visible = true
	(ui["hotspot_card"] as PanelContainer).visible = true

	var edu: Dictionary = def.get("education", {})
	var tax: Dictionary = edu.get("taxonomy", {})
	var badges: Array = gs.state.get("unlockedBadges", [])
	var has_badge: bool = badges.has("ATLAS_" + sp_id)

	var insp_rarity_pill: Label = ui["insp_rarity_pill"]
	insp_rarity_pill.text = "ATLAS ALAM · %s" % ("LENCANA TERBUKA" if has_badge else "EKSPLORASI")
	insp_rarity_pill.add_theme_color_override("font_color", BotanicalTheme.get_rarity_color(1 if has_badge else 0))
	(ui["insp_name"] as Label).text = str(def.get("commonName", sp_id))
	(ui["insp_latin"] as Label).text = str(def.get("scientificName", ""))
	(ui["insp_meta"] as Label).text = "%s · Ordo %s · Famili %s" % [
		str(tax.get("className", "Insecta")),
		str(tax.get("order", "")),
		str(tax.get("family", ""))
	]
	(ui["insp_growth_bar"] as ProgressBar).value = 100.0

	var insp_sprite: TextureRect = ui["insp_sprite"]
	var tex: Texture2D = CardBuilder.resolve_stage_texture(manifest_species, sp_id, "IMAGO")
	if tex:
		insp_sprite.texture = tex
	var mat: ShaderMaterial = ui["insp_shader_mat"]
	_apply_inspector_shader_motion(mat, manifest_species, sp_id, "IMAGO", 0, false)

	(ui["taxonomy_label"] as Label).text = "Taksonomi: %s / %s / %s" % [str(tax.get("className", "")), str(tax.get("order", "")), str(tax.get("family", ""))]
	(ui["ecology_label"] as Label).text = "Peran Ekologi: " + str(edu.get("ecologicalRoleSummary", ""))
	(ui["lifecycle_label"] as Label).text = "Metamorfosis (%s): %s" % [str(def.get("metamorphosis", "")), str(edu.get("lifecycleExplanation", ""))]
	(ui["microclimate_label"] as Label).text = "Mikroklimat Ideal (%d–%d°C · %d–%d%% RH): %s" % [
		int(def.get("idealTempMinC", 22)),
		int(def.get("idealTempMaxC", 28)),
		int(def.get("idealHumidityMinPct", 60)),
		int(def.get("idealHumidityMaxPct", 80)),
		str(edu.get("microclimateReason", ""))
	]
	_render_habitat_guide(ui["habitat_guide_label"] as Label, gs, def)
	(ui["conservation_label"] as Label).text = "Konservasi: " + str(edu.get("conservationNote", ""))
	(ui["fun_fact_label"] as Label).text = "Fakta Lapangan: " + str(edu.get("funFact", ""))

	build_hotspot_pins(ui, edu.get("anatomyHotspots", []), on_pulse)
	build_quiz_ui(ui, gs, sp_id, edu.get("fieldQuiz", []), on_rebuild_grid)


static func _render_habitat_guide(lbl: Label, gs: Node, def: Dictionary) -> void:
	var biome_id: String = str(def.get("biomeId", ""))
	var vit_pct: int = int(gs.state.get("biomeVitality", {}).get(biome_id, 50))
	var diets_arr: Array = def.get("preferredDiets", [])
	var morph_names: Array = []
	for m_raw in def.get("morphs", []):
		var m: Dictionary = m_raw as Dictionary
		morph_names.append("%s (%s)" % [str(m.get("rarity", "")), str(m.get("label", ""))])
	var g_sec: Dictionary = def.get("growthSeconds", {})
	lbl.text = "Panduan Habitat & Morf: Bioma %s (Vitality %d%%) · Pakan: %s · Fase (Telur %dd / Muda %dd / Pupa %dd) · Nilai Dasar %d Koin · Varian Morf: %s" % [
		biome_id,
		vit_pct,
		", ".join(PackedStringArray(diets_arr)).replace("_", " ").capitalize(),
		int(g_sec.get("egg", 90)),
		int(g_sec.get("juvenile", 200)),
		int(g_sec.get("pupa", 0)),
		int(def.get("basePriceCoins", 180)),
		" | ".join(PackedStringArray(morph_names))
	]


## Renders interactive UV anatomy pin buttons over the inspector specimen viewport.
static func build_hotspot_pins(ui: Dictionary, hotspots: Array, on_pulse: Callable) -> void:
	var hotspot_overlay: Control = ui["hotspot_overlay"]
	var hotspot_title: Label = ui["hotspot_title"]
	var hotspot_body: Label = ui["hotspot_body"]
	_clear_children(hotspot_overlay)
	hotspot_title.text = "Lensa Anatomi: Pilih Pin [1–%d]" % hotspots.size()
	hotspot_body.text = "Ketuk pin bernomor di atas tubuh spesimen untuk mempelajari fungsi biologisnya."

	var pin_style: StyleBoxFlat = BotanicalTheme.make_surface_box(
		BotanicalTheme.COLOR_PIN_BG, BotanicalTheme.COLOR_PIN_BORDER, 2, 18, 0, 0
	)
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
		pin.add_theme_stylebox_override("normal", pin_style)
		pin.add_theme_color_override("font_color", BotanicalTheme.COLOR_WHITE)
		pin.pressed.connect(func() -> void:
			hotspot_title.text = "[%d] %s" % [i + 1, str(spot.get("label", ""))]
			hotspot_body.text = str(spot.get("bioFunction", ""))
			on_pulse.call()
		)
		hotspot_overlay.add_child(pin)

	if hotspots.size() > 0:
		var first: Dictionary = hotspots[0] as Dictionary
		hotspot_title.text = "[1] %s" % str(first.get("label", ""))
		hotspot_body.text = str(first.get("bioFunction", ""))


## Renders the interactive naturalist identification quiz list for the selected species.
static func build_quiz_ui(
	ui: Dictionary,
	gs: Node,
	sp_id: String,
	quiz_arr: Array,
	on_rebuild_grid: Callable
) -> void:
	var quiz_box: VBoxContainer = ui["quiz_box"]
	var insp_status_note: Label = ui["insp_status_note"]
	_clear_children(quiz_box)

	var completed: Array = gs.state.get("quizCompletedIds", []) if gs else []
	quiz_box.add_child(BotanicalTheme.make_label("Kuis Identifikasi Naturalis (+45 Koin / soal)", 13, BotanicalTheme.COLOR_BORDER_TERRA))

	for qi in range(quiz_arr.size()):
		var q: Dictionary = quiz_arr[qi] as Dictionary
		var q_key := "%s#%d" % [sp_id, qi]
		var is_done: bool = completed.has(q_key)

		var q_panel := PanelContainer.new()
		q_panel.add_theme_stylebox_override("panel", BotanicalTheme.make_surface_box(BotanicalTheme.COLOR_PARCEL_QUIZ_BG, Color.TRANSPARENT, 0, 8, 8, 8))
		quiz_box.add_child(q_panel)

		var q_vbox := VBoxContainer.new()
		q_vbox.add_theme_constant_override("separation", 4)
		q_panel.add_child(q_vbox)

		q_vbox.add_child(BotanicalTheme.make_label("%d. %s %s" % [qi + 1, str(q.get("question", "")), "[LULUS]" if is_done else ""], 12, BotanicalTheme.COLOR_INK_DARK, true))

		var opts: Array = q.get("options", [])
		for oi in range(opts.size()):
			var opt_btn := Button.new()
			opt_btn.text = str(opts[oi])
			opt_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			opt_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			opt_btn.custom_minimum_size = Vector2(0, 36)
			opt_btn.pressed.connect(func() -> void:
				var res: Dictionary = gs.submit_quiz_answer(sp_id, qi, oi)
				var ok_ans: bool = bool(res.get("correct", false))
				var reward: int = int(res.get("rewardCoins", 0))
				if ok_ans:
					insp_status_note.text = "Benar! %s %s" % [str(res.get("explanation", "")), ("(+%d Koin!)" % reward if reward > 0 else "")]
					insp_status_note.add_theme_color_override("font_color", BotanicalTheme.COLOR_INK_SUCCESS)
					on_rebuild_grid.call()
				else:
					insp_status_note.text = "Belum tepat — baca ringkasan metamorfosis & ekologi di atas lalu coba lagi!"
					insp_status_note.add_theme_color_override("font_color", BotanicalTheme.COLOR_INK_DANGER)
			)
			q_vbox.add_child(opt_btn)


static func _clear_children(container: Node) -> void:
	for c in container.get_children():
		c.queue_free()
