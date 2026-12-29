extends Control
class_name TouchControls

signal look_dragged(delta: Vector2)
signal interact_pressed()
signal hide_pressed()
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
var _hide_btn: Button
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
	GameState.hide_prompt_changed.connect(_on_hide_prompt_changed)
	GameState.hiding_changed.connect(_on_hiding_changed)
	GameState.battery_changed.connect(func(_v): _refresh_button_states())
	get_viewport().size_changed.connect(_layout_controls)
	call_deferred("_layout_controls")


func _build_buttons() -> void:
	# Primary Contextual Interact Button ("اضغط للتفاعل") — glowing cyan/ocean
	_interact_btn = _make_action_btn("اضغط للتفاعل", Vector2(215, 64), Color(0.071, 0.231, 0.353, 0.90), ThemeHelper.COL_PUZZLE_CYAN)
	_interact_btn.visible = false
	_interact_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		interact_pressed.emit()
	)
	add_child(_interact_btn)

	# Dedicated Hide Button ("اختبئ") — appears cleanly whenever near a hiding location!
	_hide_btn = _make_action_btn("اختبئ", Vector2(180, 64), Color(0.055, 0.20, 0.20, 0.92), ThemeHelper.COL_SAFE_ROOM)
	_hide_btn.visible = false
	_hide_btn.pressed.connect(func():
		AudioManager.play_ui_click()
		hide_pressed.emit()
	)
	add_child(_hide_btn)

	# Flashlight Toggle Button (warm-white border highlight when ON)
	_flashlight_btn = _make_action_btn("المصباح: تشغيل", Vector2(160, 56), Color(0.043, 0.114, 0.200, 0.84), ThemeHelper.COL_WARM_WHITE)
	_flashlight_btn.pressed.connect(func():
		flashlight_pressed.emit()
		_refresh_button_states()
	)
	add_child(_flashlight_btn)

	# Crouch / Stealth Toggle
	_crouch_btn = _make_action_btn("تسلّل", Vector2(118, 56), Color(0.043, 0.114, 0.200, 0.82), ThemeHelper.COL_CYAN_MUTED)
	_crouch_btn.pressed.connect(func():
		crouch_toggled.emit()
		_refresh_button_states()
	)
	add_child(_crouch_btn)

	# Sprint Hold Button (warning orange / danger red accent)
	_sprint_btn = _make_action_btn("ركض", Vector2(126, 56), Color(0.22, 0.08, 0.07, 0.86), ThemeHelper.COL_WARN_ORANGE)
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
	b.add_theme_stylebox_override("normal", ThemeHelper.make_button_style(bg, border, 28, 2))
	b.add_theme_stylebox_override("hover", ThemeHelper.make_button_style(bg.lightened(0.14), border, 28, 2))
	b.add_theme_stylebox_override("pressed", ThemeHelper.make_button_style(bg.lightened(0.28), ThemeHelper.COL_ENDING_LIGHT, 28, 2))
	return b


