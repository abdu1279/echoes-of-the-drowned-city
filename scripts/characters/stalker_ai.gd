extends CharacterBody3D
class_name StalkerAI

signal hiding_danger_passed()

const PATROL_SPEED := 2.4
const INVESTIGATE_SPEED := 3.15
const CHASE_SPEED := 4.95
const ATTACK_RANGE := 1.75
const GRAVITY := 18.0

var world: FloodedCityWorld
var player: PlayerController

var rig_root: Node3D
var anim_player: AnimationPlayer
var skeleton: Skeleton3D
var eye_light: OmniLight3D
var splash_particles: CPUParticles3D
var bone_ids: Dictionary = {}

# dormant, sighting, patrol, investigate, chase, hiding_search, ending_reveal
var state: String = "dormant"
var _current_anim: String = ""
var _path_points: Array[Vector3] = []
var _path_idx: int = 0
var _repath_timer: float = 0.0
var _search_timer: float = 0.0
var _moan_timer: float = 4.0
var _attack_cooldown: float = 0.0
var _time_since_saw_player: float = 99.0
var _saw_player_hide: bool = false
var _was_chasing: bool = false
var _sighting_timer: float = 0.0
var _surge_timer: float = 0.0
var _twitch_t: float = 0.0
var _climax_rise_t: float = 0.0


func _ready() -> void:
	name = "AlGhariq"
	collision_layer = 4
	collision_mask = 1
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.40
	cap.height = 2.15
	col.shape = cap
	col.position.y = 1.08
	add_child(col)

	var rig := CharacterRigHelper.build_stalker_rig()
	rig_root = rig["root"]
	anim_player = rig["anim_player"]
	skeleton = rig["skeleton"]
	eye_light = rig["eye_light"]
	bone_ids = rig["bone_ids"]
	splash_particles = rig["splash_particles"]
	add_child(rig_root)
	play_anim("Zombie_Idle")


func setup(p_world: FloodedCityWorld, p_player: PlayerController) -> void:
	world = p_world
	player = p_player
	player.noise_emitted.connect(_on_player_noise)
	player.entered_hiding.connect(_on_player_entered_hiding)
	global_position = Vector3(0.0, 0.12, -25.0)
	visible = false


func trigger_first_sighting() -> void:
	# Stage 6: Brief glimpse behind rain & blue fog with glowing deep red eyes #D91F3D!
	visible = true
	GameState.creature_active = true
	global_position = Vector3(-0.6, 0.14, -24.8)
	rig_root.rotation.y = 0.0  # Face South (+Z) directly toward Layan!
	_sighting_timer = 2.9
	_set_state("sighting")
	play_anim("Zombie_Idle", true)
	AudioManager.play_monster_sound(true, 11.0)
	if splash_particles:
		splash_particles.emitting = true


func start_corridor_chase() -> void:
	# Stage 7: Controlled behind-the-player emergence in the narrow red-lit flooded chase corridor!
	visible = true
	GameState.creature_active = true
	var spawn_z := minf(player.global_position.z + 10.5, -13.0)
	global_position = Vector3(0.0, 0.14, spawn_z)
	_surge_timer = 0.0
	_set_state("chase")
	AudioManager.play_monster_sound(true, 6.0)
	player.add_camera_shake(0.65)
	GameState.vibrate_ms(120)


func stage_submerged_climax_reveal() -> void:
	# Stage 9: Al-Ghariq emerges slowly from beneath the flooded lighthouse under pale #D9F3FF light!
	visible = true
	GameState.creature_active = true
	_climax_rise_t = 0.0
	global_position = Vector3(0.0, -1.75, -62.2)
	rig_root.rotation.y = 0.0  # Face South (+Z) staring directly up at Layan in the Radio Room!
	_set_state("ending_reveal")
	play_anim("Zombie_Idle", true)
	if eye_light:
		eye_light.light_color = ThemeHelper.COL_CREATURE_EYE
		eye_light.light_energy = 4.6
	if splash_particles:
		splash_particles.emitting = true


func alert_to_position(pos: Vector3) -> void:
	if state in ["dormant", "sighting", "chase", "ending_reveal"]:
		return
	_search_timer = 5.0
	_set_state("investigate")
	_compute_path_to(pos)


