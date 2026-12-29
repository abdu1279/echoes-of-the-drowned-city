extends Area3D
class_name Interactable

@export var interact_id: String = ""
@export var interact_type: String = "clue"  # clue, battery, save_station, gen_switch, hiding_spot, lighthouse_radio
@export var prompt_label: String = "اضغط للتفاعل"
@export var interact_radius: float = 2.7

var is_used: bool = false
var switch_color: String = ""          # "cyan", "orange", "red" for gen_switch
var shelter_name: String = ""          # Arabic shelter display name for hiding_spot
var indicator_mesh: MeshInstance3D = null
var indicator_mat: StandardMaterial3D = null
var visual_root: Node3D = null         # Optional mesh hidden upon battery pickup or animated on switch flip
var lever_pivot: Node3D = null         # Animated lever for generator switches
var hide_camera_pos: Vector3 = Vector3.ZERO
var hide_camera_yaw: float = 0.0
var hide_exit_pos: Vector3 = Vector3.ZERO

var _pulse_t: float = 0.0


func _ready() -> void:
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	monitorable = true
	add_to_group("interactables")


func _process(delta: float) -> void:
	_pulse_t += delta
	var col := ThemeHelper.COL_WARM_WHITE
	var energy := 1.4

	match interact_type:
		"clue":
			var found := GameState.has_clue(interact_id)
			col = ThemeHelper.COL_PUZZLE_CYAN if interact_id == "torn_map" else ThemeHelper.COL_WARM_WHITE
			energy = 0.55 if found else (1.8 + 0.9 * sin(_pulse_t * 3.0))
		"battery":
			if is_used or (interact_id in GameState.collected_batteries):
				visible = false
				return
			col = ThemeHelper.COL_PUZZLE_CYAN
			energy = 2.0 + 1.0 * sin(_pulse_t * 4.0)
			if visual_root:
				visual_root.rotation.y += delta * 1.1
		"save_station":
			col = ThemeHelper.COL_SAFE_ROOM
			energy = 1.6 + 0.7 * sin(_pulse_t * 2.4)
		"gen_switch":
			var pressed := (switch_color in GameState.generator_pressed) or GameState.generator_solved
			col = _get_switch_rgb()
			energy = 3.8 if pressed else (1.4 + 1.2 * absf(sin(_pulse_t * 3.6)))
			if lever_pivot:
				var target_x := -0.62 if pressed else 0.52
				lever_pivot.rotation.x = lerpf(lever_pivot.rotation.x, target_x, clampf(delta * 9.0, 0.0, 1.0))
		"hiding_spot":
			col = ThemeHelper.COL_SAFE_ROOM if GameState.chase_active else ThemeHelper.COL_CYAN_MUTED
			energy = (2.2 + 1.1 * sin(_pulse_t * 4.8)) if GameState.chase_active else (0.9 + 0.4 * sin(_pulse_t * 2.0))
		"lighthouse_radio":
			col = ThemeHelper.COL_PUZZLE_CYAN
			energy = 2.6 + 1.2 * sin(_pulse_t * 4.2)

	if indicator_mat:
		indicator_mat.albedo_color = col
		indicator_mat.emission = col
		indicator_mat.emission_energy_multiplier = energy


func _get_switch_rgb() -> Color:
	match switch_color:
		"cyan":
			return ThemeHelper.COL_PUZZLE_CYAN
		"orange":
			return ThemeHelper.COL_WARN_ORANGE
		"red":
			return ThemeHelper.COL_DANGER_RED
		_:
			return ThemeHelper.COL_WARM_WHITE


func get_dynamic_prompt() -> String:
	match interact_type:
		"clue":
			if GameState.has_clue(interact_id):
				return "اضغط للتفاعل — فحص الدليل مجدداً"
			return "هناك أثر هنا — " + prompt_label
		"battery":
			if is_used or (interact_id in GameState.collected_batteries):
				return ""
			return "اضغط للتفاعل — التقاط بطارية (+45%)"
		"save_station":
			return "احفظ تقدمك"
		"gen_switch":
			if GameState.generator_solved:
				return ""
			if switch_color in GameState.generator_pressed:
				return ""
			return "اضغط للتفاعل — " + prompt_label
		"hiding_spot":
			if GameState.is_hiding:
				return "الخروج من المخبأ"
			return "اختبئ — " + shelter_name
		"lighthouse_radio":
			if GameState.is_ending:
				return ""
			return "اضغط للتفاعل — " + prompt_label
	return prompt_label


func can_interact() -> bool:
	return get_dynamic_prompt() != ""
