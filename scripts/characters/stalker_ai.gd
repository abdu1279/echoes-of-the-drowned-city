extends CharacterBody3D
class_name StalkerAI

const PATROL_SPEED := 2.45
const INVESTIGATE_SPEED := 3.2
const CHASE_SPEED := 4.85
const FINAL_CHASE_SPEED := 5.15
const ATTACK_RANGE := 1.75
const GRAVITY := 18.0

var world: FloodedCityWorld
var player: PlayerController

var rig_root: Node3D
var anim_player: AnimationPlayer
var eye_light: OmniLight3D

var state: String = "dormant"  # dormant, patrol, investigate, chase, final_chase, ending_stopped
var _current_anim: String = ""
var _path_points: Array[Vector3] = []
var _path_idx: int = 0
var _repath_timer: float = 0.0
var _investigate_pos: Vector3 = Vector3.ZERO
var _search_timer: float = 0.0
var _moan_timer: float = 4.0
var _attack_cooldown: float = 0.0
var _time_since_saw_player: float = 99.0
var _saw_player_hide: bool = false
var _was_chasing: bool = false
var _speed_multiplier: float = 1.0


func _ready() -> void:
	name = "DrownedStalker"
	collision_layer = 4
	collision_mask = 1
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.95
	col.shape = cap
	col.position.y = 0.98
	add_child(col)

	var rig := CharacterRigHelper.build_stalker_rig()
	rig_root = rig["root"]
	anim_player = rig["anim_player"]
	eye_light = rig["eye_light"]
	add_child(rig_root)
	play_anim("Zombie_Idle")


func setup(p_world: FloodedCityWorld, p_player: PlayerController) -> void:
	world = p_world
	player = p_player
	player.noise_emitted.connect(_on_player_noise)
	player.entered_hiding.connect(_on_player_entered_hiding)
	# Start lurking silently in the fog near the northern flooded avenue
	global_position = Vector3(-5.2, 0.2, -10.5)
	visible = false


func awaken(alert_pos: Vector3 = Vector3.ZERO) -> void:
	if state != "dormant":
		if alert_pos != Vector3.ZERO:
			alert_to_position(alert_pos)
		return
	visible = true
	GameState.stalker_active = true
	AudioManager.play_monster_sound(true, 12.0)
	if alert_pos != Vector3.ZERO:
		_set_state("investigate")
		_investigate_pos = alert_pos
		_compute_path_to(alert_pos)
	else:
		_set_state("patrol")
		_pick_next_patrol_target()


func escalate_difficulty(repaired_count: int) -> void:
	_speed_multiplier = 1.0 + repaired_count * 0.06


func alert_to_position(pos: Vector3) -> void:
	if state == "dormant":
		awaken(pos)
		return
	if state in ["chase", "final_chase", "ending_stopped"]:
		return
	_investigate_pos = pos
	_search_timer = 5.5
	_set_state("investigate")
	_compute_path_to(pos)


func start_final_chase() -> void:
	visible = true
	GameState.stalker_active = true
	# Position behind the Seawall Plaza if too far away so the climax chase is always thrilling!
	if global_position.distance_to(player.global_position) > 22.0 or global_position.z < -15.5:
		global_position = Vector3(0.0, 0.2, -2.0)
	_set_state("final_chase")
	AudioManager.play_monster_sound(true, 4.0)


func freeze_at_pier_edge_for_ending() -> void:
	_set_state("ending_stopped")
	global_position = Vector3(0.0, 0.55, -42.5)
	look_at(Vector3(0.0, 0.55, -55.0), Vector3.UP)
	play_anim("Zombie_Scratch", true)


