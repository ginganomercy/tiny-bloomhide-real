class_name BreedingShopController
extends Control

## Sprint 5 Scene: Genetics Breeding Lab, Diet Morph Nutrition & Story/Order Shop Counter.
## Coordinates tab navigation and delegates Lab/Shop rendering to dedicated presenter helpers.

const TERRARIUM_SCENE_PATH := "res://scenes/screens/TerrariumMain.tscn"
const EXPEDITION_SCENE_PATH := "res://scenes/screens/FieldExpedition.tscn"
const CATALOG_SCENE_PATH := "res://scenes/screens/CollectionCatalog.tscn"
const OVERWORLD_SCENE_PATH := "res://scenes/screens/OverworldWorld.tscn"
const UiNavStyleHelper = preload("res://scripts/ui/UiNavStyleHelper.gd")
const LabPresenterScript = preload("res://scripts/scenes/breeding/BreedingLabPresenter.gd")
const ShopPresenterScript = preload("res://scripts/scenes/breeding/OrderShopPresenter.gd")
const VisualRouter = preload("res://scripts/diorama/SceneVisualRouter.gd")

var active_tab: String = "LAB" # "LAB" | "SHOP"
var parent_a_id: String = ""
var parent_b_id: String = ""
var focus_instance_id: String = ""
var _lab_presenter: RefCounted
var _shop_presenter: RefCounted

@onready var lab_tab_btn: Button = %LabTabBtn
@onready var shop_tab_btn: Button = %ShopTabBtn
@onready var day_label: Label = %DayLabel
@onready var conservation_label: Label = %ConservationLabel
@onready var coins_label: Label = %CoinsLabel

@onready var lab_pane: HBoxContainer = %LabPane
@onready var specimen_list_vbox: VBoxContainer = %SpecimenListVBox
@onready var parents_summary_label: Label = %ParentsSummaryLabel
@onready var odds_summary_label: Label = %OddsSummaryLabel
@onready var breed_btn: Button = %BreedBtn
@onready var focus_specimen_label: Label = %FocusSpecimenLabel
@onready var diet_buttons_box: HBoxContainer = %DietButtonsBox
@onready var warmth_lamp_btn: Button = %WarmthLampBtn
@onready var lab_status_label: Label = %LabStatusLabel

@onready var shop_pane: ScrollContainer = %ShopPane
@onready var npc_portrait: TextureRect = %NpcPortrait
@onready var story_headline_label: Label = %StoryHeadlineLabel
@onready var story_dialogue_label: Label = %StoryDialogueLabel
@onready var story_req_label: Label = %StoryReqLabel
@onready var story_action_row: HBoxContainer = %StoryActionRow
@onready var story_specimen_select: OptionButton = %StorySpecimenSelect
@onready var story_deliver_btn: Button = %StoryDeliverBtn

@onready var darmawan_panel: PanelContainer = %DarmawanPanel
@onready var darmawan_prompt_label: Label = %DarmawanPromptLabel
@onready var darmawan_specimen_select: OptionButton = %DarmawanSpecimenSelect
@onready var regular_orders_vbox: VBoxContainer = %RegularOrdersVBox
@onready var shop_status_label: Label = %ShopStatusLabel


## Initializes presenters, connects GameStateService, and refreshes Lab & Shop views.
func _ready() -> void:
	_lab_presenter = LabPresenterScript.new()
	_shop_presenter = ShopPresenterScript.new()
	var gs := _get_game_state()
	if gs:
		gs.state_changed.connect(_refresh_all)
	_apply_nav_bar_styles()
	_apply_tab_styles()
	_refresh_all()


func _get_game_state() -> Node:
	return get_node_or_null("/root/GameStateService")


func _apply_nav_bar_styles() -> void:
	UiNavStyleHelper.style_back_button(get_node_or_null("%BackBtn") as Button)
	UiNavStyleHelper.style_global_destination(get_node_or_null("%OverworldBtn") as Button)
	UiNavStyleHelper.style_global_destination(get_node_or_null("%TerrariumBtn") as Button)
	UiNavStyleHelper.style_active_location(get_node_or_null("%LabLocationPill") as Button)
	UiNavStyleHelper.style_global_destination(get_node_or_null("%CatalogBtn") as Button)


func _apply_tab_styles() -> void:
	var is_lab: bool = (active_tab == "LAB")
	lab_pane.visible = is_lab
	shop_pane.visible = not is_lab
	UiNavStyleHelper.style_segmented_tab(lab_tab_btn, is_lab)
	UiNavStyleHelper.style_segmented_tab(shop_tab_btn, not is_lab)


