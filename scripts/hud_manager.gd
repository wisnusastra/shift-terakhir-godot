class_name HudManager
extends CanvasLayer

signal episode_selected(ep: int)
signal intro_skipped()
signal dialogue_chosen(index: int)
signal phone_reply_chosen(index: int)
signal phone_toggled()
signal interact_pressed()
signal crouch_pressed()
signal pause_toggled()
signal retry_checkpoint_pressed()
signal return_title_pressed()
signal cctv_closed()
signal peephole_closed()
signal document_closed()
signal settings_changed(volume: float, sens: float, vhs_on: bool, touch_on: bool)
signal mic_detection_toggled(enabled: bool)

# VHS Post-processing layer (lives on CanvasLayer 1, crisp UI on CanvasLayer 2)
var vhs_layer: CanvasLayer
var vhs_rect: ColorRect
var vhs_mat: ShaderMaterial
var _glitch := 0.0
var _danger := 0.0

# Structured HUD containers (prevents any label/button overlap on desktop & iPhone!)
var top_left_hud: VBoxContainer
var top_right_hud: VBoxContainer
var rec_label: Label
var objective_label: Label
var subtitle_panel: PanelContainer
var subtitle_label: Label
var _subtitle_full := ""
var _subtitle_chars := 0.0
var _subtitle_timer := 0.0
var _obj_fade_timer := 0.0
var _rec_blink_t := 0.0
var _clock_raw := "00:30 WIB"
var crosshair: Panel
var _crosshair_idle_style: StyleBoxFlat
var _crosshair_hover_style: StyleBoxFlat
var prompt_label: Label
var btn_pause_top: Button

# Peek slats & breath bar
var peek_overlay: Control
var breath_panel: PanelContainer
var breath_bar: ProgressBar
var breath_label: Label

# Phone UI
var phone_panel: PanelContainer
var phone_title: Label
var phone_messages_box: VBoxContainer
var phone_scroll: ScrollContainer
var phone_replies_box: VBoxContainer
var phone_badge: Label
var phone_open := false
var _phone_unread := false
var _active_replies: Array = []

# Dialogue UI
var dialogue_panel: PanelContainer
var dialogue_speaker: Label
var dialogue_text: Label
var dialogue_buttons_box: VBoxContainer
var dialogue_open := false

# CCTV 4-Channel & Peephole Overlays
var cctv_overlay: PanelContainer
var cctv_textures: Array[TextureRect] = []
var cctv_cam4_static: ColorRect
var cctv_open := false

var peephole_overlay: Control
var peephole_tex: TextureRect
var peephole_caption: Label
var peephole_open := false

# Document / Clue Note Reader Overlay
var doc_overlay: ColorRect
var doc_title: Label
var doc_body: Label
var doc_open := false

# Brand typography & textures (Thread of Fear — by Wisnu Sastra Wijaya)
var _font_display: FontVariation
var _font_mono: FontFile
var _font_body: FontVariation
var _font_body_bold: FontVariation
var _logo_tex: Texture2D

# Title, Splash, Intro, Loading, Ending, Pause Overlays
var splash_overlay: ColorRect
var _splash_box: VBoxContainer
var _splash_active := false
var _splash_t := 0.0
var title_overlay: Control
var _menu_home_view: Control
var _menu_episodes_view: Control
var _menu_settings_view: Control
var _menu_about_view: Control
var _menu_credits_view: Control
var _menu_rec_label: Label
var _vhs_checks: Array[CheckButton] = []
var _touch_checks: Array[CheckButton] = []
var _mic_checks: Array[CheckButton] = []
var intro_overlay: ColorRect
var intro_label: Label
var _intro_lock_timer := 0.0
var loading_overlay: ColorRect
var loading_label: Label
var ending_overlay: ColorRect
var ending_title: Label
var ending_body: Label
var retry_btn: Button
var pause_overlay: ColorRect

# Touch Controls (iOS/Mobile)
var touch_root: Control
var touch_enabled := false
var _joy_touch_id := -1
var _joy_origin := Vector2.ZERO
var _joy_rest_pos := Vector2.ZERO
var _joy_bg: Panel
var _joy_knob: Panel
var _joy_bg_style: StyleBoxFlat
var _joy_knob_style: StyleBoxFlat
var _look_touch_id := -1
var _look_last := Vector2.ZERO
var touch_move_vec := Vector2.ZERO
var touch_sprint := false
var touch_look_delta := Vector2.ZERO
var touch_holding_breath := false
var _btn_int: Button
var _btn_crouch: Button
var _btn_phone: Button
var _btn_breath: Button

# Episode 3 camera flash & jumpscare strobe + driving HUD
var _flash_rect: ColorRect
var _flash_alpha := 0.0
var _flash_color := Color(1.0, 0.99, 0.96)
var _phone_hint_name := "HP"
var _drive_panel: PanelContainer
var _drive_label: Label

var _volume := 0.82
var _sensitivity := 1.0
var _vhs_on := true


func _ready() -> void:
	layer = 2
	touch_enabled = DisplayServer.is_touchscreen_available() or OS.get_name() in ["iOS", "Android"]
	_load_brand_assets()

	# Layer 1: VHS Shader over 3D scene ONLY (below crisp UI!)
	vhs_layer = CanvasLayer.new()
	vhs_layer.layer = 1
	add_child(vhs_layer)
	vhs_rect = ColorRect.new()
	vhs_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vhs_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vhs_mat = ShaderMaterial.new()
	vhs_mat.shader = load("res://shaders/vhs_f2f.gdshader")
	vhs_rect.material = vhs_mat
	vhs_layer.add_child(vhs_rect)

	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 0.99, 0.96, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)

	_drive_panel = PanelContainer.new()
	_drive_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_drive_panel.offset_left = -230
	_drive_panel.offset_right = 230
	_drive_panel.offset_top = 64
	_drive_panel.offset_bottom = 112
	_drive_panel.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.07, 0.86), Color(0.28, 0.72, 0.44, 0.85), 8, 8))
	_drive_panel.visible = false
	_drive_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_drive_panel)
	_drive_label = Label.new()
	_drive_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_drive_label.add_theme_font_size_override("font_size", 14)
	_drive_label.add_theme_color_override("font_color", Color(0.72, 0.98, 0.78))
	_drive_panel.add_child(_drive_label)

	_build_gameplay_hud()
	_build_peek_and_breath()
	_build_touch_controls()
	_build_phone_ui()
	_build_dialogue_ui()
	_build_cctv_ui()
	_build_peephole_ui()
	_build_document_ui()
	_build_title_screen()
	_build_splash_screen()
	_build_intro_screen()
	_build_loading_screen()
	_build_ending_screen()
	_build_pause_screen()

	show_title(true)


func _load_brand_assets() -> void:
	var oswald := load("res://assets/fonts/Oswald-Variable.ttf") as FontFile
	if oswald != null:
		_font_display = FontVariation.new()
		_font_display.base_font = oswald
		_font_display.variation_opentype = {"wght": 620}
		_font_display.spacing_glyph = 1

	_font_mono = load("res://assets/fonts/IBMPlexMono-Medium.ttf") as FontFile

	var inter := load("res://assets/fonts/Inter-Variable.ttf") as FontFile
	if inter != null:
		_font_body = FontVariation.new()
		_font_body.base_font = inter
		_font_body.variation_opentype = {"wght": 420}
		_font_body_bold = FontVariation.new()
		_font_body_bold.base_font = inter
		_font_body_bold.variation_opentype = {"wght": 650}

	_logo_tex = load("res://assets/ui/logo_thread_of_fear.png") as Texture2D


func _apply_font(ctrl: Control, font: Font) -> void:
	if ctrl != null and font != null:
		ctrl.add_theme_font_override("font", font)


func _make_menu_nav_button(label_text: String, tag_text := "", primary := false) -> Button:
	var b := Button.new()
	b.text = "  " + label_text + (("    —  " + tag_text) if tag_text != "" else "")
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(360, 46 if primary else 40)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_font(b, _font_display if primary else _font_body_bold)
	b.add_theme_font_size_override("font_size", 19 if primary else 15)
	b.add_theme_color_override("font_color", Color(0.96, 0.94, 0.89) if primary else Color(0.84, 0.86, 0.88))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.94))
	b.add_theme_color_override("font_pressed_color", Color(0.95, 0.42, 0.40))

	var s_norm := StyleBoxFlat.new()
	s_norm.bg_color = Color(0.55, 0.11, 0.12, 0.28) if primary else Color(0.06, 0.08, 0.11, 0.46)
	s_norm.border_color = Color(0.85, 0.21, 0.21, 0.95) if primary else Color(0.28, 0.32, 0.38, 0.45)
	s_norm.border_width_left = 3 if primary else 2
	s_norm.border_width_top = 1 if primary else 0
	s_norm.border_width_right = 1 if primary else 0
	s_norm.border_width_bottom = 1 if primary else 0
	s_norm.set_corner_radius_all(4)
	s_norm.content_margin_left = 14
	s_norm.content_margin_right = 14
	s_norm.content_margin_top = 8
	s_norm.content_margin_bottom = 8

	var s_hov := s_norm.duplicate() as StyleBoxFlat
	s_hov.bg_color = Color(0.72, 0.14, 0.15, 0.44) if primary else Color(0.14, 0.17, 0.22, 0.78)
	s_hov.border_color = Color(0.96, 0.28, 0.26, 1.0)
	s_hov.border_width_left = 4

	var s_prs := s_hov.duplicate() as StyleBoxFlat
	s_prs.bg_color = Color(0.45, 0.08, 0.09, 0.65)

	b.add_theme_stylebox_override("normal", s_norm)
	b.add_theme_stylebox_override("hover", s_hov)
	b.add_theme_stylebox_override("pressed", s_prs)
	b.add_theme_stylebox_override("focus", s_hov)
	return b


func _make_style(bg: Color, border := Color(0, 0, 0, 0), radius := 6, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	if border.a > 0.01:
		s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s


func _make_button(text: String, bg := Color(0.11, 0.14, 0.17, 0.92), border := Color(0.32, 0.38, 0.42, 0.8), font_size := 15) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color(0.94, 0.94, 0.90))
	b.add_theme_stylebox_override("normal", _make_style(bg, border, 6, 9))
	b.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.14), border.lightened(0.2), 6, 9))
	b.add_theme_stylebox_override("pressed", _make_style(bg.darkened(0.15), border, 6, 9))
	return b


func _safe_x() -> float:
	# Generous horizontal safe-area margin for iPhone Dynamic Island / Notch in landscape!
	return 44.0 if touch_enabled else 22.0


