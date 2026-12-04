extends SceneTree

## integration/test_mobile_ux_safe_area.gd
## Headless test suite for Sprint 13:
## Safe-Area Notch, Multi-Aspect Ratio Scaling, Pinch-to-Zoom Clamping & Universal Touch Feedback.

func _init() -> void:
	print("--- Running Sprint 13 Mobile UX & Safe Area Verification ---")
	var failures: int = 0

	# 1. Verify MobileSafeAreaService Autoload in project.godot and runtime tree
	var project_cfg := ConfigFile.new()
	if project_cfg.load("res://project.godot") != OK or not project_cfg.has_section_key("autoload", "MobileSafeAreaService"):
		push_error("[FAIL] MobileSafeAreaService not registered in project.godot [autoload]!")
		failures += 1
	else:
		print("[PASS] MobileSafeAreaService autoload registered in project.godot.")

	var safe_service: Node = root.get_node_or_null("MobileSafeAreaService")
	if not safe_service:
		var safe_service_script = load("res://scripts/services/MobileSafeAreaService.gd")
		safe_service = safe_service_script.new()
		safe_service.name = "MobileSafeAreaService"
		root.add_child(safe_service)

	if not safe_service:
		push_error("[FAIL] Failed to instantiate MobileSafeAreaService!")
		failures += 1
	else:
		print("[PASS] MobileSafeAreaService operational.")

		var orient_val: int = int(project_cfg.get_value("display", "window/handheld/orientation", -1))
		if orient_val != 4:
			push_error("[FAIL] window/handheld/orientation must be 4 (SENSOR_LANDSCAPE), got %d" % orient_val)
			failures += 1
		else:
			print("[PASS] project.godot handheld orientation locked to SENSOR_LANDSCAPE (4).")

		if not safe_service.has_method("_enforce_mobile_landscape_orientation") or safe_service.SAFE_CORNER_BASE_H_PX < 24:
			push_error("[FAIL] MobileSafeAreaService missing runtime landscape enforcement or rounded corner margin!")
			failures += 1
		else:
			print("[PASS] Runtime mobile orientation & rounded-corner safe-area floor verified.")

		var dpad_packed := load("res://scenes/ui/MobileDPadOverlay.tscn") as PackedScene
		if dpad_packed:
			root.size = Vector2i(2400, 1080)
			safe_service.set_simulated_notch(48, 20, 48, 22)
			var dpad := dpad_packed.instantiate() as Control
			root.add_child(dpad)
			await process_frame
			var d_cont := dpad.find_child("DPadContainer", true, false) as Control
			var a_cluster := dpad.find_child("ActionCluster", true, false) as Control
			if not d_cont or d_cont.offset_left < 32.0 or d_cont.offset_bottom > -24.0:
				push_error("[FAIL] DPadContainer still too close to bottom-left corner!")
				failures += 1
			elif not a_cluster or a_cluster.offset_right > -32.0 or a_cluster.offset_bottom > -24.0:
				push_error("[FAIL] ActionCluster still too close to bottom-right corner!")
				failures += 1
			else:
				print("[PASS] MobileDPadOverlay corners padded cleanly at 2400x1080 + simulated notch.")
			dpad.queue_free()
			safe_service.clear_simulated_notch()
			root.size = Vector2i(1280, 720)

		# Test safe area insets
		var insets: Dictionary = safe_service.get_safe_area_insets()
		if not insets.has("left") or not insets.has("top") or not insets.has("right") or not insets.has("bottom"):
			push_error("[FAIL] get_safe_area_insets() missing cardinal keys!")
			failures += 1
		else:
			print("[PASS] Initial safe area insets valid: ", insets)

		# Test simulated notch insertion
		safe_service.set_simulated_notch(32, 0, 32, 18)
		var notched_insets: Dictionary = safe_service.get_safe_area_insets()
		if int(notched_insets["left"]) < 32 or int(notched_insets["bottom"]) < 18:
			push_error("[FAIL] Simulated notch insets not correctly applied: " + str(notched_insets))
			failures += 1
		else:
			print("[PASS] Simulated notch margins applied correctly: ", notched_insets)

		# Test apply_safe_area_to_margin on a test MarginContainer
		var test_margin := MarginContainer.new()
		root.add_child(test_margin)
		safe_service.apply_safe_area_to_margin(test_margin, 12, 12, 12, 12)
		var applied_left: int = test_margin.get_theme_constant("margin_left")
		var applied_bottom: int = test_margin.get_theme_constant("margin_bottom")
		if applied_left != 12 + 32 or applied_bottom != 12 + 18:
			push_error("[FAIL] MarginContainer constant overrides mismatch: left=%d, bottom=%d" % [applied_left, applied_bottom])
			failures += 1
		else:
			print("[PASS] MarginContainer theme constants dynamically insets safe margins (left=%d, bottom=%d)." % [applied_left, applied_bottom])

		# Reset simulated notch
		safe_service.clear_simulated_notch()
		test_margin.queue_free()

	# 2. Verify TerrariumSceneController Pinch-to-Zoom & Pan Clamping
	var terrarium_packed: PackedScene = load("res://scenes/screens/TerrariumMain.tscn")
	if not terrarium_packed:
		push_error("[FAIL] Failed to load res://scenes/screens/TerrariumMain.tscn")
		failures += 1
	else:
		var terrarium: Node = terrarium_packed.instantiate()
		root.add_child(terrarium)

		if not terrarium is TerrariumSceneController:
			push_error("[FAIL] TerrariumMain root node is not TerrariumSceneController!")
			failures += 1
		else:
			var ctrl: TerrariumSceneController = terrarium as TerrariumSceneController
			if ctrl.MIN_ZOOM_LEVEL != 1.0 or ctrl.MAX_ZOOM_LEVEL != 2.2:
				push_error("[FAIL] Terrarium zoom limits mismatch: MIN=%f, MAX=%f" % [ctrl.MIN_ZOOM_LEVEL, ctrl.MAX_ZOOM_LEVEL])
				failures += 1
			else:
				print("[PASS] Terrarium zoom bounds verified (1.0 <= zoom <= 2.2).")

			# Test zoom clamping logic
			ctrl.target_zoom = 3.5
			ctrl._clamp_camera_target()
			if ctrl.target_zoom > ctrl.MAX_ZOOM_LEVEL:
				# target_zoom clamp test via simulated drag event
				var drag_zoom_in := InputEventScreenDrag.new()
				ctrl.active_touch_points[0] = Vector2(100, 100)
				ctrl.active_touch_points[1] = Vector2(300, 100)
				ctrl.last_pinch_distance = 100.0
				drag_zoom_in.index = 1
				drag_zoom_in.position = Vector2(500, 100) # Increased distance -> zoom in
				ctrl._unhandled_input(drag_zoom_in)
				if ctrl.target_zoom > ctrl.MAX_ZOOM_LEVEL:
					push_error("[FAIL] target_zoom was not clamped to MAX_ZOOM_LEVEL: %f" % ctrl.target_zoom)
					failures += 1
				else:
					print("[PASS] Pinch zoom-in clamped cleanly at MAX_ZOOM_LEVEL: %f" % ctrl.target_zoom)

			# Test zoom-out clamping
			var drag_zoom_out := InputEventScreenDrag.new()
			ctrl.active_touch_points[0] = Vector2(100, 100)
			ctrl.active_touch_points[1] = Vector2(120, 100)
			ctrl.last_pinch_distance = 600.0
			drag_zoom_out.index = 1
			drag_zoom_out.position = Vector2(110, 100) # Decreased distance -> zoom out
			ctrl._unhandled_input(drag_zoom_out)
			if ctrl.target_zoom < ctrl.MIN_ZOOM_LEVEL:
				push_error("[FAIL] target_zoom was not clamped to MIN_ZOOM_LEVEL: %f" % ctrl.target_zoom)
				failures += 1
			else:
				print("[PASS] Pinch zoom-out clamped cleanly at MIN_ZOOM_LEVEL: %f" % ctrl.target_zoom)

			# Test boundary clamping at zoom = 1.0
			ctrl.target_zoom = 1.0
			ctrl.target_camera_pos = Vector2(-200.0, 999.0)
			ctrl._clamp_camera_target()
			if ctrl.target_camera_pos != Vector2(640.0, 360.0):
				push_error("[FAIL] Camera at zoom 1.0 did not lock to viewport center (640, 360): " + str(ctrl.target_camera_pos))
				failures += 1
			else:
				print("[PASS] Camera at zoom 1.0 firmly locks to conservatory center (640, 360), preventing out-of-bounds black borders.")

			# Test double-tap reset
			ctrl.active_touch_points.clear()
			ctrl.last_pinch_distance = -1.0
			ctrl.target_zoom = 2.0
			ctrl.target_camera_pos = Vector2(800.0, 450.0)
			var touch1 := InputEventScreenTouch.new()
			touch1.pressed = true
			touch1.index = 0
			touch1.position = Vector2(640, 360)
			ctrl._unhandled_input(touch1)
			touch1.pressed = false
			ctrl._unhandled_input(touch1)

			var touch2 := InputEventScreenTouch.new()
			touch2.pressed = true
			touch2.index = 0
			touch2.position = Vector2(640, 360)
			ctrl._unhandled_input(touch2) # Quick consecutive tap
			if ctrl.target_zoom != 1.0 or ctrl.target_camera_pos != Vector2(640, 360):
				push_error("[FAIL] Double-tap did not reset camera zoom & pos to defaults!")
				failures += 1
			else:
				print("[PASS] Double-tap successfully resets camera zoom to 1.0 and recenters conservatory view.")

		terrarium.queue_free()

	# 3. Verify Universal Button Touch Feedback
	var test_btn := Button.new()
	test_btn.text = "Test Touch Button"
	test_btn.custom_minimum_size = Vector2(60, 44)
	root.add_child(test_btn)
	# Allow frame for node_added signal to wire feedback
	if safe_service and safe_service.has_method("register_touch_feedback"):
		safe_service.register_touch_feedback(test_btn)
		if test_btn.button_down.get_connections().is_empty():
			push_error("[FAIL] Button does not have touch feedback connected!")
			failures += 1
		else:
			print("[PASS] Universal button touch feedback micro-press wiring verified.")
	test_btn.queue_free()

	if failures > 0:
		push_error("[FAIL] Sprint 13 verification failed with %d error(s)!" % failures)
		quit(1)
	else:
		print("==================================================================")
		print("[PASS] Sprint 13 Mobile UX & Safe Area verification succeeded! (0 errors)")
		print("SPRINT_13_MOBILE_UX_AND_SAFE_AREA_OK")
		print("==================================================================")
		quit(0)
