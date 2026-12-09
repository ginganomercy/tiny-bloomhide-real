class_name OverworldHudController
extends RefCounted

## HUD navigation styling, mobile D-pad signal binding, and status readout helpers for OverworldController.

const UiNavStyleHelper = preload("res://scripts/ui/UiNavStyleHelper.gd")

const FALLBACK_D_PAD_DIRS := {
	"UpBtn": Vector2i(0, -1),
	"DownBtn": Vector2i(0, 1),
	"LeftBtn": Vector2i(-1, 0),
	"RightBtn": Vector2i(1, 0)
}


## Styles top-bar global destination buttons and status pills with shared UiNavStyleHelper tokens.
static func apply_hud_nav_styles(host: Node) -> void:
	UiNavStyleHelper.style_hud_status_pill(host.get_node_or_null("%CompassBadge") as PanelContainer)
	UiNavStyleHelper.style_active_location(host.get_node_or_null("%SaveBtn") as Button)
	UiNavStyleHelper.style_back_button(host.get_node_or_null("%JournalBtn") as Button)
	UiNavStyleHelper.style_back_button(host.get_node_or_null("%MuteAudioBtn") as Button)
	UiNavStyleHelper.style_back_button(host.get_node_or_null("%TimePhaseBtn") as Button)
	UiNavStyleHelper.style_global_destination(host.get_node_or_null("%TerrariumBtn") as Button)
	UiNavStyleHelper.style_global_destination(host.get_node_or_null("%LabShopBtn") as Button)
	UiNavStyleHelper.style_global_destination(host.get_node_or_null("%CatalogBtn") as Button)
	UiNavStyleHelper.style_global_destination(host.get_node_or_null("%SettingsBtn") as Button)


## Triggers an explicit manual save on GameStateService and displays SaveToastBanner feedback.
static func perform_manual_save(gs: Node, toast: Node, audio: Node) -> Dictionary:
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("UI_TAP")
	if not gs or not gs.has_method("manual_save_game"):
		return {"ok": false}
	var res: Dictionary = gs.manual_save_game()
	if is_instance_valid(toast) and toast.has_method("show_saved"):
		toast.show_saved(res)
	return res


## Connects MobileDPadOverlay signals and fallback buttons to player movement handlers.
static func wire_mobile_dpad(
	dpad_overlay: Control,
	player_provider: Callable,
	gs: Node,
	on_dir: Callable,
	on_sneak: Callable,
	on_interact: Callable,
	on_mode: Callable
) -> void:
	if not is_instance_valid(dpad_overlay):
		return

	if dpad_overlay.has_signal("direction_changed") and not dpad_overlay.direction_changed.is_connected(on_dir):
		dpad_overlay.direction_changed.connect(on_dir)
	if dpad_overlay.has_signal("sneak_toggled") and not dpad_overlay.sneak_toggled.is_connected(on_sneak):
		dpad_overlay.sneak_toggled.connect(on_sneak)
	if dpad_overlay.has_signal("interact_pressed") and not dpad_overlay.interact_pressed.is_connected(on_interact):
		dpad_overlay.interact_pressed.connect(on_interact)
	if dpad_overlay.has_signal("mode_changed") and not dpad_overlay.mode_changed.is_connected(on_mode):
		dpad_overlay.mode_changed.connect(on_mode)

	for btn_name in FALLBACK_D_PAD_DIRS.keys():
		var btn := dpad_overlay.find_child(btn_name, true, false) as Button
		var vec: Vector2i = FALLBACK_D_PAD_DIRS[btn_name]
		if btn and not btn.button_down.is_connected(on_dir.bind(vec)):
			btn.button_down.connect(func() -> void:
				var p: PlayerOverworld2D = player_provider.call()
				if is_instance_valid(p):
					p.set_virtual_direction(vec)
			)
			btn.button_up.connect(func() -> void:
				var p: PlayerOverworld2D = player_provider.call()
				if is_instance_valid(p) and p.virtual_dir == vec:
					p.set_virtual_direction(Vector2i.ZERO)
			)

	var sneak_btn := dpad_overlay.find_child("SneakToggleBtn", true, false) as Button
	if sneak_btn and not sneak_btn.toggled.is_connected(on_sneak):
		sneak_btn.toggled.connect(func(pressed: bool) -> void: on_sneak.call(pressed))

	var interact_btn := dpad_overlay.find_child("InteractBtn", true, false) as Button
	if interact_btn and not interact_btn.pressed.is_connected(on_interact):
		interact_btn.pressed.connect(func() -> void: on_interact.call())

	if gs and dpad_overlay.has_method("set_control_mode_by_name"):
		var ctrl_settings: Dictionary = gs.state.get("controlSettings", {})
		var initial_mode: String = str(ctrl_settings.get("joystickMode", "DPAD_FIXED"))
		dpad_overlay.set_control_mode_by_name(initial_mode)


