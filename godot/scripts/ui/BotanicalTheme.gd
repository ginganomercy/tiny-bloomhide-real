class_name BotanicalTheme
extends RefCounted

## Shared Botanical Parchment & Wingspan UI Design Tokens and StyleBox factories.
## Eliminates inline Color(...) and StyleBoxFlat boilerplate across scene controllers.

const COLOR_PARCHMENT_CARD := Color(0.996, 0.984, 0.949, 1.0)
const COLOR_PARCEL_QUIZ_BG := Color(0.95, 0.92, 0.85, 1.0)
const COLOR_STAGE_MINT_BG := Color(0.81, 0.89, 0.85, 1.0)

const COLOR_BORDER_DEFAULT := Color(0.76, 0.69, 0.56, 1.0)
const COLOR_BORDER_MUTED := Color(0.796, 0.729, 0.616, 1.0)
const COLOR_BORDER_INPUT := Color(0.678, 0.592, 0.467, 1.0)
const COLOR_BORDER_SELECTED := Color(0.55, 0.18, 0.10, 1.0)
const COLOR_BORDER_TERRA := Color(0.55, 0.25, 0.14, 1.0)

const COLOR_INK_DARK := Color(0.20, 0.14, 0.08, 1.0)
const COLOR_INK_SUBTLE := Color(0.45, 0.37, 0.28, 1.0)
const COLOR_INK_LATIN := Color(0.47, 0.39, 0.30, 1.0)
const COLOR_INK_PLACEHOLDER := Color(0.55, 0.47, 0.37, 1.0)
const COLOR_INK_SUCCESS := Color(0.18, 0.48, 0.28, 1.0)
const COLOR_INK_WARN := Color(0.65, 0.36, 0.10, 1.0)
const COLOR_INK_DANGER := Color(0.74, 0.22, 0.14, 1.0)
const COLOR_INK_TEAL := Color(0.29, 0.45, 0.35, 1.0)
const COLOR_INK_GOLD := Color(0.55, 0.36, 0.12, 1.0)

const COLOR_PIN_BG := Color(0.88, 0.56, 0.12, 0.95)
const COLOR_PIN_BORDER := Color(1.0, 0.98, 0.92, 1.0)
const COLOR_WHITE := Color(1.0, 1.0, 1.0, 1.0)
const COLOR_CARD_SHADOW := Color(0.14, 0.10, 0.06, 0.22)
const COLOR_HEADER_BANNER := Color(0.937, 0.875, 0.745, 1.0)
const DEFAULT_CARD_SHADOW_PX: int = 5

const COLOR_BRAND_ORCHID_PURPLE := Color(0.357, 0.169, 0.839, 1.0) # #5B2BD6
const COLOR_BRAND_ORCHID_PINK := Color(0.910, 0.204, 0.541, 1.0)   # #E8348A
const COLOR_BRAND_LIP_GOLD := Color(1.0, 0.788, 0.235, 1.0)        # #FFC93C
const COLOR_BRAND_PLUM_INK := Color(0.169, 0.090, 0.271, 1.0)      # #2B1745
const COLOR_BRAND_CREAM := Color(1.0, 0.988, 0.980, 1.0)           # #FFFCFA

const RARITY_NAMES := ["COMMON", "UNCOMMON", "RARE", "EPIC", "MYTHIC"]
const RARITY_COLORS := [
	Color(0.40, 0.36, 0.31, 1.0),
	Color(0.14, 0.48, 0.32, 1.0),
	Color(0.75, 0.22, 0.36, 1.0),
	Color(0.44, 0.28, 0.65, 1.0),
	Color(0.80, 0.48, 0.06, 1.0),
]

const BIOME_COMPASS_COLORS := {
	"SUNLIT_MEADOW": Color(0.22, 0.48, 0.20, 1.0),
	"MOSSY_HOLLOW": Color(0.18, 0.40, 0.28, 1.0),
	"ORCHID_MIST_RIDGE": Color(0.55, 0.22, 0.50, 1.0),
	"LANTERN_MARSH": Color(0.12, 0.48, 0.56, 1.0),
	"AMBER_CANOPY": Color(0.68, 0.45, 0.12, 1.0),
}


## Creates a generic rounded StyleBoxFlat container with configurable colors, padding, and drop shadow.
static func make_surface_box(
	bg_color: Color,
	border_color: Color = Color.TRANSPARENT,
	border_width: int = 0,
	corner_radius: int = 8,
	pad_h: int = 10,
	pad_v: int = 8,
	shadow_px: int = 0,
	bottom_lip_px: int = 0
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_width)
	if bottom_lip_px > border_width:
		sb.border_width_bottom = bottom_lip_px
	sb.set_corner_radius_all(corner_radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	if shadow_px > 0:
		sb.shadow_color = COLOR_CARD_SHADOW
		sb.shadow_size = shadow_px
		sb.shadow_offset = Vector2(0, 3)
	return sb


## Creates a standard parchment specimen/order card StyleBoxFlat with Citampi-style soft shadow and bevel lip.
static func make_card_style(
	is_selected: bool,
	corner_radius: int = 10,
	pad_h: int = 10,
	pad_v: int = 10
) -> StyleBoxFlat:
	var border := COLOR_BORDER_SELECTED if is_selected else COLOR_BORDER_DEFAULT
	var width: int = 3 if is_selected else 1
	return make_surface_box(COLOR_PARCHMENT_CARD, border, width, corner_radius, pad_h, pad_v, DEFAULT_CARD_SHADOW_PX, width + 2)


## Creates a cozy caramel-parchment header banner StyleBoxFlat for modal and dossier titles.
static func make_header_banner_style(corner_radius: int = 10) -> StyleBoxFlat:
	return make_surface_box(COLOR_HEADER_BANNER, COLOR_BORDER_TERRA, 2, corner_radius, 12, 8, 3, 4)


## Creates a parchment LineEdit/OptionButton StyleBoxFlat.
static func make_input_style() -> StyleBoxFlat:
	return make_surface_box(COLOR_PARCHMENT_CARD, COLOR_BORDER_INPUT, 1, 8, 10, 6)


## Returns the rarity badge Color corresponding to a 0-based rarity index.
static func get_rarity_color(rarity_idx: int) -> Color:
	return RARITY_COLORS[clampi(rarity_idx, 0, RARITY_COLORS.size() - 1)]


## Instantiates a styled Label using shared botanical typography tokens.
static func make_label(
	text: String,
	font_size: int,
	color: Color,
	autowrap: bool = false
) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	if autowrap:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return lbl