func _layout_controls() -> void:
	var vp := get_viewport_rect().size
	# Safe edge inset for notched & curved Android phones across 16:9 and 20:9 aspect ratios!
	var safe_x := clampf(vp.x * 0.028, 24.0, 56.0)
	var safe_y := clampf(vp.y * 0.040, 24.0, 42.0)

	_joy_center = Vector2(safe_x + 116.0, vp.y - safe_y - 110.0)
	if _joy_touch_id == -1:
		_joy_knob_pos = _joy_center

	# Bottom-Right ergonomic thumb cluster
	var right_edge := vp.x - safe_x
	var bot_edge := vp.y - safe_y

	_sprint_btn.size = _sprint_btn.get_combined_minimum_size()
	_crouch_btn.size = _crouch_btn.get_combined_minimum_size()
	_flashlight_btn.size = _flashlight_btn.get_combined_minimum_size()
	_interact_btn.size = _interact_btn.get_combined_minimum_size()
	_hide_btn.size = _hide_btn.get_combined_minimum_size()

	_sprint_btn.position = Vector2(right_edge - _sprint_btn.size.x, bot_edge - _sprint_btn.size.y)
	_crouch_btn.position = Vector2(_sprint_btn.position.x - _crouch_btn.size.x - 14.0, bot_edge - _crouch_btn.size.y)
	_flashlight_btn.position = Vector2(right_edge - _flashlight_btn.size.x, _sprint_btn.position.y - _flashlight_btn.size.y - 14.0)

	# Place Hide & Interact cleanly stacked above the right thumb cluster with zero overlap
	var action_y := _flashlight_btn.position.y - 76.0
	_interact_btn.position = Vector2(right_edge - _interact_btn.size.x, action_y)
	if _interact_btn.visible:
		_hide_btn.position = Vector2(right_edge - _hide_btn.size.x, action_y - 74.0)
	else:
		_hide_btn.position = Vector2(right_edge - _hide_btn.size.x, action_y)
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
	if GameState.battery <= 0.5:
		_flashlight_btn.text = "المصباح: فارغ"
	else:
		_flashlight_btn.text = "المصباح: تشغيل" if GameState.flashlight_on else "المصباح: إيقاف"
	_crouch_btn.text = "وقوف" if GameState.is_crouching else "تسلّل"
	var hiding := GameState.is_hiding
	_sprint_btn.visible = not hiding
	_crouch_btn.visible = not hiding
	_flashlight_btn.visible = true  # Player can still toggle flashlight carefully (affects visibility while hiding!)


func _on_hiding_changed(_h: bool, _shelter: String) -> void:
	_refresh_button_states()
	if GameState.is_hiding:
		move_vector = Vector2.ZERO
		is_sprinting = false
		_joy_touch_id = -1
		_joy_knob_pos = _joy_center
		queue_redraw()
	_layout_controls()


func _on_prompt_changed(is_vis: bool, label: String, _action_type: String) -> void:
	_interact_btn.visible = is_vis and _controls_enabled
	if is_vis:
		_interact_btn.text = label
	_layout_controls()


func _on_hide_prompt_changed(is_vis: bool, label: String) -> void:
	_hide_btn.visible = is_vis and _controls_enabled
	if is_vis:
		_hide_btn.text = label
	_layout_controls()


func _is_point_on_button(pt: Vector2) -> bool:
	for b in [_interact_btn, _hide_btn, _flashlight_btn, _crouch_btn, _sprint_btn]:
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
			if pos.y < 112.0 or _is_point_on_button(pos):
				return
			if pos.x < vp.x * 0.44 and _joy_touch_id == -1 and not GameState.is_hiding:
				_joy_touch_id = event.index
				_joy_center = Vector2(clampf(pos.x, 104.0, vp.x * 0.36), clampf(pos.y, vp.y * 0.46, vp.y - 104.0))
				_joy_knob_pos = _joy_center
				move_vector = Vector2.ZERO
				queue_redraw()
			elif pos.x >= vp.x * 0.44 and _look_touch_id == -1:
				_look_touch_id = event.index
		else:
			if event.index == _joy_touch_id:
				_joy_touch_id = -1
				move_vector = Vector2.ZERO
				_layout_controls()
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
	var ring_col := Color(0.212, 0.843, 0.831, 0.38 if _joy_touch_id == -1 else 0.82)  # #36D7D4
	var fill_col := Color(0.027, 0.078, 0.149, 0.38 if _joy_touch_id == -1 else 0.62)  # #071426
	draw_circle(_joy_center, _joy_radius, fill_col)
	draw_arc(_joy_center, _joy_radius, 0.0, TAU, 48, ring_col, 2.6, true)
	draw_arc(_joy_center, _joy_radius * 0.48, 0.0, TAU, 32, Color(0.298, 0.612, 0.710, 0.25), 1.5, true)
	var knob_col := Color(0.298, 0.612, 0.710, 0.62 if _joy_touch_id == -1 else 0.94)
	draw_circle(_joy_knob_pos, 32.0, knob_col)
	draw_arc(_joy_knob_pos, 32.0, 0.0, TAU, 32, Color(0.85, 0.95, 1.0, 0.78), 2.0, true)
