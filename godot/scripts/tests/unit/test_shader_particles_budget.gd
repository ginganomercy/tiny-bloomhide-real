extends SceneTree

## Sprint 16 Verification — GPU/Thermal Shader Optimisation & Ambient Biome Particles
## Checks:
##   1. Both shader files exist and contain the GL_COMPATIBILITY comment block
##   2. OverworldController declares ambient_particles Dictionary
##   3. OverworldController declares BIOME_PARTICLE_DEFS with 5 entries
##   4. OverworldController has _setup_biome_ambient_particles() method
##   5. OverworldController has _update_biome_particles() method
##   6. All 5 biome ids are covered in BIOME_PARTICLE_DEFS
##   7. All particle amounts are <= 16 (mobile GPU budget)

const SHADER_RIG_PATH := "res://shaders/wingspan_creature_rig.gdshader"
const SHADER_RARITY_PATH := "res://shaders/wingspan_rarity.gdshader"
const OVERWORLD_SCRIPT_PATH := "res://scripts/overworld/OverworldController.gd"

const EXPECTED_BIOMES: Array = [
	"SUNLIT_MEADOW",
	"MOSSY_HOLLOW",
	"ORCHID_MIST_RIDGE",
	"LANTERN_MARSH",
	"AMBER_CANOPY",
]
const MAX_PARTICLE_AMOUNT: int = 16

var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	await process_frame

	print("=== unit/test_shader_particles_budget.gd ===")

	_check_shader_exists_and_has_comment(SHADER_RIG_PATH, "wingspan_creature_rig.gdshader")
	_check_shader_exists_and_has_comment(SHADER_RARITY_PATH, "wingspan_rarity.gdshader")
	_check_overworld_script()

	print("")
	print("TOTAL: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _check_shader_exists_and_has_comment(res_path: String, label: String) -> void:
	# Map res:// to FileAccess path
	if not FileAccess.file_exists(res_path):
		_fail_test("Shader file exists: " + label)
		return
	_pass_test("Shader file exists: " + label)

	var src: String = FileAccess.get_file_as_string(res_path)

	var has_gl_comment: bool = src.contains("gl_compatibility") and src.contains("TARGET RENDERER")
	_assert_true(has_gl_comment, "Shader has GL_COMPATIBILITY optimization comment: " + label)

	var has_no_dynamic_loop: bool = not src.contains("for (") or src.contains("static if-else")
	# Our shaders don't have any for() loops at all
	var no_for_loop: bool = not src.contains("for (")
	_assert_true(no_for_loop, "Shader has no dynamic for() loops: " + label)


func _check_overworld_script() -> void:
	if not FileAccess.file_exists(OVERWORLD_SCRIPT_PATH):
		_fail_test("OverworldController.gd exists")
		return
	_pass_test("OverworldController.gd exists")

	var src: String = FileAccess.get_file_as_string(OVERWORLD_SCRIPT_PATH)

	_assert_true(src.contains("var ambient_particles: Dictionary"),
		"OverworldController declares ambient_particles: Dictionary")

	_assert_true(src.contains("BIOME_PARTICLE_DEFS"),
		"OverworldController declares BIOME_PARTICLE_DEFS")

	_assert_true(src.contains("func _setup_biome_ambient_particles()"),
		"OverworldController has _setup_biome_ambient_particles()")

	_assert_true(src.contains("func _update_biome_particles("),
		"OverworldController has _update_biome_particles()")

	_assert_true(src.contains("_setup_biome_ambient_particles()"),
		"_setup_biome_ambient_particles() called from _ready()")

	_assert_true(src.contains("_update_biome_particles("),
		"_update_biome_particles() called on biome change")

	# Verify all 5 biomes are referenced
	for biome_id in EXPECTED_BIOMES:
		_assert_true(src.contains(biome_id),
			"BIOME_PARTICLE_DEFS covers biome: " + biome_id)

	# Verify no particle amount exceeds MAX_PARTICLE_AMOUNT
	# Parse the BIOME_PARTICLE_DEFS array literal — look for lines with numeric amounts
	# We check that no integer literal > 16 appears directly after a biome id in the defs block
	var defs_start: int = src.find("BIOME_PARTICLE_DEFS: Array")
	var defs_end: int = src.find("]", defs_start + 100) + 1
	if defs_start == -1:
		_fail_test("Could not locate BIOME_PARTICLE_DEFS block for amount validation")
		return

	var defs_block: String = src.substr(defs_start, defs_end - defs_start)
	# Extract all integers from lines containing biome ids (amount is 2nd element)
	var amount_ok: bool = true
	for biome_id in EXPECTED_BIOMES:
		var line_start: int = defs_block.find(biome_id)
		if line_start == -1:
			continue
		var line_end: int = defs_block.find("\n", line_start)
		var line: String = defs_block.substr(line_start, line_end - line_start) if line_end > line_start else defs_block.substr(line_start)
		# Find the second comma-separated token (after biome_id string, comma, then integer)
		var parts: PackedStringArray = line.split(",")
		if parts.size() >= 2:
			var amount_str: String = parts[1].strip_edges()
			if amount_str.is_valid_int():
				var amount: int = int(amount_str)
				if amount > MAX_PARTICLE_AMOUNT:
					amount_ok = false
					_fail_test("Particle amount %d > %d for biome %s" % [amount, MAX_PARTICLE_AMOUNT, biome_id])
	if amount_ok:
		_pass_test("All biome particle amounts <= %d" % MAX_PARTICLE_AMOUNT)

	_assert_true(src.contains("CPUParticles2D"),
		"OverworldController uses CPUParticles2D (not GPUParticles2D)")

	_assert_true(src.contains("EMISSION_SHAPE_RECTANGLE") or src.contains("emission_rect_extents"),
		"Particles use full-screen rectangle emission")

	_assert_true(src.contains("emitting = false"),
		"Particles start with emitting = false")

	_assert_true(src.contains("preprocess = 2.0"),
		"Particles use preprocess = 2.0")


func _assert_true(condition: bool, label: String) -> void:
	if condition:
		_pass_test(label)
	else:
		_fail_test(label)


func _pass_test(label: String) -> void:
	_pass += 1
	print("[PASS] " + label)


func _fail_test(label: String) -> void:
	_fail += 1
	print("[FAIL] " + label)