func _build_gameplay_hud() -> void:
	var sx := _safe_x()

	# Top-Left VBox: Clock + Objective (capped width so it never touches Top-Right!)
	top_left_hud = VBoxContainer.new()
	top_left_hud.anchor_left = 0.0
	top_left_hud.anchor_top = 0.0
	top_left_hud.anchor_right = 0.56
	top_left_hud.anchor_bottom = 0.0
	top_left_hud.offset_left = sx
	top_left_hud.offset_top = 16.0
	top_left_hud.offset_right = 0.0
	top_left_hud.offset_bottom = 120.0
	top_left_hud.add_theme_constant_override("separation", 4)
	top_left_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_left_hud)

	rec_label = Label.new()
	_apply_font(rec_label, _font_mono)
	rec_label.add_theme_font_size_override("font_size", 13)
	rec_label.add_theme_color_override("font_color", Color(0.94, 0.28, 0.28, 0.86))
	rec_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	rec_label.add_theme_constant_override("shadow_offset_x", 1)
	rec_label.add_theme_constant_override("shadow_offset_y", 1)
	rec_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rec_label.text = "● REC  00:30 WIB"
	top_left_hud.add_child(rec_label)

	objective_label = Label.new()
	_apply_font(objective_label, _font_body)
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.add_theme_font_size_override("font_size", 13)
	objective_label.add_theme_color_override("font_color", Color(0.88, 0.91, 0.88, 0.92))
	objective_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.92))
	objective_label.add_theme_constant_override("shadow_offset_x", 1)
	objective_label.add_theme_constant_override("shadow_offset_y", 1)
	objective_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left_hud.add_child(objective_label)

	# Top-Right VBox: Phone Badge + Pause button stacked cleanly with zero overlap!
	top_right_hud = VBoxContainer.new()
	top_right_hud.anchor_left = 1.0
	top_right_hud.anchor_top = 0.0
	top_right_hud.anchor_right = 1.0
	top_right_hud.anchor_bottom = 0.0
	top_right_hud.offset_left = -(230.0 + sx)
	top_right_hud.offset_right = -sx
	top_right_hud.offset_top = 16.0
	top_right_hud.offset_bottom = 110.0
	top_right_hud.alignment = BoxContainer.ALIGNMENT_BEGIN
	top_right_hud.add_theme_constant_override("separation", 6)
	top_right_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_right_hud)

	phone_badge = Label.new()
	phone_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	phone_badge.add_theme_font_size_override("font_size", 14)
	phone_badge.add_theme_color_override("font_color", Color(0.76, 0.88, 0.94, 0.92))
	phone_badge.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	phone_badge.add_theme_constant_override("shadow_offset_x", 1)
	phone_badge.add_theme_constant_override("shadow_offset_y", 1)
	phone_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	phone_badge.text = "[TAB / P] HP" if not touch_enabled else ""
	top_right_hud.add_child(phone_badge)

	var pause_row := HBoxContainer.new()
	pause_row.alignment = BoxContainer.ALIGNMENT_END
	pause_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right_hud.add_child(pause_row)

	btn_pause_top = _make_button("JEDA", Color(0.10, 0.11, 0.14, 0.78), Color(0.45, 0.45, 0.45, 0.7), 13)
	btn_pause_top.custom_minimum_size = Vector2(78, 32)
	btn_pause_top.pressed.connect(func(): pause_toggled.emit())
	btn_pause_top.visible = touch_enabled
	pause_row.add_child(btn_pause_top)

	# Subtle Fears-to-Fathom circular crosshair dot (4x4 soft dot idle, 8x8 warm ring on interactable!)
	_crosshair_idle_style = StyleBoxFlat.new()
	_crosshair_idle_style.bg_color = Color(0.96, 0.96, 0.92, 0.52)
	_crosshair_idle_style.border_color = Color(0.0, 0.0, 0.0, 0.45)
	_crosshair_idle_style.set_border_width_all(1)
	_crosshair_idle_style.set_corner_radius_all(8)

	_crosshair_hover_style = StyleBoxFlat.new()
	_crosshair_hover_style.bg_color = Color(0.98, 0.92, 0.56, 0.92)
	_crosshair_hover_style.border_color = Color(0.08, 0.06, 0.02, 0.78)
	_crosshair_hover_style.set_border_width_all(1)
	_crosshair_hover_style.set_corner_radius_all(8)

	crosshair = Panel.new()
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -2
	crosshair.offset_top = -2
	crosshair.offset_right = 2
	crosshair.offset_bottom = 2
	crosshair.add_theme_stylebox_override("panel", _crosshair_idle_style)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(crosshair)

	prompt_label = Label.new()
	prompt_label.set_anchors_preset(Control.PRESET_CENTER)
	prompt_label.offset_left = -250
	prompt_label.offset_right = 250
	prompt_label.offset_top = 18
	prompt_label.offset_bottom = 50
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 16)
	prompt_label.add_theme_color_override("font_color", Color(0.98, 0.96, 0.82))
	prompt_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.96))
	prompt_label.add_theme_constant_override("shadow_offset_x", 1)
	prompt_label.add_theme_constant_override("shadow_offset_y", 2)
	prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(prompt_label)

	# Signature Fears-to-Fathom dark-highlighted bottom subtitle bar (BATPANn F2F_DialogueBackground style!)
	subtitle_panel = PanelContainer.new()
	subtitle_panel.anchor_left = 0.23
	subtitle_panel.anchor_right = 0.77
	subtitle_panel.anchor_top = 1.0
	subtitle_panel.anchor_bottom = 1.0
	subtitle_panel.offset_left = 0.0
	subtitle_panel.offset_right = 0.0
	subtitle_panel.offset_top = -84.0
	subtitle_panel.offset_bottom = -22.0
	subtitle_panel.add_theme_stylebox_override("panel", _make_style(Color(0.02, 0.02, 0.025, 0.78), Color(0.18, 0.18, 0.16, 0.35), 4, 8))
	subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_panel.visible = false
	add_child(subtitle_panel)

	subtitle_label = Label.new()
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_label.add_theme_font_size_override("font_size", 16)
	subtitle_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.70))
	subtitle_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.96))
	subtitle_label.add_theme_constant_override("shadow_offset_x", 1)
	subtitle_label.add_theme_constant_override("shadow_offset_y", 1)
	subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_panel.add_child(subtitle_label)


func _build_peek_and_breath() -> void:
	peek_overlay = Control.new()
	peek_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	peek_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	peek_overlay.visible = false
	add_child(peek_overlay)

	for rect_cfg in [
		[0.0, 0.0, 1.0, 0.22],
		[0.0, 0.78, 1.0, 1.0],
		[0.0, 0.22, 0.12, 0.78],
		[0.88, 0.22, 1.0, 0.78],
	]:
		var bar := ColorRect.new()
		bar.anchor_left = rect_cfg[0]
		bar.anchor_top = rect_cfg[1]
		bar.anchor_right = rect_cfg[2]
		bar.anchor_bottom = rect_cfg[3]
		bar.color = Color(0.01, 0.012, 0.016, 0.92)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		peek_overlay.add_child(bar)

	# Positioned cleanly ABOVE subtitle_label with zero overlap!
	breath_panel = PanelContainer.new()
	breath_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	breath_panel.offset_left = -195
	breath_panel.offset_right = 195
	breath_panel.offset_top = -156
	breath_panel.offset_bottom = -98
	breath_panel.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.06, 0.08, 0.88), Color(0.68, 0.24, 0.24, 0.85), 6, 8))
	breath_panel.visible = false
	add_child(breath_panel)

	var vb := VBoxContainer.new()
	breath_panel.add_child(vb)
	breath_label = Label.new()
	breath_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	breath_label.add_theme_font_size_override("font_size", 13)
	breath_label.add_theme_color_override("font_color", Color(0.96, 0.78, 0.76))
	breath_label.text = "[TAHAN NAPAS] JANGAN BERSUARA"
	vb.add_child(breath_label)

	breath_bar = ProgressBar.new()
	breath_bar.max_value = 100.0
	breath_bar.value = 100.0
	breath_bar.show_percentage = false
	breath_bar.custom_minimum_size = Vector2(0, 10)
	vb.add_child(breath_bar)


func _build_touch_controls() -> void:
	var sx := _safe_x()
	touch_root = Control.new()
	touch_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_root.visible = false
	add_child(touch_root)

	# Ergonomic LARGE circular virtual thumbstick shifted comfortably inward from left bezel!
	# Size: 176x176 outer ring, 74x74 circular thumb knob, directional chevrons, sprint rim highlight!
	_joy_bg = Panel.new()
	_joy_bg.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	var joy_left := sx + 56.0
	_joy_bg.offset_left = joy_left
	_joy_bg.offset_top = -214.0
	_joy_bg.offset_right = joy_left + 176.0
	_joy_bg.offset_bottom = -38.0
	_joy_bg_style = StyleBoxFlat.new()
	_joy_bg_style.bg_color = Color(0.08, 0.10, 0.12, 0.34)
	_joy_bg_style.border_color = Color(0.92, 0.94, 0.88, 0.42)
	_joy_bg_style.set_border_width_all(2)
	_joy_bg_style.set_corner_radius_all(88)
	_joy_bg.add_theme_stylebox_override("panel", _joy_bg_style)
	_joy_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_root.add_child(_joy_bg)

	# Subtle N/S/E/W directional guide dots inside the circular ring
	for dir_lbl_cfg in [
		["▲", Vector2(78, 8)],
		["▼", Vector2(78, 146)],
		["◀", Vector2(10, 77)],
		["▶", Vector2(148, 77)],
	]:
		var dl := Label.new()
		dl.text = dir_lbl_cfg[0]
		dl.position = dir_lbl_cfg[1]
		dl.add_theme_font_size_override("font_size", 14)
		dl.add_theme_color_override("font_color", Color(0.92, 0.92, 0.86, 0.44))
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_joy_bg.add_child(dl)

	_joy_knob = Panel.new()
	_joy_knob.size = Vector2(74, 74)
	_joy_knob.position = Vector2(51, 51)
	_joy_knob_style = StyleBoxFlat.new()
	_joy_knob_style.bg_color = Color(0.96, 0.94, 0.86, 0.56)
	_joy_knob_style.border_color = Color(1.0, 0.98, 0.92, 0.85)
	_joy_knob_style.set_border_width_all(2)
	_joy_knob_style.set_corner_radius_all(37)
	_joy_knob.add_theme_stylebox_override("panel", _joy_knob_style)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_bg.add_child(_joy_knob)

	# Right action buttons laid out in a clean ergonomic 2x2 grid (spaced inward from right bezel too!)
	var rx := sx + 22.0
	_btn_int = _make_button("INTERAKSI", Color(0.16, 0.30, 0.21, 0.88), Color(0.46, 0.78, 0.54, 0.88), 14)
	_btn_int.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_int.offset_left = -(132.0 + rx)
	_btn_int.offset_right = -rx
	_btn_int.offset_top = -170
	_btn_int.offset_bottom = -112
	_btn_int.pressed.connect(func(): interact_pressed.emit())
	touch_root.add_child(_btn_int)

	_btn_crouch = _make_button("JONGKOK", Color(0.14, 0.16, 0.20, 0.86), Color(0.45, 0.5, 0.56, 0.85), 13)
	_btn_crouch.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_crouch.offset_left = -(132.0 + rx)
	_btn_crouch.offset_right = -rx
	_btn_crouch.offset_top = -98
	_btn_crouch.offset_bottom = -44
	_btn_crouch.pressed.connect(func(): crouch_pressed.emit())
	touch_root.add_child(_btn_crouch)

	_btn_phone = _make_button("HP", Color(0.12, 0.22, 0.30, 0.88), Color(0.38, 0.62, 0.78, 0.85), 14)
	_btn_phone.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_phone.offset_left = -(232.0 + rx)
	_btn_phone.offset_right = -(144.0 + rx)
	_btn_phone.offset_top = -98
	_btn_phone.offset_bottom = -44
	_btn_phone.pressed.connect(func(): phone_toggled.emit())
	touch_root.add_child(_btn_phone)

	_btn_breath = _make_button("TAHAN\nNAPAS", Color(0.38, 0.12, 0.12, 0.92), Color(0.86, 0.36, 0.36, 0.9), 12)
	_btn_breath.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_breath.offset_left = -(242.0 + rx)
	_btn_breath.offset_right = -(144.0 + rx)
	_btn_breath.offset_top = -170
	_btn_breath.offset_bottom = -112
	_btn_breath.button_down.connect(func(): touch_holding_breath = true)
	_btn_breath.button_up.connect(func(): touch_holding_breath = false)
	_btn_breath.visible = false
	touch_root.add_child(_btn_breath)


