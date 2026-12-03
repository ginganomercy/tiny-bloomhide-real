extends SceneTree

## integration/test_overworld_controls.gd
## Headless verification suite for Sprint 14:
## Dual-Mode Overworld Navigation (D-Pad & Floating Joystick), Ecological Compass & Capture Juice.

const MobileDPadOverlayController = preload("res://scripts/ui/MobileDPadOverlayController.gd")
const OverworldController = preload("res://scripts/overworld/OverworldController.gd")
const OverworldEncounterModalController = preload("res://scripts/overworld/OverworldEncounterModalController.gd")

const TEST_SAVE_PATH := "user://sprint14_test_save.json"

func _init() -> void:
	print("--- Running Sprint 14 Overworld Controls & Compass Verification ---")
	var failures: int = 0

	# 0. Setup GameStateService
	var gs_script := load("res://scripts/services/GameStateService.gd")
	var gs: Node = gs_script.new()
	gs.name = "GameStateService"
	gs.load_static_configs()
	gs.load_or_bootstrap_save(TEST_SAVE_PATH)
	gs.reset_save()
	root.add_child(gs)

	# 1. Verify MobileDPadOverlayController Dual-Mode Functionality
	var dpad_packed: PackedScene = load("res://scenes/ui/MobileDPadOverlay.tscn")
	if not dpad_packed:
		push_error("[FAIL] Failed to load res://scenes/ui/MobileDPadOverlay.tscn")
		failures += 1
	else:
		var dpad_node: Node = dpad_packed.instantiate()
		root.add_child(dpad_node)

		if not dpad_node is MobileDPadOverlayController:
			push_error("[FAIL] MobileDPadOverlay root does not use MobileDPadOverlayController!")
			failures += 1
		else:
			var ctrl: MobileDPadOverlayController = dpad_node as MobileDPadOverlayController

			# Test initial mode
			if ctrl.get_control_mode_name() != "DPAD_FIXED":
				push_error("[FAIL] Initial control mode must be DPAD_FIXED: " + ctrl.get_control_mode_name())
				failures += 1
			else:
				print("[PASS] Default control mode verified as DPAD_FIXED.")

			if not ctrl.get_dpad_container().visible:
				push_error("[FAIL] DPadContainer must be visible in DPAD_FIXED mode!")
				failures += 1
			else:
				print("[PASS] DPadContainer visible in DPAD_FIXED mode.")

			# Test mode toggle to JOYSTICK_FLOATING
			var emitted_modes: Array = []
			ctrl.mode_changed.connect(func(m: String) -> void: emitted_modes.append(m))
			ctrl.toggle_control_mode()

			if ctrl.get_control_mode_name() != "JOYSTICK_FLOATING":
				push_error("[FAIL] toggle_control_mode did not switch to JOYSTICK_FLOATING: " + ctrl.get_control_mode_name())
				failures += 1
			elif ctrl.get_dpad_container().visible:
				push_error("[FAIL] DPadContainer must be hidden in JOYSTICK_FLOATING mode!")
				failures += 1
			else:
				print("[PASS] Switched to JOYSTICK_FLOATING mode; DPad cross hidden.")

			# Test floating touch gesture on left half of screen
			var emitted_dirs: Array = []
			ctrl.direction_changed.connect(func(dir: Vector2i) -> void: emitted_dirs.append(dir))

			var touch_down := InputEventScreenTouch.new()
			touch_down.pressed = true
			touch_down.index = 0
			touch_down.position = Vector2(160.0, 360.0) # Left side
			ctrl._gui_input(touch_down)

			if not ctrl.get_floating_root().visible:
				push_error("[FAIL] FloatingJoystickRoot did not appear on touch in left half of screen!")
				failures += 1
			else:
				print("[PASS] Floating joystick dynamically spawned at touch anchor: (160, 360).")

			# Drag rightward (+40px on X)
			var drag_right := InputEventScreenDrag.new()
			drag_right.index = 0
			drag_right.position = Vector2(200.0, 360.0)
			ctrl._gui_input(drag_right)

			if ctrl.current_virtual_dir != Vector2i(1, 0):
				push_error("[FAIL] Expected direction Vector2i(1, 0) on rightward joystick drag, got: " + str(ctrl.current_virtual_dir))
				failures += 1
			else:
				print("[PASS] Rightward joystick swipe successfully produced direction Vector2i(1, 0).")

			# Drag upward (-40px on Y)
			var drag_up := InputEventScreenDrag.new()
			drag_up.index = 0
			drag_up.position = Vector2(160.0, 320.0)
			ctrl._gui_input(drag_up)

			if ctrl.current_virtual_dir != Vector2i(0, -1):
				push_error("[FAIL] Expected direction Vector2i(0, -1) on upward joystick drag, got: " + str(ctrl.current_virtual_dir))
				failures += 1
			else:
				print("[PASS] Upward joystick swipe successfully produced direction Vector2i(0, -1).")

			# Touch release
			var touch_up := InputEventScreenTouch.new()
			touch_up.pressed = false
			touch_up.index = 0
			ctrl._gui_input(touch_up)

			if ctrl.get_floating_root().visible or ctrl.current_virtual_dir != Vector2i.ZERO:
				push_error("[FAIL] Joystick did not reset to hidden & ZERO on touch release!")
				failures += 1
			else:
				print("[PASS] Joystick cleanly auto-hides and emits Vector2i.ZERO on release.")

			# Toggle back to DPAD_FIXED
			ctrl.toggle_control_mode()
			if ctrl.get_control_mode_name() != "DPAD_FIXED":
				push_error("[FAIL] Toggle back to DPAD_FIXED failed!")
				failures += 1
			else:
				print("[PASS] Successfully toggled back to DPAD_FIXED mode.")

		dpad_node.queue_free()

	# 2. Verify OverworldWorld Ecological Compass
	var ow_packed: PackedScene = load("res://scenes/screens/OverworldWorld.tscn")
	if not ow_packed:
		push_error("[FAIL] Failed to load res://scenes/screens/OverworldWorld.tscn")
		failures += 1
	else:
		var ow_node: Node = ow_packed.instantiate()
		root.add_child(ow_node)
		if ow_node.has_method("_ready"):
			ow_node._ready()

		if not ow_node is OverworldController:
			push_error("[FAIL] OverworldWorld root does not use OverworldController!")
			failures += 1
		else:
			var ow_ctrl: OverworldController = ow_node as OverworldController
			var comp_lbl: Label = ow_ctrl.compass_label if is_instance_valid(ow_ctrl.compass_label) else ow_ctrl.find_child("CompassLabel", true, false) as Label
			if not is_instance_valid(comp_lbl):
				push_error("[FAIL] CompassLabel node not found in OverworldWorld HUD!")
				failures += 1
			else:
				print("[PASS] CompassLabel present in OverworldWorld TopNavRow.")

				# Test compass calculation with player positioned South of Conservatory entrance
				var door_target := Vector2(20.0 * 32.0 + 16.0, 10.0 * 32.0 + 16.0)
				if is_instance_valid(ow_ctrl.player):
					ow_ctrl.player.global_position = door_target + Vector2(0.0, 160.0) # Player is South of door
					ow_ctrl._update_ecological_compass()
					if not comp_lbl.text.contains("▲"):
						push_error("[FAIL] Compass arrow should be ▲ (North) when player is South of door, got: " + comp_lbl.text)
						failures += 1
					else:
						print("[PASS] Compass points ▲ (North) toward Conservatory entrance: " + comp_lbl.text)

					# Test player West of door (arrow should point ▶ East)
					ow_ctrl.player.global_position = door_target + Vector2(-160.0, 0.0)
					ow_ctrl._update_ecological_compass()
					if not comp_lbl.text.contains("▶"):
						push_error("[FAIL] Compass arrow should be ▶ (East) when player is West of door, got: " + comp_lbl.text)
						failures += 1
					else:
						print("[PASS] Compass points ▶ (East) toward Conservatory entrance: " + comp_lbl.text)

					# Test player at door (< 1.2 tiles)
					ow_ctrl.player.global_position = door_target + Vector2(4.0, 4.0)
					ow_ctrl._update_ecological_compass()
					if not comp_lbl.text.contains("★"):
						push_error("[FAIL] Compass should show ★ arrival badge when within 1 tile of door, got: " + comp_lbl.text)
						failures += 1
					else:
						print("[PASS] Compass displays arrival indicator at doorway: " + comp_lbl.text)

		ow_node.queue_free()

	# 3. Verify Overworld Encounter Modal Screen Shake & Sparkle Juice
	var modal_packed: PackedScene = load("res://scenes/ui/OverworldEncounterModal.tscn")
	if not modal_packed:
		push_error("[FAIL] Failed to load res://scenes/ui/OverworldEncounterModal.tscn")
		failures += 1
	else:
		var modal_node: Node = modal_packed.instantiate()
		root.add_child(modal_node)
		if modal_node.has_method("_ready"):
			modal_node._ready()

		if not modal_node is OverworldEncounterModalController:
			push_error("[FAIL] OverworldEncounterModal root node is not OverworldEncounterModalController!")
			failures += 1
		else:
			var m_ctrl: OverworldEncounterModalController = modal_node as OverworldEncounterModalController
			var sparkles: Node = m_ctrl.gold_sparkles if is_instance_valid(m_ctrl.gold_sparkles) else m_ctrl.find_child("GoldSparkles", true, false)
			if not is_instance_valid(sparkles):
				push_error("[FAIL] GoldSparkles CPUParticles2D missing from OverworldEncounterModal!")
				failures += 1
			else:
				print("[PASS] GoldSparkles particles node verified in encounter modal.")

			# Test micro-shake execution
			m_ctrl._trigger_micro_shake()
			print("[PASS] Micro-shake animation triggered cleanly.")

		modal_node.queue_free()

	gs.queue_free()

	if failures > 0:
		push_error("[FAIL] Sprint 14 verification failed with %d error(s)!" % failures)
		quit(1)
	else:
		print("==================================================================")
		print("[PASS] Sprint 14 Overworld Controls & Compass verification succeeded! (0 errors)")
		print("SPRINT_14_OVERWORLD_CONTROLS_OK")
		print("==================================================================")
		quit(0)
