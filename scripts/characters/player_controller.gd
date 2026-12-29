extends CharacterBody3D
class_name PlayerController

signal noise_emitted(world_pos: Vector3, radius: float)
signal clue_interacted(clue_id: String)
signal battery_collected(pickup_id: String)
signal save_station_interacted(station_id: String)
signal generator_switch_interacted(switch_color: String)
signal lighthouse_radio_interacted()
signal entered_hiding(spot: Interactable)
signal exited_hiding()

const WALK_SPEED := 3.55
const SPRINT_SPEED := 6.25
const CROUCH_SPEED := 2.0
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
var dust_particles: CPUParticles3D

var touch_controls: TouchControls = null

var yaw: float = 0.0
var pitch: float = -0.10
var _current_anim: String = ""
var _shake_amount: float = 0.0
var _bob_time: float = 0.0
var _noise_cooldown: float = 0.0

var _nearest_interactable: Interactable = null
var _nearest_hide_spot: Interactable = null
var _active_hiding_spot: Interactable = null
var _hide_peek_yaw: float = 0.0
var _hide_peek_pitch: float = 0.0
var _hide_move_impulse: float = 0.0
var _adrenaline_timer: float = 0.0


func _ready() -> void:
	name = "PlayerLayan"
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(52.0)
	_build_collision()
	_build_character_rig()
	_build_camera_and_flashlight()
	_build_weather_particles()
	GameState.player_damaged.connect(_on_damaged)
	GameState.player_died.connect(_on_died)
	GameState.settings_changed.connect(_on_settings_changed)


func _build_collision() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.66
	col.shape = cap
	col.position.y = 0.85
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
	cam_pivot.position = Vector3(0.0, 1.50, 0.0)
	add_child(cam_pivot)

	spring_arm = SpringArm3D.new()
	spring_arm.name = "SpringArm"
	spring_arm.collision_mask = 1
	spring_arm.spring_length = 2.65
	spring_arm.margin = 0.22
	# Cinematic survival-horror over-the-right-shoulder framing
	spring_arm.position = Vector3(0.46, 0.14, 0.0)
	cam_pivot.add_child(spring_arm)

	camera = Camera3D.new()
	camera.name = "PlayerCamera"
	camera.fov = 66.0
	camera.near = 0.08
	camera.far = 170.0
	spring_arm.add_child(camera)

	# Warm White (#FFF1C7) flashlight mounted slightly forward of right hand so Layan never self-shadows clues!
	flashlight_pivot = Node3D.new()
	flashlight_pivot.name = "FlashlightPivot"
	flashlight_pivot.position = Vector3(0.36, 1.38, -0.44)
	add_child(flashlight_pivot)

	flashlight_spot = SpotLight3D.new()
	flashlight_spot.name = "FlashlightSpot"
	flashlight_spot.light_color = ThemeHelper.COL_WARM_WHITE
	flashlight_spot.light_energy = 7.4
	flashlight_spot.spot_range = 28.0
	flashlight_spot.spot_angle = 32.0
	flashlight_spot.spot_angle_attenuation = 1.65  # Soft cinematic beam falloff!
	flashlight_spot.spot_attenuation = 1.12
	flashlight_spot.shadow_enabled = true
	flashlight_spot.shadow_bias = 0.04
	flashlight_pivot.add_child(flashlight_spot)

	flashlight_cone = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.08
	cm.bottom_radius = 2.45
	cm.height = 9.0
	cm.radial_segments = 14
	cm.cap_top = false
	cm.cap_bottom = false
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/light_cone.gdshader")
	sm.set_shader_parameter("beam_color", Color(1.0, 0.945, 0.78, 0.15))  # #FFF1C7
	cm.material = sm
	flashlight_cone.mesh = cm
	flashlight_cone.position = Vector3(0.0, 0.0, -4.6)
	flashlight_cone.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	flashlight_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flashlight_pivot.add_child(flashlight_cone)