func _build_phone_ui() -> void:
	var sx := _safe_x()
	phone_panel = PanelContainer.new()
	phone_panel.anchor_left = 1.0
	phone_panel.anchor_right = 1.0
	phone_panel.anchor_top = 0.08
	phone_panel.anchor_bottom = 0.94
	phone_panel.offset_left = -(350.0 + sx)
	phone_panel.offset_right = -sx
	phone_panel.offset_top = 0.0
	phone_panel.offset_bottom = 0.0
	phone_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.11, 0.97), Color(0.28, 0.42, 0.52, 0.92), 16, 12))
	phone_panel.visible = false
	add_child(phone_panel)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 8)
	phone_panel.add_child(root_vb)

	var header := HBoxContainer.new()
	root_vb.add_child(header)
	phone_title = Label.new()
	phone_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	phone_title.add_theme_font_size_override("font_size", 15)
	phone_title.add_theme_color_override("font_color", Color(0.84, 0.94, 0.98))
	phone_title.text = "Rian (Shift Sore)"
	header.add_child(phone_title)

	var close_btn := _make_button("Tutup", Color(0.22, 0.12, 0.14, 0.95), Color(0.55, 0.28, 0.30, 0.85), 12)
	close_btn.pressed.connect(func(): phone_toggled.emit())
	header.add_child(close_btn)

	phone_scroll = ScrollContainer.new()
	phone_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	phone_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vb.add_child(phone_scroll)

	phone_messages_box = VBoxContainer.new()
	phone_messages_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	phone_messages_box.add_theme_constant_override("separation", 6)
	phone_scroll.add_child(phone_messages_box)

	phone_replies_box = VBoxContainer.new()
	phone_replies_box.add_theme_constant_override("separation", 6)
	root_vb.add_child(phone_replies_box)


func _build_dialogue_ui() -> void:
	dialogue_panel = PanelContainer.new()
	dialogue_panel.anchor_left = 0.16
	dialogue_panel.anchor_right = 0.84
	dialogue_panel.anchor_top = 1.0
	dialogue_panel.anchor_bottom = 1.0
	dialogue_panel.offset_left = 0.0
	dialogue_panel.offset_right = 0.0
	dialogue_panel.offset_top = -238.0
	dialogue_panel.offset_bottom = -22.0
	dialogue_panel.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.06, 0.08, 0.95), Color(0.45, 0.43, 0.36, 0.85), 8, 14))
	dialogue_panel.visible = false
	add_child(dialogue_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	dialogue_panel.add_child(vb)

	dialogue_speaker = Label.new()
	dialogue_speaker.add_theme_font_size_override("font_size", 14)
	dialogue_speaker.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
	vb.add_child(dialogue_speaker)

	dialogue_text = Label.new()
	dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_text.add_theme_font_size_override("font_size", 15)
	dialogue_text.add_theme_color_override("font_color", Color(0.95, 0.95, 0.92))
	vb.add_child(dialogue_text)

	dialogue_buttons_box = VBoxContainer.new()
	dialogue_buttons_box.add_theme_constant_override("separation", 6)
	vb.add_child(dialogue_buttons_box)


func _build_cctv_ui() -> void:
	cctv_overlay = PanelContainer.new()
	cctv_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cctv_overlay.offset_left = 44
	cctv_overlay.offset_right = -44
	cctv_overlay.offset_top = 28
	cctv_overlay.offset_bottom = -28
	cctv_overlay.add_theme_stylebox_override("panel", _make_style(Color(0.03, 0.04, 0.04, 0.97), Color(0.28, 0.46, 0.34, 0.9), 8, 12))
	cctv_overlay.visible = false
	add_child(cctv_overlay)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	cctv_overlay.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	var lbl := Label.new()
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", Color(0.55, 0.92, 0.62))
	lbl.text = "DVR CCTV PUNI MART — 4 CHANNEL LIVE FEED"
	top.add_child(lbl)

	var btn_close := _make_button("Tutup Monitor [E / ESC]", Color(0.24, 0.1, 0.1), Color(0.65, 0.25, 0.25), 14)
	btn_close.pressed.connect(func(): cctv_closed.emit())
	top.add_child(btn_close)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)

	var cam_names := ["CAM 01 — PARKIRAN DEPAN", "CAM 02 — MEJA KASIR", "CAM 03 — LORONG RAK", "CAM 04 — GANG BELAKANG"]
	for i in range(4):
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cell.add_theme_stylebox_override("panel", _make_style(Color(0.02, 0.03, 0.03), Color(0.22, 0.34, 0.26), 2, 2))
		grid.add_child(cell)

		var tr := TextureRect.new()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cell.add_child(tr)
		cctv_textures.append(tr)

		if i == 3:
			cctv_cam4_static = ColorRect.new()
			cctv_cam4_static.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			cctv_cam4_static.color = Color(0.06, 0.07, 0.08, 0.98)
			cctv_cam4_static.visible = false
			var ns := Label.new()
			ns.set_anchors_preset(Control.PRESET_CENTER)
			ns.offset_left = -90
			ns.offset_right = 90
			ns.offset_top = -18
			ns.offset_bottom = 18
			ns.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ns.add_theme_font_size_override("font_size", 22)
			ns.add_theme_color_override("font_color", Color(0.95, 0.28, 0.28))
			ns.text = "NO SIGNAL"
			cctv_cam4_static.add_child(ns)
			cell.add_child(cctv_cam4_static)

		var tag := Label.new()
		tag.position = Vector2(10, 8)
		tag.add_theme_font_size_override("font_size", 13)
		tag.add_theme_color_override("font_color", Color(0.68, 0.96, 0.72))
		tag.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
		tag.text = cam_names[i]
		cell.add_child(tag)


func _build_peephole_ui() -> void:
	peephole_overlay = Control.new()
	peephole_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	peephole_overlay.visible = false
	add_child(peephole_overlay)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.01, 0.012, 0.96)
	peephole_overlay.add_child(bg)

	var frame := PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = -220
	frame.offset_right = 220
	frame.offset_top = -230
	frame.offset_bottom = 180
	frame.add_theme_stylebox_override("panel", _make_style(Color(0.0, 0.0, 0.0), Color(0.35, 0.3, 0.24), 210, 10))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	peephole_overlay.add_child(frame)

	peephole_tex = TextureRect.new()
	peephole_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	peephole_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(peephole_tex)

	peephole_caption = Label.new()
	peephole_caption.anchor_left = 0.12
	peephole_caption.anchor_right = 0.88
	peephole_caption.anchor_top = 1.0
	peephole_caption.anchor_bottom = 1.0
	peephole_caption.offset_top = -106
	peephole_caption.offset_bottom = -62
	peephole_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	peephole_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	peephole_caption.add_theme_font_size_override("font_size", 16)
	peephole_caption.add_theme_color_override("font_color", Color(0.96, 0.91, 0.7))
	peephole_overlay.add_child(peephole_caption)

	var close_btn := _make_button("Mundur dari Lubang Intip [E / ESC]", Color(0.18, 0.12, 0.12), Color(0.55, 0.3, 0.3), 15)
	close_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	close_btn.offset_left = -160
	close_btn.offset_right = 160
	close_btn.offset_top = -54
	close_btn.offset_bottom = -14
	close_btn.pressed.connect(func(): peephole_closed.emit())
	peephole_overlay.add_child(close_btn)


func _build_document_ui() -> void:
	doc_overlay = ColorRect.new()
	doc_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	doc_overlay.color = Color(0.015, 0.018, 0.024, 0.88)
	doc_overlay.visible = false
	add_child(doc_overlay)

	var paper := PanelContainer.new()
	paper.anchor_left = 0.18
	paper.anchor_right = 0.82
	paper.anchor_top = 0.08
	paper.anchor_bottom = 0.92
	paper.offset_left = 0
	paper.offset_right = 0
	paper.offset_top = 0
	paper.offset_bottom = 0
	paper.add_theme_stylebox_override("panel", _make_style(Color(0.90, 0.87, 0.79, 0.98), Color(0.32, 0.28, 0.22), 6, 22))
	doc_overlay.add_child(paper)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	paper.add_child(vb)

	doc_title = Label.new()
	doc_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	doc_title.add_theme_font_size_override("font_size", 19)
	doc_title.add_theme_color_override("font_color", Color(0.45, 0.12, 0.12))
	vb.add_child(doc_title)

	var sep := HSeparator.new()
	vb.add_child(sep)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	doc_body = Label.new()
	doc_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	doc_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	doc_body.add_theme_font_size_override("font_size", 15)
	doc_body.add_theme_color_override("font_color", Color(0.14, 0.13, 0.11))
	scroll.add_child(doc_body)

	var close_btn := _make_button("Tutup Catatan [E / ESC]", Color(0.20, 0.16, 0.14), Color(0.45, 0.36, 0.30), 14)
	close_btn.pressed.connect(func(): document_closed.emit())
	vb.add_child(close_btn)


