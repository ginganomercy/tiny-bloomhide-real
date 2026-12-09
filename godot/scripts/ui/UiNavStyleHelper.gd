class_name UiNavStyleHelper
extends RefCounted

## Shared UI/UX styling helper enforcing consistent visual hierarchy across all scenes:
## - Active location / active tab: high-contrast Emerald Sage (#246144) or Terracotta (#8C3F25)
## - Global navigation destinations: warm Terracotta with explicit hover/pressed/focus states
## - Back / secondary utility buttons: neutral parchment with sepia ink outline
## Eliminates Godot's default grey hover/focus fallback that makes active tabs look disabled.

const COLOR_CREAM_TEXT := Color(1.0, 0.985, 0.945, 1.0)
const COLOR_INK_TEXT := Color(0.204, 0.141, 0.086, 1.0)

const COLOR_SAGE_NORMAL := Color(0.141, 0.380, 0.267, 1.0)
const COLOR_SAGE_HOVER := Color(0.180, 0.455, 0.322, 1.0)
const COLOR_SAGE_PRESSED := Color(0.110, 0.302, 0.212, 1.0)
const COLOR_SAGE_BORDER := Color(0.094, 0.259, 0.180, 1.0)

const COLOR_TERRA_NORMAL := Color(0.549, 0.247, 0.145, 1.0)
const COLOR_TERRA_HOVER := Color(0.643, 0.310, 0.192, 1.0)
const COLOR_TERRA_PRESSED := Color(0.439, 0.188, 0.106, 1.0)
const COLOR_TERRA_BORDER := Color(0.392, 0.165, 0.090, 1.0)

const COLOR_PARCHMENT_NORMAL := Color(0.941, 0.902, 0.824, 1.0)
const COLOR_PARCHMENT_HOVER := Color(0.894, 0.843, 0.745, 1.0)
const COLOR_PARCHMENT_PRESSED := Color(0.835, 0.776, 0.667, 1.0)
const COLOR_PARCHMENT_BORDER := Color(0.600, 0.506, 0.376, 1.0)

const PILL_CORNER_RADIUS_PX: int = 8
const PILL_PAD_H_PX: int = 12
const PILL_PAD_V_PX: int = 8
const PILL_BOTTOM_LIP_PX: int = 3
const PILL_SHADOW_PX: int = 3
const BRAND_SEAL_DEFAULT_PX: int = 24
const COLOR_SHADOW := Color(0.14, 0.10, 0.06, 0.24)

const BRAND_ICON_64: Texture2D = preload("res://assets/icons/app_icon_64.png")
const BRAND_EMBLEM: Texture2D = preload("res://assets/branding/tiny_bloomhide_emblem_clean.png")