func _build_weather_particles() -> void:
	# 1. Heavy midnight rain curtain following Layan
	rain_particles = CPUParticles3D.new()
	rain_particles.name = "RainCurtain"
	rain_particles.position = Vector3(0.0, 9.5, 0.0)
	rain_particles.amount = 230
	rain_particles.lifetime = 0.70
	rain_particles.preprocess = 0.6
	rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain_particles.emission_box_extents = Vector3(13.0, 1.5, 13.0)
	rain_particles.direction = Vector3(-0.14, -1.0, 0.08).normalized()
	rain_particles.spread = 3.5
	rain_particles.gravity = Vector3(0.0, -9.8, 0.0)
	rain_particles.initial_velocity_min = 16.0
	rain_particles.initial_velocity_max = 22.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.024, 0.66)
	var rmat := StandardMaterial3D.new()
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	rmat.albedo_color = Color(0.58, 0.78, 0.90, 0.34)
	qm.material = rmat
	rain_particles.mesh = qm
	add_child(rain_particles)

	# 2. Floating storm mist & illuminated dust particles in the air
	dust_particles = CPUParticles3D.new()
	dust_particles.name = "FloatingMistDust"
	dust_particles.position = Vector3(0.0, 2.2, 0.0)
	dust_particles.amount = 42
	dust_particles.lifetime = 3.2
	dust_particles.preprocess = 1.5
	dust_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust_particles.emission_box_extents = Vector3(7.5, 2.2, 7.5)
	dust_particles.direction = Vector3(0.4, 0.2, 0.3).normalized()
	dust_particles.spread = 65.0
	dust_particles.gravity = Vector3(0.0, -0.05, 0.0)
	dust_particles.initial_velocity_min = 0.12
	dust_particles.initial_velocity_max = 0.35
	var dm := QuadMesh.new()
	dm.size = Vector2(0.14, 0.14)
	var dmat := StandardMaterial3D.new()
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dmat.albedo_color = Color(0.45, 0.62, 0.72, 0.24)
	if ResourceLoader.exists("res://assets/textures/fx/soft_splash.png"):
		dmat.albedo_texture = load("res://assets/textures/fx/soft_splash.png")
	dm.material = dmat
	dust_particles.mesh = dm
	add_child(dust_particles)

	_on_settings_changed()


func _on_settings_changed() -> void:
	if rain_particles:
		match GameState.graphics_quality:
			0: rain_particles.amount = 110
			1: rain_particles.amount = 220
			_: rain_particles.amount = 340
	if dust_particles:
		dust_particles.visible = (GameState.graphics_quality >= 1)
	if flashlight_spot:
		flashlight_spot.shadow_enabled = (GameState.graphics_quality >= 1)


func connect_touch_controls(tc: TouchControls) -> void:
	touch_controls = tc
	tc.look_dragged.connect(_on_touch_look)
	tc.interact_pressed.connect(trigger_interact)
	tc.hide_pressed.connect(trigger_hide)
	tc.flashlight_pressed.connect(toggle_flashlight)
	tc.crouch_toggled.connect(toggle_crouch)


func _on_touch_look(delta_px: Vector2) -> void:
	var sens := 0.0046 * GameState.touch_sensitivity
	var y_sign := -1.0 if GameState.invert_y else 1.0
	if GameState.is_hiding:
		_hide_peek_yaw = clampf(_hide_peek_yaw - delta_px.x * sens * 0.60, -0.50, 0.50)
		_hide_peek_pitch = clampf(_hide_peek_pitch - delta_px.y * sens * 0.45 * y_sign, -0.22, 0.22)
		# Moving camera sharply while hiding makes slight noise & raises visibility!
		_hide_move_impulse = clampf(_hide_move_impulse + delta_px.length() * 0.006, 0.0, 0.65)
	else:
		yaw -= delta_px.x * sens
		pitch = clampf(pitch - delta_px.y * sens * y_sign, -0.66, 0.54)


func _unhandled_input(event: InputEvent) -> void:
	if GameState.is_cutscene or GameState.is_modal_open or GameState.is_dead:
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		_on_touch_look(event.relative * 0.75)
	if event.is_action_pressed("flashlight"):
		toggle_flashlight()
	elif event.is_action_pressed("crouch") and not GameState.is_hiding:
		toggle_crouch()
	elif event.is_action_pressed("interact"):
		if GameState.is_hiding:
			exit_hiding()
		elif _nearest_interactable:
			trigger_interact()
		elif _nearest_hide_spot:
			trigger_hide()


func toggle_flashlight() -> void:
	if GameState.is_cutscene or GameState.is_dead:
		return
	if not GameState.flashlight_on and GameState.battery <= 0.5:
		AudioManager.play_sfx("door_lock", -6.0, 1.3, 1.4)
		GameState.show_toast("البطارية فارغة! ابحث عن بطارية بديلة", ThemeHelper.COL_DANGER_RED)
		return
	GameState.flashlight_on = not GameState.flashlight_on
	AudioManager.play_sfx("flashlight_click", -2.5, 0.96, 1.06)
	_update_flashlight_visuals(0.0)