func _build_title_screen() -> void:
	title_overlay = Control.new()
	title_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(title_overlay)

	# Cinematic left-to-right obsidian gradient scrim so live 3D street shines clearly on the right!
	var scrim := TextureRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.42, 0.78, 1.0])
	grad.colors = PackedColorArray([
		Color(0.02, 0.026, 0.035, 0.94),
		Color(0.02, 0.028, 0.038, 0.76),
		Color(0.02, 0.028, 0.038, 0.24),
		Color(0.02, 0.026, 0.035, 0.48),
	])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.width = 512
	gtex.height = 16
	gtex.fill_from = Vector2(0.0, 0.5)
	gtex.fill_to = Vector2(1.0, 0.5)
	scrim.texture = gtex
	title_overlay.add_child(scrim)

	var sx := _safe_x()

	# ==================== 1. MAIN MENU HOME VIEW ====================
	_menu_home_view = Control.new()
	_menu_home_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_overlay.add_child(_menu_home_view)

	# Top-Left Archival Camcorder Bar
	_menu_rec_label = Label.new()
	_menu_rec_label.anchor_left = 0.0
	_menu_rec_label.anchor_top = 0.0
	_menu_rec_label.offset_left = sx + 18.0
	_menu_rec_label.offset_top = 22.0
	_menu_rec_label.offset_right = 680.0
	_menu_rec_label.offset_bottom = 44.0
	_apply_font(_menu_rec_label, _font_mono)
	_menu_rec_label.add_theme_font_size_override("font_size", 12)
	_menu_rec_label.add_theme_color_override("font_color", Color(0.88, 0.28, 0.28, 0.92))
	_menu_rec_label.text = "● REC  ARCHIVE v2.2   |   REAL STORIES FROM SOCIAL MEDIA SURVEYS"
	_menu_home_view.add_child(_menu_rec_label)

	# Left Editorial Hero Column (Logo + Tagline + Vertical Nav Stack)
	var left_col := VBoxContainer.new()
	left_col.anchor_left = 0.0
	left_col.anchor_top = 0.5
	left_col.anchor_bottom = 0.5
	left_col.offset_left = sx + 18.0
	left_col.offset_right = sx + 482.0
	left_col.offset_top = -252.0
	left_col.offset_bottom = 252.0
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 10)
	_menu_home_view.add_child(left_col)

	if _logo_tex != null:
		var logo_rect := TextureRect.new()
		logo_rect.texture = _logo_tex
		logo_rect.custom_minimum_size = Vector2(430, 92)
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		left_col.add_child(logo_rect)
	else:
		var fallback_title := Label.new()
		_apply_font(fallback_title, _font_display)
		fallback_title.add_theme_font_size_override("font_size", 46)
		fallback_title.add_theme_color_override("font_color", Color(0.95, 0.93, 0.87))
		fallback_title.text = "THREAD OF FEAR"
		left_col.add_child(fallback_title)

	# Thin crimson thread accent line beneath logo
	var thread_line := ColorRect.new()
	thread_line.custom_minimum_size = Vector2(0, 2)
	thread_line.color = Color(0.85, 0.21, 0.21, 0.82)
	left_col.add_child(thread_line)

	var sub_tag := Label.new()
	_apply_font(sub_tag, _font_mono)
	sub_tag.add_theme_font_size_override("font_size", 11)
	sub_tag.add_theme_color_override("font_color", Color(0.76, 0.78, 0.80, 0.90))
	sub_tag.text = "KISAH NYATA HASIL SURVEI MEDIA SOSIAL  •  EPISODIC HORROR"
	left_col.add_child(sub_tag)

	var spacer_top := Control.new()
	spacer_top.custom_minimum_size = Vector2(0, 12)
	left_col.add_child(spacer_top)

	var btn_episodes := _make_menu_nav_button("PLAY EPISODES", "03 CASES →", true)
	btn_episodes.pressed.connect(func(): set_menu_page("episodes"))
	left_col.add_child(btn_episodes)

	var btn_quick := _make_menu_nav_button("QUICK PLAY", "CASE #01: SHIFT TERAKHIR", false)
	btn_quick.pressed.connect(func(): episode_selected.emit(1))
	left_col.add_child(btn_quick)

	var btn_settings := _make_menu_nav_button("SETTINGS", "AUDIO, VHS & KONTROL", false)
	btn_settings.pressed.connect(func(): set_menu_page("settings"))
	left_col.add_child(btn_settings)

	var btn_about := _make_menu_nav_button("SURVEY ARCHIVE", "TENTANG KISAH NYATA", false)
	btn_about.pressed.connect(func(): set_menu_page("about"))
	left_col.add_child(btn_about)

	var btn_credits := _make_menu_nav_button("CREDITS", "WISNU SASTRA WIJAYA", false)
	btn_credits.pressed.connect(func(): set_menu_page("credits"))
	left_col.add_child(btn_credits)

	if OS.get_name() not in ["iOS", "Android", "Web"]:
		var btn_quit := _make_menu_nav_button("QUIT GAME", "KELUAR", false)
		btn_quit.pressed.connect(func(): get_tree().quit(0))
		left_col.add_child(btn_quit)

	# Bottom-Left Official Developer Credit Signature
	var dev_footer := Label.new()
	dev_footer.anchor_left = 0.0
	dev_footer.anchor_top = 1.0
	dev_footer.anchor_bottom = 1.0
	dev_footer.offset_left = sx + 18.0
	dev_footer.offset_top = -38.0
	dev_footer.offset_right = 680.0
	dev_footer.offset_bottom = -14.0
	_apply_font(dev_footer, _font_mono)
	dev_footer.add_theme_font_size_override("font_size", 11)
	dev_footer.add_theme_color_override("font_color", Color(0.62, 0.65, 0.70, 0.85))
	dev_footer.text = "A GAME BY WISNU SASTRA WIJAYA   •   © 2026 THREAD OF FEAR"
	_menu_home_view.add_child(dev_footer)

	# Bottom-Right Subtle Featured Anthology Card (leaves live 3D scenery wide open above it!)
	var info_card := PanelContainer.new()
	info_card.anchor_left = 1.0
	info_card.anchor_right = 1.0
	info_card.anchor_top = 1.0
	info_card.anchor_bottom = 1.0
	info_card.offset_left = -(360.0 + sx)
	info_card.offset_right = -(20.0 + sx)
	info_card.offset_top = -132.0
	info_card.offset_bottom = -20.0
	info_card.add_theme_stylebox_override("panel", _make_style(Color(0.04, 0.055, 0.075, 0.80), Color(0.32, 0.36, 0.42, 0.48), 6, 14))
	_menu_home_view.add_child(info_card)

	var ic_vb := VBoxContainer.new()
	ic_vb.add_theme_constant_override("separation", 5)
	info_card.add_child(ic_vb)

	var ic_head := Label.new()
	_apply_font(ic_head, _font_mono)
	ic_head.add_theme_font_size_override("font_size", 11)
	ic_head.add_theme_color_override("font_color", Color(0.86, 0.68, 0.36))
	ic_head.text = "ARCHIVE STATUS  •  3 VERIFIED CASES"
	ic_vb.add_child(ic_head)

	var ic_list := Label.new()
	_apply_font(ic_list, _font_body_bold)
	ic_list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ic_list.add_theme_font_size_override("font_size", 12)
	ic_list.add_theme_color_override("font_color", Color(0.86, 0.88, 0.90))
	ic_list.text = "01 Shift Terakhir • 02 Kamar 304 • 03 Menara 07"
	ic_vb.add_child(ic_list)

	var ic_tip := Label.new()
	_apply_font(ic_tip, _font_body)
	ic_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ic_tip.add_theme_font_size_override("font_size", 11)
	ic_tip.add_theme_color_override("font_color", Color(0.62, 0.68, 0.72))
	ic_tip.text = "Gunakan headset/earphone untuk audio 3D maksimal."
	ic_vb.add_child(ic_tip)

	# Build the 4 sub-pages (Episodes, Settings, Survey Archive, Credits)
	_build_menu_episodes_view(sx)
	_build_menu_settings_view()
	_build_menu_about_view()
	_build_menu_credits_view()
	set_menu_page("home")


func _make_subpage_backdrop() -> ColorRect:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.025, 0.032, 0.044, 0.88)
	bg.visible = false
	title_overlay.add_child(bg)
	return bg