func _refresh_all() -> void:
	var gs := _get_game_state()
	if not gs:
		return
	var st: Dictionary = gs.state
	var progress: Dictionary = st.get("storyProgress", {})
	day_label.text = "Hari %d" % int(progress.get("currentDay", 1))
	conservation_label.text = "Alam: %d" % int(st.get("conservationAlignment", 10))
	coins_label.text = "%d K · %d A" % [int(st.get("coins", 0)), int(st.get("amberGems", 0))]

	var lab_out: Dictionary = _lab_presenter.refresh_lab(
		gs, specimen_list_vbox, parents_summary_label, odds_summary_label, breed_btn,
		focus_specimen_label, warmth_lamp_btn, diet_buttons_box, parent_a_id, parent_b_id,
		focus_instance_id, _on_select_parent_a, _on_select_parent_b, _on_select_focus, _feed_focus
	)
	focus_instance_id = str(lab_out.get("focusInstanceId", focus_instance_id))

	_shop_presenter.refresh_shop(
		gs, npc_portrait, story_headline_label, story_dialogue_label, story_req_label,
		story_action_row, story_specimen_select, story_deliver_btn, darmawan_panel,
		darmawan_prompt_label, darmawan_specimen_select, regular_orders_vbox, _on_regular_order_sold
	)


func _on_select_parent_a(inst_id: String) -> void:
	parent_a_id = inst_id
	focus_instance_id = inst_id
	_refresh_all()


func _on_select_parent_b(inst_id: String) -> void:
	parent_b_id = inst_id
	focus_instance_id = inst_id
	_refresh_all()


func _on_select_focus(inst_id: String) -> void:
	focus_instance_id = inst_id
	_refresh_all()


func _on_regular_order_sold(message: String) -> void:
	shop_status_label.text = message


func _feed_focus(tag: String) -> void:
	var gs := _get_game_state()
	if gs and not focus_instance_id.is_empty():
		var res: Dictionary = gs.care_feed(focus_instance_id, tag)
		lab_status_label.text = str(res.get("message", ""))


func _on_breed_pressed() -> void:
	var gs := _get_game_state()
	if gs:
		var res: Dictionary = gs.breed_pair(parent_a_id, parent_b_id)
		lab_status_label.text = str(res.get("message", ""))


func _on_warmth_lamp_pressed() -> void:
	var gs := _get_game_state()
	if gs and not focus_instance_id.is_empty():
		var res: Dictionary = gs.boost_warmth_lamp(focus_instance_id)
		lab_status_label.text = str(res.get("message", ""))


func _on_story_deliver_pressed() -> void:
	var gs := _get_game_state()
	if not gs:
		return
	var ch: Dictionary = gs.get_active_story_chapter()
	if ch.is_empty():
		return
	var meta_id: Variant = story_specimen_select.get_selected_metadata()
	if meta_id == null:
		shop_status_label.text = "Belum ada spesimen Imago yang cocok untuk misi cerita."
		return
	var res: Dictionary = gs.fulfill_order(str(ch.get("order", {}).get("orderId", "")), str(meta_id))
	var msg: String = str(res.get("message", ""))
	var prog: Dictionary = gs.state.get("storyProgress", {})
	if bool(res.get("ok", false)) and bool(prog.get("epilogueUnlocked", false)) and not bool(prog.get("epilogueCompleted", false)):
		msg += "  |  ✨ Kembalilah ke Peta Lembah untuk merayakan Festival Mekarnya Lembah Kabut!"
	shop_status_label.text = msg


func _on_accept_darmawan_pressed() -> void:
	var gs := _get_game_state()
	if not gs:
		return
	var dilemma: Dictionary = gs.get_active_darmawan_dilemma()
	var meta_id: Variant = darmawan_specimen_select.get_selected_metadata()
	if dilemma.is_empty() or meta_id == null:
		shop_status_label.text = "Butuh spesimen Imago Rare ke atas untuk tawaran Tuan Darmawan."
		return
	var res: Dictionary = gs.fulfill_order(str(dilemma.get("eventId", "")), str(meta_id))
	shop_status_label.text = str(res.get("message", ""))


func _on_reject_darmawan_pressed() -> void:
	var gs := _get_game_state()
	if gs:
		var res: Dictionary = gs.reject_darmawan_offer()
		shop_status_label.text = str(res.get("message", ""))


func _on_lab_tab_pressed() -> void:
	active_tab = "LAB"
	_apply_tab_styles()
	_refresh_all()


func _on_shop_tab_pressed() -> void:
	active_tab = "SHOP"
	_apply_tab_styles()
	_refresh_all()


func _on_back_pressed() -> void:
	handle_back_request()


func _on_terrarium_pressed() -> void:
	get_tree().change_scene_to_file(VisualRouter.resolve_terrarium_scene(_get_game_state()))


func _on_expedition_pressed() -> void:
	get_tree().change_scene_to_file(EXPEDITION_SCENE_PATH)


func _on_overworld_pressed() -> void:
	get_tree().change_scene_to_file(VisualRouter.resolve_overworld_scene(_get_game_state()))


## Handles mobile/keyboard back navigation cleanly back to the Overworld.
func handle_back_request() -> bool:
	_on_overworld_pressed()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		handle_back_request()


func _on_catalog_pressed() -> void:
	var gs := _get_game_state()
	if gs and gs.has_method("set_catalog_return_scene"):
		gs.set_catalog_return_scene("res://scenes/screens/BreedingShop.tscn")
	get_tree().change_scene_to_file(CATALOG_SCENE_PATH)