func _set_state(new_state: String) -> void:
	if state == new_state:
		return
	if state == "chase" and new_state in ["patrol", "investigate", "hiding_search"]:
		if _was_chasing and not GameState.is_dead:
			_was_chasing = false
	state = new_state
	GameState.creature_state = new_state
	if new_state == "chase":
		_was_chasing = true
		AudioManager.play_monster_sound(true, global_position.distance_to(player.global_position))
		player.add_camera_shake(0.55)
		GameState.vibrate_ms(95)
	if eye_light:
		eye_light.light_color = ThemeHelper.COL_CREATURE_EYE
		eye_light.light_energy = 3.8 if new_state in ["chase", "sighting", "ending_reveal"] else 2.4


func _on_player_noise(pos: Vector3, radius: float) -> void:
	if state in ["dormant", "sighting", "ending_reveal", "hiding_search"]:
		return
	if global_position.distance_to(pos) <= radius and state != "chase":
		alert_to_position(pos)


func _on_player_entered_hiding(spot: Interactable) -> void:
	if state in ["dormant", "sighting", "ending_reveal"]:
		return
	# Fair & tense hiding rule: only ripped out immediately if Al-Ghariq was literally right on top of you (<2.2m)
	var dist := global_position.distance_to(spot.global_position)
	_saw_player_hide = (dist < 2.2 and _time_since_saw_player < 0.65)
	_set_state("hiding_search")
	_search_timer = 6.2
	_compute_path_to(spot.hide_exit_pos)


func _process(delta: float) -> void:
	_twitch_t += delta
	# Unique non-human aquatic skeletal distortion layered smoothly after animation update!
	if skeleton and visible:
		_apply_aquatic_distortion()


func _apply_aquatic_distortion() -> void:
	# Hunched predatory spine + lopsided aquatic shoulder + eerie snapping head twitch!
	var hunch := 0.34 + 0.08 * sin(_twitch_t * 3.1)
	var sway := 0.14 * sin(_twitch_t * 2.3)
	var twitch_pulse := 1.0 if sin(_twitch_t * 17.0) * sin(_twitch_t * 7.3) > 0.78 else 0.0
	var head_roll := 0.24 * sin(_twitch_t * 1.9) + twitch_pulse * 0.32 * sin(_twitch_t * 39.0)
	var head_yaw := 0.18 * cos(_twitch_t * 2.7) + twitch_pulse * 0.25

	var b_s2: int = bone_ids.get("spine_02", -1)
	if b_s2 >= 0:
		var base_q := skeleton.get_bone_pose_rotation(b_s2)
		skeleton.set_bone_pose_rotation(b_s2, base_q * Quaternion.from_euler(Vector3(hunch * 0.65, 0.0, sway)))

	var b_s3: int = bone_ids.get("spine_03", -1)
	if b_s3 >= 0:
		var base_q := skeleton.get_bone_pose_rotation(b_s3)
		skeleton.set_bone_pose_rotation(b_s3, base_q * Quaternion.from_euler(Vector3(hunch * 0.55, 0.0, -sway * 0.7)))

	var b_head: int = bone_ids.get("Head", -1)
	if b_head >= 0:
		var base_q := skeleton.get_bone_pose_rotation(b_head)
		skeleton.set_bone_pose_rotation(b_head, base_q * Quaternion.from_euler(Vector3(-0.22, head_yaw, head_roll)))