func _build_menu_episodes_view(sx: float) -> void:
	_menu_episodes_view = _make_subpage_backdrop()

	var root_vb := VBoxContainer.new()
	root_vb.anchor_left = 0.0
	root_vb.anchor_right = 1.0
	root_vb.anchor_top = 0.0
	root_vb.anchor_bottom = 1.0
	root_vb.offset_left = sx + 22.0
	root_vb.offset_right = -(sx + 22.0)
	root_vb.offset_top = 26.0
	root_vb.offset_bottom = -24.0
	root_vb.add_theme_constant_override("separation", 18)
	_menu_episodes_view.add_child(root_vb)

	# Top Header Bar
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 16)
	root_vb.add_child(top_bar)

	var back_btn := _make_button("←  BACK", Color(0.09, 0.11, 0.15, 0.92), Color(0.36, 0.40, 0.46, 0.75), 14)
	_apply_font(back_btn, _font_mono)
	back_btn.custom_minimum_size = Vector2(118, 38)
	back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back_btn.pressed.connect(func(): set_menu_page("home"))
	top_bar.add_child(back_btn)

	var head_vb := VBoxContainer.new()
	head_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_vb.add_theme_constant_override("separation", 2)
	top_bar.add_child(head_vb)

	var h_title := Label.new()
	_apply_font(h_title, _font_display)
	h_title.add_theme_font_size_override("font_size", 26)
	h_title.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
	h_title.text = "SELECT CASE FILE  —  PLAY EPISODES"
	head_vb.add_child(h_title)

	var h_sub := Label.new()
	_apply_font(h_sub, _font_mono)
	h_sub.add_theme_font_size_override("font_size", 11)
	h_sub.add_theme_color_override("font_color", Color(0.68, 0.72, 0.76))
	h_sub.text = "BASED ON REAL SOCIAL MEDIA SURVEY SUBMISSIONS  •  MULTI-ENDING ANTHOLOGY"
	head_vb.add_child(h_sub)

	# 3-Column Cinematic Episode Cover Cards
	var cards_row := HBoxContainer.new()
	cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_row.add_theme_constant_override("separation", 18)
	root_vb.add_child(cards_row)

	var ep_defs := [
		{
			"ep": 1,
			"case": "CASE #01  •  16:30 WIB  •  5 BABAK",
			"title": "SHIFT TERAKHIR",
			"loc": "Rumah & Puni Mart 24 Jam",
			"desc": "Berangkat shift malam sendirian di minimarket pinggir jalan. Tepat pukul 01:00 WIB, pria berjaket gelap berdiri menatap dari balik kaca depan.",
			"cover": "res://assets/ui/cover_ep1.png",
			"accent": Color(0.84, 0.24, 0.24),
			"btn_bg": Color(0.46, 0.12, 0.13, 0.96),
		},
		{
			"ep": 2,
			"case": "CASE #02  •  18:10 WIB  •  5 BABAK",
			"title": "KAMAR 304",
			"loc": "Kost Melati Lantai 2",
			"desc": "Pulang bimbingan skripsi saat hampir semua penghuni kost mudik. Lampu lorong berkedip — dan selembar foto diselipkan di bawah pintu kamarmu.",
			"cover": "res://assets/ui/cover_ep2.png",
			"accent": Color(0.38, 0.66, 0.84),
			"btn_bg": Color(0.11, 0.24, 0.34, 0.96),
		},
		{
			"ep": 3,
			"case": "CASE #03  •  16:50 WIB  •  5 BABAK",
			"title": "MENARA PANTAU 07",
			"loc": "Cagar Hutan Gunung Rangga",
			"desc": "Bertugas sendiri di menara kayu tengah hutan. Tiga aturan tak tertulis: jangan bersiul malam, dan jangan pernah menengok ke api di Sektor Utara.",
			"cover": "res://assets/ui/cover_ep3.png",
			"accent": Color(0.44, 0.78, 0.48),
			"btn_bg": Color(0.13, 0.30, 0.16, 0.96),
		},
	]

	for ed in ep_defs:
		var ep_num: int = ed["ep"]
		var accent: Color = ed["accent"]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_style(Color(0.055, 0.072, 0.095, 0.96), Color(accent.r, accent.g, accent.b, 0.45), 8, 14))
		cards_row.add_child(card)

		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 10)
		card.add_child(cvb)

		var cover_frame := PanelContainer.new()
		cover_frame.custom_minimum_size = Vector2(0, 178)
		cover_frame.add_theme_stylebox_override("panel", _make_style(Color(0.02, 0.025, 0.03), Color(0.25, 0.28, 0.32, 0.6), 4, 0))
		cvb.add_child(cover_frame)

		var ctex := TextureRect.new()
		ctex.texture = load(ed["cover"]) as Texture2D
		ctex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ctex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		ctex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cover_frame.add_child(ctex)

		var case_lbl := Label.new()
		_apply_font(case_lbl, _font_mono)
		case_lbl.add_theme_font_size_override("font_size", 11)
		case_lbl.add_theme_color_override("font_color", accent)
		case_lbl.text = ed["case"]
		cvb.add_child(case_lbl)

		var title_lbl := Label.new()
		_apply_font(title_lbl, _font_display)
		title_lbl.add_theme_font_size_override("font_size", 24)
		title_lbl.add_theme_color_override("font_color", Color(0.96, 0.94, 0.89))
		title_lbl.text = ed["title"]
		cvb.add_child(title_lbl)

		var loc_lbl := Label.new()
		_apply_font(loc_lbl, _font_body_bold)
		loc_lbl.add_theme_font_size_override("font_size", 12)
		loc_lbl.add_theme_color_override("font_color", Color(0.72, 0.76, 0.80))
		loc_lbl.text = ed["loc"]
		cvb.add_child(loc_lbl)

		var desc_lbl := Label.new()
		_apply_font(desc_lbl, _font_body)
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 13)
		desc_lbl.add_theme_color_override("font_color", Color(0.78, 0.81, 0.84))
		desc_lbl.text = ed["desc"]
		cvb.add_child(desc_lbl)

		var play_btn := _make_button("PLAY EPISODE 0%d  →" % ep_num, ed["btn_bg"], accent, 15)
		_apply_font(play_btn, _font_display)
		play_btn.custom_minimum_size = Vector2(0, 42)
		play_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		play_btn.pressed.connect(func(): episode_selected.emit(ep_num))
		cvb.add_child(play_btn)

	# Bottom Footer Reminder
	var ep_foot := Label.new()
	_apply_font(ep_foot, _font_mono)
	ep_foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ep_foot.add_theme_font_size_override("font_size", 11)
	ep_foot.add_theme_color_override("font_color", Color(0.56, 0.60, 0.66))
	ep_foot.text = "CASE #04  —  COMING SOON FROM NEXT COMMUNITY SOCIAL MEDIA SURVEY  •  THREAD OF FEAR BY WISNU SASTRA WIJAYA"
	root_vb.add_child(ep_foot)


func _build_menu_settings_view() -> void:
	_menu_settings_view = _make_subpage_backdrop()

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -280
	card.offset_right = 280
	card.offset_top = -235
	card.offset_bottom = 235
	card.add_theme_stylebox_override("panel", _make_style(Color(0.055, 0.072, 0.095, 0.98), Color(0.36, 0.40, 0.46, 0.7), 10, 26))
	_menu_settings_view.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var hdr := Label.new()
	_apply_font(hdr, _font_display)
	hdr.add_theme_font_size_override("font_size", 26)
	hdr.add_theme_color_override("font_color", Color(0.96, 0.94, 0.89))
	hdr.text = "SETTINGS  —  PENGATURAN"
	vb.add_child(hdr)

	var sep := HSeparator.new()
	vb.add_child(sep)

	# Master Volume Slider
	var vol_row := HBoxContainer.new()
	vb.add_child(vol_row)
	var vol_lbl := Label.new()
	_apply_font(vol_lbl, _font_body_bold)
	vol_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_lbl.add_theme_font_size_override("font_size", 14)
	vol_lbl.text = "Master Audio Volume"
	vol_row.add_child(vol_lbl)
	var vol_val := Label.new()
	_apply_font(vol_val, _font_mono)
	vol_val.add_theme_font_size_override("font_size", 13)
	vol_val.add_theme_color_override("font_color", Color(0.86, 0.68, 0.36))
	vol_val.text = "%d%%" % int(round(_volume * 100.0))
	vol_row.add_child(vol_val)

	var vol_slider := HSlider.new()
	vol_slider.min_value = 0.0
	vol_slider.max_value = 1.0
	vol_slider.step = 0.05
	vol_slider.value = _volume
	vol_slider.value_changed.connect(func(v: float):
		_volume = v
		vol_val.text = "%d%%" % int(round(v * 100.0))
		settings_changed.emit(_volume, _sensitivity, _vhs_on, touch_enabled)
	)
	vb.add_child(vol_slider)

	# Camera Sensitivity Slider
	var sens_row := HBoxContainer.new()
	vb.add_child(sens_row)
	var sens_lbl := Label.new()
	_apply_font(sens_lbl, _font_body_bold)
	sens_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sens_lbl.add_theme_font_size_override("font_size", 14)
	sens_lbl.text = "Camera Look Sensitivity"
	sens_row.add_child(sens_lbl)
	var sens_val := Label.new()
	_apply_font(sens_val, _font_mono)
	sens_val.add_theme_font_size_override("font_size", 13)
	sens_val.add_theme_color_override("font_color", Color(0.86, 0.68, 0.36))
	sens_val.text = "%.1fx" % _sensitivity
	sens_row.add_child(sens_val)

	var sens_slider := HSlider.new()
	sens_slider.min_value = 0.4
	sens_slider.max_value = 2.2
	sens_slider.step = 0.1
	sens_slider.value = _sensitivity
	sens_slider.value_changed.connect(func(v: float):
		_sensitivity = v
		sens_val.text = "%.1fx" % v
		settings_changed.emit(_volume, _sensitivity, _vhs_on, touch_enabled)
	)
	vb.add_child(sens_slider)

	var vhs_chk := CheckButton.new()
	_apply_font(vhs_chk, _font_body)
	vhs_chk.text = "Efek Analog VHS Camcorder"
	vhs_chk.button_pressed = _vhs_on
	vhs_chk.toggled.connect(func(v: bool): _apply_vhs_toggle(v))
	_vhs_checks.append(vhs_chk)
	vb.add_child(vhs_chk)

	var touch_chk := CheckButton.new()
	_apply_font(touch_chk, _font_body)
	touch_chk.text = "Kontrol Sentuh (iOS / Layar Sentuh)"
	touch_chk.button_pressed = touch_enabled
	touch_chk.toggled.connect(func(v: bool): _apply_touch_toggle(v))
	_touch_checks.append(touch_chk)
	vb.add_child(touch_chk)

	var mic_chk := CheckButton.new()
	_apply_font(mic_chk, _font_body)
	mic_chk.text = "Deteksi Mikrofon Asli (PC Desktop)"
	mic_chk.button_pressed = false
	mic_chk.visible = OS.get_name() != "iOS"
	mic_chk.toggled.connect(func(v: bool): _apply_mic_toggle(v))
	_mic_checks.append(mic_chk)
	vb.add_child(mic_chk)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sp)

	var back_btn := _make_button("←  SIMPAN & KEMBALI", Color(0.42, 0.12, 0.13), Color(0.84, 0.28, 0.28), 15)
	_apply_font(back_btn, _font_display)
	back_btn.custom_minimum_size = Vector2(0, 42)
	back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back_btn.pressed.connect(func(): set_menu_page("home"))
	vb.add_child(back_btn)


func _build_menu_about_view() -> void:
	_menu_about_view = _make_subpage_backdrop()

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -330
	card.offset_right = 330
	card.offset_top = -230
	card.offset_bottom = 230
	card.add_theme_stylebox_override("panel", _make_style(Color(0.055, 0.072, 0.095, 0.98), Color(0.84, 0.24, 0.24, 0.55), 10, 28))
	_menu_about_view.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var badge := Label.new()
	_apply_font(badge, _font_mono)
	badge.add_theme_font_size_override("font_size", 11)
	badge.add_theme_color_override("font_color", Color(0.88, 0.28, 0.28))
	badge.text = "● SURVEY ARCHIVE  —  REAL STORIES PROJECT"
	vb.add_child(badge)

	var hdr := Label.new()
	_apply_font(hdr, _font_display)
	hdr.add_theme_font_size_override("font_size", 28)
	hdr.add_theme_color_override("font_color", Color(0.96, 0.94, 0.89))
	hdr.text = "DIADAPTASI DARI KISAH NYATA MEDIA SOSIAL"
	vb.add_child(hdr)

	var body := Label.new()
	_apply_font(body, _font_body)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 14)
	body.add_theme_color_override("font_color", Color(0.84, 0.86, 0.88))
	body.text = (
		"THREAD OF FEAR adalah seri game antologi horor psikologis yang menghidupkan kembali pengalaman nyata paling mencekam "
		+ "hasil survei dan kiriman cerita dari media sosial.\n\n"
		+ "Bukan tentang hantu klise — setiap episode menyoroti teror nyata yang bisa menimpa siapa saja: "
		+ "jaga shift malam sendirian, tinggal di kost sepi, hingga berjaga di menara hutan terpencil.\n\n"
		+ "Seluruh nama tokoh, identitas responden, dan alamat persis telah disamarkan demi privasi narasumber. "
		+ "Episode-episode baru akan terus ditambahkan berdasarkan hasil survei komunitas berikutnya."
	)
	vb.add_child(body)

	var sep := HSeparator.new()
	vb.add_child(sep)

	var ctrl := Label.new()
	_apply_font(ctrl, _font_mono)
	ctrl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ctrl.add_theme_font_size_override("font_size", 11)
	ctrl.add_theme_color_override("font_color", Color(0.68, 0.72, 0.76))
	ctrl.text = "DESKTOP: WASD Jalan • Mouse Lihat • E Interaksi • C Jongkok • TAB/P HP/Radio • SPASI Tahan Napas\niPHONE / TOUCH: Joystick Kiri + Geser Layar Kanan + Tombol Aksi"
	vb.add_child(ctrl)

	var back_btn := _make_button("←  KEMBALI KE MENU UTAMA", Color(0.10, 0.13, 0.18), Color(0.42, 0.48, 0.56), 15)
	_apply_font(back_btn, _font_display)
	back_btn.custom_minimum_size = Vector2(0, 42)
	back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back_btn.pressed.connect(func(): set_menu_page("home"))
	vb.add_child(back_btn)


