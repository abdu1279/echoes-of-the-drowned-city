extends CharacterBody3D
class_name PlayerController

signal noise_emitted(world_pos: Vector3, radius: float)
signal clue_interacted(clue_id: String)
signal breaker_completed(breaker_id: String)
signal gate_terminal_interacted()
signal escape_boat_interacted()
signal entered_hiding(spot: Interactable)
signal exited_hiding()

const WALK_SPEED := 3.4
const SPRINT_SPEED := 6.0
const CROUCH_SPEED := 1.9
const GRAVITY := 18.0

var rig_root: Node3D
var anim_player: AnimationPlayer
var cam_pivot: Node3D
var spring_arm: SpringArm3D
var camera: Camera3D
var flashlight_pivot: Node3D
var flashlight_spot: SpotLight3D
var flashlight_cone: MeshInstance3D
var rain_particles: CPUParticles3D

var touch_controls: TouchControls = null

var yaw: float = 0.0
var pitch: float = -0.14
var _current_anim: String = ""
var _shake_amount: float = 0.0
var _bob_time: float = 0.0
var _noise_cooldown: float = 0.0

var _nearest_interactable: Interactable = null
var _active_hiding_spot: Interactable = null
var _hide_peek_yaw: float = 0.0
var _hide_peek_pitch: float = 0.0

# Breaker repair hold/auto-progress state
var _repairing_breaker: Interactable = null
var _repair_timer: float = 0.0
const REPAIR_DURATION := 2.4

var _adrenaline_timer: float = 0.0


func _ready() -> void:
	name = "Player"
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(50.0)
	_build_collision()
	_build_character_rig()
	_build_camera_and_flashlight()
	_build_rain_curtain()
	GameState.player_damaged.connect(_on_damaged)
	GameState.player_died.connect(_on_died)
	GameState.settings_changed.connect(_on_settings_changed)


func _build_collision() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.68
	col.shape = cap
	col.position.y = 0.86
	add_child(col)


func _build_character_rig() -> void:
	var rig := CharacterRigHelper.build_protagonist_rig()
	rig_root = rig["root"]
	anim_player = rig["anim_player"]
	add_child(rig_root)
	play_anim("Idle_Torch")


func _build_camera_and_flashlight() -> void:
	cam_pivot = Node3D.new()
	cam_pivot.name = "CameraPivot"
	cam_pivot.position = Vector3(0.0, 1.54, 0.0)
	add_child(cam_pivot)

	spring_arm = SpringArm3D.new()
	spring_arm.name = "SpringArm"
	spring_arm.collision_mask = 1
	spring_arm.spring_length = 2.65
	spring_arm.margin = 0.22
	# Over-the-right-shoulder survival horror framing!
	spring_arm.position = Vector3(0.46, 0.14, 0.0)
	cam_pivot.add_child(spring_arm)

	camera = Camera3D.new()
	camera.name = "PlayerCamera"
	camera.fov = 66.0
	camera.near = 0.08
	camera.far = 160.0
	spring_arm.add_child(camera)

	# Tactical flashlight beam anchored smoothly to player shoulder/camera aim
	flashlight_pivot = Node3D.new()
	flashlight_pivot.name = "FlashlightPivot"
	flashlight_pivot.position = Vector3(0.28, 1.38, -0.22)
	add_child(flashlight_pivot)

	flashlight_spot = SpotLight3D.new()
	flashlight_spot.name = "FlashlightSpot"
	flashlight_spot.light_color = Color(1.0, 0.94, 0.82)
	flashlight_spot.light_energy = 7.2
	flashlight_spot.spot_range = 28.0
	flashlight_spot.spot_angle = 30.0
	flashlight_spot.spot_attenuation = 1.15
	flashlight_spot.shadow_enabled = true
	flashlight_spot.shadow_bias = 0.04
	flashlight_pivot.add_child(flashlight_spot)

	# Volumetric light cone in fog
	flashlight_cone = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.08
	cm.bottom_radius = 2.4
	cm.height = 9.0
	cm.radial_segments = 14
	cm.cap_top = false
	cm.cap_bottom = false
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/light_cone.gdshader")
	sm.set_shader_parameter("beam_color", Color(1.0, 0.94, 0.80, 0.15))
	cm.material = sm
	flashlight_cone.mesh = cm
	flashlight_cone.position = Vector3(0.0, 0.0, -4.6)
	flashlight_cone.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	flashlight_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flashlight_pivot.add_child(flashlight_cone)


