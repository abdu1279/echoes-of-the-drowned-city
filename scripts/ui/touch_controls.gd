extends Control
class_name TouchControls

signal look_dragged(delta: Vector2)
signal interact_pressed()
signal flashlight_pressed()
signal crouch_toggled()
signal sprint_changed(active: bool)

var move_vector: Vector2 = Vector2.ZERO
var is_sprinting: bool = false

var _joy_touch_id: int = -1
var _look_touch_id: int = -1
var _joy_center: Vector2 = Vector2(150, 540)
var _joy_knob_pos: Vector2 = Vector2(150, 540)
var _joy_radius: float = 82.0

var _interact_btn: Button
var _flashlight_btn: Button
var _crouch_btn: Button
var _sprint_btn: Button
var _controls_enabled: bool = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_buttons()
	ThemeHelper.apply_rtl(self)
	ThemeHelper.make_fullscreen_root(self)
	GameState.interaction_prompt_changed.connect(_on_prompt_changed)
	GameState.hiding_changed.connect(_on_hiding_changed)
	get_viewport().size_changed.connect(_layout_controls)
	call_deferred("_layout_controls")


func _build_buttons() -> void:
	# Primary Context Interact / Hide / Examine Button (Right-Center-Bottom, glowing amber-gold)
	_interact_btn = _make_action_btn("تفاعل", Vector2(178, 66), Color(0.24, 0.19, 0.08, 0.92), ThemeHelper.COL_ACCENT_GOLD)
	_interact_btn.visible = false
	_interact_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		interact_pressed.emit()
	)
	add_child(_interact_btn)

	# Flashlight toggle
	_flashlight_btn = _make_action_btn("المصباح: تشغيل", Vector2(146, 56), Color(0.08, 0.16, 0.21, 0.86), ThemeHelper.COL_ACCENT_TEAL)
	_flashlight_btn.pressed.connect(func():
		flashlight_pressed.emit()
		_refresh_button_states()
	)
	add_child(_flashlight_btn)

	# Crouch / Stealth toggle
	_crouch_btn = _make_action_btn("تسلّل", Vector2(118, 56), Color(0.07, 0.11, 0.15, 0.86), ThemeHelper.COL_BORDER_SUBTLE)
	_crouch_btn.pressed.connect(func():
		crouch_toggled.emit()
		_refresh_button_states()
	)
	add_child(_crouch_btn)

	# Sprint hold/toggle button
	_sprint_btn = _make_action_btn("ركض", Vector2(118, 56), Color(0.14, 0.11, 0.08, 0.86), ThemeHelper.COL_BORDER_GOLD)
	_sprint_btn.button_down.connect(func():
		is_sprinting = true
		sprint_changed.emit(true)
	)
	_sprint_btn.button_up.connect(func():
		is_sprinting = false
		sprint_changed.emit(false)
	)
	add_child(_sprint_btn)