func _build_menu_credits_view() -> void:
	_menu_credits_view = _make_subpage_backdrop()

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -310
	card.offset_right = 310
	card.offset_top = -238
	card.offset_bottom = 238
	card.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.065, 0.088, 0.98), Color(0.36, 0.40, 0.46, 0.65), 10, 28))
	_menu_credits_view.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	if _logo_tex != null:
		var lr := TextureRect.new()
		lr.texture = _logo_tex
		lr.custom_minimum_size = Vector2(300, 64)
		lr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		vb.add_child(lr)

	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 2)
	line.color = Color(0.85, 0.21, 0.21, 0.85)
	vb.add_child(line)

	var entries := [
		["CREATED, DIRECTED & DEVELOPED BY", "WISNU SASTRA WIJAYA"],
		["CONCEPT & SOCIAL MEDIA STORY CURATION", "Wisnu Sastra Wijaya"],
		["GAME DESIGN, 3D WORLDS & AUDIO DIRECTION", "Wisnu Sastra Wijaya"],
		["REAL STORY CONTRIBUTORS", "Responden Survei Media Sosial (Anonim)"],
		["ENGINE & PLATFORM", "Godot Engine 4.7.2  •  iOS & Desktop"],
	]
	for pair in entries:
		var role_l := Label.new()
		_apply_font(role_l, _font_mono)
		role_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		role_l.add_theme_font_size_override("font_size", 10)
		role_l.add_theme_color_override("font_color", Color(0.84, 0.34, 0.34))
		role_l.text = pair[0]
		vb.add_child(role_l)

		var name_l := Label.new()
		_apply_font(name_l, _font_display if pair[1] == "WISNU SASTRA WIJAYA" else _font_body_bold)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.add_theme_font_size_override("font_size", 24 if pair[1] == "WISNU SASTRA WIJAYA" else 14)
		name_l.add_theme_color_override("font_color", Color(0.96, 0.94, 0.89))
		name_l.text = pair[1]
		vb.add_child(name_l)

	var copy_l := Label.new()
	_apply_font(copy_l, _font_mono)
	copy_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	copy_l.add_theme_font_size_override("font_size", 11)
	copy_l.add_theme_color_override("font_color", Color(0.56, 0.60, 0.66))
	copy_l.text = "© 2026 Wisnu Sastra Wijaya. All Rights Reserved."
	vb.add_child(copy_l)

	var back_btn := _make_button("←  KEMBALI KE MENU UTAMA", Color(0.10, 0.13, 0.18), Color(0.42, 0.48, 0.56), 15)
	_apply_font(back_btn, _font_display)
	back_btn.custom_minimum_size = Vector2(0, 40)
	back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back_btn.pressed.connect(func(): set_menu_page("home"))
	vb.add_child(back_btn)


func _build_splash_screen() -> void:
	splash_overlay = ColorRect.new()
	splash_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	splash_overlay.color = Color(0.015, 0.018, 0.024, 1.0)
	splash_overlay.visible = false
	splash_overlay.gui_input.connect(func(ev: InputEvent):
		if not _splash_active:
			return
		if (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed) or (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed):
			skip_developer_splash()
	)
	add_child(splash_overlay)

	_splash_box = VBoxContainer.new()
	_splash_box.set_anchors_preset(Control.PRESET_CENTER)
	_splash_box.offset_left = -360
	_splash_box.offset_right = 360
	_splash_box.offset_top = -120
	_splash_box.offset_bottom = 120
	_splash_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_splash_box.add_theme_constant_override("separation", 12)
	_splash_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	splash_overlay.add_child(_splash_box)

	var pre := Label.new()
	_apply_font(pre, _font_mono)
	pre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pre.add_theme_font_size_override("font_size", 13)
	pre.add_theme_color_override("font_color", Color(0.86, 0.26, 0.26))
	pre.text = "●   A   G A M E   B Y"
	_splash_box.add_child(pre)

	var dev_name := Label.new()
	_apply_font(dev_name, _font_display)
	dev_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dev_name.add_theme_font_size_override("font_size", 46)
	dev_name.add_theme_color_override("font_color", Color(0.95, 0.93, 0.87))
	dev_name.text = "WISNU SASTRA WIJAYA"
	_splash_box.add_child(dev_name)

	var bar_wrap := CenterContainer.new()
	_splash_box.add_child(bar_wrap)
	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(220, 2)
	bar.color = Color(0.85, 0.21, 0.21, 0.90)
	bar_wrap.add_child(bar)

	var sub := Label.new()
	_apply_font(sub, _font_mono)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.68, 0.72, 0.76))
	sub.text = "TRUE HORROR ANTHOLOGY   •   COLLECTED FROM SOCIAL MEDIA SURVEYS"
	_splash_box.add_child(sub)


func show_developer_splash() -> void:
	if splash_overlay == null:
		return
	_splash_active = true
	_splash_t = 0.0
	splash_overlay.visible = true
	splash_overlay.modulate.a = 1.0
	_splash_box.modulate.a = 0.0
	_sync_hud_state()


func skip_developer_splash() -> void:
	_splash_active = false
	if splash_overlay != null:
		splash_overlay.visible = false
	_sync_hud_state()


func set_menu_page(page: String) -> void:
	if _menu_home_view != null:
		_menu_home_view.visible = (page == "home")
	if _menu_episodes_view != null:
		_menu_episodes_view.visible = (page == "episodes")
	if _menu_settings_view != null:
		_menu_settings_view.visible = (page == "settings")
	if _menu_about_view != null:
		_menu_about_view.visible = (page == "about")
	if _menu_credits_view != null:
		_menu_credits_view.visible = (page == "credits")


func _apply_vhs_toggle(v: bool) -> void:
	_vhs_on = v
	vhs_mat.set_shader_parameter("vhs_strength", 1.0 if v else 0.0)
	for chk in _vhs_checks:
		if chk != null and chk.button_pressed != v:
			chk.set_pressed_no_signal(v)
	settings_changed.emit(_volume, _sensitivity, _vhs_on, touch_enabled)


func _apply_touch_toggle(v: bool) -> void:
	touch_enabled = v
	btn_pause_top.visible = v
	_refresh_phone_badge()
	_sync_hud_state()
	for chk in _touch_checks:
		if chk != null and chk.button_pressed != v:
			chk.set_pressed_no_signal(v)
	settings_changed.emit(_volume, _sensitivity, _vhs_on, touch_enabled)


func _apply_mic_toggle(v: bool) -> void:
	for chk in _mic_checks:
		if chk != null and chk.button_pressed != v:
			chk.set_pressed_no_signal(v)
	mic_detection_toggled.emit(v)


func _build_intro_screen() -> void:
	intro_overlay = ColorRect.new()
	intro_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro_overlay.color = Color(0.015, 0.018, 0.022, 0.98)
	intro_overlay.visible = false
	# Tap or click ANYWHERE on the intro screen to continue (prevents stuck intro on iPhone!)
	intro_overlay.gui_input.connect(func(ev: InputEvent):
		if not intro_overlay.visible or _intro_lock_timer > 0.0:
			return
		if (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed) or (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed):
			intro_skipped.emit()
	)
	add_child(intro_overlay)

	intro_label = Label.new()
	intro_label.anchor_left = 0.12
	intro_label.anchor_right = 0.88
	intro_label.anchor_top = 0.14
	intro_label.anchor_bottom = 0.78
	intro_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	intro_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_label.add_theme_font_size_override("font_size", 20)
	intro_label.add_theme_color_override("font_color", Color(0.94, 0.92, 0.84))
	intro_overlay.add_child(intro_label)

	var skip := _make_button("Lanjut [TAP LAYAR / SPASI]", Color(0.16, 0.20, 0.22, 0.92), Color(0.55, 0.58, 0.52), 15)
	skip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	skip.offset_left = -145
	skip.offset_right = 145
	skip.offset_top = -78
	skip.offset_bottom = -28
	skip.pressed.connect(func():
		if _intro_lock_timer <= 0.0:
			intro_skipped.emit()
	)
	intro_overlay.add_child(skip)


func _build_loading_screen() -> void:
	loading_overlay = ColorRect.new()
	loading_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading_overlay.color = Color(0.012, 0.015, 0.020, 1.0)
	loading_overlay.visible = false
	add_child(loading_overlay)

	loading_label = Label.new()
	loading_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	loading_label.offset_left = -300
	loading_label.offset_right = 300
	loading_label.offset_top = -36
	loading_label.offset_bottom = 36
	loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	loading_label.add_theme_font_size_override("font_size", 22)
	loading_label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.82))
	loading_label.text = "● MEMUAT EPISODE..."
	loading_overlay.add_child(loading_label)


func _build_ending_screen() -> void:
	ending_overlay = ColorRect.new()
	ending_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ending_overlay.color = Color(0.015, 0.015, 0.02, 0.96)
	ending_overlay.visible = false
	add_child(ending_overlay)

	var box := VBoxContainer.new()
	box.anchor_left = 0.14
	box.anchor_right = 0.86
	box.anchor_top = 0.14
	box.anchor_bottom = 0.86
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	ending_overlay.add_child(box)

	ending_title = Label.new()
	ending_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ending_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ending_title.add_theme_font_size_override("font_size", 32)
	ending_title.add_theme_color_override("font_color", Color(0.96, 0.36, 0.34))
	box.add_child(ending_title)

	ending_body = Label.new()
	ending_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ending_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ending_body.add_theme_font_size_override("font_size", 16)
	ending_body.add_theme_color_override("font_color", Color(0.90, 0.88, 0.82))
	box.add_child(ending_body)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 14)
	box.add_child(hb)

	retry_btn = _make_button("Ulangi Checkpoint Babak 5", Color(0.45, 0.14, 0.14), Color(0.88, 0.38, 0.36), 15)
	retry_btn.pressed.connect(func(): retry_checkpoint_pressed.emit())
	hb.add_child(retry_btn)

	var menu_btn := _make_button("Kembali ke Menu Utama", Color(0.14, 0.18, 0.22), Color(0.42, 0.5, 0.58), 15)
	menu_btn.pressed.connect(func(): return_title_pressed.emit())
	hb.add_child(menu_btn)