static func _make_box(bg: Color, border: Color, border_w: int = 1, radius: int = PILL_CORNER_RADIUS_PX, pad_h: int = PILL_PAD_H_PX, pad_v: int = PILL_PAD_V_PX, bottom_lip_px: int = PILL_BOTTOM_LIP_PX, top_shift_px: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.border_width_bottom = maxi(border_w, bottom_lip_px)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = COLOR_SHADOW
	sb.shadow_size = PILL_SHADOW_PX
	sb.shadow_offset = Vector2(0, 2)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v + top_shift_px
	sb.content_margin_bottom = maxi(2, pad_v - top_shift_px)
	return sb


static func _apply_button_palette(btn: Button, normal_sb: StyleBoxFlat, hover_sb: StyleBoxFlat, pressed_sb: StyleBoxFlat, text_color: Color) -> void:
	if not is_instance_valid(btn):
		return
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", hover_sb)
	btn.add_theme_stylebox_override("disabled", normal_sb)
	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", text_color)
	btn.add_theme_color_override("font_pressed_color", text_color)
	btn.add_theme_color_override("font_focus_color", text_color)
	btn.add_theme_color_override("font_disabled_color", text_color)


## Styles a primary navigation button representing the player's current active location (Emerald Sage).
static func style_active_location(btn: Button) -> void:
	var n := _make_box(COLOR_SAGE_NORMAL, COLOR_SAGE_BORDER, 2, PILL_CORNER_RADIUS_PX, PILL_PAD_H_PX, PILL_PAD_V_PX, 4, 0)
	var h := _make_box(COLOR_SAGE_HOVER, COLOR_SAGE_BORDER, 2, PILL_CORNER_RADIUS_PX, PILL_PAD_H_PX, PILL_PAD_V_PX, 4, 0)
	var p := _make_box(COLOR_SAGE_PRESSED, COLOR_SAGE_BORDER, 2, PILL_CORNER_RADIUS_PX, PILL_PAD_H_PX, PILL_PAD_V_PX, 2, 1)
	_apply_button_palette(btn, n, h, p, COLOR_CREAM_TEXT)


## Styles a global navigation destination button (Terracotta) with tactile 3D bottom lip.
static func style_global_destination(btn: Button) -> void:
	var n := _make_box(COLOR_TERRA_NORMAL, COLOR_TERRA_BORDER, 1, PILL_CORNER_RADIUS_PX, PILL_PAD_H_PX, PILL_PAD_V_PX, 3, 0)
	var h := _make_box(COLOR_TERRA_HOVER, COLOR_TERRA_BORDER, 1, PILL_CORNER_RADIUS_PX, PILL_PAD_H_PX, PILL_PAD_V_PX, 3, 0)
	var p := _make_box(COLOR_TERRA_PRESSED, COLOR_TERRA_BORDER, 1, PILL_CORNER_RADIUS_PX, PILL_PAD_H_PX, PILL_PAD_V_PX, 1, 1)
	_apply_button_palette(btn, n, h, p, COLOR_CREAM_TEXT)


## Styles a secondary back or utility button (Parchment + Ink border + soft shadow).
static func style_back_button(btn: Button) -> void:
	var n := _make_box(COLOR_PARCHMENT_NORMAL, COLOR_PARCHMENT_BORDER, 2, PILL_CORNER_RADIUS_PX, PILL_PAD_H_PX, PILL_PAD_V_PX, 3, 0)
	var h := _make_box(COLOR_PARCHMENT_HOVER, COLOR_PARCHMENT_BORDER, 2, PILL_CORNER_RADIUS_PX, PILL_PAD_H_PX, PILL_PAD_V_PX, 3, 0)
	var p := _make_box(COLOR_PARCHMENT_PRESSED, COLOR_PARCHMENT_BORDER, 2, PILL_CORNER_RADIUS_PX, PILL_PAD_H_PX, PILL_PAD_V_PX, 2, 1)
	_apply_button_palette(btn, n, h, p, COLOR_INK_TEXT)


## Styles a segmented tab toggle button reflecting active vs inactive visual hierarchy.
static func style_segmented_tab(btn: Button, is_active: bool) -> void:
	if is_active:
		var n := _make_box(COLOR_TERRA_NORMAL, COLOR_TERRA_BORDER, 2, 8, 14, 7, 3, 0)
		var h := _make_box(COLOR_TERRA_HOVER, COLOR_TERRA_BORDER, 2, 8, 14, 7, 3, 0)
		var p := _make_box(COLOR_TERRA_PRESSED, COLOR_TERRA_BORDER, 2, 8, 14, 7, 2, 1)
		_apply_button_palette(btn, n, h, p, COLOR_CREAM_TEXT)
	else:
		var n := _make_box(COLOR_PARCHMENT_NORMAL, COLOR_PARCHMENT_BORDER, 1, 8, 14, 7, 3, 0)
		var h := _make_box(COLOR_PARCHMENT_HOVER, COLOR_PARCHMENT_BORDER, 1, 8, 14, 7, 3, 0)
		var p := _make_box(COLOR_PARCHMENT_PRESSED, COLOR_PARCHMENT_BORDER, 1, 8, 14, 7, 1, 1)
		_apply_button_palette(btn, n, h, p, COLOR_INK_TEXT)


## Styles a top-HUD parchment status pill with subtle warm Citampi shadow and bottom lip.
static func style_hud_status_pill(panel: PanelContainer) -> void:
	if not is_instance_valid(panel):
		return
	var sb := _make_box(Color(0.996, 0.984, 0.949, 0.94), COLOR_PARCHMENT_BORDER, 2, 10, 10, 6, 3, 0)
	panel.add_theme_stylebox_override("panel", sb)


## Creates a non-interactive Tiny Bloomhide brand seal TextureRect for HUD pills and modal headers.
static func create_brand_seal(size_px: int = BRAND_SEAL_DEFAULT_PX, use_full_icon: bool = true) -> TextureRect:
	var icon_rect := TextureRect.new()
	icon_rect.texture = BRAND_ICON_64 if use_full_icon else BRAND_EMBLEM
	icon_rect.custom_minimum_size = Vector2(size_px, size_px)
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return icon_rect