func _make_action_btn(txt: String, min_sz: Vector2, bg: Color, border: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = min_sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_stylebox_override("normal", ThemeHelper.make_button_style(bg, border, 28))
	b.add_theme_stylebox_override("hover", ThemeHelper.make_button_style(bg.lightened(0.14), border, 28))
	b.add_theme_stylebox_override("pressed", ThemeHelper.make_button_style(bg.lightened(0.28), Color.WHITE, 28))
	return b


func _layout_controls() -> void:
	var vp := get_viewport_rect().size
	_joy_center = Vector2(138.0, vp.y - 142.0)
	if _joy_touch_id == -1:
		_joy_knob_pos = _joy_center

	# Position mobile thumb cluster cleanly on bottom-right with wide clearance from centered subtitles
	_sprint_btn.position = Vector2(vp.x - 134.0, vp.y - 84.0)
	_crouch_btn.position = Vector2(vp.x - 262.0, vp.y - 84.0)
	_flashlight_btn.position = Vector2(vp.x - 166.0, vp.y - 154.0)
	_interact_btn.position = Vector2(vp.x - 200.0, vp.y - 234.0)
	queue_redraw()


func set_controls_enabled(enabled: bool) -> void:
	_controls_enabled = enabled
	visible = enabled
	if not enabled:
		_joy_touch_id = -1
		_look_touch_id = -1
		move_vector = Vector2.ZERO
		is_sprinting = false
		_joy_knob_pos = _joy_center
		queue_redraw()


func _refresh_button_states() -> void:
	_flashlight_btn.text = "المصباح: تشغيل" if GameState.flashlight_on else "المصباح: إيقاف"
	_crouch_btn.text = "وقوف" if GameState.is_crouching else "تسلّل"
	var hiding := GameState.is_hiding
	_sprint_btn.visible = not hiding
	_crouch_btn.visible = not hiding
	_flashlight_btn.visible = not hiding


func _on_hiding_changed(_h: bool) -> void:
	_refresh_button_states()
	if GameState.is_hiding:
		move_vector = Vector2.ZERO
		is_sprinting = false
		_joy_touch_id = -1
		_joy_knob_pos = _joy_center
		queue_redraw()


func _on_prompt_changed(is_vis: bool, label: String, _action_type: String) -> void:
	_interact_btn.visible = is_vis and _controls_enabled
	if is_vis:
		_interact_btn.text = label
		_layout_controls()


func _is_point_on_button(pt: Vector2) -> bool:
	for b in [_interact_btn, _flashlight_btn, _crouch_btn, _sprint_btn]:
		if b and b.visible and b.get_global_rect().grow(8.0).has_point(pt):
			return true
	return false


func _input(event: InputEvent) -> void:
	if not _controls_enabled or GameState.is_modal_open or GameState.is_cutscene or GameState.is_dead:
		return

	var vp := get_viewport_rect().size
	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position
		if event.pressed:
			# Ignore top HUD strip & button regions
			if pos.y < 105.0 or _is_point_on_button(pos):
				return
			if pos.x < vp.x * 0.44 and _joy_touch_id == -1 and not GameState.is_hiding:
				_joy_touch_id = event.index
				_joy_center = Vector2(clampf(pos.x, 96.0, vp.x * 0.36), clampf(pos.y, vp.y * 0.48, vp.y - 96.0))
				_joy_knob_pos = _joy_center
				move_vector = Vector2.ZERO
				queue_redraw()
			elif pos.x >= vp.x * 0.44 and _look_touch_id == -1:
				_look_touch_id = event.index
		else:
			if event.index == _joy_touch_id:
				_joy_touch_id = -1
				move_vector = Vector2.ZERO
				_joy_center = Vector2(138.0, vp.y - 142.0)
				_joy_knob_pos = _joy_center
				queue_redraw()
			elif event.index == _look_touch_id:
				_look_touch_id = -1

	elif event is InputEventScreenDrag:
		if event.index == _joy_touch_id:
			var delta_v: Vector2 = event.position - _joy_center
			var clamped: Vector2 = delta_v.limit_length(_joy_radius)
			_joy_knob_pos = _joy_center + clamped
			move_vector = clamped / _joy_radius
			queue_redraw()
		elif event.index == _look_touch_id:
			look_dragged.emit(event.relative)


func _draw() -> void:
	if not _controls_enabled or GameState.is_hiding or GameState.is_cutscene or GameState.is_modal_open:
		return
	# Subtle premium translucent virtual thumbstick ring
	var ring_col := Color(0.76, 0.65, 0.44, 0.34 if _joy_touch_id == -1 else 0.72)
	var fill_col := Color(0.04, 0.08, 0.11, 0.34 if _joy_touch_id == -1 else 0.56)
	draw_circle(_joy_center, _joy_radius, fill_col)
	draw_arc(_joy_center, _joy_radius, 0.0, TAU, 48, ring_col, 2.5, true)
	draw_arc(_joy_center, _joy_radius * 0.45, 0.0, TAU, 32, Color(0.45, 0.65, 0.72, 0.22), 1.5, true)
	var knob_col := Color(0.88, 0.75, 0.48, 0.58 if _joy_touch_id == -1 else 0.92)
	draw_circle(_joy_knob_pos, 32.0, knob_col)
	draw_arc(_joy_knob_pos, 32.0, 0.0, TAU, 32, Color(1.0, 0.95, 0.85, 0.7), 2.0, true)