func _build_pause_screen() -> void:
	pause_overlay = ColorRect.new()
	pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_overlay.color = Color(0.02, 0.025, 0.035, 0.86)
	pause_overlay.visible = false
	add_child(pause_overlay)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -220
	panel.offset_right = 220
	panel.offset_top = -175
	panel.offset_bottom = 175
	panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.10, 0.96), Color(0.35, 0.4, 0.42), 10, 20))
	pause_overlay.add_child(panel)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.text = "JEDA & PENGATURAN"
	vb.add_child(lbl)

	var vhs_chk := CheckButton.new()
	_apply_font(vhs_chk, _font_body)
	vhs_chk.text = "Efek Analog VHS Camcorder"
	vhs_chk.button_pressed = _vhs_on
	vhs_chk.toggled.connect(func(v: bool): _apply_vhs_toggle(v))
	_vhs_checks.append(vhs_chk)
	vb.add_child(vhs_chk)

	var touch_chk := CheckButton.new()
	_apply_font(touch_chk, _font_body)
	touch_chk.text = "Kontrol Sentuh (iOS / Layar)"
	touch_chk.button_pressed = touch_enabled
	touch_chk.toggled.connect(func(v: bool): _apply_touch_toggle(v))
	_touch_checks.append(touch_chk)
	vb.add_child(touch_chk)

	var mic_chk := CheckButton.new()
	_apply_font(mic_chk, _font_body)
	mic_chk.text = "Deteksi Mikrofon Asli (PC Desktop)"
	mic_chk.button_pressed = false
	mic_chk.visible = OS.get_name() != "iOS"
	mic_chk.toggled.connect(func(v: bool): _apply_mic_toggle(v))
	_mic_checks.append(mic_chk)
	vb.add_child(mic_chk)

	var resume := _make_button("Lanjutkan Main", Color(0.16, 0.34, 0.22), Color(0.4, 0.75, 0.5), 15)
	resume.pressed.connect(func(): pause_toggled.emit())
	vb.add_child(resume)

	var to_menu := _make_button("Kembali ke Menu Utama", Color(0.32, 0.12, 0.12), Color(0.7, 0.3, 0.3), 15)
	to_menu.pressed.connect(func(): return_title_pressed.emit())
	vb.add_child(to_menu)


func _sync_hud_state() -> void:
	# Single source of truth preventing ANY overlap between HUD, subtitles, touch buttons, and modals!
	var load_vis := loading_overlay != null and loading_overlay.visible
	var splash_vis := splash_overlay != null and splash_overlay.visible
	var fullscreen_overlay := title_overlay.visible or splash_vis or intro_overlay.visible or load_vis or ending_overlay.visible or cctv_open or peephole_open or doc_open
	var modal_open := fullscreen_overlay or pause_overlay.visible or phone_open or dialogue_open

	top_left_hud.visible = not fullscreen_overlay and not pause_overlay.visible
	top_right_hud.visible = not modal_open
	crosshair.visible = not modal_open
	prompt_label.visible = not modal_open
	subtitle_panel.visible = (not modal_open) and (subtitle_label.text != "")
	touch_root.visible = touch_enabled and not modal_open
	btn_pause_top.visible = touch_enabled and not modal_open
	if modal_open:
		_reset_touch_state()


func _reset_touch_state() -> void:
	_joy_touch_id = -1
	_look_touch_id = -1
	touch_move_vec = Vector2.ZERO
	touch_sprint = false
	touch_holding_breath = false
	_reset_joy_visual()


func _reset_joy_visual() -> void:
	if _joy_bg != null:
		var sx := _safe_x()
		var joy_left := sx + 56.0
		_joy_bg.offset_left = joy_left
		_joy_bg.offset_top = -214.0
		_joy_bg.offset_right = joy_left + 176.0
		_joy_bg.offset_bottom = -38.0
	if _joy_knob != null:
		_joy_knob.position = Vector2(51, 51)
	if _joy_bg_style != null:
		_joy_bg_style.border_color = Color(0.92, 0.94, 0.88, 0.42)


func set_phone_button_label(lbl: String) -> void:
	_phone_hint_name = lbl
	if _btn_phone != null:
		_btn_phone.text = lbl
	_refresh_phone_badge()


func trigger_camera_flash() -> void:
	_flash_color = Color(1.0, 0.99, 0.96)
	_flash_alpha = 0.96
	if _flash_rect != null:
		_flash_rect.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha)


func trigger_jumpscare(intensity := 0.95) -> void:
	_flash_color = Color(0.85, 0.06, 0.05)
	_flash_alpha = clampf(intensity * 0.78, 0.35, 0.85)
	trigger_glitch(1.0)
	if _flash_rect != null:
		_flash_rect.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha)


func set_driving_hud(active: bool, speed_kmh := 0.0, dist_m := 0.0) -> void:
	if _drive_panel == null:
		return
	_drive_panel.visible = active
	if active:
		var ctl := "Joystick Kiri: Gas & Belok" if touch_enabled else "W/S Gas-Rem • A/D Belok"
		_drive_label.text = "4x4 RANGER  |  %d km/j  |  Gerbang: %dm  (%s)" % [int(speed_kmh), int(dist_m), ctl]


func _is_point_on_touch_button(pt: Vector2) -> bool:
	for b in [_btn_int, _btn_crouch, _btn_phone, _btn_breath, btn_pause_top]:
		if b != null and b.visible and b.get_global_rect().grow(10.0).has_point(pt):
			return true
	return false


func _refresh_phone_badge() -> void:
	if _phone_unread:
		phone_badge.text = ("● PESAN BARU" if _phone_hint_name == "HP" else "● RADIO MASUK") if touch_enabled else ("● PESAN BARU [TAB / P]" if _phone_hint_name == "HP" else "● RADIO MASUK [TAB / P]")
		phone_badge.add_theme_color_override("font_color", Color(0.98, 0.42, 0.40))
	else:
		phone_badge.text = "" if touch_enabled else ("[TAB / P] " + _phone_hint_name)
		phone_badge.add_theme_color_override("font_color", Color(0.75, 0.86, 0.92, 0.85))


func _process(delta: float) -> void:
	if _intro_lock_timer > 0.0:
		_intro_lock_timer = maxf(0.0, _intro_lock_timer - delta)
	_glitch = maxf(0.0, _glitch - delta * 1.4)
	vhs_mat.set_shader_parameter("glitch_intensity", _glitch)
	vhs_mat.set_shader_parameter("danger_intensity", _danger)

	# Authentic camcorder blinking REC dot + Developer Splash animation + clean F2F auto-fade objective after 7.5s!
	_rec_blink_t += delta
	var rec_dot := "●" if fmod(_rec_blink_t, 1.3) < 0.72 else "○"
	if rec_label != null and rec_label.visible:
		rec_label.text = "%s REC  %s" % [rec_dot, _clock_raw]
	if _menu_rec_label != null and title_overlay.visible:
		_menu_rec_label.text = "%s REC  ARCHIVE v2.2   |   REAL STORIES FROM SOCIAL MEDIA SURVEYS" % rec_dot
	if _splash_active and splash_overlay != null:
		_splash_t += delta
		if _splash_t < 0.85:
			_splash_box.modulate.a = clampf(_splash_t / 0.85, 0.0, 1.0)
			splash_overlay.modulate.a = 1.0
		elif _splash_t < 2.85:
			_splash_box.modulate.a = 1.0
			splash_overlay.modulate.a = 1.0
		elif _splash_t < 3.65:
			var out_u := clampf((_splash_t - 2.85) / 0.80, 0.0, 1.0)
			_splash_box.modulate.a = 1.0 - out_u
			splash_overlay.modulate.a = 1.0 - out_u
		else:
			skip_developer_splash()
	if objective_label != null:
		if _obj_fade_timer > 0.0:
			_obj_fade_timer = maxf(0.0, _obj_fade_timer - delta)
			objective_label.modulate.a = lerpf(objective_label.modulate.a, 0.96, minf(1.0, delta * 8.0))
		else:
			objective_label.modulate.a = lerpf(objective_label.modulate.a, 0.28, minf(1.0, delta * 2.2))

	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 2.2)
		if _flash_rect != null:
			_flash_rect.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha)

	if _subtitle_timer > 0.0:
		if _subtitle_chars < float(_subtitle_full.length()):
			_subtitle_chars = minf(float(_subtitle_full.length()), _subtitle_chars + delta * 68.0)
			subtitle_label.text = _subtitle_full.substr(0, int(_subtitle_chars))
		_subtitle_timer -= delta
		if _subtitle_timer <= 0.0:
			_subtitle_full = ""
			subtitle_label.text = ""
			subtitle_panel.visible = false


