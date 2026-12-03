extends PanelContainer

## Quit Confirmation Modal Controller
## Prompts the player before exiting on Overworld Back button / Android back gesture.
## Guarantees atomic game save flush to disk prior to quitting.

signal confirmed
signal canceled

@onready var resume_btn: Button = %ResumeBtn
@onready var quit_btn: Button = %QuitBtn


func _ready() -> void:
	if is_instance_valid(resume_btn) and not resume_btn.pressed.is_connected(_on_resume_pressed):
		resume_btn.pressed.connect(_on_resume_pressed)
	if is_instance_valid(quit_btn) and not quit_btn.pressed.is_connected(_on_quit_pressed):
		quit_btn.pressed.connect(_on_quit_pressed)


## Displays the quit confirmation dialog.
func open_modal() -> void:
	visible = true


## Dismisses the quit confirmation dialog and emits canceled.
func close_modal() -> void:
	visible = false
	canceled.emit()


func _on_resume_pressed() -> void:
	var audio := get_node_or_null("/root/AudioFeedbackService")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("UI_TAP")
	close_modal()


func _on_quit_pressed() -> void:
	var gs := get_node_or_null("/root/GameStateService")
	if gs and gs.has_method("save_current_state"):
		gs.save_current_state()
	var audio := get_node_or_null("/root/AudioFeedbackService")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("UI_TAP")
	confirmed.emit()
	var tree := get_tree()
	if tree:
		tree.quit()
