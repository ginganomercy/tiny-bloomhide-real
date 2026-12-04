class_name SaveToastBannerController
extends MarginContainer

## Animated non-blocking notification pill confirming explicit manual or checkpoint saves.

const FADE_IN_SEC: float = 0.18
const HOLD_VISIBLE_SEC: float = 2.2
const FADE_OUT_SEC: float = 0.35

@onready var message_label: Label = %SaveToastMessageLabel

var _toast_tween: Tween = null


func _ready() -> void:
	visible = false
	modulate.a = 0.0


## Displays the saved progress banner with day, act title, and timestamp for a brief duration.
func show_saved(summary: Dictionary) -> void:
	var day_num: int = int(summary.get("day", 1))
	var act_title: String = str(summary.get("actTitle", "Babak I"))
	var saved_time: String = str(summary.get("formattedTime", "--:--"))
	if is_instance_valid(message_label):
		message_label.text = "✓ Tersimpan · Hari %d · %s (%s)" % [day_num, act_title, saved_time]

	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()

	visible = true
	modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(self, "modulate:a", 1.0, FADE_IN_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_interval(HOLD_VISIBLE_SEC)
	_toast_tween.tween_property(self, "modulate:a", 0.0, FADE_OUT_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_toast_tween.finished.connect(func() -> void:
		if is_instance_valid(self):
			visible = false
	)
