extends Area3D
class_name Interactable

@export var interact_id: String = ""
@export var interact_type: String = "clue"  # clue, breaker, hiding_spot, gate_terminal, escape_boat
@export var prompt_label: String = "تفاعل"
@export var interact_radius: float = 2.6

var is_used: bool = false
var indicator_light: OmniLight3D = null
var indicator_mesh: MeshInstance3D = null
var indicator_mat: StandardMaterial3D = null
var hide_camera_pos: Vector3 = Vector3.ZERO
var hide_camera_yaw: float = 0.0
var hide_exit_pos: Vector3 = Vector3.ZERO

var _pulse_t: float = 0.0
var _base_energy: float = 1.0


func _ready() -> void:
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	monitorable = true
	add_to_group("interactables")
	if indicator_light:
		_base_energy = indicator_light.light_energy


func _process(delta: float) -> void:
	_pulse_t += delta
	var col := Color(1.0, 0.82, 0.38)
	var energy := 1.0
	if interact_type == "breaker":
		if GameState.is_breaker_repaired(interact_id):
			col = Color(0.28, 0.96, 0.55)
			energy = 2.4
		else:
			col = Color(1.0, 0.22, 0.14)
			energy = 1.4 + 1.6 * absf(sin(_pulse_t * 3.8))
	elif interact_type == "clue":
		var found := GameState.has_clue(interact_id)
		col = Color(0.35, 0.92, 0.80) if interact_id == "radio_distress" else Color(1.0, 0.82, 0.38)
		energy = 0.5 if found else (1.5 + 0.9 * sin(_pulse_t * 2.8))
	elif interact_type == "gate_terminal":
		if GameState.gate_unlocked:
			col = Color(0.28, 0.96, 0.55)
			energy = 2.6
		elif GameState.breakers_repaired.size() >= GameState.TOTAL_BREAKERS:
			col = Color(1.0, 0.78, 0.26)
			energy = 1.8 + 1.2 * sin(_pulse_t * 4.5)
		else:
			col = Color(0.95, 0.2, 0.2)
			energy = 1.1 + 0.7 * sin(_pulse_t * 2.2)
	elif interact_type == "hiding_spot":
		col = Color(0.42, 0.78, 0.88)
		energy = 0.85 + 0.35 * sin(_pulse_t * 2.0)
	elif interact_type == "escape_boat":
		col = Color(0.35, 0.98, 0.78)
		energy = (2.8 + 1.2 * sin(_pulse_t * 5.0)) if GameState.gate_unlocked else 0.7

	if indicator_mat:
		indicator_mat.albedo_color = col
		indicator_mat.emission = col
		indicator_mat.emission_energy_multiplier = energy
	if indicator_light and is_instance_valid(indicator_light):
		indicator_light.light_color = col
		indicator_light.light_energy = energy * 0.65


func get_dynamic_prompt() -> String:
	match interact_type:
		"clue":
			if GameState.has_clue(interact_id):
				return "قراءة الدليل مجدداً"
			return prompt_label
		"breaker":
			if GameState.is_breaker_repaired(interact_id):
				return ""
			return "إصلاح " + prompt_label
		"hiding_spot":
			if GameState.is_hiding:
				return "الخروج من الخزانة"
			return "اختبئ داخل الخزانة"
		"gate_terminal":
			if GameState.gate_unlocked:
				return ""
			if GameState.breakers_repaired.size() < GameState.TOTAL_BREAKERS:
				return "لوحة البوابة (التيار مقطوع %d/%d)" % [GameState.breakers_repaired.size(), GameState.TOTAL_BREAKERS]
			return "إدخال رمز فتح بوابة المنارة"
		"escape_boat":
			if not GameState.gate_unlocked:
				return ""
			return "تشغيل قارب النجاة والهروب!"
	return prompt_label


func can_interact() -> bool:
	return get_dynamic_prompt() != ""