func _build_rain_curtain() -> void:
	rain_particles = CPUParticles3D.new()
	rain_particles.name = "RainCurtain"
	rain_particles.position = Vector3(0.0, 9.5, 0.0)
	rain_particles.amount = 240
	rain_particles.lifetime = 0.72
	rain_particles.preprocess = 0.6
	rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain_particles.emission_box_extents = Vector3(13.0, 1.5, 13.0)
	rain_particles.direction = Vector3(-0.14, -1.0, 0.08).normalized()
	rain_particles.spread = 3.5
	rain_particles.gravity = Vector3(0.0, -9.8, 0.0)
	rain_particles.initial_velocity_min = 16.0
	rain_particles.initial_velocity_max = 22.0

	var qm := QuadMesh.new()
	qm.size = Vector2(0.022, 0.62)
	var rmat := StandardMaterial3D.new()
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	rmat.albedo_color = Color(0.68, 0.82, 0.92, 0.30)
	qm.material = rmat
	rain_particles.mesh = qm
	add_child(rain_particles)
	_on_settings_changed()


func _on_settings_changed() -> void:
	if rain_particles:
		match GameState.graphics_quality:
			0: rain_particles.amount = 110
			1: rain_particles.amount = 220
			_: rain_particles.amount = 340
	if flashlight_spot:
		flashlight_spot.shadow_enabled = (GameState.graphics_quality >= 1)


func connect_touch_controls(tc: TouchControls) -> void:
	touch_controls = tc
	tc.look_dragged.connect(_on_touch_look)
	tc.interact_pressed.connect(trigger_interact)
	tc.flashlight_pressed.connect(toggle_flashlight)
	tc.crouch_toggled.connect(toggle_crouch)


func _on_touch_look(delta_px: Vector2) -> void:
	var sens := 0.0046 * GameState.touch_sensitivity
	var y_sign := -1.0 if GameState.invert_y else 1.0
	if GameState.is_hiding:
		_hide_peek_yaw = clampf(_hide_peek_yaw - delta_px.x * sens * 0.65, -0.52, 0.52)
		_hide_peek_pitch = clampf(_hide_peek_pitch - delta_px.y * sens * 0.5 * y_sign, -0.22, 0.22)
	else:
		yaw -= delta_px.x * sens
		pitch = clampf(pitch - delta_px.y * sens * y_sign, -0.68, 0.56)


func _unhandled_input(event: InputEvent) -> void:
	if GameState.is_cutscene or GameState.is_modal_open or GameState.is_dead:
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		_on_touch_look(event.relative * 0.75)
	if event.is_action_pressed("flashlight") and not GameState.is_hiding:
		toggle_flashlight()
	elif event.is_action_pressed("crouch") and not GameState.is_hiding:
		toggle_crouch()
	elif event.is_action_pressed("interact"):
		trigger_interact()


func toggle_flashlight() -> void:
	if GameState.is_hiding or GameState.is_cutscene or GameState.is_dead:
		return
	GameState.flashlight_on = not GameState.flashlight_on
	AudioManager.play_sfx("flashlight_click", -3.0, 0.96, 1.06)
	_update_flashlight_visuals(0.0)


func toggle_crouch() -> void:
	if GameState.is_hiding or GameState.is_cutscene or GameState.is_dead:
		return
	GameState.is_crouching = not GameState.is_crouching
	AudioManager.play_ui_click()


func add_camera_shake(amount: float) -> void:
	if GameState.camera_shake:
		_shake_amount = maxf(_shake_amount, amount)