func _physics_process(delta: float) -> void:
	if not player or not world:
		return

	# Climax submerged reveal rising slowly from the flooded abyss beneath the lighthouse
	if state == "ending_reveal":
		velocity = Vector3.ZERO
		_climax_rise_t = minf(1.0, _climax_rise_t + delta * 0.22)
		var ep := smoothstep(0.0, 1.0, _climax_rise_t)
		global_position.y = lerpf(-1.75, 0.16, ep)
		if _climax_rise_t > 0.65:
			play_anim("Zombie_Scratch")
		return

	# Brief First Sighting in Mist Alley -> lunges sideways into shadows & disappears!
	if state == "sighting":
		_sighting_timer -= delta
		GameState.danger_level = lerpf(GameState.danger_level, 0.72, clampf(delta * 4.0, 0.0, 1.0))
		if _sighting_timer < 1.1:
			# Dart unnaturally sideways behind fog/building!
			global_position.x -= delta * 6.5
			play_anim("Zombie_Walk_Fwd")
		if _sighting_timer <= 0.0:
			visible = false
			_set_state("dormant")
		return

	if GameState.is_cutscene or GameState.is_modal_open or GameState.is_dead:
		velocity = Vector3.ZERO
		return

	if state == "dormant":
		GameState.danger_level = move_toward(GameState.danger_level, 0.0, delta * 1.4)
		return

	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_repath_timer -= delta
	_moan_timer -= delta

	var dist := global_position.distance_to(player.global_position)
	var can_see := _can_see_player(dist)
	if can_see:
		_time_since_saw_player = 0.0
	else:
		_time_since_saw_player += delta

	if _moan_timer <= 0.0:
		_moan_timer = randf_range(4.2, 7.8) if state != "chase" else randf_range(2.4, 3.9)
		AudioManager.play_monster_sound(state == "chase", dist)

	# Dynamic tension / heartbeat / red vignette danger level
	var prox := clampf(1.0 - (dist - 3.0) / 21.0, 0.0, 1.0)
	var boost := 0.36 if state == "chase" else (0.24 if state == "hiding_search" else 0.0)
	GameState.danger_level = lerpf(GameState.danger_level, clampf(prox * 0.85 + boost, 0.0, 1.0), clampf(delta * 4.2, 0.0, 1.0))

	if dist < 7.0 and not GameState.is_hiding and state == "chase":
		player.add_camera_shake(0.16)

	match state:
		"chase":
			# Controlled horror surge: if Layan runs very far ahead in the corridor, Al-Ghariq stays ominously close behind!
			_surge_timer += delta
			if dist > 18.0 and player.global_position.z < -22.0 and player.global_position.z > -44.0:
				global_position = Vector3(0.0, 0.14, player.global_position.z + 13.5)
				AudioManager.play_monster_sound(true, 10.0)
			if _repath_timer <= 0.0:
				_repath_timer = 0.38
				if can_see and dist < 13.0:
					_path_points = [player.global_position]
					_path_idx = 0
				else:
					_compute_path_to(player.global_position)
			if dist <= ATTACK_RANGE and _attack_cooldown <= 0.0:
				_perform_attack()
			else:
				_follow_path(delta, CHASE_SPEED, true)

		"hiding_search":
			if not GameState.is_hiding:
				_set_state("chase")
			else:
				# Check if Layan gave away her position (moved camera wildly or turned flashlight on!)
				if (_saw_player_hide or GameState.hiding_visibility > 0.86) and dist < 4.5:
					_saw_player_hide = false
					player.force_rip_from_hiding()
					_perform_attack()
					_set_state("chase")
				else:
					_follow_path(delta, INVESTIGATE_SPEED, false)
					if _is_path_finished() or dist < 3.4:
						velocity.x = 0.0
						velocity.z = 0.0
						play_anim("Zombie_Idle")
						_search_timer -= delta
						# Eerie stalking sweep looking right toward Layan's shelter!
						var to_p := player.global_position - global_position
						var look_yaw := atan2(-to_p.x, -to_p.z) + PI
						rig_root.rotation.y = lerp_angle(rig_root.rotation.y, look_yaw + sin(_twitch_t * 2.1) * 0.55, clampf(delta * 4.0, 0.0, 1.0))
						if _search_timer <= 0.0:
							# Danger passed! Al-Ghariq stalks back down corridor so Layan can slip to the Lighthouse!
							GameState.chases_survived += 1
							GameState.set_chase_active(false)
							hiding_danger_passed.emit()
							_set_state("patrol")
							_compute_path_to(world.waypoints[17])

		"investigate":
			if can_see:
				_set_state("chase")
			else:
				_follow_path(delta, INVESTIGATE_SPEED, false)
				if _is_path_finished():
					velocity.x = 0.0
					velocity.z = 0.0
					play_anim("Zombie_Idle")
					_search_timer -= delta
					rig_root.rotation.y += sin(_twitch_t * 2.8) * delta * 1.6
					if _search_timer <= 0.0:
						_set_state("patrol")
						_pick_next_patrol_target()

		"patrol":
			if can_see:
				_set_state("chase")
			else:
				_follow_path(delta, PATROL_SPEED, false)
				if _is_path_finished():
					_search_timer += delta
					play_anim("Zombie_Idle")
					if _search_timer >= 2.4:
						_search_timer = 0.0
						_pick_next_patrol_target()

	if splash_particles:
		splash_particles.emitting = Vector2(velocity.x, velocity.z).length() > 0.45

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5
	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	if is_on_floor() and horiz.length() > 0.25:
		var step_motion := horiz * delta
		if test_move(global_transform, step_motion):
			var up_xform := global_transform
			up_xform.origin.y += 0.34
			if not test_move(up_xform, step_motion):
				global_position.y += 0.34
				move_and_slide()
				move_and_collide(Vector3(0.0, -0.34, 0.0))
				return
	move_and_slide()