func toggle_crouch() -> void:
	if GameState.is_hiding or GameState.is_cutscene or GameState.is_dead:
		return
	GameState.is_crouching = not GameState.is_crouching
	AudioManager.play_ui_click()


func add_camera_shake(amount: float) -> void:
	if GameState.camera_shake:
		_shake_amount = maxf(_shake_amount, amount)


func _is_indoors(p: Vector3) -> bool:
	# West Rescue Station
	if p.x <= -10.8 and p.x >= -23.0 and p.z >= 4.8 and p.z <= 16.2:
		return true
	# East Storage Room shelter
	if p.x >= 7.2 and p.x <= 12.0 and p.z >= -36.0 and p.z <= -31.0:
		return true
	# West Underwater Maintenance Tunnel
	if p.x <= -7.2 and p.x >= -12.2 and p.z >= -41.4 and p.z <= -36.6:
		return true
	# Lighthouse Radio Room
	if p.x >= -4.8 and p.x <= 4.8 and p.z >= -58.2 and p.z <= -48.6:
		return true
	return false


func _physics_process(delta: float) -> void:
	if rain_particles:
		rain_particles.emitting = not _is_indoors(global_position) and not GameState.is_hiding
	if _adrenaline_timer > 0.0:
		_adrenaline_timer = maxf(0.0, _adrenaline_timer - delta)

	if GameState.is_cutscene or GameState.is_dead or GameState.is_modal_open:
		velocity = Vector3.ZERO
		_update_flashlight_visuals(delta)
		return

	# === HIDING SEQUENCE LOGIC (Damaged Ambulance / Storage Room / Maintenance Tunnel) ===
	if GameState.is_hiding and _active_hiding_spot:
		velocity = Vector3.ZERO
		camera.global_position = camera.global_position.lerp(_active_hiding_spot.hide_camera_pos, clampf(delta * 8.0, 0.0, 1.0))
		camera.global_rotation = Vector3(_hide_peek_pitch, _active_hiding_spot.hide_camera_yaw + _hide_peek_yaw, 0.0)

		# Live Hiding Visibility Meter: stay still & dark to stay invisible!
		_hide_move_impulse = maxf(0.0, _hide_move_impulse - delta * 0.45)
		var target_vis := 0.06 + _hide_move_impulse * 0.75 + (0.62 if GameState.flashlight_on else 0.0)
		if GameState.danger_level > 0.5:
			target_vis += 0.14 * GameState.danger_level
		GameState.hiding_visibility = lerpf(GameState.hiding_visibility, clampf(target_vis, 0.04, 1.0), clampf(delta * 3.2, 0.0, 1.0))

		GameState.interaction_prompt_changed.emit(false, "", "")
		GameState.hide_prompt_changed.emit(true, "الخروج من المخبأ")
		_update_flashlight_visuals(delta)
		return

	# Gather movement input (Left Touch Joystick + Keyboard WASD)
	var input_2d := Vector2.ZERO
	if touch_controls:
		input_2d += touch_controls.move_vector
	var kb := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	input_2d += kb
	if input_2d.length() > 1.0:
		input_2d = input_2d.normalized()

	var wants_sprint := Input.is_action_pressed("sprint") or (touch_controls != null and touch_controls.is_sprinting)
	var moving := input_2d.length() > 0.12
	var can_sprint := wants_sprint and moving and not GameState.is_crouching and GameState.stamina > 3.0
	if can_sprint:
		GameState.stamina = maxf(0.0, GameState.stamina - delta * 21.0)
	else:
		GameState.stamina = minf(100.0, GameState.stamina + delta * (20.0 if not moving else 12.0))

	var speed := CROUCH_SPEED if GameState.is_crouching else (SPRINT_SPEED if can_sprint else WALK_SPEED)
	if _adrenaline_timer > 0.0:
		speed *= 1.18
	# Slight wading resistance when floodwater rises during chase (still faster than Al-Ghariq when sprinting!)
	if GameState.chase_active and not can_sprint:
		speed *= 0.94

	var cam_basis := Basis(Vector3.UP, yaw)
	var move_dir := (cam_basis * Vector3(input_2d.x, 0.0, input_2d.y)).normalized()

	if moving:
		velocity.x = lerpf(velocity.x, move_dir.x * speed, clampf(delta * 10.5, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, move_dir.z * speed, clampf(delta * 10.5, 0.0, 1.0))
		var target_angle := atan2(-move_dir.x, -move_dir.z)
		rig_root.rotation.y = lerp_angle(rig_root.rotation.y, target_angle + PI, clampf(delta * 10.5, 0.0, 1.0))
		AudioManager.play_footstep(can_sprint, GameState.is_crouching)

		_noise_cooldown -= delta
		if _noise_cooldown <= 0.0:
			_noise_cooldown = 0.45
			var n_rad := 17.5 if can_sprint else (2.2 if GameState.is_crouching else 6.5)
			noise_emitted.emit(global_position, n_rad)
	else:
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		rig_root.rotation.y = lerp_angle(rig_root.rotation.y, yaw + PI, clampf(delta * 5.0, 0.0, 1.0))

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5

	_move_with_step_up(delta)

	# Character Animations (Layan rescue diver)
	if GameState.is_crouching:
		play_anim("Crouch_Fwd" if moving else "Crouch_Idle")
	elif can_sprint:
		play_anim("Sprint")
	elif moving:
		play_anim("Jog_Fwd" if input_2d.length() > 0.65 else "Walk")
	else:
		play_anim("Idle_Torch" if GameState.flashlight_on else "Idle")

	# Smooth camera pivot, wading bob, chase adrenaline shake & slight FOV kick when sprinting
	var target_eye_y := 1.10 if GameState.is_crouching else 1.50
	if moving:
		_bob_time += delta * (11.5 if can_sprint else (5.5 if GameState.is_crouching else 7.8))
	var bob_y := sin(_bob_time) * (0.048 if can_sprint else 0.022) if (moving and GameState.camera_shake) else 0.0
	cam_pivot.position.y = lerpf(cam_pivot.position.y, target_eye_y + bob_y, clampf(delta * 9.0, 0.0, 1.0))

	var target_fov := 73.0 if (can_sprint and GameState.chase_active) else (70.0 if can_sprint else 66.0)
	camera.fov = lerpf(camera.fov, target_fov, clampf(delta * 6.0, 0.0, 1.0))

	var shake_off := Vector3.ZERO
	if _shake_amount > 0.001 and GameState.camera_shake:
		_shake_amount = maxf(0.0, _shake_amount - delta * 2.1)
		shake_off = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * _shake_amount * 0.14
	cam_pivot.rotation = Vector3(pitch + shake_off.y, yaw + shake_off.x, 0.0)
	camera.position = camera.position.lerp(Vector3.ZERO, clampf(delta * 10.0, 0.0, 1.0))
	camera.rotation = camera.rotation.lerp(Vector3.ZERO, clampf(delta * 10.0, 0.0, 1.0))

	_update_flashlight_visuals(delta)
	_scan_interactables()


func _move_with_step_up(delta: float) -> void:
	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	if is_on_floor() and horiz.length() > 0.20:
		var step_motion := horiz * maxf(delta, 0.016)
		if test_move(global_transform, step_motion):
			var max_step := 0.34
			var up_xform := global_transform
			up_xform.origin.y += max_step
			if not test_move(up_xform, step_motion):
				global_position.y += max_step
				move_and_slide()
				move_and_collide(Vector3(0.0, -max_step - 0.04, 0.0))
				return
	move_and_slide()


func _update_flashlight_visuals(delta: float) -> void:
	if not flashlight_pivot or not flashlight_spot:
		return
	var active := GameState.flashlight_on and GameState.battery > 0.05 and not GameState.is_dead and GameState.blackout_amount < 0.45
	flashlight_spot.visible = active
	if flashlight_cone:
		flashlight_cone.visible = active and (GameState.graphics_quality >= 1) and not GameState.is_hiding
	if active:
		if GameState.is_hiding and _active_hiding_spot:
			flashlight_pivot.global_position = camera.global_position + Vector3(0.0, -0.15, 0.0)
			flashlight_pivot.global_rotation = camera.global_rotation
		else:
			flashlight_pivot.position = Vector3(0.36, 1.38, -0.44)
			flashlight_pivot.rotation.y = lerp_angle(flashlight_pivot.rotation.y, yaw, clampf(delta * 14.0 if delta > 0 else 1.0, 0.0, 1.0))
			flashlight_pivot.rotation.x = lerpf(flashlight_pivot.rotation.x, pitch, clampf(delta * 14.0 if delta > 0 else 1.0, 0.0, 1.0))

		var bat_factor := 1.0 if GameState.battery > 20.0 else lerpf(0.45, 1.0, GameState.battery / 20.0)
		var base_e := 7.4 * bat_factor
		var flicker_chance := (GameState.danger_level * 0.14 if GameState.danger_level > 0.50 else 0.0) + (0.14 if GameState.battery < 18.0 else 0.0)
		if flicker_chance > 0.01 and randf() < flicker_chance:
			flashlight_spot.light_energy = randf_range(1.2, base_e * 0.72)
		else:
			flashlight_spot.light_energy = lerpf(flashlight_spot.light_energy, base_e, clampf(delta * 12.0 if delta > 0 else 1.0, 0.0, 1.0))


func _scan_interactables() -> void:
	var best_inter: Interactable = null
	var best_inter_d := 999.0
	var best_hide: Interactable = null
	var best_hide_d := 999.0

	for n in get_tree().get_nodes_in_group("interactables"):
		if not (n is Interactable):
			continue
		var inter: Interactable = n
		if not inter.can_interact():
			continue
		var d := global_position.distance_to(inter.global_position)
		if d > inter.interact_radius:
			continue
		if inter.interact_type == "hiding_spot":
			if d < best_hide_d:
				best_hide = inter
				best_hide_d = d
		else:
			if d < best_inter_d:
				best_inter = inter
				best_inter_d = d

	_nearest_interactable = best_inter
	_nearest_hide_spot = best_hide

	if best_inter:
		GameState.interaction_prompt_changed.emit(true, best_inter.get_dynamic_prompt(), best_inter.interact_type)
	else:
		GameState.interaction_prompt_changed.emit(false, "", "")

	if best_hide:
		GameState.hide_prompt_changed.emit(true, "اختبئ — " + best_hide.shelter_name)
	else:
		GameState.hide_prompt_changed.emit(false, "")


func trigger_interact() -> void:
	if GameState.is_cutscene or GameState.is_modal_open or GameState.is_dead:
		return
	if GameState.is_hiding:
		exit_hiding()
		return
	if not _nearest_interactable or not _nearest_interactable.can_interact():
		return

	var inter := _nearest_interactable
	match inter.interact_type:
		"clue":
			play_anim("Interact")
			AudioManager.play_sfx("flashlight_click", -2.0)
			clue_interacted.emit(inter.interact_id)
		"battery":
			inter.is_used = true
			inter.visible = false
			play_anim("PickUp_Table")
			AudioManager.play_switch()
			GameState.add_battery(45.0, inter.interact_id)
			battery_collected.emit(inter.interact_id)
		"save_station":
			play_anim("Interact")
			AudioManager.play_switch()
			save_station_interacted.emit(inter.interact_id)
		"gen_switch":
			play_anim("Interact")
			AudioManager.play_switch()
			generator_switch_interacted.emit(inter.switch_color)
		"lighthouse_radio":
			play_anim("Interact")
			lighthouse_radio_interacted.emit()


func trigger_hide() -> void:
	if GameState.is_cutscene or GameState.is_modal_open or GameState.is_dead:
		return
	if GameState.is_hiding:
		exit_hiding()
		return
	if _nearest_hide_spot and _nearest_hide_spot.can_interact():
		enter_hiding(_nearest_hide_spot)


func enter_hiding(spot: Interactable) -> void:
	_active_hiding_spot = spot
	_hide_peek_yaw = 0.0
	_hide_peek_pitch = 0.0
	_hide_move_impulse = 0.0
	# Automatically switch off flashlight when ducking into shelter so Layan stays concealed!
	GameState.flashlight_on = false
	GameState.set_hiding(true, spot.shelter_name)
	rig_root.visible = false
	AudioManager.play_metal_door()
	GameState.vibrate_ms(55)
	entered_hiding.emit(spot)


func exit_hiding() -> void:
	if not GameState.is_hiding:
		return
	GameState.set_hiding(false, "")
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
		add_camera_shake(0.90)


func _on_damaged(new_hp: int) -> void:
	AudioManager.play_hit_stinger()
	add_camera_shake(0.95)
	_adrenaline_timer = 3.2
	if new_hp > 0:
		play_anim("Hit_Chest", true)
		GameState.show_subtitle("ليان", "آه! أصابني «الغارق»... عليّ الهرب والاختباء فوراً!", 3.2)


func _on_died() -> void:
	if GameState.is_hiding:
		GameState.set_hiding(false, "")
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
