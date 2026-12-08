class_name OverworldEncounterModalController
extends PanelContainer

## Integrated Overworld Encounter Modal triggered when approaching wild insects in tall grass.
## Reuses GameStateService's ecological clues, calm capture timing bar, & Wingspan stage sprites.

signal encounter_closed(go_to_terrarium: bool)

const RIG_SHADER: Shader = preload("res://shaders/wingspan_creature_rig.gdshader")
const MANIFEST_JSON_PATH := "res://assets/sprites/manifest.json"
const CLUE_BONUS_PURITY: int = 12
const MASCOT_SPECIES_ID: String = "ORC_01"
const SPARKLE_RARITIES: Array[String] = ["RARE", "EPIC", "MYTHIC"]

var manifest_species: Dictionary = {}
var active_encounter: Dictionary = {}
var clue_answered: bool = false
var clue_was_correct: bool = false
var stealth_bonus: bool = false
var needle_t: float = 0.0
var needle_u: float = 0.5
var _result_shader_mat: ShaderMaterial = null

@onready var modal_card: PanelContainer = %ModalCard
@onready var gold_sparkles: CPUParticles2D = %GoldSparkles
@onready var title_label: Label = %EncounterTitleLabel
@onready var clue_text_label: Label = %ClueTextLabel
@onready var clue_options_box: VBoxContainer = %ClueOptionsBox
@onready var net_needle: ColorRect = %NetNeedle
@onready var swing_net_btn: Button = %SwingNetBtn
@onready var result_row: HBoxContainer = %ResultRow
@onready var result_sprite: TextureRect = %ResultSprite
@onready var sparkle_banner: PanelContainer = %SparkleBanner
@onready var sparkle_badge_label: Label = %SparkleBadgeLabel
@onready var result_summary_label: Label = %ResultSummaryLabel
@onready var modal_status_label: Label = %ModalStatusLabel