func _set_state(new_state: String) -> void:
	if state == new_state:
		return
	if state == "chase" and new_state in ["patrol", "investigate"]:
		if _was_chasing and not GameState.is_dead:
			GameState.chases_survived += 1
			_was_chasing = false
	state = new_state
	GameState.stalker_state = new_state
	if new_state == "chase":
		_was_chasing = true
		AudioManager.play_monster_sound(true, global_position.distance_to(player.global_position))
		player.add_camera_shake(0.55)
		GameState.vibrate_ms(95)
	if eye_light:
		eye_light.light_color = Color(1.0, 0.22, 0.20) if new_state in ["chase", "final_chase"] else Color(0.28, 0.88, 0.82)
		eye_light.light_energy = 2.4 if new_state in ["chase", "final_chase"] else 1.15


func _on_player_noise(pos: Vector3, radius: float) -> void:
	if state in ["dormant", "final_chase", "ending_stopped"]:
		return
	if global_position.distance_to(pos) <= radius:
		if state != "chase":
			alert_to_position(pos)


func _on_player_entered_hiding(spot: Interactable) -> void:
	# Fair horror rule: if the Stalker had clear sight of you in the last 1.3s, it knows which cabinet you entered!
	_saw_player_hide = (_time_since_saw_player < 1.35 and global_position.distance_to(spot.global_position) < 15.0)
	if not _saw_player_hide and state == "chase":
		# Lost sight just before hiding -> walks near cabinet, searches tensely, then leaves!
		_investigate_pos = spot.hide_exit_pos
		_search_timer = 4.2
		_set_state("investigate")
		_compute_path_to(_investigate_pos)


func _physics_process(delta: float) -> void:
	if not player or not world:
		return

	if state == "ending_stopped":
		velocity = Vector3.ZERO
		if not anim_player.is_playing():
			play_anim("Zombie_Idle")
		return

	if GameState.is_cutscene or GameState.is_modal_open or GameState.is_dead:
		velocity = Vector3.ZERO
		return

	# Auto-awaken if player walks deep into the flooded square even before Breaker #1
	if state == "dormant":
		if player.global_position.z < 1.0:
			awaken(Vector3(0.0, 0.2, 3.0))
		GameState.danger_level = move_toward(GameState.danger_level, 0.0, delta)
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

	# Ambient eerie stalker vocalizations
	if _moan_timer <= 0.0:
		_moan_timer = randf_range(4.8, 9.5) if state != "chase" else randf_range(2.6, 4.4)
		AudioManager.play_monster_sound(state in ["chase", "final_chase"], dist)

	# Update HUD/Audio dynamic danger level (0..1)
	var prox := clampf(1.0 - (dist - 3.5) / 22.0, 0.0, 1.0)
	var state_boost := 0.35 if state in ["chase", "final_chase"] else (0.14 if state == "investigate" else 0.0)
	var target_danger := clampf(prox * 0.85 + state_boost, 0.0, 1.0)
	GameState.danger_level = lerpf(GameState.danger_level, target_danger, clampf(delta * 4.0, 0.0, 1.0))

	# Subtle terror tremor when monster stalks very close
	if dist < 6.5 and not GameState.is_hiding and state in ["chase", "final_chase"]:
		player.add_camera_shake(0.14)

	match state:
		"patrol":
			if can_see:
				_set_state("chase")
			else:
				_follow_path(delta, PATROL_SPEED * _speed_multiplier)
				if _is_path_finished():
					_search_timer += delta
					play_anim("Zombie_Idle")
					if _search_timer >= 2.2:
						_search_timer = 0.0
						_pick_next_patrol_target()

		"investigate":
			if can_see:
				_set_state("chase")
			elif GameState.is_hiding and _saw_player_hide and dist < 2.6:
				# Caught hiding in plain sight!
				_saw_player_hide = false
				player.force_rip_from_hiding()
				_perform_attack()
				_set_state("chase")
			else:
				_follow_path(delta, INVESTIGATE_SPEED * _speed_multiplier)
				if _is_path_finished():
					velocity.x = 0.0
					velocity.z = 0.0
					play_anim("Zombie_Idle")
					_search_timer -= delta
					# Slowly look side-to-side while searching!
					rig_root.rotation.y += sin(Time.get_ticks_msec() * 0.0025) * delta * 1.4
					if _search_timer <= 0.0:
						_set_state("patrol")
						_pick_next_patrol_target()

		"chase":
			if GameState.is_hiding and not _saw_player_hide:
				_set_state("investigate")
				_search_timer = 3.8
			elif _time_since_saw_player > 5.5 and dist > 14.0:
				_investigate_pos = player.global_position
				_search_timer = 4.0
				_set_state("investigate")
				_compute_path_to(_investigate_pos)
			else:
				if _repath_timer <= 0.0:
					_repath_timer = 0.45
					if can_see and dist < 12.0:
						_path_points = [player.global_position]
						_path_idx = 0
					else:
						_compute_path_to(player.global_position)
				if dist <= ATTACK_RANGE and _attack_cooldown <= 0.0:
					if GameState.is_hiding and _saw_player_hide:
						player.force_rip_from_hiding()
					_perform_attack()
				else:
					_follow_path(delta, CHASE_SPEED * _speed_multiplier, true)

		"final_chase":
			if _repath_timer <= 0.0:
				_repath_timer = 0.35
				if global_position.z < -15.0 and player.global_position.z < -15.0:
					_path_points = [player.global_position]
					_path_idx = 0
				else:
					_compute_path_to(player.global_position)
			if dist <= ATTACK_RANGE and _attack_cooldown <= 0.0:
				_perform_attack()
			else:
				_follow_path(delta, FINAL_CHASE_SPEED, true)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5
	move_and_slide()