func _physics_process(delta: float) -> void:
	if _adrenaline_timer > 0.0:
		_adrenaline_timer = maxf(0.0, _adrenaline_timer - delta)

	if GameState.is_cutscene or GameState.is_dead:
		velocity = Vector3.ZERO
		_update_flashlight_visuals(delta)
		return

	if GameState.is_modal_open:
		velocity = Vector3.ZERO
		_update_flashlight_visuals(delta)
		return

	# Handle Hiding inside Cabinet
	if GameState.is_hiding and _active_hiding_spot:
		velocity = Vector3.ZERO
		camera.global_position = camera.global_position.lerp(_active_hiding_spot.hide_camera_pos, clampf(delta * 8.0, 0.0, 1.0))
		camera.global_rotation = Vector3(_hide_peek_pitch, _active_hiding_spot.hide_camera_yaw + _hide_peek_yaw, 0.0)
		GameState.interaction_prompt_changed.emit(true, "الخروج من الخزانة", "hiding_spot")
		_update_flashlight_visuals(delta)
		return

	# Handle Breaker Repairing Action
	if _repairing_breaker != null:
		_process_repair(delta)
		return

	# Gather movement input (Touch joystick + Keyboard WASD)
	var input_2d := Vector2.ZERO
	if touch_controls:
		input_2d += touch_controls.move_vector
	var kb := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	input_2d += kb
	if input_2d.length() > 1.0:
		input_2d = input_2d.normalized()

	var wants_sprint := Input.is_action_pressed("sprint") or (touch_controls != null and touch_controls.is_sprinting)
	if input_2d.length() > 0.88 and touch_controls and touch_controls.move_vector.length() > 0.92 and not GameState.is_crouching:
		# Allow full thumbstick tilt + optional sprint button, keep stamina responsive
		pass

	var moving := input_2d.length() > 0.12
	var can_sprint := wants_sprint and moving and not GameState.is_crouching and GameState.stamina > 4.0
	if can_sprint:
		GameState.stamina = maxf(0.0, GameState.stamina - delta * 24.0)
	else:
		GameState.stamina = minf(100.0, GameState.stamina + delta * (19.0 if not moving else 11.0))

	var speed := CROUCH_SPEED if GameState.is_crouching else (SPRINT_SPEED if can_sprint else WALK_SPEED)
	if _adrenaline_timer > 0.0:
		speed *= 1.18

	# Camera-relative world movement
	var cam_basis := Basis(Vector3.UP, yaw)
	var move_dir := (cam_basis * Vector3(input_2d.x, 0.0, input_2d.y)).normalized()

	if moving:
		velocity.x = lerpf(velocity.x, move_dir.x * speed, clampf(delta * 10.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, move_dir.z * speed, clampf(delta * 10.0, 0.0, 1.0))
		# Smoothly rotate Tariq model toward movement direction
		var target_angle := atan2(-move_dir.x, -move_dir.z)
		rig_root.rotation.y = lerp_angle(rig_root.rotation.y, target_angle + PI, clampf(delta * 10.0, 0.0, 1.0))
		AudioManager.play_footstep(can_sprint, GameState.is_crouching)

		# Emit noise radius to Stalker AI
		_noise_cooldown -= delta
		if _noise_cooldown <= 0.0:
			_noise_cooldown = 0.45
			var n_rad := 17.5 if can_sprint else (2.4 if GameState.is_crouching else 6.8)
			noise_emitted.emit(global_position, n_rad)
	else:
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		# Turn subtly toward camera aim when aiming flashlight idle
		rig_root.rotation.y = lerp_angle(rig_root.rotation.y, yaw + PI, clampf(delta * 5.0, 0.0, 1.0))

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5

	move_and_slide()

	# Update animations cleanly
	if GameState.is_crouching:
		play_anim("Crouch_Fwd" if moving else "Crouch_Idle")
	elif can_sprint:
		play_anim("Sprint")
	elif moving:
		play_anim("Jog_Fwd" if input_2d.length() > 0.65 else "Walk")
	else:
		play_anim("Idle_Torch" if GameState.flashlight_on else "Idle")

	# Update Camera Pivot (smooth crouch dip + subtle walking bob + danger shake)
	var target_eye_y := 1.12 if GameState.is_crouching else 1.54
	if moving:
		_bob_time += delta * (11.0 if can_sprint else (5.5 if GameState.is_crouching else 7.8))
	var bob_y := sin(_bob_time) * (0.045 if can_sprint else 0.022) if (moving and GameState.camera_shake) else 0.0
	cam_pivot.position.y = lerpf(cam_pivot.position.y, target_eye_y + bob_y, clampf(delta * 9.0, 0.0, 1.0))

	var shake_off := Vector3.ZERO
	if _shake_amount > 0.001 and GameState.camera_shake:
		_shake_amount = maxf(0.0, _shake_amount - delta * 2.2)
		shake_off = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * _shake_amount * 0.14
	cam_pivot.rotation = Vector3(pitch + shake_off.y, yaw + shake_off.x, 0.0)
	camera.position = camera.position.lerp(Vector3.ZERO, clampf(delta * 10.0, 0.0, 1.0))
	camera.rotation = camera.rotation.lerp(Vector3.ZERO, clampf(delta * 10.0, 0.0, 1.0))

	_update_flashlight_visuals(delta)
	_scan_interactables()


func _update_flashlight_visuals(delta: float) -> void:
	if not flashlight_pivot or not flashlight_spot:
		return
	var active := GameState.flashlight_on and not GameState.is_hiding and not GameState.is_dead
	flashlight_spot.visible = active
	if flashlight_cone:
		flashlight_cone.visible = active and (GameState.graphics_quality >= 1)
	if active:
		# Aim flashlight smoothly toward camera look direction
		flashlight_pivot.rotation.y = lerp_angle(flashlight_pivot.rotation.y, yaw, clampf(delta * 14.0 if delta > 0 else 1.0, 0.0, 1.0))
		flashlight_pivot.rotation.x = lerpf(flashlight_pivot.rotation.x, pitch, clampf(delta * 14.0 if delta > 0 else 1.0, 0.0, 1.0))
		# Eerie electromagnetic flicker when the Drowned Stalker is very close!
		if GameState.danger_level > 0.55 and randf() < GameState.danger_level * 0.14:
			flashlight_spot.light_energy = randf_range(1.6, 5.0)
		else:
			flashlight_spot.light_energy = lerpf(flashlight_spot.light_energy, 7.2, clampf(delta * 12.0 if delta > 0 else 1.0, 0.0, 1.0))


func _scan_interactables() -> void:
	var best: Interactable = null
	var best_dist := 999.0
	for n in get_tree().get_nodes_in_group("interactables"):
		if not (n is Interactable):
			continue
		var inter: Interactable = n
		if not inter.can_interact():
			continue
		var d := global_position.distance_to(inter.global_position)
		if d <= inter.interact_radius and d < best_dist:
			best = inter
			best_dist = d

	_nearest_interactable = best
	if best:
		GameState.interaction_prompt_changed.emit(true, best.get_dynamic_prompt(), best.interact_type)
	else:
		GameState.interaction_prompt_changed.emit(false, "", "")


func trigger_interact() -> void:
	if GameState.is_cutscene or GameState.is_modal_open or GameState.is_dead:
		return
	if GameState.is_hiding:
		exit_hiding()
		return
	if _repairing_breaker != null:
		return
	if not _nearest_interactable or not _nearest_interactable.can_interact():
		return

	var inter := _nearest_interactable
	match inter.interact_type:
		"clue":
			play_anim("Interact")
			AudioManager.play_sfx("flashlight_click", -2.0)
			clue_interacted.emit(inter.interact_id)
		"breaker":
			_start_repair(inter)
		"hiding_spot":
			enter_hiding(inter)
		"gate_terminal":
			gate_terminal_interacted.emit()
		"escape_boat":
			escape_boat_interacted.emit()


func _start_repair(breaker: Interactable) -> void:
	_repairing_breaker = breaker
	_repair_timer = 0.0
	play_anim("Fixing_Kneeling")
	AudioManager.play_sfx("electric_buzz", -4.0)
	GameState.interaction_prompt_changed.emit(false, "", "")
	GameState.repair_progress_changed.emit(true, 0.0, "جاري إعادة توصيل " + breaker.prompt_label + "...")
	# Repair sparks emit loud noise!
	noise_emitted.emit(breaker.global_position, 22.0)


func _process_repair(delta: float) -> void:
	velocity = Vector3.ZERO
	_repair_timer += delta
	var prog := clampf(_repair_timer / REPAIR_DURATION, 0.0, 1.0)
	GameState.repair_progress_changed.emit(true, prog, "جاري إعادة توصيل " + _repairing_breaker.prompt_label + "...")
	if prog >= 1.0:
		var bid := _repairing_breaker.interact_id
		_repairing_breaker = null
		GameState.repair_progress_changed.emit(false, 0.0, "")
		AudioManager.play_sfx("circuit_breaker", 1.5)
		GameState.vibrate_ms(110)
		add_camera_shake(0.35)
		breaker_completed.emit(bid)


func enter_hiding(spot: Interactable) -> void:
	_active_hiding_spot = spot
	_hide_peek_yaw = 0.0
	_hide_peek_pitch = 0.0
	GameState.set_hiding(true)
	rig_root.visible = false
	AudioManager.play_door()
	GameState.vibrate_ms(45)
	entered_hiding.emit(spot)


func exit_hiding() -> void:
	if not GameState.is_hiding:
		return
	GameState.set_hiding(false)
	rig_root.visible = true
	if _active_hiding_spot:
		global_position = _active_hiding_spot.hide_exit_pos
		yaw = _active_hiding_spot.hide_camera_yaw
	_active_hiding_spot = null
	AudioManager.play_door()
	exited_hiding.emit()


func force_rip_from_hiding() -> void:
	if GameState.is_hiding:
		exit_hiding()
		add_camera_shake(0.85)


func _on_damaged(new_hp: int) -> void:
	AudioManager.play_hit_stinger()
	add_camera_shake(0.95)
	_adrenaline_timer = 3.0
	if _repairing_breaker != null:
		_repairing_breaker = null
		GameState.repair_progress_changed.emit(false, 0.0, "")
	if new_hp > 0:
		play_anim("Hit_Chest", true)
		GameState.show_subtitle("طارق", "آه! أصابني... يجب أن أختبئ فوراً!", 3.2)


func _on_died() -> void:
	if GameState.is_hiding:
		GameState.set_hiding(false)
		rig_root.visible = true
	play_anim("Death01", true)
	AudioManager.play_monster_sound(true, 1.0)
	add_camera_shake(1.0)


func play_anim(anim_name: String, force: bool = false) -> void:
	if not anim_player or not anim_player.has_animation(anim_name):
		return
	if _current_anim == anim_name and not force and anim_player.is_playing():
		return
	_current_anim = anim_name
	anim_player.play(anim_name, 0.22)
