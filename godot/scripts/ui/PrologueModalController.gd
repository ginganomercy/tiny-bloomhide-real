class_name PrologueModalController
extends PanelContainer

## Interactive 4-slide opening Prologue cutscene introducing Grandpa Ardi's conservatory,
## Tuan Darmawan's auction threat, and the player's Day 1 conservation focus choice.

signal prologue_finished(choice_id: String)

const BotanicalTheme = preload("res://scripts/ui/BotanicalTheme.gd")
const UiNavStyleHelper = preload("res://scripts/ui/UiNavStyleHelper.gd")
const OrderShopPresenter = preload("res://scripts/scenes/breeding/OrderShopPresenter.gd")
const PortraitChoreographer = preload("res://scripts/ui/PortraitChoreographer.gd")

var _gs: Node = null
var _slides: Array = []
var _choices: Array = []
var _slide_idx: int = 0
var _is_replay: bool = false
var _portrait_shader_mat: ShaderMaterial = null
var _blink_state: Dictionary = {"timer": 2.9, "blinking": false}

@onready var speaker_portrait: TextureRect = get_node_or_null("%PrologueSpeakerPortrait") as TextureRect
@onready var progress_label: Label = %PrologueProgressLabel
@onready var speaker_label: Label = %PrologueSpeakerLabel
@onready var headline_label: Label = %PrologueHeadlineLabel
@onready var body_label: Label = %PrologueBodyLabel
@onready var choices_box: VBoxContainer = %PrologueChoicesBox
@onready var nav_row: HBoxContainer = %PrologueNavRow
@onready var skip_btn: Button = %PrologueSkipBtn
@onready var next_btn: Button = %PrologueNextBtn


func _ready() -> void:
	if is_instance_valid(skip_btn) and not skip_btn.pressed.is_connected(_on_skip_pressed):
		skip_btn.pressed.connect(_on_skip_pressed)
	if is_instance_valid(next_btn) and not next_btn.pressed.is_connected(_on_next_pressed):
		next_btn.pressed.connect(_on_next_pressed)


func _process(delta: float) -> void:
	if visible:
		PortraitChoreographer.step_blink(_portrait_shader_mat, _blink_state, delta)


## Opens the Prologue cutscene from campaign_story.json slides (starting at slide 0).
func open_modal(gs: Node, replay_mode: bool = false) -> void:
	_gs = gs
	_is_replay = replay_mode
	_slide_idx = 0
	_slides = []
	_choices = []
	if _gs and _gs.story_script is Dictionary:
		_slides = (_gs.story_script as Dictionary).get("prologueSlides", [])
		_choices = (_gs.story_script as Dictionary).get("prologueChoices", [])
	if _slides.is_empty():
		_finish_with_choice("")
		return
	_render_current_slide()
	visible = true


## Closes the Prologue modal gracefully when dismissed via hardware back / skip.
func close_modal() -> void:
	if _is_replay:
		visible = false
		prologue_finished.emit("")
		return
	_finish_with_choice("FOCUS_POLLINATORS")


func _render_current_slide() -> void:
	var slide: Dictionary = _slides[_slide_idx] as Dictionary
	var total: int = _slides.size()
	if is_instance_valid(progress_label):
		progress_label.text = "PROLOG KISAH · %d / %d" % [_slide_idx + 1, total]
	if is_instance_valid(speaker_label):
		speaker_label.text = str(slide.get("speaker", "Narasi")).to_upper()
	_update_speaker_portrait(
		str(slide.get("speaker", "")),
		str(slide.get("emotion", "NEUTRAL")),
		str(slide.get("emote", "NONE")),
		str(slide.get("posture", "IDLE_BREATH"))
	)
	if is_instance_valid(headline_label):
		headline_label.text = str(slide.get("headline", ""))
	if is_instance_valid(body_label):
		body_label.text = str(slide.get("body", ""))
		body_label.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(body_label, "modulate:a", 1.0, 0.22)

	var is_last_slide: bool = (_slide_idx >= total - 1)
	if is_instance_valid(choices_box):
		for child in choices_box.get_children():
			child.queue_free()
		choices_box.visible = is_last_slide and not _is_replay and _choices.size() > 0
		if choices_box.visible:
			for c_raw in _choices:
				var c: Dictionary = c_raw as Dictionary
				var c_id: String = str(c.get("choiceId", ""))
				var btn := Button.new()
				btn.custom_minimum_size = Vector2(0, 44)
				btn.focus_mode = Control.FOCUS_NONE
				btn.text = str(c.get("label", c_id))
				UiNavStyleHelper.style_active_location(btn)
				btn.pressed.connect(func() -> void: _finish_with_choice(c_id))
				choices_box.add_child(btn)

	if is_instance_valid(next_btn):
		next_btn.visible = (not is_last_slide) or _is_replay or _choices.is_empty()
		next_btn.text = "Tutup Putar Ulang" if (is_last_slide and _is_replay) else ("Mulai Hari 1 →" if is_last_slide else "Lanjutkan Kisah →")


func _update_speaker_portrait(
	speaker_name: String,
	emotion: String = "NEUTRAL",
	emote: String = "NONE",
	posture: String = "IDLE_BREATH"
) -> void:
	if not is_instance_valid(speaker_portrait):
		return
	var lower: String = speaker_name.to_lower()
	var cast_id := "Player_naturalist"
	if lower.contains("sekar"):
		cast_id = "NPC_sekar"
	elif lower.contains("darmawan"):
		cast_id = "NPC_darmawan"
	elif lower.contains("ardi"):
		cast_id = "NPC_ardi"
	var tex: Texture2D = PortraitChoreographer.resolve_expression_texture(cast_id, emotion)
	if tex == null:
		tex = OrderShopPresenter.resolve_portrait_texture(cast_id)
	if tex == null:
		tex = OrderShopPresenter.resolve_portrait_texture("Player_naturalist")
	speaker_portrait.texture = tex
	speaker_portrait.visible = (tex != null)
	if speaker_portrait.visible:
		_portrait_shader_mat = PortraitChoreographer.apply_live_portrait_shader(speaker_portrait, emotion, "#7B5E42", false, 0.4)
		PortraitChoreographer.spawn_emote_bubble(self, speaker_portrait, emote, false)
		PortraitChoreographer.play_posture(self, speaker_portrait, posture)


func _on_next_pressed() -> void:
	_play_tap()
	if _slide_idx < _slides.size() - 1:
		_slide_idx += 1
		_render_current_slide()
	else:
		close_modal()


func _on_skip_pressed() -> void:
	_play_tap()
	close_modal()


func _finish_with_choice(choice_id: String) -> void:
	_play_tap()
	if not _is_replay and _gs and _gs.has_method("complete_prologue"):
		_gs.complete_prologue(choice_id)
	visible = false
	prologue_finished.emit(choice_id)


func _play_tap() -> void:
	var audio := get_node_or_null("/root/AudioFeedbackService") if is_inside_tree() else null
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("UI_TAP")
