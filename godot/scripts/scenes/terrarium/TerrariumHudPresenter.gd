class_name TerrariumHudPresenter
extends RefCounted

## HUD formatting, specimen selector strip, and metamorphosis modal presenter for TerrariumSceneController.

const BotanicalTheme = preload("res://scripts/ui/BotanicalTheme.gd")
const InsectActor = preload("res://scripts/entities/InsectCreature2D.gd")


## Refreshes header stats, audio toggle label, micro-climate readouts, and selected specimen panel.
static func refresh_hud(
	controls: Dictionary,
	game_state: Node,
	audio: Node,
	selected_instance_id: String,
	on_select_specimen: Callable
) -> void:
	if not game_state:
		return
	var st: Dictionary = game_state.state
	var env: Dictionary = st.get("terrarium", {})
	var story: Dictionary = st.get("storyProgress", {})
	var owned: Array = game_state.get_owned_insects()

	var header_stats_label: Label = controls.get("header_stats_label")
	var mute_audio_btn: Button = controls.get("mute_audio_btn")
	var temp_label: Label = controls.get("temp_label")
	var humidity_label: Label = controls.get("humidity_label")
	var specimen_strip: HBoxContainer = controls.get("specimen_strip")
	var selected_title_label: Label = controls.get("selected_title_label")
	var selected_stats_label: Label = controls.get("selected_stats_label")
	var climate_reason_label: Label = controls.get("climate_reason_label")
	var growth_progress: ProgressBar = controls.get("growth_progress")

	header_stats_label.text = "Hari %d · %d Koin · %d/%d" % [
		int(story.get("currentDay", 1)),
		int(st.get("coins", 0)),
		owned.size(),
		int(env.get("capacitySlots", 4))
	]
	if is_instance_valid(mute_audio_btn):
		mute_audio_btn.text = audio.get_mute_button_label() if (audio and audio.has_method("get_mute_button_label")) else "Suara: ON"
	temp_label.text = "%d°C" % int(env.get("tempC", 25))
	humidity_label.text = "%d%% RH" % int(env.get("humidityPct", 72))

	for child in specimen_strip.get_children():
		child.queue_free()
	var selected_inst: Dictionary = {}
	for inst_raw in owned:
		var inst: Dictionary = inst_raw as Dictionary
		var inst_id: String = str(inst.get("instanceId", ""))
		var sp_id: String = str(inst.get("speciesId", ""))
		var def: Dictionary = game_state.get_species_def(sp_id)
		var btn := Button.new()
		btn.text = "%s · %s" % [str(def.get("commonName", sp_id)).split(" ")[0], str(inst.get("lifecycleStage", ""))]
		btn.custom_minimum_size = Vector2(0, 34)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.disabled = (inst_id == selected_instance_id)
		btn.pressed.connect(func() -> void: on_select_specimen.call(inst_id))
		specimen_strip.add_child(btn)
		if inst_id == selected_instance_id:
			selected_inst = inst

	if selected_inst.is_empty():
		selected_title_label.text = "Belum ada spesimen terpilih."
		climate_reason_label.text = ""
		return

	_render_selected_specimen(
		selected_inst, env, game_state, selected_title_label, selected_stats_label, climate_reason_label, growth_progress
	)


static func _render_selected_specimen(
	selected_inst: Dictionary,
	env: Dictionary,
	game_state: Node,
	selected_title_label: Label,
	selected_stats_label: Label,
	climate_reason_label: Label,
	growth_progress: ProgressBar
) -> void:
	var s_sp_id: String = str(selected_inst.get("speciesId", ""))
	var s_def: Dictionary = game_state.get_species_def(s_sp_id)
	var s_stage: String = str(selected_inst.get("lifecycleStage", "IMAGO"))
	var dormant: bool = bool(selected_inst.get("isDormant", false))
	selected_title_label.text = "%s · %s · %s%s" % [
		str(s_def.get("commonName", s_sp_id)),
		s_stage,
		str(selected_inst.get("rarity", "COMMON")),
		" [DORMAN]" if dormant else ""
	]
	selected_stats_label.text = "Hidrasi %.0f%% · Kenyang %.0f%% · Gen %d · Purity %d" % [
		float(selected_inst.get("hydration", 0.0)),
		float(selected_inst.get("satiety", 0.0)),
		int(selected_inst.get("generation", 1)),
		int(selected_inst.get("purityScore", 72))
	]

	var t_cur: float = float(env.get("tempC", 25))
	var h_cur: float = float(env.get("humidityPct", 72))
	var t_min: float = float(s_def.get("idealTempMinC", 22))
	var t_max: float = float(s_def.get("idealTempMaxC", 28))
	var h_min: float = float(s_def.get("idealHumidityMinPct", 60))
	var h_max: float = float(s_def.get("idealHumidityMaxPct", 80))

	if dormant:
		climate_reason_label.text = "Dorman ⚠ (Perlu Embun & Pakan)"
		climate_reason_label.add_theme_color_override("font_color", BotanicalTheme.COLOR_INK_DANGER)
	elif t_cur >= t_min and t_cur <= t_max and h_cur >= h_min and h_cur <= h_max:
		climate_reason_label.text = "Iklim Ideal ✓ (%d–%d°C)" % [int(t_min), int(t_max)]
		climate_reason_label.add_theme_color_override("font_color", BotanicalTheme.COLOR_INK_SUCCESS)
	else:
		climate_reason_label.text = "Target: %d–%d°C · %d–%d%% RH" % [int(t_min), int(t_max), int(h_min), int(h_max)]
		climate_reason_label.add_theme_color_override("font_color", BotanicalTheme.COLOR_INK_WARN)

	if s_stage == "IMAGO" or s_stage == "ELDER":
		growth_progress.value = 100.0
	else:
		var dur: float = _stage_duration_sec(s_stage, s_def)
		var prog: float = float(selected_inst.get("stageProgressSec", 0.0))
		growth_progress.value = clampf((prog / maxf(1.0, dur)) * 100.0, 0.0, 100.0)


static func _stage_duration_sec(stage: String, def: Dictionary) -> float:
	var g: Dictionary = def.get("growthSeconds", {})
	if stage == "EGG":
		return float(g.get("egg", 90))
	if stage == "JUVENILE":
		return float(g.get("juvenile", 200))
	if stage == "PUPA":
		return float(g.get("pupa", 0))
	return 1.0


## Displays the educational metamorphosis note modal when a specimen reaches a new lifecycle stage.
static func show_evolution_modal(
	evo_modal: CenterContainer,
	evo_title_label: Label,
	evo_body_label: Label,
	game_state: Node,
	sp_id: String,
	new_stage: String
) -> void:
	if not game_state:
		return
	var def: Dictionary = game_state.get_species_def(sp_id)
	var edu_text: String = str(def.get("education", {}).get("lifecycleExplanation", "Serangga telah berevolusi ke tahap baru."))
	evo_title_label.text = "Catatan Metamorfosis: %s → %s!" % [str(def.get("commonName", sp_id)), new_stage]
	evo_body_label.text = edu_text
	evo_modal.visible = true


## Finds the nearest InsectCreature2D actor within tap radius of world_pos.
static func find_tapped_creature(creatures_root: Node2D, world_pos: Vector2, max_radius_px: float) -> Node2D:
	if not is_instance_valid(creatures_root):
		return null
	var best: InsectActor = null
	var best_dist: float = max_radius_px
	for child in creatures_root.get_children():
		if child is InsectActor:
			var creature: InsectActor = child as InsectActor
			var d: float = creature.position.distance_to(world_pos)
			if d < best_dist:
				best_dist = d
				best = creature
	return best