func _input(event: InputEvent) -> void:
	# Multi-touch ergonomic floating joystick (left 44% of screen) & button-safe touch-look (right 56%)
	if touch_enabled and touch_root.visible and not phone_open and not dialogue_open and not cctv_open and not peephole_open and not doc_open:
		var vp := get_viewport().get_visible_rect().size
		if event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.pressed:
				if _is_point_on_touch_button(st.position):
					return
				if st.position.x < vp.x * 0.44 and _joy_touch_id == -1:
					_joy_touch_id = st.index
					# Clamp floating joystick anchor inside comfortable margins so dragging left never hits screen edge!
					var sx := _safe_x()
					var clamped := Vector2(
						clampf(st.position.x, sx + 96.0, vp.x * 0.40),
						clampf(st.position.y, vp.y * 0.42, vp.y - 98.0)
					)
					_joy_origin = clamped
					if _joy_bg != null:
						_joy_bg.offset_left = clamped.x - 88.0
						_joy_bg.offset_right = clamped.x + 88.0
						_joy_bg.offset_top = clamped.y - vp.y - 88.0
						_joy_bg.offset_bottom = clamped.y - vp.y + 88.0
					_joy_knob.position = Vector2(51, 51)
				elif st.position.x >= vp.x * 0.44 and _look_touch_id == -1:
					_look_touch_id = st.index
					_look_last = st.position
			else:
				if st.index == _joy_touch_id:
					_joy_touch_id = -1
					touch_move_vec = Vector2.ZERO
					touch_sprint = false
					_reset_joy_visual()
				elif st.index == _look_touch_id:
					_look_touch_id = -1
		elif event is InputEventScreenDrag:
			var sd := event as InputEventScreenDrag
			if sd.index == _joy_touch_id:
				var raw_v: Vector2 = (sd.position - _joy_origin) / 64.0
				var mag := raw_v.length()
				if mag < 0.10:
					touch_move_vec = Vector2.ZERO
					touch_sprint = false
					_joy_knob.position = Vector2(51, 51)
					_joy_bg_style.border_color = Color(0.92, 0.94, 0.88, 0.42)
				else:
					var clamped_v := raw_v / maxf(1.0, mag)
					var scaled_mag := clampf((mag - 0.10) / 0.90, 0.0, 1.0)
					touch_move_vec = clamped_v.normalized() * scaled_mag
					# Pushing joystick to the outer rim automatically engages smooth sprint!
					touch_sprint = mag >= 0.86 and clamped_v.y < -0.25
					_joy_knob.position = Vector2(51, 51) + clamped_v * 52.0
					_joy_bg_style.border_color = Color(0.98, 0.78, 0.36, 0.88) if touch_sprint else Color(0.92, 0.94, 0.88, 0.62)
			elif sd.index == _look_touch_id:
				touch_look_delta += (sd.position - _look_last) * 1.45
				_look_last = sd.position

	# Keyboard shortcuts for phone replies / dialogue choices / intro & splash skip / menu back
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode
		if _splash_active and (kc == KEY_SPACE or kc == KEY_ENTER or kc == KEY_ESCAPE):
			skip_developer_splash()
			return
		if title_overlay.visible and kc == KEY_ESCAPE:
			set_menu_page("home")
			return
		if intro_overlay.visible and (kc == KEY_SPACE or kc == KEY_ENTER):
			intro_skipped.emit()
			return
		if cctv_open and (kc == KEY_E or kc == KEY_ESCAPE):
			cctv_closed.emit()
			return
		if peephole_open and (kc == KEY_E or kc == KEY_ESCAPE):
			peephole_closed.emit()
			return
		if doc_open and (kc == KEY_E or kc == KEY_ESCAPE or kc == KEY_SPACE):
			document_closed.emit()
			return
		if dialogue_open:
			if kc == KEY_1:
				dialogue_chosen.emit(0)
			elif kc == KEY_2:
				dialogue_chosen.emit(1)
			return
		if phone_open and not _active_replies.is_empty():
			if kc == KEY_1:
				phone_reply_chosen.emit(0)
			elif kc == KEY_2 and _active_replies.size() > 1:
				phone_reply_chosen.emit(1)


func consume_touch_look() -> Vector2:
	var out := touch_look_delta
	touch_look_delta = Vector2.ZERO
	return out


func trigger_glitch(amount := 0.85) -> void:
	_glitch = maxf(_glitch, amount)


func set_danger(level: float) -> void:
	_danger = clampf(level, 0.0, 1.0)


func show_title(visible_flag: bool) -> void:
	title_overlay.visible = visible_flag
	if visible_flag:
		set_menu_page("home")
		intro_overlay.visible = false
		ending_overlay.visible = false
		pause_overlay.visible = false
		phone_panel.visible = false
		dialogue_panel.visible = false
		cctv_overlay.visible = false
		peephole_overlay.visible = false
		doc_overlay.visible = false
		peek_overlay.visible = false
		breath_panel.visible = false
		phone_open = false
		dialogue_open = false
		cctv_open = false
		peephole_open = false
		doc_open = false
	_sync_hud_state()


func show_intro(text: String) -> void:
	intro_overlay.visible = true
	intro_label.text = text
	_intro_lock_timer = 0.35
	_sync_hud_state()


func hide_intro() -> void:
	intro_overlay.visible = false
	_sync_hud_state()


func show_loading(text := "● MEMUAT EPISODE...") -> void:
	if loading_overlay != null:
		loading_label.text = text
		loading_overlay.visible = true
	title_overlay.visible = false
	intro_overlay.visible = false
	_sync_hud_state()


func hide_loading() -> void:
	if loading_overlay != null:
		loading_overlay.visible = false
	_sync_hud_state()


func show_ending(title: String, body: String, show_retry: bool, is_good: bool) -> void:
	ending_overlay.visible = true
	ending_title.text = title
	ending_title.add_theme_color_override("font_color", Color(0.62, 0.92, 0.72) if is_good else Color(0.95, 0.30, 0.28))
	ending_body.text = body
	retry_btn.visible = show_retry
	_sync_hud_state()


func hide_ending() -> void:
	ending_overlay.visible = false
	_sync_hud_state()


func set_pause_visible(show: bool) -> void:
	pause_overlay.visible = show
	_sync_hud_state()


func set_clock(clock_text: String) -> void:
	_clock_raw = clock_text
	rec_label.text = "● REC  " + clock_text


func set_objective(text: String) -> void:
	var new_txt := ("▸ " + text) if text != "" else ""
	if objective_label.text != new_txt and new_txt != "":
		_obj_fade_timer = 7.5
		objective_label.modulate.a = 0.96
	objective_label.text = new_txt


func show_subtitle(text: String, duration := 4.4) -> void:
	_subtitle_full = text
	# Instant reveal for static preview captures (>= 8.5s), smooth F2F typewriter in live play!
	if duration >= 8.5 or text == "":
		_subtitle_chars = float(text.length())
		subtitle_label.text = text
	else:
		_subtitle_chars = 0.0
		subtitle_label.text = ""
	_subtitle_timer = duration
	var modal_open := title_overlay.visible or intro_overlay.visible or ending_overlay.visible or cctv_open or peephole_open or doc_open or pause_overlay.visible or phone_open or dialogue_open
	subtitle_panel.visible = (not modal_open) and (text != "")


func set_prompt(text: String) -> void:
	prompt_label.text = text
	if text != "":
		crosshair.offset_left = -4
		crosshair.offset_top = -4
		crosshair.offset_right = 4
		crosshair.offset_bottom = 4
		crosshair.add_theme_stylebox_override("panel", _crosshair_hover_style)
	else:
		crosshair.offset_left = -2
		crosshair.offset_top = -2
		crosshair.offset_right = 2
		crosshair.offset_bottom = 2
		crosshair.add_theme_stylebox_override("panel", _crosshair_idle_style)


func set_hiding_ui(hiding: bool, danger_near: bool, stamina: float, mic_active := false, mic_level := 0.0) -> void:
	peek_overlay.visible = hiding
	breath_panel.visible = hiding and danger_near and not phone_open and not pause_overlay.visible
	_btn_breath.visible = hiding and touch_enabled and touch_root.visible
	breath_bar.value = clampf(stamina * 100.0, 0.0, 100.0)
	if mic_active:
		if mic_level > 0.34:
			breath_label.text = "[MIKROFON TERDETEKSI!] DIAM — SUARAMU TERDENGAR!"
			breath_label.add_theme_color_override("font_color", Color(1.0, 0.36, 0.32))
		else:
			breath_label.text = "[MIC AKTIF + TAHAN NAPAS] JANGAN BERSUARA"
			breath_label.add_theme_color_override("font_color", Color(0.96, 0.84, 0.68))
	else:
		breath_label.text = "[TAHAN NAPAS] JANGAN BERSUARA"
		breath_label.add_theme_color_override("font_color", Color(0.96, 0.78, 0.76))


func set_phone_unread(unread: bool, contact_name := "Rian") -> void:
	_phone_unread = unread
	phone_title.text = contact_name
	_refresh_phone_badge()


func set_phone_open(open: bool) -> void:
	phone_open = open
	phone_panel.visible = open
	_sync_hud_state()


func render_phone(messages: Array, replies: Array) -> void:
	_active_replies = replies
	for c in phone_messages_box.get_children():
		c.queue_free()
	for m in messages:
		var p := PanelContainer.new()
		var is_me: bool = m["sender"] == "me"
		p.add_theme_stylebox_override("panel", _make_style(
			Color(0.14, 0.34, 0.28, 0.92) if is_me else Color(0.13, 0.16, 0.20, 0.92),
			Color(0.28, 0.52, 0.42, 0.5) if is_me else Color(0.26, 0.32, 0.38, 0.5),
			10, 8
		))
		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color(0.95, 0.96, 0.95))
		lbl.text = m["text"]
		p.add_child(lbl)
		phone_messages_box.add_child(p)

	for c in phone_replies_box.get_children():
		c.queue_free()
	for i in range(replies.size()):
		var r_text: String = replies[i]
		var idx := i
		var btn := _make_button("[%d] %s" % [i + 1, r_text], Color(0.12, 0.24, 0.32), Color(0.35, 0.58, 0.72), 13)
		btn.pressed.connect(func(): phone_reply_chosen.emit(idx))
		phone_replies_box.add_child(btn)
	call_deferred("_scroll_phone_bottom")


func _scroll_phone_bottom() -> void:
	if phone_scroll != null:
		phone_scroll.scroll_vertical = int(phone_scroll.get_v_scroll_bar().max_value)


func show_dialogue(speaker: String, text: String, options: Array) -> void:
	dialogue_open = true
	dialogue_panel.visible = true
	dialogue_speaker.text = speaker
	dialogue_text.text = text
	for c in dialogue_buttons_box.get_children():
		c.queue_free()
	for i in range(options.size()):
		var idx := i
		var btn := _make_button("[%d] %s" % [i + 1, options[i]], Color(0.12, 0.16, 0.20), Color(0.45, 0.48, 0.42), 14)
		btn.pressed.connect(func(): dialogue_chosen.emit(idx))
		dialogue_buttons_box.add_child(btn)
	_sync_hud_state()


func hide_dialogue() -> void:
	dialogue_open = false
	dialogue_panel.visible = false
	_sync_hud_state()


func bind_cctv_textures(textures: Array) -> void:
	for i in range(mini(textures.size(), cctv_textures.size())):
		cctv_textures[i].texture = textures[i]


func set_cctv_open(open: bool, cam4_dead: bool) -> void:
	cctv_open = open
	cctv_overlay.visible = open
	cctv_cam4_static.visible = cam4_dead
	_sync_hud_state()


func set_peephole_open(open: bool, tex: Texture2D = null, caption := "") -> void:
	peephole_open = open
	peephole_overlay.visible = open
	if tex != null:
		peephole_tex.texture = tex
	peephole_caption.text = caption
	_sync_hud_state()


func show_document(title: String, body: String) -> void:
	doc_open = true
	doc_overlay.visible = true
	doc_title.text = title
	doc_body.text = body
	_sync_hud_state()


func hide_document() -> void:
	doc_open = false
	doc_overlay.visible = false
	_sync_hud_state()