## Loads sprite manifest paths for post-capture specimen preview rendering.
func _ready() -> void:
	if FileAccess.file_exists(MANIFEST_JSON_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_JSON_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			manifest_species = (parsed as Dictionary).get("speciesSprites", {})


func _process(delta: float) -> void:
	if visible and not active_encounter.is_empty():
		needle_t += delta * 2.2
		needle_u = 0.5 + 0.44 * sin(needle_t)
		net_needle.anchor_left = needle_u
		net_needle.anchor_right = needle_u


## Opens the wild encounter capture modal for a biome and populates ecological identification clues.
func open_for_biome(gs: Node, biome_id: String, bait_tag: String, time_of_day: String, is_sneaking: bool) -> Dictionary:
	var res: Dictionary = gs.preview_expedition_encounter(biome_id, bait_tag, time_of_day)
	if not bool(res.get("ok", false)):
		return res

	active_encounter = res
	clue_answered = false
	clue_was_correct = false
	stealth_bonus = is_sneaking
	needle_t = 0.0
	needle_u = 0.5
	result_row.visible = false
	if is_instance_valid(sparkle_banner):
		sparkle_banner.visible = false
	swing_net_btn.visible = true
	swing_net_btn.disabled = false

	var vit: int = int(res.get("currentVitality", 50))
	title_label.text = "Jejak Serangga di %s · Vitality %d%%" % [biome_id, vit]
	clue_text_label.text = str(res.get("clueText", ""))
	modal_status_label.text = "Bonus Mengendap Aktif! Pilih jawaban jejak (+%d Purity) lalu ayunkan jaring." % CLUE_BONUS_PURITY if stealth_bonus else "Pilih identifikasi spesies (+%d Purity) lalu ayunkan jaring di zona hijau." % CLUE_BONUS_PURITY

	for c in clue_options_box.get_children():
		c.queue_free()
	var target_sp_id: String = str(res.get("speciesId", ""))
	for opt_raw in res.get("clueOptions", []):
		var opt: Dictionary = opt_raw as Dictionary
		var opt_id: String = str(opt.get("speciesId", ""))
		var btn := Button.new()
		btn.text = str(opt.get("label", opt_id))
		btn.custom_minimum_size = Vector2(0, 34)
		btn.pressed.connect(func() -> void: select_clue_species(opt_id, target_sp_id))
		clue_options_box.add_child(btn)

	visible = true
	return {"ok": true}


## Records the player's species identification guess and grants clue purity feedback.
func select_clue_species(opt_id: String, target_sp_id: String) -> void:
	if clue_answered:
		return
	clue_answered = true
	clue_was_correct = (opt_id == target_sp_id)
	for child in clue_options_box.get_children():
		(child as Button).disabled = true
	modal_status_label.text = "Identifikasi Tepat (+12 Purity)! Sekarang ayunkan jaring di zona hijau!" if clue_was_correct else "Kurang tepat, tapi serangga masih tenang — ayunkan jaring sekarang!"


func _on_swing_net_pressed() -> void:
	swing_with_needle(needle_u)


## Resolves the capture attempt using the timing needle position and commits the wild catch.
func swing_with_needle(u_val: float) -> Dictionary:
	if active_encounter.is_empty():
		return {"ok": false}
	var gs := get_node_or_null("/root/GameStateService")
	if not gs:
		return {"ok": false}

	var sweet_hit: bool = (u_val >= 0.35 and u_val <= 0.65) or stealth_bonus
	if sweet_hit:
		_trigger_micro_shake()

	var audio := get_node_or_null("/root/AudioFeedbackService")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("NET_SWING")
	var biome_id: String = str(active_encounter.get("biomeId", "SUNLIT_MEADOW"))
	var sp_id: String = str(active_encounter.get("speciesId", ""))
	var res: Dictionary = gs.commit_expedition_capture(biome_id, sp_id, clue_was_correct, sweet_hit)
	active_encounter = {}
	swing_net_btn.visible = false

	if not bool(res.get("ok", false)):
		modal_status_label.text = str(res.get("message", ""))
		return res
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("CAPTURE_SUCCESS")

	# Gold sparkle juice (#FFC93C) on Rare/Epic/Mythic or mascot Orchid Mantis (ORC_01)
	var def: Dictionary = gs.get_species_def(sp_id)
	var rarity_str: String = str(def.get("rarity", "COMMON"))
	var is_sparkle_highlight: bool = (rarity_str in SPARKLE_RARITIES) or (sp_id == MASCOT_SPECIES_ID)
	if is_sparkle_highlight and is_instance_valid(gold_sparkles):
		gold_sparkles.restart()
		gold_sparkles.emitting = true
	if is_instance_valid(sparkle_banner):
		sparkle_banner.visible = is_sparkle_highlight
	if is_sparkle_highlight and is_instance_valid(sparkle_badge_label):
		sparkle_badge_label.text = "★ MASKOT KONSERVATORI · ORCHID MANTIS!" if sp_id == MASCOT_SPECIES_ID else "★ TEMUAN %s!" % rarity_str

	var tex_rel: String = str(manifest_species.get(sp_id, {}).get("stages", {}).get("JUVENILE", ""))
	if not tex_rel.is_empty() and ResourceLoader.exists("res://" + tex_rel):
		result_sprite.texture = load("res://" + tex_rel) as Texture2D
		_apply_result_rig_shader(sp_id, rarity_str)

	result_summary_label.text = "%s\nRawat di Rumah Kaca hingga IMAGO untuk kawinkan atau lepas liar (+Vitality)." % str(res.get("message", ""))
	result_row.visible = true
	modal_status_label.text = "Tangkapan berhasil dikirim ke Rumah Kaca Konservatori!"
	return res


func _apply_result_rig_shader(sp_id: String, rarity_str: String) -> void:
	if not is_instance_valid(result_sprite):
		return
	if _result_shader_mat == null:
		_result_shader_mat = ShaderMaterial.new()
		_result_shader_mat.shader = RIG_SHADER
	result_sprite.material = _result_shader_mat
	var behavior: String = str(manifest_species.get(sp_id, {}).get("behavior", "PATROL_CRAWLER"))
	var profile: int = 2 if behavior == "AMBUSH_STALKER" else 3
	var r_idx: int = maxi(0, ["COMMON", "UNCOMMON", "RARE", "EPIC", "MYTHIC"].find(rarity_str))
	_result_shader_mat.set_shader_parameter("motion_profile", profile)
	_result_shader_mat.set_shader_parameter("peristalsis_mix", 0.85 if profile == 3 else 0.0)
	_result_shader_mat.set_shader_parameter("sway_amp_rad", 0.028)
	_result_shader_mat.set_shader_parameter("speed_hz", 0.85)
	_result_shader_mat.set_shader_parameter("rarity_mode", r_idx)
	_result_shader_mat.set_shader_parameter("tap_spring", 0.65)
	result_sprite.scale = Vector2(0.86, 1.14)
	var tw := create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(result_sprite, "scale", Vector2.ONE, 0.45)


func _trigger_micro_shake() -> void:
	if not is_instance_valid(modal_card):
		return
	var orig_pos := modal_card.position
	var tw := create_tween()
	tw.tween_property(modal_card, "position", orig_pos + Vector2(6.0, -3.0), 0.04)
	tw.tween_property(modal_card, "position", orig_pos + Vector2(-6.0, 4.0), 0.04)
	tw.tween_property(modal_card, "position", orig_pos + Vector2(3.0, -2.0), 0.04)
	tw.tween_property(modal_card, "position", orig_pos, 0.04)


func _on_close_pressed() -> void:
	active_encounter = {}
	visible = false
	encounter_closed.emit(false)


func _on_go_terrarium_pressed() -> void:
	active_encounter = {}
	visible = false
	encounter_closed.emit(true)
