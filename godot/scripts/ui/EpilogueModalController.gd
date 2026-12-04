class_name EpilogueModalController
extends PanelContainer

## Grand Epilogue celebration modal ("Festival Mekarnya Lembah Kabut"),
## presenting player legacy stats, Master Penjaga badge unlock, and transition to Endless Sanctuary mode.

signal epilogue_finished(entered_sanctuary: bool)

const StoryCampaignService = preload("res://scripts/services/domains/StoryCampaignService.gd")

var _gs: Node = null
var _is_replay: bool = false

@onready var badge_label: Label = %EpilogueBadgeLabel
@onready var title_label: Label = %EpilogueTitleLabel
@onready var subtitle_label: Label = %EpilogueSubtitleLabel
@onready var body_label: Label = %EpilogueBodyLabel
@onready var stats_label: Label = %EpilogueStatsLabel
@onready var replay_close_btn: Button = %EpilogueReplayCloseBtn
@onready var sanctuary_btn: Button = %EpilogueSanctuaryBtn


func _ready() -> void:
	if is_instance_valid(sanctuary_btn) and not sanctuary_btn.pressed.is_connected(_on_sanctuary_pressed):
		sanctuary_btn.pressed.connect(_on_sanctuary_pressed)
	if is_instance_valid(replay_close_btn) and not replay_close_btn.pressed.is_connected(close_modal):
		replay_close_btn.pressed.connect(close_modal)


## Opens the Epilogue celebration overlay synced with current conservation & Atlas legacy stats.
func open_modal(gs: Node, replay_mode: bool = false) -> void:
	_gs = gs
	_is_replay = replay_mode
	var helper := StoryCampaignService.new()
	var script_dict: Dictionary = (gs.story_script as Dictionary) if (gs and gs.story_script is Dictionary) else {}
	var st_dict: Dictionary = (gs.state as Dictionary) if (gs and gs.state is Dictionary) else {}
	var summary: Dictionary = helper.build_epilogue_summary(st_dict, script_dict)

	if is_instance_valid(badge_label):
		badge_label.text = "★ LENCANA MASTER: %s ★" % str(summary.get("rewardBadgeTitle", "Penjaga Abadi Lembah Kabut")).to_upper()
	if is_instance_valid(title_label):
		title_label.text = str(summary.get("title", "Festival Mekarnya Lembah Kabut"))
	if is_instance_valid(subtitle_label):
		subtitle_label.text = str(summary.get("subtitle", ""))
	if is_instance_valid(body_label):
		body_label.text = str(summary.get("body", ""))
		body_label.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(body_label, "modulate:a", 1.0, 0.28)
	if is_instance_valid(stats_label):
		var path_label: String = "Penjaga Sejati (Jalur Tebusan)" if bool(summary.get("isRedeemed", false)) else "Penjaga Sejati (Konservasi Murni)"
		stats_label.text = "Warisan Hari %d  ·  Spesies Terbuka: %d/12  ·  Rata-rata Bioma: %d%%\nSkor Konservasi: %d  ·  Diari Kakek: %d/7  ·  Kedekatan Warga: %d  ·  %s" % [
			int(summary.get("currentDay", 1)),
			int(summary.get("speciesCount", 0)),
			int(summary.get("avgBiomeVitality", 50)),
			int(summary.get("alignment", 10)),
			int(summary.get("diaryCount", 1)),
			int(summary.get("totalTrust", 0)),
			path_label,
		]
	if is_instance_valid(replay_close_btn):
		replay_close_btn.visible = _is_replay
	if is_instance_valid(sanctuary_btn):
		sanctuary_btn.text = "Kembali ke Sanctuary" if _is_replay else "Masuk Mode Sanctuary Bebas & Simpan"
	_play_sfx("BADGE_UNLOCK")
	visible = true


## Dismisses the Epilogue celebration modal gracefully and records completion if first viewing.
func close_modal() -> void:
	if not _is_replay and _gs and _gs.has_method("mark_epilogue_completed"):
		_gs.mark_epilogue_completed()
	visible = false
	epilogue_finished.emit(true)


func _on_sanctuary_pressed() -> void:
	_play_sfx("UI_TAP")
	if not _is_replay and _gs:
		if _gs.has_method("mark_epilogue_completed"):
			_gs.mark_epilogue_completed()
		if _gs.has_method("manual_save_game"):
			_gs.manual_save_game()
	visible = false
	epilogue_finished.emit(true)


func _play_sfx(cue_id: String) -> void:
	var audio := get_node_or_null("/root/AudioFeedbackService") if is_inside_tree() else null
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx(cue_id)
