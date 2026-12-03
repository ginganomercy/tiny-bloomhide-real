extends Node

## Autoload service for acoustic conservatory SFX, step cooldown throttling,
## gentle procedural ambiance, and persistent Mute / Volume controls synced with GameStateService.

signal sfx_played(cue_id: String)
signal audio_settings_changed(settings: Dictionary)

const MIN_STEP_SFX_INTERVAL_SEC: float = 0.24
const SFX_POOL_SIZE: int = 6
const SAMPLE_RATE_HZ: int = 22050
const DEFAULT_SFX_VOL_PCT: int = 85
const DEFAULT_BGM_VOL_PCT: int = 60
const MUTED_DB: float = -80.0

var sfx_pool: Array = []
var pool_cursor: int = 0
var bgm_player: AudioStreamPlayer
var sfx_bank: Dictionary = {}
var last_step_ticks_ms: int = -10000
var sfx_play_counts: Dictionary = {}
var last_cue_id: String = ""

var is_muted: bool = false
var focus_lost_muted: bool = false
var sfx_volume_pct: int = DEFAULT_SFX_VOL_PCT
var bgm_volume_pct: int = DEFAULT_BGM_VOL_PCT


## Initializes pooled audio players, synthesizes procedural SFX, and binds GameStateService signals.
func _ready() -> void:
	_build_sfx_pool()
	_synthesize_acoustic_bank()
	_connect_game_state()
	sync_from_game_state()


