class_name SceneVisualRouter
extends RefCounted

## Central scene path resolver switching cleanly between Parallel Bridge Classic 2D
## and HD-2D Semi-3D (2.5D) modes based on user preference in controlSettings.visualMode.

const OVERWORLD_2D_PATH := "res://scenes/screens/OverworldWorld.tscn"
const OVERWORLD_3D_PATH := "res://scenes/screens/OverworldWorld3D.tscn"
const TERRARIUM_2D_PATH := "res://scenes/screens/TerrariumMain.tscn"
const TERRARIUM_3D_PATH := "res://scenes/screens/TerrariumMain3D.tscn"

const MODE_3D := "2.5D"
const MODE_2D := "2D"
const DEFAULT_VISUAL_MODE := MODE_3D


## Reads persisted visual mode ("2.5D" or "2D") from GameStateService controlSettings.
static func get_visual_mode(gs: Node) -> String:
	if gs and gs.state is Dictionary:
		var ctrl: Dictionary = gs.state.get("controlSettings", {})
		var mode: String = str(ctrl.get("visualMode", DEFAULT_VISUAL_MODE))
		if mode == MODE_3D or mode == MODE_2D:
			return mode
	return DEFAULT_VISUAL_MODE


## Persists selected visual mode into GameStateService controlSettings cleanly.
static func set_visual_mode(gs: Node, mode: String) -> void:
	var norm: String = MODE_3D if mode == MODE_3D else MODE_2D
	if gs and gs.state is Dictionary:
		if not gs.state.has("controlSettings"):
			gs.state["controlSettings"] = {}
		(gs.state["controlSettings"] as Dictionary)["visualMode"] = norm
		if gs.has_method("save_current_state"):
			gs.save_current_state()


## Resolves target Overworld scene path based on active visual mode and scene availability.
static func resolve_overworld_scene(gs: Node) -> String:
	if get_visual_mode(gs) == MODE_3D and ResourceLoader.exists(OVERWORLD_3D_PATH):
		return OVERWORLD_3D_PATH
	return OVERWORLD_2D_PATH


## Resolves target Terrarium scene path based on active visual mode and scene availability.
static func resolve_terrarium_scene(gs: Node) -> String:
	if get_visual_mode(gs) == MODE_3D and ResourceLoader.exists(TERRARIUM_3D_PATH):
		return TERRARIUM_3D_PATH
	return TERRARIUM_2D_PATH