## Updates top bar audio label, time phase label, current biome name/vitality, and inventory stats.
static func refresh_top_hud(
	controls: Dictionary,
	gs: Node,
	audio: Node,
	current_biome_id: String,
	biome_display_names: Dictionary
) -> void:
	var mute_audio_btn: Button = controls.get("mute_audio_btn")
	var time_phase_btn: Button = controls.get("time_phase_btn")
	var circadian_lighting: CircadianLighting2D = controls.get("circadian_lighting")
	var location_label: Label = controls.get("location_label")
	var stats_label: Label = controls.get("stats_label")

	if is_instance_valid(mute_audio_btn):
		mute_audio_btn.text = audio.get_mute_button_label() if (audio and audio.has_method("get_mute_button_label")) else "Suara: ON"
	if is_instance_valid(time_phase_btn) and is_instance_valid(circadian_lighting):
		time_phase_btn.text = circadian_lighting.get_phase_display_label()

	if current_biome_id.is_empty():
		location_label.text = "Lembah Kabut"
	else:
		var vit: int = int(gs.state.get("biomeVitality", {}).get(current_biome_id, 50)) if gs else 50
		location_label.text = "%s · %d%%" % [str(biome_display_names.get(current_biome_id, current_biome_id)), vit]

	if gs:
		var st: Dictionary = gs.state
		var cap: int = int(st.get("terrarium", {}).get("capacitySlots", 4))
		stats_label.text = "H%d · %dk · %d/%d" % [
			int(st.get("storyProgress", {}).get("currentDay", 1)),
			int(st.get("coins", 0)),
			(st.get("insects", []) as Array).size(),
			cap
		]


## Returns contextual Overworld prompt when cycling time of day unlocks/highlights an active story quest.
static func get_phase_story_prompt(gs: Node, phase: String) -> String:
	if not gs or phase != "NIGHT":
		return ""
	var ch: Dictionary = gs.get_active_story_chapter()
	if str(ch.get("chapterId", "")) == "ACT2_CH5_LAKSMI_LANTERN_NIGHT":
		return "Malam tiba! Jelajahi Rawa Lentera (Selatan) untuk mengamati Kunang-kunang BIOLUMINESCENT bagi Nenek Laksmi."
	return ""


## Connects Prologue, Journal, and Epilogue modals and opens pending opening/climax cutscenes cleanly.
static func wire_story_modals(
	journal_modal: Node,
	prologue_modal: Node,
	epilogue_modal: Node,
	gs: Node,
	cbs: Dictionary
) -> void:
	if is_instance_valid(journal_modal):
		if not journal_modal.journal_closed.is_connected(cbs["journal_closed"]):
			journal_modal.journal_closed.connect(cbs["journal_closed"])
		if not journal_modal.replay_prologue_requested.is_connected(cbs["replay_prologue"]):
			journal_modal.replay_prologue_requested.connect(cbs["replay_prologue"])
	var opened_prologue := false
	if is_instance_valid(prologue_modal):
		if not prologue_modal.prologue_finished.is_connected(cbs["prologue_finished"]):
			prologue_modal.prologue_finished.connect(cbs["prologue_finished"])
		if gs and gs.has_method("consume_prologue_autoplay") and gs.consume_prologue_autoplay():
			(cbs["pause"] as Callable).call(true)
			prologue_modal.open_modal(gs, false)
			opened_prologue = true
	if is_instance_valid(epilogue_modal):
		if not epilogue_modal.epilogue_finished.is_connected(cbs["epilogue_finished"]):
			epilogue_modal.epilogue_finished.connect(cbs["epilogue_finished"])
		if not opened_prologue:
			try_open_pending_epilogue(epilogue_modal, gs, cbs["pause"])


## Opens EpilogueModal automatically once Act IV climax unlocks epilogueUnlocked until first completion.
static func try_open_pending_epilogue(epilogue_modal: Node, gs: Node, pause_cb: Callable) -> bool:
	if not is_instance_valid(epilogue_modal) or not gs:
		return false
	var progress: Dictionary = gs.state.get("storyProgress", {})
	if bool(progress.get("epilogueUnlocked", false)) and not bool(progress.get("epilogueCompleted", false)):
		pause_cb.call(true)
		epilogue_modal.open_modal(gs, false)
		return true
	return false