func _can_see_player(dist: float) -> bool:
	if GameState.is_hiding or GameState.is_dead or GameState.is_ending:
		return false
	var sight_range := 19.0 if GameState.flashlight_on else (6.5 if GameState.is_crouching else 11.0)
	if dist > sight_range:
		return false
	if dist > 3.6:
		var fwd := Vector3.FORWARD.rotated(Vector3.UP, rig_root.rotation.y - PI)
		var to_p := player.global_position - global_position
		to_p.y = 0.0
		if to_p.length() > 0.1 and fwd.dot(to_p.normalized()) < 0.05:
			return false
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0, 1.65, 0),
		player.global_position + Vector3(0, 1.25, 0),
		1
	)
	var hit := space.intersect_ray(q)
	return hit.is_empty()


func _perform_attack() -> void:
	_attack_cooldown = 2.5
	play_anim("Zombie_Scratch", true)
	GameState.apply_damage(1)


func _follow_path(delta: float, move_speed: float, is_chase: bool = false) -> void:
	if _path_idx >= _path_points.size():
		velocity.x = lerpf(velocity.x, 0.0, delta * 8.0)
		velocity.z = lerpf(velocity.z, 0.0, delta * 8.0)
		return
	var target := _path_points[_path_idx]
	var flat := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	if flat.length() < 0.95:
		_path_idx += 1
		return
	var dir := flat.normalized()
	velocity.x = lerpf(velocity.x, dir.x * move_speed, clampf(delta * 7.5, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, dir.z * move_speed, clampf(delta * 7.5, 0.0, 1.0))
	var target_yaw := atan2(-dir.x, -dir.z) + PI
	rig_root.rotation.y = lerp_angle(rig_root.rotation.y, target_yaw, clampf(delta * 8.5, 0.0, 1.0))
	if _attack_cooldown < 1.8:
		# Always use distorted aquatic shambling / lunging animation (never normal human sprint!)
		play_anim("Zombie_Walk_Fwd")
		anim_player.speed_scale = 1.68 if is_chase else (1.18 if state in ["investigate", "hiding_search"] else 0.92)


func _is_path_finished() -> bool:
	return _path_idx >= _path_points.size()


func _pick_next_patrol_target() -> void:
	var pool := [16, 17, 18, 19, 20, 22, 24]
	var idx: int = pool[randi() % pool.size()]
	_compute_path_to(world.waypoints[idx])


func _nearest_waypoint(pos: Vector3) -> int:
	var best := 0
	var best_d := 1e9
	var max_n := world.waypoints.size() if GameState.floodgate_open else 16
	for i in range(max_n):
		var d := pos.distance_squared_to(world.waypoints[i])
		if d < best_d:
			best_d = d
			best = i
	return best


func _compute_path_to(goal_pos: Vector3) -> void:
	var start_i := _nearest_waypoint(global_position)
	var goal_i := _nearest_waypoint(goal_pos)
	var n_count := world.waypoints.size()

	var dist_arr: Array[float] = []
	var prev_arr: Array[int] = []
	var visited: Array[bool] = []
	for i in range(n_count):
		dist_arr.append(1e9)
		prev_arr.append(-1)
		visited.append(false)
	dist_arr[start_i] = 0.0

	for _step in range(n_count):
		var u := -1
		var best := 1e9
		for i in range(n_count):
			if not visited[i] and dist_arr[i] < best:
				best = dist_arr[i]
				u = i
		if u == -1 or u == goal_i:
			break
		visited[u] = true
		var edges: Array = world.waypoint_edges.get(u, [])
		for v in edges:
			if v >= 16 and not GameState.floodgate_open:
				continue
			var w := world.waypoints[u].distance_to(world.waypoints[v])
			if dist_arr[u] + w < dist_arr[v]:
				dist_arr[v] = dist_arr[u] + w
				prev_arr[v] = u

	var rev: Array[Vector3] = []
	var cur := goal_i
	while cur != -1:
		rev.append(world.waypoints[cur])
		if cur == start_i:
			break
		cur = prev_arr[cur]
	rev.reverse()
	rev.append(goal_pos)
	_path_points = rev
	_path_idx = 0


func play_anim(anim_name: String, force: bool = false) -> void:
	if not anim_player or not anim_player.has_animation(anim_name):
		return
	if _current_anim == anim_name and not force and anim_player.is_playing():
		return
	_current_anim = anim_name
	anim_player.speed_scale = 1.0
	anim_player.play(anim_name, 0.25)