func _build_sfx_pool() -> void:
	for i in range(SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer_%d" % i
		add_child(player)
		sfx_pool.append(player)

	bgm_player = AudioStreamPlayer.new()
	bgm_player.name = "AcousticBgmPlayer"
	add_child(bgm_player)


func _connect_game_state() -> void:
	var gs := _get_game_state()
	if not gs:
		return
	if gs.has_signal("state_changed") and not gs.state_changed.is_connected(sync_from_game_state):
		gs.state_changed.connect(sync_from_game_state)
	if gs.has_signal("specimen_evolved") and not gs.specimen_evolved.is_connected(_on_specimen_evolved):
		gs.specimen_evolved.connect(_on_specimen_evolved)
	if gs.has_signal("badge_unlocked") and not gs.badge_unlocked.is_connected(_on_badge_unlocked):
		gs.badge_unlocked.connect(_on_badge_unlocked)


func _get_game_state() -> Node:
	if is_inside_tree():
		return get_tree().root.get_node_or_null("GameStateService")
	return null


func _synthesize_acoustic_bank() -> void:
	sfx_bank["STEP_GRASS"] = _make_tone_wav([190.0, 145.0], 0.085, 0.22, true)
	sfx_bank["STEP_STONE"] = _make_tone_wav([310.0, 220.0], 0.075, 0.24, false)
	sfx_bank["ENCOUNTER_ALERT"] = _make_tone_wav([660.0, 880.0], 0.22, 0.34, false)
	sfx_bank["NET_SWING"] = _make_tone_wav([440.0, 260.0], 0.18, 0.26, true)
	sfx_bank["CAPTURE_SUCCESS"] = _make_tone_wav([523.25, 659.25, 783.99, 1046.5], 0.40, 0.32, false)
	sfx_bank["MIST_SPRAY"] = _make_tone_wav([920.0, 720.0], 0.20, 0.18, true)
	sfx_bank["FEED_CRUNCH"] = _make_tone_wav([392.0, 523.25], 0.14, 0.28, false)
	sfx_bank["NIGHT_CHIRP"] = _make_tone_wav([1320.0, 1480.0, 1320.0], 0.24, 0.16, false)
	sfx_bank["JINGLE_EVOLVE"] = _make_tone_wav([440.0, 554.37, 659.25, 880.0], 0.46, 0.30, false)
	sfx_bank["JINGLE_BADGE"] = _make_tone_wav([587.33, 739.99, 880.0, 1174.66], 0.48, 0.32, false)
	sfx_bank["PORTAL_DOOR"] = _make_tone_wav([329.63, 440.0], 0.18, 0.24, false)
	sfx_bank["UI_TAP"] = _make_tone_wav([520.0], 0.06, 0.18, false)

	var bgm_wav := _make_tone_wav([261.63, 329.63, 392.0, 329.63], 2.4, 0.06, false)
	bgm_wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	bgm_wav.loop_end = int(2.4 * SAMPLE_RATE_HZ)
	sfx_bank["BGM_CONSERVATORY"] = bgm_wav
	if is_instance_valid(bgm_player):
		bgm_player.stream = bgm_wav


func _make_tone_wav(freqs: Array, duration_sec: float, amp: float, with_breath_noise: bool) -> AudioStreamWAV:
	var sample_count: int = maxi(64, int(duration_sec * float(SAMPLE_RATE_HZ)))
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	var step_len: float = float(sample_count) / float(maxi(1, freqs.size()))

	for i in range(sample_count):
		var t_norm: float = float(i) / float(sample_count)
		var seg_idx: int = mini(freqs.size() - 1, int(float(i) / step_len))
		var freq: float = float(freqs[seg_idx])
		var env: float = sin(PI * clampf(t_norm, 0.0, 1.0))
		var phase: float = TAU * freq * (float(i) / float(SAMPLE_RATE_HZ))
		var val: float = sin(phase) * 0.72 + sin(phase * 2.0) * 0.18
		if with_breath_noise:
			var pseudo: float = float(((i * 1103515245 + 12345) & 0x7FFF)) / 16384.0 - 1.0
			val = val * 0.55 + pseudo * 0.45
		var s16: int = clampi(int(round(val * env * amp * 32767.0)), -32768, 32767)
		pcm.encode_s16(i * 2, s16)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE_HZ
	wav.stereo = false
	wav.data = pcm
	return wav


## Pulls mute state and SFX/BGM volumes from GameStateService and applies them to the mixer.
func sync_from_game_state() -> void:
	var gs := _get_game_state()
	if not gs or not gs.has_method("get_audio_settings"):
		return
	var cfg: Dictionary = gs.get_audio_settings()
	is_muted = bool(cfg.get("isMuted", false))
	sfx_volume_pct = clampi(int(cfg.get("sfxVolumePct", DEFAULT_SFX_VOL_PCT)), 0, 100)
	bgm_volume_pct = clampi(int(cfg.get("bgmVolumePct", DEFAULT_BGM_VOL_PCT)), 0, 100)
	_apply_mixer_volumes()
	audio_settings_changed.emit(cfg)


## Temporarily ducks or restores audio output when the OS app window loses focus.
func mute_on_focus_loss(lost: bool) -> void:
	focus_lost_muted = lost
	_apply_mixer_volumes()


func _apply_mixer_volumes() -> void:
	var effective_mute: bool = is_muted or focus_lost_muted
	var sfx_db: float = MUTED_DB if (effective_mute or sfx_volume_pct <= 0) else linear_to_db(float(sfx_volume_pct) / 100.0)
	var bgm_db: float = MUTED_DB if (effective_mute or bgm_volume_pct <= 0) else linear_to_db((float(bgm_volume_pct) / 100.0) * 0.35)
	for p_raw in sfx_pool:
		var player: AudioStreamPlayer = p_raw as AudioStreamPlayer
		if is_instance_valid(player):
			player.volume_db = sfx_db
	if is_instance_valid(bgm_player):
		bgm_player.volume_db = bgm_db


## Toggles global mute state via GameStateService when available, or locally as fallback.
func toggle_mute() -> Dictionary:
	var gs := _get_game_state()
	if gs and gs.has_method("toggle_audio_mute"):
		return gs.toggle_audio_mute()
	is_muted = not is_muted
	_apply_mixer_volumes()
	return {"isMuted": is_muted, "sfxVolumePct": sfx_volume_pct, "bgmVolumePct": bgm_volume_pct}


## Persists and applies new mute flag and SFX/BGM volume percentages (0-100).
func set_volumes(new_muted: bool, new_sfx_pct: int, new_bgm_pct: int) -> Dictionary:
	var gs := _get_game_state()
	if gs and gs.has_method("set_audio_settings"):
		return gs.set_audio_settings(new_muted, new_sfx_pct, new_bgm_pct)
	is_muted = new_muted
	sfx_volume_pct = clampi(new_sfx_pct, 0, 100)
	bgm_volume_pct = clampi(new_bgm_pct, 0, 100)
	_apply_mixer_volumes()
	return {"isMuted": is_muted, "sfxVolumePct": sfx_volume_pct, "bgmVolumePct": bgm_volume_pct}


## Returns a compact HUD toggle label reflecting the current mute state.
func get_mute_button_label() -> String:
	return "Mute" if is_muted else "Audio"


## Plays a grass or stone footstep SFX subject to MIN_STEP_SFX_INTERVAL_SEC cooldown throttling.
func play_step(on_grass: bool = true) -> bool:
	var now_ms: int = Time.get_ticks_msec()
	var min_ms: int = int(round(MIN_STEP_SFX_INTERVAL_SEC * 1000.0))
	if now_ms - last_step_ticks_ms < min_ms:
		return false
	last_step_ticks_ms = now_ms
	return play_sfx("STEP_GRASS" if on_grass else "STEP_STONE")


## Plays a named cue from the procedural sound bank using a round-robin player pool.
func play_sfx(cue_id: String) -> bool:
	if not sfx_bank.has(cue_id):
		return false
	last_cue_id = cue_id
	sfx_play_counts[cue_id] = int(sfx_play_counts.get(cue_id, 0)) + 1
	sfx_played.emit(cue_id)

	if is_muted or sfx_volume_pct <= 0 or sfx_pool.is_empty():
		return true

	var player: AudioStreamPlayer = sfx_pool[pool_cursor % sfx_pool.size()] as AudioStreamPlayer
	pool_cursor = (pool_cursor + 1) % sfx_pool.size()
	if is_instance_valid(player):
		player.stream = sfx_bank[cue_id] as AudioStream
		player.play()
	return true


## Plays a celebratory acoustic jingle for specimen evolution or Atlas badge unlock.
func play_jingle(kind: String) -> bool:
	return play_sfx("JINGLE_BADGE" if kind == "BADGE" else "JINGLE_EVOLVE")


func _on_specimen_evolved(_inst_id: String, _species_id: String, _new_stage: String) -> void:
	play_jingle("EVOLVE")


func _on_badge_unlocked(_badge_id: String) -> void:
	play_jingle("BADGE")
