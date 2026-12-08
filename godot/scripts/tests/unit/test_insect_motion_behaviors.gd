extends SceneTree

## Unit suite for Sprints 55-57: Multi-archetype insect locomotion behaviors,
## shader v2 articulation parameters, Mist/Feed/Play care reactions,
## and OverworldWildCritter meandering + stealth-startle patience curves.

const FlightBehaviors = preload("res://scripts/entities/InsectFlightBehaviors.gd")
const CritterMotion = preload("res://scripts/overworld/OverworldCritterMotion.gd")

var _pass: int = 0
var _fail: int = 0


func _make_dummy_tex() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.85, 0.72, 0.38, 1.0))
	return ImageTexture.create_from_image(img)


func _init() -> void:
	await process_frame
	print("=== unit/test_insect_motion_behaviors.gd ===")

	var tex := _make_dummy_tex()
	var perches := [
		{"x": 0.28, "y": 0.35},
		{"x": 0.52, "y": 0.25},
		{"x": 0.72, "y": 0.40},
	]
	var spline := [[0.2, 0.72], [0.5, 0.68], [0.8, 0.72]]
	var bounds := Vector2(1280.0, 720.0)

	# 1. Pollinator (MDW_01) Figure-8 Hover Loop, Feed -> NECTAR_SIP, & Mist reaction
	var butterfly := InsectCreature2D.new()
	root.add_child(butterfly)
	butterfly.setup_specimen(
		"MDW_01", "FLYER_GLIDE",
		{"IDLE_PERCHED": tex, "WINGS_OPEN": tex, "FLIGHT_GLIDE": tex},
		"IDLE_PERCHED", perches, spline, bounds, 0.96, 0.5, 0, "b1", "IMAGO", 1, false
	)
	_assert_true(butterfly.anim_player.has_animation("nectar_sip"), "RigBuilder includes nectar_sip animation clip")
	_assert_true(butterfly.anim_player.has_animation("curious_tilt"), "RigBuilder includes curious_tilt animation clip")
	_assert_true(butterfly.anim_player.has_animation("mist_shake"), "RigBuilder includes mist_shake animation clip")

	FlightBehaviors.launch_figure_eight_hover(butterfly)
	_assert_true(butterfly.state == "HOVER_LOOP", "Pollinator enters HOVER_LOOP state on figure-8 launch")
	_assert_true(float(butterfly.shader_mat.get_shader_parameter("wing_beat_hz")) > 2.0, "Pollinator HOVER_LOOP elevates shader wing_beat_hz")

	butterfly.state = "PERCHED"
	butterfly.trigger_care_reaction("FEED")
	_assert_true(butterfly.state == "NECTAR_SIP", "FEED reaction puts perched flyer into NECTAR_SIP")
	butterfly.trigger_care_reaction("MIST")
	_assert_true(butterfly.reaction_shake > 0.5, "MIST reaction triggers reaction_shake pulse")

	# 2. Dart Hover Damselfly (MRS_02)
	var damselfly := InsectCreature2D.new()
	root.add_child(damselfly)
	damselfly.setup_specimen(
		"MRS_02", "FLYER_GLIDE", {"IDLE_PERCHED": tex}, "IDLE_PERCHED",
		perches, spline, bounds, 0.96, 0.5, 0, "d1", "IMAGO", 0, false
	)
	FlightBehaviors.launch_dart_hover_flight(damselfly, func(p: Dictionary, b: Vector2) -> Vector2:
		return Vector2(float(p["x"]) * b.x, float(p["y"]) * b.y)
	)
	_assert_true(damselfly.state == "HOVER_LOCK", "Damselfly enters HOVER_LOCK state before darting")
	_assert_true(float(damselfly.shader_mat.get_shader_parameter("wing_beat_hz")) >= 15.0, "Damselfly HOVER_LOCK sets rapid wing_beat_hz (>= 15 Hz)")

	# 3. Bioluminescent Firefly (MRS_01) spiral glide
	var firefly := InsectCreature2D.new()
	root.add_child(firefly)
	firefly.setup_specimen(
		"MRS_01", "FLYER_GLIDE", {"PERCHED_GLOW": tex, "FLIGHT_GLOW": tex}, "PERCHED_GLOW",
		perches, spline, bounds, 0.96, 0.5, 0, "f1", "IMAGO", 2, false
	)
	_assert_true(firefly.firefly_light != null, "Firefly IMAGO spawns PointLight2D glow halo")
	FlightBehaviors.launch_firefly_spiral(firefly, func(p: Dictionary, b: Vector2) -> Vector2:
		return Vector2(float(p["x"]) * b.x, float(p["y"]) * b.y)
	)
	_assert_true(firefly.state == "FLYING", "Firefly spiral patrol starts in FLYING state")

	# 4. Juvenile inchworm peristalsis & grounded crawler forage
	var grub := InsectCreature2D.new()
	root.add_child(grub)
	grub.setup_specimen(
		"MSH_03", "PATROL_CRAWLER", {"STEP_A": tex, "STEP_B": tex}, "STEP_A",
		[], spline, bounds, 0.96, 0.5, 0, "g1", "JUVENILE", 0, false
	)
	_assert_true(float(grub.shader_mat.get_shader_parameter("peristalsis_mix")) >= 0.5, "JUVENILE crawler enables shader peristalsis_mix")
	grub.trigger_care_reaction("FEED")
	_assert_true(grub.state == "FORAGE_NIBBLE", "FEED reaction shifts grounded specimen into FORAGE_NIBBLE")

	# 5. Orchid Mantis (ORC_01) PLAY_TAP -> STRIKE_DISPLAY
	var mantis := InsectCreature2D.new()
	root.add_child(mantis)
	mantis.setup_specimen(
		"ORC_01", "AMBUSH_STALKER", {"SWAY_REST": tex, "STRIKE_DISPLAY": tex}, "SWAY_REST",
		[], spline, bounds, 0.96, 0.5, 0, "m1", "IMAGO", 3, false
	)
	mantis.trigger_tap_reaction()
	_assert_true(mantis.current_pose == "STRIKE_DISPLAY" and mantis.tap_spring > 1.0, "Mantis PLAY_TAP engages STRIKE_DISPLAY & tap_spring")

	# 6. OverworldWildCritter meandering + stealth vs startle patience drain
	var player := PlayerOverworld2D.new()
	player.global_position = Vector2(120.0, 120.0)
	var critter := OverworldWildCritter.new()
	root.add_child(player)
	root.add_child(critter)
	critter.setup("SUNLIT_MEADOW", "LANTANA_NECTAR", Vector2(140.0, 120.0))

	player.is_sneaking = true
	var calm_res := CritterMotion.step_critter(critter, player, 0.25)
	_assert_true(not bool(calm_res.get("isStartled", true)) and float(calm_res.get("drainMult", 1.0)) < 1.0, "Sneaking near critter keeps it calm (drainMult < 1.0)")

	player.is_sneaking = false
	var startle_res := CritterMotion.step_critter(critter, player, 0.25)
	_assert_true(bool(startle_res.get("isStartled", false)) and float(startle_res.get("drainMult", 1.0)) > 1.5, "Standing near critter startles it and speeds patience drain")
	_assert_true(critter.position.distance_to(critter.spawn_origin) > 1.0, "Wild critter physically meanders/escapes from spawn_origin")

	print("INSECT_MOTION_BEHAVIORS_OK: passed=%d, failed=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  [PASS] " + label)
	else:
		_fail += 1
		print("  [FAIL] " + label)
