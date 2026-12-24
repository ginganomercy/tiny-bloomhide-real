class_name World3DHudBridge
extends RefCounted

## Bridge helpers connecting Overworld3DController actors and terrain coordinates to shared
## 2D CanvasLayer HUD controls, NPC quest badges, Darmawan unlocks, and D-Pad overlays.

const ElevationMap = preload("res://scripts/diorama/World3DElevationMap.gd")
const Npc3DScript = preload("res://scripts/diorama/OverworldNpc3D.gd")
const Portal3DScript = preload("res://scripts/diorama/PortalDoor3D.gd")
const COMPASS_ARRIVED_M: float = 1.25


## Registers initial lanterns & fireflies onto CircadianLighting3D from decorLayer.
static func spawn_lanterns_3d(circadian_3d: Node3D, decor_layer: Array, ground: Array) -> void:
	if not is_instance_valid(circadian_3d):
		return
	for tz in range(decor_layer.size()):
		var row: Array = decor_layer[tz] as Array
		for tx in range(row.size()):
			var d_idx: int = int(row[tx])
			if d_idx == 15:
				circadian_3d.add_lantern_light(Vector3(float(tx) + 0.5, ElevationMap.get_tile_base_elevation(tx, tz, ground), float(tz) + 0.5), false)
			elif d_idx == 12 and (tx + tz) % 7 == 0:
				circadian_3d.add_lantern_light(Vector3(float(tx) + 0.5, ElevationMap.get_tile_base_elevation(tx, tz, ground), float(tz) + 0.5), true)


## Instantiates PortalDoor3D doorways on the 3D terrain surface.
static func spawn_portals_3d(actors_root: Node3D, portals: Array, ground: Array, on_triggered: Callable) -> Array:
	var out: Array = []
	for p_raw in portals:
		var p: Dictionary = p_raw as Dictionary
		var pt: Array = p.get("tile", [19, 10])
		var wx: float = float(pt[0]) + 0.5
		var wz: float = float(pt[1]) + 0.5
		var door: Area3D = Portal3DScript.new()
		door.name = str(p.get("id", "PortalDoor3D"))
		door.setup(p, Vector3(wx, ElevationMap.sample_surface_height(wx, wz, ground), wz))
		door.portal_triggered.connect(on_triggered)
		actors_root.add_child(door)
		out.append(door)
	return out


## Spawns unlocked OverworldNpc3D villagers onto the 3D diorama terrain.
static func spawn_npcs_3d(actors_root: Node3D, map_data: Dictionary, gs: Node) -> Array:
	var out: Array = []
	var darmawan_ok: bool = bool(gs.state.get("storyProgress", {}).get("darmawanUnlocked", false)) if gs else false
	var ground: Array = map_data.get("groundLayer", [])
	for npc_raw in map_data.get("npcSpawns", []):
		var npc: Dictionary = npc_raw as Dictionary
		if bool(npc.get("requiresUnlock", false)) and not darmawan_ok:
			continue
		var t_arr: Array = npc.get("tile", [19, 13])
		var wx: float = float(t_arr[0]) + 0.5
		var wz: float = float(t_arr[1]) + 0.5
		var actor: StaticBody3D = Npc3DScript.new()
		actor.name = str(npc.get("npcId", "NPC"))
		actor.setup(str(npc.get("npcId", "NPC")), int(npc.get("rowIdx", 0)), str(npc.get("facing", "DOWN")), Vector3(wx, ElevationMap.sample_surface_height(wx, wz, ground), wz))
		actors_root.add_child(actor)
		out.append(actor)
	return out


## Wires MobileDPadOverlay signals directly to Overworld3D callbacks without strict 2D node casts.
static func wire_dpad_3d(
	dpad_overlay: Control,
	gs: Node,
	on_dir: Callable,
	on_sneak: Callable,
	on_interact: Callable,
	on_mode: Callable
) -> void:
	if not is_instance_valid(dpad_overlay):
		return
	if dpad_overlay.has_signal("direction_changed") and not dpad_overlay.direction_changed.is_connected(on_dir):
		dpad_overlay.direction_changed.connect(on_dir)
	if dpad_overlay.has_signal("sneak_toggled") and not dpad_overlay.sneak_toggled.is_connected(on_sneak):
		dpad_overlay.sneak_toggled.connect(on_sneak)
	if dpad_overlay.has_signal("interact_pressed") and not dpad_overlay.interact_pressed.is_connected(on_interact):
		dpad_overlay.interact_pressed.connect(on_interact)
	if dpad_overlay.has_signal("mode_changed") and not dpad_overlay.mode_changed.is_connected(on_mode):
		dpad_overlay.mode_changed.connect(on_mode)
	if gs and dpad_overlay.has_method("set_control_mode_by_name"):
		var mode: String = str(gs.state.get("controlSettings", {}).get("joystickMode", "DPAD_FIXED"))
		dpad_overlay.set_control_mode_by_name(mode)