func _can_see_player(dist: float) -> bool:
	if GameState.is_hiding or GameState.is_dead:
		return false
	# Flashlight makes you visible from far away; turning it off + crouching makes you stealthy!
	var sight_range := 20.0 if GameState.flashlight_on else (7.0 if GameState.is_crouching else 11.5)
	if dist > sight_range:
		return false
	# Instant close-quarters proximity detection
	if dist > 3.8:
		var fwd := Vector3.FORWARD.rotated(Vector3.UP, rig_root.rotation.y - PI)
		var to_p := (player.global_position - global_position)
		to_p.y = 0.0
		if to_p.length() > 0.1 and fwd.dot(to_p.normalized()) < 0.08:
			return false
	# Physics Line-of-Sight raycast against environment walls (layer 1)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0, 1.55, 0),
		player.global_position + Vector3(0, 1.25, 0),
		1
	)
	var hit := space.intersect_ray(q)
	return hit.is_empty()


func _perform_attack() -> void:
	_attack_cooldown = 2.6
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
	rig_root.rotation.y = lerp_angle(rig_root.rotation.y, target_yaw, clampf(delta * 8.0, 0.0, 1.0))
	if _attack_cooldown < 1.9:
		if is_chase:
			play_anim("Sprint" if anim_player.has_animation("Sprint") else "Zombie_Walk_Fwd")
			anim_player.speed_scale = 0.96
		else:
			play_anim("Zombie_Walk_Fwd")
			anim_player.speed_scale = 1.15 if state == "investigate" else 0.95


func _is_path_finished() -> bool:
	return _path_idx >= _path_points.size()


func _pick_next_patrol_target() -> void:
	# Patrol across city streets, West Alley, and East Courtyard (nodes 1..21)
	var patrol_pool := [1, 2, 4, 5, 6, 7, 8, 9, 13, 14, 15, 18, 19, 20]
	var idx: int = patrol_pool[randi() % patrol_pool.size()]
	_compute_path_to(world.waypoints[idx])


func _nearest_waypoint(pos: Vector3) -> int:
	var best := 0
	var best_d := 1e9
	var max_n := world.waypoints.size() if GameState.gate_unlocked else 22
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

	# Clean Dijkstra shortest path over connected coastal street/alley graph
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
			if v >= 22 and not GameState.gate_unlocked:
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