## Spawns Tuan Darmawan dynamically in 3D when darmawanUnlocked flips true mid-session.
static func ensure_darmawan_spawned_3d(actors_root: Node3D, npc_nodes: Array, map_data: Dictionary, gs: Node) -> void:
	if not gs or not bool(gs.state.get("storyProgress", {}).get("darmawanUnlocked", false)):
		return
	for actor_raw in npc_nodes:
		var actor: Node3D = actor_raw as Node3D
		if is_instance_valid(actor) and str(actor.get("npc_id")) == "NPC_darmawan":
			return
	var ground: Array = map_data.get("groundLayer", [])
	for npc_raw in map_data.get("npcSpawns", []):
		var npc: Dictionary = npc_raw as Dictionary
		if str(npc.get("npcId", "")) == "NPC_darmawan":
			var t_arr: Array = npc.get("tile", [22, 16])
			var wx: float = float(t_arr[0]) + 0.5
			var wz: float = float(t_arr[1]) + 0.5
			var pos := Vector3(wx, ElevationMap.sample_surface_height(wx, wz, ground), wz)
			var darma: StaticBody3D = Npc3DScript.new()
			darma.name = "NPC_darmawan"
			darma.setup("NPC_darmawan", int(npc.get("rowIdx", 3)), str(npc.get("facing", "UP")), pos)
			actors_root.add_child(darma)
			npc_nodes.append(darma)
			return


## Refreshes !, READY, and HEART_READY badges on 3D NPC billboard actors.
static func refresh_npc_badges_3d(npc_nodes: Array, gs: Node) -> void:
	var active_npc := ""
	var active_order: Dictionary = {}
	var darmawan_ready := false
	var npc_dialogues: Dictionary = {}
	if gs:
		var ch: Dictionary = gs.get_active_story_chapter()
		active_npc = str(ch.get("npcId", ""))
		active_order = ch.get("order", {})
		darmawan_ready = not gs.get_active_darmawan_dilemma().is_empty()
		if FileAccess.file_exists("res://data/overworld_dialogues.json"):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/overworld_dialogues.json"))
			if typeof(parsed) == TYPE_DICTIONARY:
				npc_dialogues = (parsed as Dictionary).get("npcs", {})

	var has_ready_active: bool = _has_eligible_specimen(gs, active_order) if (gs and not active_order.is_empty()) else false
	var has_ready_darmawan: bool = _has_eligible_specimen(gs, {"minRarity": "RARE", "requiredTags": [], "exactSpeciesId": null}) if (gs and darmawan_ready) else false

	for actor_raw in npc_nodes:
		var actor: Node3D = actor_raw as Node3D
		if not is_instance_valid(actor) or not actor.has_method("set_quest_state"):
			continue
		var nid: String = str(actor.get("npc_id"))
		if nid == active_npc and not active_npc.is_empty():
			actor.set_quest_state("READY" if has_ready_active else "AVAILABLE")
		elif nid == "NPC_darmawan" and darmawan_ready:
			actor.set_quest_state("READY" if has_ready_darmawan else "AVAILABLE")
		elif gs and gs.has_method("get_next_unseen_heart_event") and not (gs.get_next_unseen_heart_event(nid, npc_dialogues.get(nid, {}) as Dictionary) as Dictionary).is_empty():
			actor.set_quest_state("HEART_READY")
		else:
			actor.set_quest_state("NONE")


static func _has_eligible_specimen(gs: Node, order: Dictionary) -> bool:
	for inst_raw in gs.get_owned_insects():
		var inst: Dictionary = inst_raw as Dictionary
		var def: Dictionary = gs.get_species_def(str(inst.get("speciesId", "")))
		var ev: Dictionary = gs.evaluate_order_sale(order, inst, def)
		if bool(ev.get("isEligible", false)):
			return true
	return false


## Formats ecological compass directional arrow string toward the Conservatory portal in 3D space.
static func update_compass_label(compass_label: Label, player: Node3D, portals: Array, current_biome_id: String, theme_colors: Dictionary, default_col: Color) -> void:
	if not is_instance_valid(compass_label) or not is_instance_valid(player):
		return
	var target_xz := Vector2(19.5, 10.5)
	for p_raw in portals:
		var p: Dictionary = p_raw as Dictionary
		if str(p.get("id", "")) == "DOOR_TERRARIUM":
			var t: Array = p.get("tile", [19, 10])
			target_xz = Vector2(float(t[0]) + 0.5, float(t[1]) + 0.5)
			break
	var player_xz := Vector2(player.global_position.x, player.global_position.z)
	var diff: Vector2 = target_xz - player_xz
	var dist_m: float = diff.length()
	if dist_m <= COMPASS_ARRIVED_M:
		compass_label.text = "🧭 Rumah Kaca: ★ Tiba"
	else:
		var octant: int = int(round(8.0 * diff.angle() / TAU)) & 7
		var arrows := ["▶", "↘", "▼", "↙", "◀", "↖", "▲", "↗"]
		compass_label.text = "🧭 Rumah Kaca: %s %dm" % [arrows[octant], maxi(1, int(round(dist_m)))]
	compass_label.add_theme_color_override("font_color", theme_colors.get(current_biome_id, default_col))
