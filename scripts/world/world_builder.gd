extends Node3D
class_name FloodedCityWorld

const BASE_WATER_LEVEL := 0.14
const CHASE_WATER_LEVEL := 0.42

var world_env: WorldEnvironment
var moon_light: DirectionalLight3D
var water_mesh: MeshInstance3D
var water_mat: ShaderMaterial

var lighthouse_pivot: Node3D
var lighthouse_spot_a: SpotLight3D
var lighthouse_spot_b: SpotLight3D
var lighthouse_cone_a: MeshInstance3D
var lighthouse_cone_b: MeshInstance3D
var lighthouse_glass_mat: StandardMaterial3D
var ending_spot: SpotLight3D

var gate_left_pivot: Node3D
var gate_right_pivot: Node3D
var gate_blocker: StaticBody3D
var gate_conduit_mat: StandardMaterial3D
var generator_light: OmniLight3D
var generator_sparks: CPUParticles3D
var _gen_status_mats: Array[StandardMaterial3D] = []

var police_red_light: OmniLight3D
var police_red_bulb: StandardMaterial3D
var ambulance_red_bulb: StandardMaterial3D
var chase_red_lights: Array[OmniLight3D] = []
var chase_red_mats: Array[StandardMaterial3D] = []

var _flicker_lamps: Array[Dictionary] = []
var _floating_debris: Array[Dictionary] = []
var _fog_planes: Array[MeshInstance3D] = []

var _lightning_timer: float = 13.0
var _lightning_flash: float = 0.0
var _gate_opening: bool = false
var _gate_open_progress: float = 0.0
var _lighthouse_cyan_mode: bool = false
var _time: float = 0.0

var _materials: Dictionary = {}
var _scene_cache: Dictionary = {}
var _submesh_cache: Dictionary = {}

# Connected 26-node coastal city / station / generator / chase corridor / lighthouse waypoint graph
# Nodes 0..15: South Avenue, Rescue Station, Generator Yard (pre-floodgate)
# Nodes 16..25: Mist Alley, Narrow Chase Corridor, Shelters, Lighthouse approach (unlocked when floodgate opens!)
var waypoints: Array[Vector3] = [
	# 0-5: South & Central Main Flooded Street
	Vector3(0.0, 0.2, 26.0),      # 0: Arrival Causeway
	Vector3(0.0, 0.1, 20.0),      # 1: Police Car Crossing
	Vector3(-2.0, 0.1, 14.0),     # 2: South-West Street
	Vector3(2.0, 0.1, 11.5),      # 3: South-East Street
	Vector3(0.0, 0.1, 6.0),       # 4: Central Intersection
	Vector3(0.0, 0.1, -1.5),      # 5: North Street
	Vector3(0.0, 0.1, -8.5),      # 6: Before Floodgate
	# 7-10: West Rescue Station Exterior & Interior
	Vector3(-8.2, 0.1, 10.5),     # 7: Outside Rescue Door
	Vector3(-13.2, 0.25, 10.5),   # 8: Inside Rescue Lobby
	Vector3(-17.8, 0.25, 8.2),    # 9: Inside Rescue Map Room
	Vector3(-17.5, 0.25, 13.0),   # 10: Inside Rescue Safe Corner
	# 11-15: East Generator Substation
	Vector3(8.5, 0.1, 4.0),       # 11: Outside Generator Gate
	Vector3(14.5, 0.25, 4.0),     # 12: Generator Courtyard Center
	Vector3(18.5, 0.25, 6.2),     # 13: Near Cyan Switch
	Vector3(18.5, 0.25, 3.4),     # 14: Near Orange Switch
	Vector3(18.5, 0.25, 0.8),     # 15: Near Red Switch
	# 16-25: North Mist Alley & Narrow Flooded Chase Corridor (unlocked with Floodgate!)
	Vector3(0.0, 0.1, -14.5),     # 16: Just past Floodgate
	Vector3(-1.5, 0.1, -19.5),    # 17: Mist Alley South
	Vector3(1.5, 0.1, -24.5),     # 18: Before Damaged Ambulance
	Vector3(1.8, 0.1, -28.0),     # 19: Opposite Damaged Ambulance
	Vector3(0.0, 0.1, -32.5),     # 20: Mid Chase Corridor
	Vector3(4.5, 0.1, -33.5),     # 21: Outside Storage Room
	Vector3(-1.2, 0.1, -37.5),    # 22: Near Maintenance Tunnel
	Vector3(-4.5, 0.1, -39.0),    # 23: Outside Maintenance Tunnel
	Vector3(0.0, 0.1, -43.5),     # 24: North End of Corridor
	Vector3(0.0, 0.45, -47.5),    # 25: Lighthouse Pier Bridge
]

var waypoint_edges: Dictionary = {
	0: [1],
	1: [0, 2, 3],
	2: [1, 3, 4, 7],
	3: [1, 2, 4, 11],
	4: [2, 3, 5, 7, 11],
	5: [4, 6],
	6: [5],
	7: [2, 4, 8],
	8: [7, 9, 10],
	9: [8, 10],
	10: [8, 9],
	11: [3, 4, 12],
	12: [11, 13, 14, 15],
	13: [12, 14],
	14: [12, 13, 15],
	15: [12, 14],
	16: [6, 17],
	17: [16, 18],
	18: [17, 19],
	19: [18, 20],
	20: [19, 21, 22],
	21: [20],
	22: [20, 23, 24],
	23: [22],
	24: [22, 25],
	25: [24],
}


func build_world(is_menu_preview: bool = false) -> void:
	_build_pbr_materials()
	_setup_environment_and_sky()
	_build_floodwater_basin()
	_build_terrain_and_roads()
	_build_coastal_architecture()
	_build_rescue_station_interior(is_menu_preview)
	_build_generator_substation(is_menu_preview)
	_build_floodgate_and_seawall()
	_build_chase_corridor_and_shelters(is_menu_preview)
	_build_lighthouse_and_radio_room(is_menu_preview)
	_build_street_lighting_and_signs()
	_build_vehicles_debris_and_fog(is_menu_preview)
	if not is_menu_preview:
		_build_collectible_batteries()
	apply_graphics_quality(GameState.graphics_quality)
	apply_brightness(GameState.screen_brightness)


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	return null


func _make_pbr(tex_folder: String, tint: Color, uv_scale: Vector3, rough_mult: float = 0.65, metal: float = 0.05) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough_mult
	m.metallic = metal
	m.uv1_scale = uv_scale
	m.uv1_triplanar = true
	var base := "res://assets/textures/%s/" % tex_folder
	var alb := _load_tex(base + "albedo.jpg")
	var nor := _load_tex(base + "normal.jpg")
	var rgh := _load_tex(base + "roughness.jpg")
	if alb:
		m.albedo_texture = alb
	if nor:
		m.normal_enabled = true
		m.normal_texture = nor
		m.normal_scale = 1.15
	if rgh:
		m.roughness_texture = rgh
	return m


func _build_pbr_materials() -> void:
	# Strictly adhering to the exact 15-color dark cinematic horror palette!
	_materials["asphalt"] = _make_pbr("asphalt_02", Color(0.24, 0.30, 0.37), Vector3(0.26, 0.26, 0.26), 0.22, 0.14)
	_materials["brick_moss"] = _make_pbr("brick_moss_001", Color(0.32, 0.38, 0.43), Vector3(0.34, 0.34, 0.34), 0.56, 0.04)
	# Sleek weathered smooth concrete (uses weathered plaster/asphalt micro-grain instead of large studded polka-dot bumps!)
	_materials["concrete"] = _make_pbr("blue_plaster_weathered", Color(0.31, 0.37, 0.43), Vector3(0.42, 0.42, 0.42), 0.52, 0.05)
	_materials["concrete_floor"] = _make_pbr("asphalt_02", Color(0.28, 0.34, 0.40), Vector3(0.45, 0.45, 0.45), 0.40, 0.08)
	_materials["plaster_navy"] = _make_pbr("blue_plaster_weathered", Color(0.22, 0.32, 0.42), Vector3(0.24, 0.24, 0.24), 0.58, 0.04)
	_materials["plaster_rust"] = _make_pbr("blue_plaster_weathered", Color(0.42, 0.29, 0.24), Vector3(0.24, 0.24, 0.24), 0.62, 0.04)
	_materials["wet_steel"] = _make_pbr("box_profile_metal_sheet", Color(0.33, 0.38, 0.42), Vector3(0.36, 0.36, 0.36), 0.34, 0.54)
	_materials["rust_steel"] = _make_pbr("box_profile_metal_sheet", Color(0.42, 0.24, 0.18), Vector3(0.36, 0.36, 0.36), 0.48, 0.44)
	_materials["wood_planks"] = _make_pbr("black_painted_planks", Color(0.32, 0.30, 0.30), Vector3(0.40, 0.40, 0.40), 0.44, 0.04)

	var win_dark := StandardMaterial3D.new()
	win_dark.albedo_color = Color(0.02, 0.05, 0.08)
	win_dark.roughness = 0.08
	win_dark.metallic = 0.55
	_materials["window_dark"] = win_dark

	var win_cyan := StandardMaterial3D.new()
	win_cyan.albedo_color = Color(0.05, 0.13, 0.20)
	win_cyan.roughness = 0.12
	win_cyan.metallic = 0.45
	win_cyan.emission_enabled = true
	win_cyan.emission = ThemeHelper.COL_COLD_OCEAN
	win_cyan.emission_energy_multiplier = 0.45
	_materials["window_cyan"] = win_cyan


func _exit_tree() -> void:
	_scene_cache.clear()
	_submesh_cache.clear()
	_materials.clear()


func _setup_environment_and_sky() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_shader := load("res://shaders/storm_sky.gdshader")
	if sky_shader:
		var smat := ShaderMaterial.new()
		smat.shader = sky_shader
		sky.sky_material = smat
		_materials["sky_mat"] = smat
	else:
		var psky := ProceduralSkyMaterial.new()
		psky.sky_top_color = ThemeHelper.COL_SHADOW_BLACK
		psky.sky_horizon_color = ThemeHelper.COL_DEEP_NAVY
		sky.sky_material = psky
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.14, 0.26, 0.39)  # Cold midnight ocean ambient
	env.ambient_light_energy = 0.90
	env.ambient_light_sky_contribution = 0.32

	# Deep midnight blue-gray fog (#071426 -> #123B5A -> #718692)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.068, 0.145, 0.220)
	env.fog_light_energy = 0.96
	env.fog_density = 0.022
	env.fog_sky_affect = 0.88

	# Calibrated ACES Filmic grading + subtle crisp bloom (keeps switch colors & eyes vivid, zero white clipping!)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.18
	env.glow_enabled = true
	env.glow_intensity = 0.56
	env.glow_strength = 0.86
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 1.05
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.96

	world_env.environment = env
	add_child(world_env)

	# Cold blue moonlight pouring from the stormy midnight sky
	moon_light = DirectionalLight3D.new()
	moon_light.name = "MoonLight"
	moon_light.light_color = Color(0.42, 0.66, 0.88)
	moon_light.light_energy = 0.96
	moon_light.shadow_enabled = false
	moon_light.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	add_child(moon_light)


func _build_floodwater_basin() -> void:
	water_mesh = MeshInstance3D.new()
	water_mesh.name = "FloodWaterSurface"
	var pm := PlaneMesh.new()
	pm.size = Vector2(260.0, 280.0)
	pm.subdivide_width = 64
	pm.subdivide_depth = 64
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water_flood.gdshader")
	pm.material = water_mat
	water_mesh.mesh = pm
	water_mesh.position = Vector3(0.0, BASE_WATER_LEVEL, -16.0)
	add_child(water_mesh)

	var seabed := MeshInstance3D.new()
	var sbm := PlaneMesh.new()
	sbm.size = Vector2(260.0, 280.0)
	var sbmat := StandardMaterial3D.new()
	sbmat.albedo_color = ThemeHelper.COL_SHADOW_BLACK
	sbmat.roughness = 0.95
	sbm.material = sbmat
	seabed.mesh = sbm
	seabed.position = Vector3(0.0, -1.8, -16.0)
	add_child(seabed)


func _add_box(parent: Node, pos: Vector3, sz: Vector3, mat: Material, with_collision: bool = true, rot_y: float = 0.0, box_name: String = "Block") -> Node3D:
	var holder: Node3D
	if with_collision:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = sz
		col.shape = shape
		sb.add_child(col)
		holder = sb
	else:
		holder = Node3D.new()
	holder.name = box_name
	holder.position = pos
	holder.rotation.y = rot_y
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	holder.add_child(mi)
	parent.add_child(holder)
	return holder


func _add_invisible_wall(pos: Vector3, sz: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	sb.add_child(col)
	add_child(sb)


func _instantiate_model(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	if not _scene_cache.has(path):
		_scene_cache[path] = load(path)
	var sc: PackedScene = _scene_cache[path]
	return sc.instantiate() if sc else null


func _place_model(path: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, parent: Node = null, collider_size: Vector3 = Vector3.ZERO, tint: Color = Color.WHITE) -> Node3D:
	var inst := _instantiate_model(path)
	if not inst:
		return null
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = scl
	if tint != Color.WHITE:
		CharacterRigHelper._tint_all_meshes(inst, tint, 0.36)
	(parent if parent else self).add_child(inst)
	if collider_size != Vector3.ZERO:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var col := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = collider_size
		col.shape = sh
		col.position.y = collider_size.y * 0.5
		sb.add_child(col)
		sb.position = pos
		sb.rotation_degrees = rot_deg
		(parent if parent else self).add_child(sb)
	return inst


func _get_modular_mesh(gltf_path: String, node_name: String) -> Mesh:
	var key := gltf_path + "::" + node_name
	if _submesh_cache.has(key):
		return _submesh_cache[key]
	var inst := _instantiate_model(gltf_path)
	if not inst:
		return null
	var found := _find_mesh_recursive(inst, node_name)
	var m: Mesh = found.mesh if found else null
	inst.free()
	_submesh_cache[key] = m
	return m


func _find_mesh_recursive(n: Node, target: String) -> MeshInstance3D:
	if n is MeshInstance3D and n.name == target:
		return n
	for c in n.get_children():
		var r := _find_mesh_recursive(c, target)
		if r:
			return r
	return null


func _place_submesh(gltf_path: String, node_name: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, parent: Node = null) -> MeshInstance3D:
	var m := _get_modular_mesh(gltf_path, node_name)
	if not m:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	(parent if parent else self).add_child(mi)
	return mi


func _create_volumetric_cone(radius: float, height: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.14
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 14
	cm.cap_top = false
	cm.cap_bottom = false
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/light_cone.gdshader")
	sm.set_shader_parameter("beam_color", col)
	cm.material = sm
	mi.mesh = cm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _place_neon_sign(tex_path: String, pos: Vector3, sz: Vector2, rot_deg: Vector3, glow_col: Color, glow_power: float = 2.6, flicker: float = 0.35) -> MeshInstance3D:
	var tex := _load_tex(tex_path)
	if not tex:
		return null
	# Metal backing frame
	_add_box(self, pos - Vector3(0, 0, 0.06).rotated(Vector3.UP, deg_to_rad(rot_deg.y)), Vector3(sz.x + 0.14, sz.y + 0.14, 0.08), _materials["wet_steel"], false, deg_to_rad(rot_deg.y))
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = sz
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/neon_sign.gdshader")
	sm.set_shader_parameter("sign_tex", tex)
	sm.set_shader_parameter("glow_tint", glow_col)
	sm.set_shader_parameter("glow_strength", glow_power)
	sm.set_shader_parameter("flicker_amount", flicker)
	sm.set_shader_parameter("flicker_seed", randf_range(0.5, 16.0))
	qm.material = sm
	mi.mesh = qm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _build_terrain_and_roads() -> void:
	# Continuous wet coastal asphalt roadbed from Arrival (+34) through Chase Corridor (-47)
	_add_box(self, Vector3(0.0, -0.5, -6.0), Vector3(56.0, 1.0, 86.0), _materials["asphalt"], true, 0.0, "FloodedRoadbed")

	# Slightly elevated arrival curb platform (Z: 25.5..33.5) with genuine smooth sloped ramp into flooded avenue
	_add_box(self, Vector3(0.0, 0.09, 29.5), Vector3(11.0, 0.18, 8.0), _materials["concrete"], true)
	_add_ramp(Vector3(0.0, 0.09, 24.8), Vector3(11.0, 0.18, 1.8), Vector3(6.0, 0.0, 0.0), _materials["concrete"])
	# Arrival south/side water safety boundaries
	_add_invisible_wall(Vector3(0.0, 1.8, 33.4), Vector3(22.0, 3.6, 0.8))
	_add_invisible_wall(Vector3(-10.6, 1.8, 28.0), Vector3(0.8, 3.6, 12.0))
	_add_invisible_wall(Vector3(10.6, 1.8, 28.0), Vector3(0.8, 3.6, 12.0))

	# Wet stone sidewalks framing the Main Flooded Street (leaving clean sloped ramps at Rescue & Generator openings!)
	_add_box(self, Vector3(-9.8, 0.11, 19.5), Vector3(2.4, 0.22, 10.5), _materials["concrete"], true)
	_add_box(self, Vector3(-9.8, 0.11, -3.5), Vector3(2.4, 0.22, 16.0), _materials["concrete"], true)
	_add_box(self, Vector3(9.8, 0.11, 17.5), Vector3(2.4, 0.22, 14.5), _materials["concrete"], true)
	_add_box(self, Vector3(9.8, 0.11, -6.5), Vector3(2.4, 0.22, 9.5), _materials["concrete"], true)

	# Genuine smooth walkable sloped ramps into West Rescue Station (Z=10.5) & East Generator (Z=4.0)
	_add_ramp(Vector3(-9.9, 0.06, 10.5), Vector3(2.6, 0.20, 4.4), Vector3(0.0, 0.0, -6.2), _materials["concrete"])
	_add_ramp(Vector3(9.9, 0.06, 4.0), Vector3(2.6, 0.20, 5.2), Vector3(0.0, 0.0, 6.2), _materials["concrete"])
	# Smooth sloped entry ramps into East Storage Room (Z=-33.5) & West Maintenance Tunnel (Z=-39.0)
	_add_ramp(Vector3(6.8, 0.06, -33.5), Vector3(2.0, 0.18, 4.2), Vector3(0.0, 0.0, 8.0), _materials["concrete"])
	_add_ramp(Vector3(-7.0, 0.02, -39.0), Vector3(1.8, 0.14, 4.0), Vector3(0.0, 0.0, -4.5), _materials["concrete"])

	# Manhole covers along flooded street
	var manhole_path := "res://assets/models/polyhaven/water_manhole_cover/water_manhole_cover_1k.gltf"
	for mpos in [Vector3(0.0, 0.02, 16.0), Vector3(-1.8, 0.02, 3.5), Vector3(1.2, 0.02, -16.5), Vector3(0.0, 0.02, -31.0)]:
		_place_model(manhole_path, mpos, Vector3(0, randf_range(0, 180), 0), Vector3.ONE * 1.15)

	# Lighthouse Quay Bridge (Z: -44.2..-49.2) sloping smoothly from roadbed (Y=0.0) up into Lighthouse Radio Room (Y=0.46)!
	_add_ramp(Vector3(0.0, 0.12, -45.5), Vector3(6.8, 0.24, 3.8), Vector3(7.2, 0.0, 0.0), _materials["concrete"])
	_add_box(self, Vector3(0.0, 0.23, -48.0), Vector3(7.2, 0.46, 2.6), _materials["concrete"], true)
	_add_invisible_wall(Vector3(-3.8, 1.8, -46.8), Vector3(0.6, 3.6, 5.2))
	_add_invisible_wall(Vector3(3.8, 1.8, -46.8), Vector3(0.6, 3.6, 5.2))


func _add_ramp(pos: Vector3, sz: Vector3, rot_deg: Vector3, mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.position = pos
	sb.rotation_degrees = rot_deg
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	col.shape = sh
	sb.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	sb.add_child(mi)
	add_child(sb)


func _build_coastal_architecture() -> void:
	var apt_path := "res://assets/models/polyhaven/modular_urban_apartments_facade/modular_urban_apartments_facade_1k.gltf"
	var fac_path := "res://assets/models/polyhaven/modular_factory_facade/modular_factory_facade_1k.gltf"
	var ac_path := "res://assets/models/polyhaven/exterior_aircon_unit/exterior_aircon_unit_1k.gltf"

	# === SOUTH AVENUE WEST & EAST COASTAL BUILDINGS ===
	_build_apartment_block(Vector3(-14.2, 0.0, 20.5), Vector3(6.2, 12.0, 9.0), _materials["plaster_navy"], apt_path, true)
	_build_apartment_block(Vector3(-14.2, 0.0, -3.5), Vector3(6.2, 11.5, 16.0), _materials["brick_moss"], apt_path, true)
	_build_apartment_block(Vector3(14.2, 0.0, 17.5), Vector3(6.2, 12.5, 15.0), _materials["plaster_rust"], apt_path, false)
	_build_apartment_block(Vector3(14.2, 0.0, -6.5), Vector3(6.2, 10.5, 9.0), _materials["plaster_navy"], apt_path, false)

	# Rusted exterior AC units on building facades for gritty coastal realism
	for ac_spec in [
		[Vector3(-10.9, 3.2, 18.5), Vector3(0, 90, 0)],
		[Vector3(-10.9, 3.4, -2.5), Vector3(0, 90, 0)],
		[Vector3(10.9, 3.1, 14.2), Vector3(0, -90, 0)],
		[Vector3(-7.7, 3.4, -22.5), Vector3(0, 90, 0)],
		[Vector3(7.7, 3.2, -26.5), Vector3(0, -90, 0)],
	]:
		_place_submesh(ac_path, "exterior_aircon_unit_rusted", ac_spec[0], ac_spec[1], Vector3.ONE * 1.1)

	# === DISTANT HALF-SUBMERGED FLOODED CITY SKYLINE (gives huge atmospheric depth in fog!) ===
	var skyline := [
		[Vector3(-34, -1.5, 10), Vector3(11, 20, 12), "plaster_navy"],
		[Vector3(34, -1.5, 12), Vector3(12, 22, 12), "concrete"],
		[Vector3(-28, -1.5, -24), Vector3(13, 24, 14), "brick_moss"],
		[Vector3(28, -1.5, -28), Vector3(14, 26, 13), "plaster_navy"],
		[Vector3(-24, -2.0, -50), Vector3(13, 23, 12), "concrete"],
		[Vector3(24, -2.0, -52), Vector3(14, 25, 12), "plaster_rust"],
		[Vector3(-34, -2.0, -78), Vector3(16, 28, 14), "plaster_navy"],
		[Vector3(34, -2.0, -80), Vector3(16, 30, 14), "concrete"],
	]
	for s in skyline:
		var p: Vector3 = s[0]
		var sz: Vector3 = s[1]
		_add_box(self, p + Vector3(0, sz.y * 0.5, 0), sz, _materials[s[2]], false)
		# Tiny distant cyan coastal beacon window on 3 towers
		if p.z < -20.0:
			_add_box(self, p + Vector3(0, sz.y * 0.72, sz.z * 0.52), Vector3(1.2, 1.6, 0.14), _materials["window_cyan"], false)

	# Industrial backdrop behind East Generator Substation
	_add_box(self, Vector3(26.5, 5.2, 4.0), Vector3(5.5, 10.4, 18.0), _materials["concrete"], true)
	_add_box(self, Vector3(26.5, 10.6, 4.0), Vector3(6.0, 0.6, 18.6), _materials["wet_steel"], false)
	for gz in [0.0, 4.0, 8.0]:
		_place_submesh(fac_path, "window_centered_medium_02", Vector3(23.6, 5.2, gz), Vector3(0, -90, 0), Vector3.ONE * 1.2)


func _build_apartment_block(base_pos: Vector3, sz: Vector3, wall_mat: Material, apt_path: String, face_east: bool) -> void:
	_add_box(self, base_pos + Vector3(0, sz.y * 0.5, 0), sz, wall_mat, true, 0.0, "CoastalBuilding")
	_add_box(self, base_pos + Vector3(0, sz.y + 0.25, 0), Vector3(sz.x + 0.4, 0.5, sz.z + 0.4), _materials["concrete"], false)
	_add_box(self, base_pos + Vector3(0, 0.65, 0), Vector3(sz.x + 0.12, 1.3, sz.z + 0.12), _materials["brick_moss"], false)

	var dir_x := 1.0 if face_east else -1.0
	var rot_y := 90.0 if face_east else -90.0
	var wall_x := base_pos.x + dir_x * (sz.x * 0.5 + 0.06)
	var span_z := maxi(1, int(floor(sz.z / 4.2)))
	for i in range(span_z):
		var z := base_pos.z - sz.z * 0.5 + 2.2 + i * 4.2
		var mname := "door_centered_large_01" if i % 2 == 0 else "door_window_small_03"
		_place_submesh(apt_path, mname, Vector3(wall_x, 0.22, z), Vector3(0, rot_y, 0))
		for fy in [4.4, 7.8]:
			if fy + 1.8 < sz.y:
				var wm: Material = _materials["window_cyan"] if ((i + int(fy)) % 5 == 0) else _materials["window_dark"]
				_add_box(self, Vector3(wall_x + dir_x * 0.04, fy, z), Vector3(0.14, 1.9, 1.3), wm, false)
				# Window mullion crossbars & concrete sill for architectural depth
				_add_box(self, Vector3(wall_x + dir_x * 0.11, fy, z), Vector3(0.06, 1.9, 0.09), _materials["wet_steel"], false)
				_add_box(self, Vector3(wall_x + dir_x * 0.11, fy + 0.15, z), Vector3(0.06, 0.09, 1.3), _materials["wet_steel"], false)
				_add_box(self, Vector3(wall_x + dir_x * 0.12, fy - 1.0, z), Vector3(0.28, 0.14, 1.55), _materials["concrete"], false)


func _build_rescue_station_interior(is_menu_preview: bool) -> void:
	# === ENTERABLE ABANDONED RESCUE STATION (West: X -22.5..-11.0, Z 5.0..16.0) ===
	# Floor slightly above floodwater (Y = 0.24)
	_add_box(self, Vector3(-16.8, 0.12, 10.5), Vector3(11.8, 0.24, 11.2), _materials["concrete_floor"], true, 0.0, "RescueStationFloor")
	# Outer West, South, North walls
	_add_box(self, Vector3(-22.6, 2.5, 10.5), Vector3(0.6, 5.0, 11.4), _materials["plaster_navy"], true)
	_add_box(self, Vector3(-16.8, 2.5, 16.0), Vector3(11.8, 5.0, 0.6), _materials["plaster_navy"], true)
	_add_box(self, Vector3(-16.8, 2.5, 5.0), Vector3(11.8, 5.0, 0.6), _materials["brick_moss"], true)
	# Front East wall split around 4.2m wide open entrance at Z=8.4..12.6
	_add_box(self, Vector3(-11.0, 2.5, 14.3), Vector3(0.6, 5.0, 3.4), _materials["plaster_navy"], true)
	_add_box(self, Vector3(-11.0, 2.5, 6.7), Vector3(0.6, 5.0, 3.4), _materials["plaster_navy"], true)
	_add_box(self, Vector3(-11.0, 4.35, 10.5), Vector3(0.7, 1.3, 4.6), _materials["concrete"], false)
	# Roof deck with 2 skylight slits for moody interior light shafts + upper story facade above
	_add_box(self, Vector3(-16.8, 4.9, 13.8), Vector3(12.0, 0.4, 4.6), _materials["concrete"], false)
	_add_box(self, Vector3(-16.8, 4.9, 7.2), Vector3(12.0, 0.4, 4.6), _materials["concrete"], false)
	_add_box(self, Vector3(-16.8, 8.2, 10.5), Vector3(12.2, 6.2, 11.4), _materials["plaster_navy"], false)

	# Volumetric interior light shafts pouring through broken rescue station skylight!
	var shaft_a := _create_volumetric_cone(1.85, 5.2, Color(0.45, 0.72, 0.88, 0.14))
	shaft_a.position = Vector3(-14.6, 2.6, 9.2)
	shaft_a.rotation_degrees = Vector3(12.0, 0.0, -14.0)
	add_child(shaft_a)

	var shaft_b := _create_volumetric_cone(1.75, 5.2, Color(0.49, 0.84, 0.77, 0.13))
	shaft_b.position = Vector3(-19.2, 2.6, 11.4)
	shaft_b.rotation_degrees = Vector3(-10.0, 0.0, -16.0)
	add_child(shaft_b)

	# Furniture & real CC0 rescue props inside station
	var rack_path := "res://assets/models/polyhaven/worn_metal_rack/worn_metal_rack_1k.gltf"
	var med_path := "res://assets/models/props/FirstAidKit.glb"
	var crate_path := "res://assets/models/polyhaven/wooden_crate_01/wooden_crate_01_1k.gltf"
	var radio_q_path := "res://assets/models/props/Radio.glb"
	var radio_ph_path := "res://assets/models/polyhaven/vintage_radio_transceiver/vintage_radio_transceiver_1k.gltf"

	_place_model(rack_path, Vector3(-21.6, 0.24, 11.0), Vector3(0, 90, 0), Vector3.ONE * 1.15, self, Vector3(0.7, 2.1, 1.1))
	_place_model(rack_path, Vector3(-21.6, 0.24, 13.6), Vector3(0, 90, 0), Vector3.ONE * 1.15, self, Vector3(0.7, 2.1, 1.1))
	_place_model(med_path, Vector3(-21.4, 1.05, 13.6), Vector3(0, 75, 0), Vector3.ONE * 0.28)
	_place_model(med_path, Vector3(-14.2, 0.96, 14.4), Vector3(0, -20, 0), Vector3.ONE * 0.28)
	_place_model(crate_path, Vector3(-13.8, 0.24, 14.4), Vector3(0, 12, 0), Vector3.ONE * 1.2, self, Vector3(0.95, 0.55, 0.6))

	# Desk #1 (Clue 1: Salem's Radio)
	_add_box(self, Vector3(-14.6, 0.64, 6.9), Vector3(2.2, 0.80, 1.1), _materials["wood_planks"], true)
	_place_model(radio_q_path, Vector3(-14.2, 1.04, 6.9), Vector3(0, 22, 0), Vector3.ONE * 0.20)
	_place_model(radio_ph_path, Vector3(-15.1, 1.04, 6.85), Vector3(0, -14, 0), Vector3.ONE * 0.95)

	# Desk #2 (Clue 2: Torn Map physically textured with torn_map_clue.png!)
	_add_box(self, Vector3(-19.2, 0.64, 6.9), Vector3(2.2, 0.80, 1.2), _materials["wood_planks"], true)
	var map_tex := _load_tex("res://assets/textures/signs/torn_map_clue.png")
	if map_tex:
		var map_mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.05, 0.72)
		var mmat := StandardMaterial3D.new()
		mmat.albedo_texture = map_tex
		mmat.emission_enabled = true
		mmat.emission_texture = map_tex
		mmat.emission_energy_multiplier = 0.55
		mmat.roughness = 0.55
		qm.material = mmat
		map_mi.mesh = qm
		map_mi.position = Vector3(-19.2, 1.06, 6.95)
		map_mi.rotation_degrees = Vector3(-88.0, 8.0, 0.0)
		add_child(map_mi)

	# Safe Room Light (#7ED6C4) inside Rescue Station — calm sanctuary glow!
	var safe_light := OmniLight3D.new()
	safe_light.name = "SafeRoomLight"
	safe_light.position = Vector3(-18.8, 3.3, 12.2)
	safe_light.light_color = ThemeHelper.COL_SAFE_ROOM
	safe_light.light_energy = 2.6
	safe_light.omni_range = 13.5
	safe_light.omni_attenuation = 1.4
	add_child(safe_light)

	# Safe Room desk & Save Terminal
	_add_box(self, Vector3(-19.2, 0.64, 14.5), Vector3(1.8, 0.80, 0.9), _materials["wet_steel"], true)
	_place_model(radio_ph_path, Vector3(-19.2, 1.04, 14.5), Vector3(0, 180, 0), Vector3.ONE * 0.9)

	# === CLUE #3: WALL WARNING GRAFFITI on a dedicated concrete corner slab (proud of apartment doorframes!) ===
	_add_box(self, Vector3(-10.88, 1.90, 1.5), Vector3(0.24, 2.2, 4.0), _materials["concrete"], true)
	var wall_tex := _load_tex("res://assets/textures/signs/wall_warning_graffiti.png")
	if wall_tex:
		var wall_mi := MeshInstance3D.new()
		var wqm := QuadMesh.new()
		wqm.size = Vector2(3.6, 1.8)
		var wmat := StandardMaterial3D.new()
		wmat.albedo_texture = wall_tex
		wmat.emission_enabled = true
		wmat.emission_texture = wall_tex
		wmat.emission_energy_multiplier = 0.62
		wmat.roughness = 0.64
		wqm.material = wmat
		wall_mi.mesh = wqm
		wall_mi.position = Vector3(-10.74, 1.90, 1.5)
		wall_mi.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		add_child(wall_mi)

	if not is_menu_preview:
		_spawn_interactable("salem_radio", "clue", "فحص راديو سالم المكسور", Vector3(-14.6, 1.15, 7.3), ThemeHelper.COL_WARM_WHITE, 2.8)
		_spawn_interactable("torn_map", "clue", "فحص خريطة سالم الممزّقة", Vector3(-19.2, 1.15, 7.4), ThemeHelper.COL_PUZZLE_CYAN, 2.8)
		_spawn_interactable("wall_warning", "clue", "قراءة رسالة التحذير على الجدار", Vector3(-9.9, 1.40, 1.5), ThemeHelper.COL_DANGER_RED, 3.0)
		_spawn_interactable("save_rescue", "save_station", "احفظ تقدمك", Vector3(-19.2, 1.18, 14.0), ThemeHelper.COL_SAFE_ROOM, 2.8)


func _build_generator_substation(is_menu_preview: bool) -> void:
	# === EAST GENERATOR SUBSTATION (X: +11.0..+23.2, Z: -1.5..+9.8) ===
	_add_box(self, Vector3(17.1, 0.12, 4.1), Vector3(12.2, 0.24, 11.4), _materials["concrete_floor"], true, 0.0, "GeneratorPad")
	_add_box(self, Vector3(17.1, 1.4, 9.8), Vector3(12.2, 2.8, 0.5), _materials["concrete"], true)
	_add_box(self, Vector3(17.1, 1.4, -1.6), Vector3(12.2, 2.8, 0.5), _materials["concrete"], true)
	_add_box(self, Vector3(11.1, 1.6, 8.2), Vector3(0.5, 3.2, 3.2), _materials["concrete"], true)
	_add_box(self, Vector3(11.1, 1.6, -0.2), Vector3(0.5, 3.2, 2.8), _materials["concrete"], true)
	_add_box(self, Vector3(11.1, 4.2, 4.0), Vector3(0.6, 0.7, 6.4), _materials["rust_steel"], false)

	var duct_path := "res://assets/models/polyhaven/modular_airduct_circular_01/modular_airduct_circular_01_1k.gltf"
	var gas_path := "res://assets/models/props/GasCan.glb"
	var ubox1_path := "res://assets/models/polyhaven/utility_box_01/utility_box_01_1k.gltf"
	var ubox2_path := "res://assets/models/polyhaven/utility_box_02/utility_box_02_1k.gltf"
	var stove_path := "res://assets/models/polyhaven/barrel_stove/barrel_stove_1k.gltf"

	_add_box(self, Vector3(22.4, 1.35, 3.6), Vector3(2.2, 2.2, 8.6), _materials["rust_steel"], true)
	for pz in [1.0, 3.6, 6.2]:
		_place_submesh(duct_path, "modular_airduct_circular_single", Vector3(22.2, 2.8, pz), Vector3(0, 0, 90), Vector3.ONE * 2.1)
		_place_submesh(duct_path, "modular_airduct_circular_smooth_bend_half", Vector3(22.2, 3.8, pz), Vector3(0, 90, 0), Vector3.ONE * 2.1)

	_place_model(gas_path, Vector3(14.5, 0.24, 8.4), Vector3(0, 35, 0), Vector3.ONE * 0.26)
	_place_model(gas_path, Vector3(15.3, 0.24, 8.1), Vector3(0, -18, 0), Vector3.ONE * 0.26)
	_place_model(stove_path, Vector3(14.2, 0.24, -0.4), Vector3.ZERO, Vector3.ONE * 1.15, self, Vector3(0.7, 1.0, 0.7))

	generator_light = OmniLight3D.new()
	generator_light.name = "GeneratorStatusLight"
	generator_light.position = Vector3(19.0, 3.3, 3.6)
	generator_light.light_color = ThemeHelper.COL_WARN_ORANGE
	generator_light.light_energy = 2.4
	generator_light.omni_range = 13.0
	generator_light.omni_attenuation = 1.4
	add_child(generator_light)

	# Warning-orange (#E87832) crackling electrical fire sparks on broken generator until solved!
	generator_sparks = CPUParticles3D.new()
	generator_sparks.name = "GeneratorElectricalSparks"
	generator_sparks.position = Vector3(21.1, 2.25, 3.6)
	generator_sparks.amount = 24
	generator_sparks.lifetime = 0.65
	generator_sparks.explosiveness = 0.45
	generator_sparks.direction = Vector3(-1.0, 0.55, 0.0).normalized()
	generator_sparks.spread = 48.0
	generator_sparks.gravity = Vector3(0.0, -9.8, 0.0)
	generator_sparks.initial_velocity_min = 1.6
	generator_sparks.initial_velocity_max = 3.8
	var spk_mesh := QuadMesh.new()
	spk_mesh.size = Vector2(0.055, 0.14)
	var spk_mat := StandardMaterial3D.new()
	spk_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spk_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	spk_mat.albedo_color = ThemeHelper.COL_WARN_ORANGE
	spk_mesh.material = spk_mat
	generator_sparks.mesh = spk_mesh
	add_child(generator_sparks)

	_gen_status_mats.clear()
	for i in range(3):
		var bulb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.14
		sm.height = 0.28  # Exact sphere (not stretched oval!)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.14, 0.18, 0.22)
		bmat.emission_enabled = true
		bmat.emission = Color(0.06, 0.08, 0.10)
		bmat.emission_energy_multiplier = 0.35
		sm.material = bmat
		bulb.mesh = sm
		bulb.position = Vector3(21.15, 2.55, 5.0 - i * 1.4)
		add_child(bulb)
		_gen_status_mats.append(bmat)

	# === 3 PHYSICAL COLORED GENERATOR SWITCHES (Vivid Cyan #36D7D4, Orange #E87832, Red #C83232 — zero white blowout!) ===
	var switch_specs := [
		["sw_cyan", "cyan", "تفعيل المفتاح السماوي", Vector3(20.9, 0.24, 6.2), ThemeHelper.COL_PUZZLE_CYAN, ubox1_path],
		["sw_orange", "orange", "تفعيل المفتاح البرتقالي", Vector3(20.9, 0.24, 3.5), ThemeHelper.COL_WARN_ORANGE, ubox2_path],
		["sw_red", "red", "تفعيل المفتاح الأحمر", Vector3(20.9, 0.24, 0.8), ThemeHelper.COL_DANGER_RED, ubox1_path],
	]
	for sw in switch_specs:
		var spos: Vector3 = sw[3]
		var scol: Color = sw[4]
		_place_model(sw[5], spos, Vector3(0, -90, 0), Vector3.ONE * 1.15, self, Vector3(0.75, 1.4, 0.75))

		# Dark steel bezel framing the recessed glowing color panel so flashlight never washes it out!
		_add_box(self, spos + Vector3(-0.36, 1.18, 0.0), Vector3(0.08, 0.64, 0.60), _materials["wet_steel"], false)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = scol * 0.22
		pmat.emission_enabled = true
		pmat.emission = scol
		pmat.emission_energy_multiplier = 0.92
		pmat.roughness = 0.78
		_add_box(self, spos + Vector3(-0.40, 1.18, 0.0), Vector3(0.05, 0.50, 0.46), pmat, false)

		var lpivot := Node3D.new()
		lpivot.position = spos + Vector3(-0.45, 1.18, 0.0)
		lpivot.rotation.x = 0.52
		add_child(lpivot)
		_add_box(lpivot, Vector3(-0.12, 0.0, 0.0), Vector3(0.28, 0.06, 0.06), _materials["wet_steel"], false)
		_add_box(lpivot, Vector3(-0.26, 0.0, 0.0), Vector3(0.08, 0.09, 0.24), pmat, false)

		var cmat := pmat.duplicate()
		cmat.emission_energy_multiplier = 0.85
		_add_box(self, spos + Vector3(-0.25, 2.25, 0.0), Vector3(0.08, 1.45, 0.08), cmat, false)

		if not is_menu_preview:
			var inter := _spawn_interactable(sw[0], "gen_switch", sw[2], spos + Vector3(-0.65, 1.1, 0.0), scol, 2.9)
			inter.switch_color = sw[1]
			inter.lever_pivot = lpivot


func _build_floodgate_and_seawall() -> void:
	_add_box(self, Vector3(-11.0, 2.6, -11.5), Vector3(15.2, 5.2, 1.5), _materials["brick_moss"], true, 0.0, "FloodwallWest")
	_add_box(self, Vector3(11.0, 2.6, -11.5), Vector3(15.2, 5.2, 1.5), _materials["brick_moss"], true, 0.0, "FloodwallEast")
	_add_box(self, Vector3(-3.3, 2.8, -11.5), Vector3(1.0, 5.6, 1.9), _materials["concrete"], true)
	_add_box(self, Vector3(3.3, 2.8, -11.5), Vector3(1.0, 5.6, 1.9), _materials["concrete"], true)
	_add_box(self, Vector3(0.0, 4.95, -11.5), Vector3(7.6, 1.0, 1.8), _materials["concrete"], false)

	gate_conduit_mat = StandardMaterial3D.new()
	gate_conduit_mat.albedo_color = ThemeHelper.COL_DANGER_RED
	gate_conduit_mat.emission_enabled = true
	gate_conduit_mat.emission = ThemeHelper.COL_DANGER_RED
	gate_conduit_mat.emission_energy_multiplier = 1.45
	_add_box(self, Vector3(0.0, 4.75, -10.55), Vector3(6.2, 0.14, 0.10), gate_conduit_mat, false)

	var fence_path := "res://assets/models/polyhaven/modular_chainlink_fence/modular_chainlink_fence_1k.gltf"
	for fx in [-8.0, -5.2, 5.2, 8.0]:
		_place_submesh(fence_path, "modular_chainlink_fence_door_frame", Vector3(fx, 5.2, -11.5), Vector3.ZERO, Vector3(1.3, 0.9, 1.0))

	# Hinged Poly Haven Large Iron Floodgate
	var gate_path := "res://assets/models/polyhaven/large_iron_gate/large_iron_gate_1k.gltf"
	gate_left_pivot = Node3D.new()
	gate_left_pivot.position = Vector3(-2.85, 0.20, -11.5)
	add_child(gate_left_pivot)
	var gl := _instantiate_model(gate_path)
	if gl:
		gl.position = Vector3(1.42, 0.0, 0.0)
		gl.scale = Vector3(0.96, 1.38, 1.0)
		gate_left_pivot.add_child(gl)

	gate_right_pivot = Node3D.new()
	gate_right_pivot.position = Vector3(2.85, 0.20, -11.5)
	add_child(gate_right_pivot)
	var gr := _instantiate_model(gate_path)
	if gr:
		gr.position = Vector3(-1.42, 0.0, 0.0)
		gr.scale = Vector3(0.96, 1.38, 1.0)
		gate_right_pivot.add_child(gr)

	gate_blocker = StaticBody3D.new()
	gate_blocker.name = "FloodgateBlocker"
	gate_blocker.collision_layer = 1
	gate_blocker.position = Vector3(0.0, 2.2, -11.5)
	var gcol := CollisionShape3D.new()
	var gsh := BoxShape3D.new()
	gsh.size = Vector3(6.2, 4.4, 1.0)
	gcol.shape = gsh
	gate_blocker.add_child(gcol)
	add_child(gate_blocker)


func _build_chase_corridor_and_shelters(is_menu_preview: bool) -> void:
	var apt_path := "res://assets/models/polyhaven/modular_urban_apartments_facade/modular_urban_apartments_facade_1k.gltf"
	var duct_path := "res://assets/models/polyhaven/modular_airduct_circular_01/modular_airduct_circular_01_1k.gltf"
	var rack_path := "res://assets/models/polyhaven/worn_metal_rack/worn_metal_rack_1k.gltf"
	var med_path := "res://assets/models/props/FirstAidKit.glb"
	var amb_path := "res://assets/models/vehicles/ambulance.glb"
	var sec_light_path := "res://assets/models/polyhaven/security_light/security_light_1k.gltf"

	# === NARROW FLOODED CHASE CORRIDOR WALLS (X = -7.6 and +7.6, Z: -12.0..-44.8) ===
	# West corridor buildings (leaving recessed opening at Z=-37.0..-41.0 for Underwater Maintenance Tunnel!)
	_build_apartment_block(Vector3(-10.8, 0.0, -24.0), Vector3(6.2, 12.5, 24.5), _materials["plaster_navy"], apt_path, true)
	_add_box(self, Vector3(-10.8, 5.5, -43.2), Vector3(6.2, 11.0, 4.2), _materials["brick_moss"], true)
	# East corridor buildings (leaving recessed opening at Z=-31.4..-35.6 for Storage Room shelter!)
	_build_apartment_block(Vector3(10.8, 0.0, -21.5), Vector3(6.2, 12.0, 19.5), _materials["brick_moss"], apt_path, false)
	_add_box(self, Vector3(10.8, 5.5, -40.5), Vector3(6.2, 11.0, 9.6), _materials["plaster_rust"], true)

	# Overhead pipe bridges spanning the narrow corridor for intense claustrophobic horror framing
	for oz in [-16.0, -24.5, -33.0, -41.5]:
		_add_box(self, Vector3(0.0, 5.2, oz), Vector3(15.6, 0.42, 0.55), _materials["rust_steel"], false)
		_place_submesh(duct_path, "modular_airduct_circular_single", Vector3(-3.2, 4.85, oz), Vector3(0, 90, 0), Vector3(1.8, 1.8, 3.2))
		_place_submesh(duct_path, "modular_airduct_circular_single", Vector3(3.2, 4.85, oz), Vector3(0, 90, 0), Vector3(1.8, 1.8, 3.2))

	# === EMERGENCY CHASE RED STROBE LIGHTS (#C83232 — ignite during chase!) ===
	chase_red_lights.clear()
	chase_red_mats.clear()
	var strobe_positions := [
		Vector3(-7.3, 4.2, -21.0),
		Vector3(7.3, 4.2, -30.0),
		Vector3(-7.3, 4.2, -38.5),
	]
	for idx in range(strobe_positions.size()):
		var sp: Vector3 = strobe_positions[idx]
		var rot_y := 90.0 if sp.x < 0.0 else -90.0
		_place_model(sec_light_path, sp, Vector3(0, rot_y, 0), Vector3.ONE * 1.4)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.28, 0.06, 0.06)
		bmat.emission_enabled = true
		bmat.emission = ThemeHelper.COL_DANGER_RED
		bmat.emission_energy_multiplier = 0.25
		var bulb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32  # Exact sphere (no oval stretch!)
		sm.material = bmat
		bulb.mesh = sm
		bulb.position = sp + Vector3(0.28 if sp.x < 0 else -0.28, -0.15, 0.0)
		add_child(bulb)
		chase_red_mats.append(bmat)

		# Use 2 real OmniLight3D nodes for chase red floods (mobile light budget friendly!)
		if idx < 2:
			var rl := OmniLight3D.new()
			rl.position = sp + Vector3(1.2 if sp.x < 0 else -1.2, -0.6, 0.0)
			rl.light_color = ThemeHelper.COL_DANGER_RED
			rl.light_energy = 0.0
			rl.omni_range = 17.5
			rl.omni_attenuation = 1.35
			add_child(rl)
			chase_red_lights.append(rl)

	# === HIDING SHELTER #1: DAMAGED AMBULANCE (Kenney CC0 ambulance.glb, dark storm-weathered, rear doors ajar!) ===
	var amb_pos := Vector3(-3.8, 0.04, -27.5)
	var amb := _place_model(amb_path, amb_pos, Vector3(0.0, 16.0, -3.0), Vector3.ONE * 1.48, self, Vector3(2.2, 2.4, 4.7), Color(0.26, 0.31, 0.36))
	if amb:
		var dl := amb.find_child("doorLeft", true, false)
		var dr := amb.find_child("doorRight", true, false)
		if dl is Node3D:
			dl.rotation_degrees.y = -44.0
		if dr is Node3D:
			dr.rotation_degrees.y = 40.0
	# Dark interior shadow bulkhead inside ambulance so open rear bay looks authentically dark & shelter-like
	_add_box(self, amb_pos + Vector3(0.0, 1.25, -0.25), Vector3(1.85, 1.75, 2.4), _materials["wet_steel"], false, deg_to_rad(16.0))
	ambulance_red_bulb = StandardMaterial3D.new()
	ambulance_red_bulb.albedo_color = ThemeHelper.COL_DANGER_RED
	ambulance_red_bulb.emission_enabled = true
	ambulance_red_bulb.emission = ThemeHelper.COL_DANGER_RED
	ambulance_red_bulb.emission_energy_multiplier = 2.2
	_add_box(self, amb_pos + Vector3(0.15, 2.44, -0.7), Vector3(0.85, 0.12, 0.18), ambulance_red_bulb, false, deg_to_rad(16.0))

	if not is_menu_preview:
		var h_amb := _spawn_interactable("hide_ambulance", "hiding_spot", "اختبئ", Vector3(-2.6, 1.0, -24.6), ThemeHelper.COL_SAFE_ROOM, 3.0)
		h_amb.shelter_name = "سيارة الإسعاف المحطّمة"
		# Position hide camera cleanly inside the rear doorway peeking out onto the flooded chase street with ZERO chassis/lightbar clipping!
		h_amb.hide_camera_pos = amb_pos + Vector3(1.15, 1.38, 1.55)
		h_amb.hide_camera_yaw = -0.68
		h_amb.hide_exit_pos = Vector3(-1.4, 0.25, -24.2)

	# === HIDING SHELTER #2: STORAGE ROOM (East Recessed Shelter Bay, X: +7.6..+11.5, Z: -31.4..-35.6) ===
	_add_box(self, Vector3(9.6, 0.14, -33.5), Vector3(4.2, 0.28, 4.4), _materials["concrete_floor"], true)
	_add_box(self, Vector3(11.6, 2.2, -33.5), Vector3(0.5, 4.4, 4.6), _materials["wet_steel"], true)
	_add_box(self, Vector3(9.6, 2.2, -31.3), Vector3(4.2, 4.4, 0.4), _materials["concrete"], true)
	_add_box(self, Vector3(9.6, 2.2, -35.7), Vector3(4.2, 4.4, 0.4), _materials["concrete"], true)
	_add_box(self, Vector3(9.6, 4.3, -33.5), Vector3(4.4, 0.4, 4.8), _materials["concrete"], false)
	_add_box(self, Vector3(7.7, 3.25, -33.5), Vector3(0.24, 1.7, 4.2), _materials["rust_steel"], false)
	_place_model(rack_path, Vector3(10.6, 0.28, -32.4), Vector3(0, -90, 0), Vector3.ONE * 1.1)
	_place_model(med_path, Vector3(10.5, 1.15, -32.4), Vector3(0, -70, 0), Vector3.ONE * 0.28)
	var sbulb := StandardMaterial3D.new()
	sbulb.albedo_color = ThemeHelper.COL_SAFE_ROOM
	sbulb.emission_enabled = true
	sbulb.emission = ThemeHelper.COL_SAFE_ROOM
	sbulb.emission_energy_multiplier = 1.6
	_add_box(self, Vector3(9.6, 3.9, -33.5), Vector3(0.9, 0.08, 0.18), sbulb, false)

	if not is_menu_preview:
		var h_sto := _spawn_interactable("hide_storage", "hiding_spot", "اختبئ", Vector3(8.5, 1.05, -33.5), ThemeHelper.COL_SAFE_ROOM, 2.9)
		h_sto.shelter_name = "غرفة التخزين"
		h_sto.hide_camera_pos = Vector3(8.9, 1.45, -33.5)
		h_sto.hide_camera_yaw = PI * 0.5
		h_sto.hide_exit_pos = Vector3(6.4, 0.25, -33.5)
		_spawn_interactable("save_corridor", "save_station", "احفظ تقدمك", Vector3(10.2, 1.10, -34.7), ThemeHelper.COL_SAFE_ROOM, 2.4)

	# === HIDING SHELTER #3: UNDERWATER MAINTENANCE TUNNEL (West Culvert, X: -7.6..-11.6, Z: -37.0..-41.0) ===
	_add_box(self, Vector3(-9.8, 0.02, -39.0), Vector3(4.4, 0.20, 4.2), _materials["concrete_floor"], true)
	_add_box(self, Vector3(-11.8, 2.0, -39.0), Vector3(0.5, 4.0, 4.4), _materials["brick_moss"], true)
	_add_box(self, Vector3(-9.8, 2.0, -36.9), Vector3(4.4, 4.0, 0.4), _materials["brick_moss"], true)
	_add_box(self, Vector3(-9.8, 2.0, -41.1), Vector3(4.4, 4.0, 0.4), _materials["brick_moss"], true)
	_add_box(self, Vector3(-9.8, 3.8, -39.0), Vector3(4.6, 0.5, 4.6), _materials["concrete"], false)
	# Set culvert pipe cleanly back into tunnel interior so peep camera has 100% unobstructed view onto flooded street!
	_place_submesh(duct_path, "modular_airduct_circular_single", Vector3(-10.1, 1.45, -39.0), Vector3(0, 90, 0), Vector3(3.8, 3.8, 3.6))
	if not is_menu_preview:
		var h_tun := _spawn_interactable("hide_tunnel", "hiding_spot", "اختبئ", Vector3(-8.4, 1.0, -39.0), ThemeHelper.COL_SAFE_ROOM, 2.9)
		h_tun.shelter_name = "نفق الصيانة الغارق"
		h_tun.hide_camera_pos = Vector3(-7.35, 1.32, -39.0)
		h_tun.hide_camera_yaw = -PI * 0.5
		h_tun.hide_exit_pos = Vector3(-6.2, 0.25, -39.0)


func _build_lighthouse_and_radio_room(is_menu_preview: bool) -> void:
	# === ENTERABLE COASTAL LIGHTHOUSE & RADIO ROOM (Centered at X=0, Z=-53.5) ===
	var lh := Node3D.new()
	lh.name = "CoastalLighthouse"
	lh.position = Vector3(0.0, 0.0, -53.5)
	add_child(lh)

	_add_box(lh, Vector3(0.0, 0.23, 0.0), Vector3(9.4, 0.46, 9.2), _materials["concrete_floor"], true, 0.0, "RadioRoomFloor")
	_add_box(lh, Vector3(-4.6, 2.7, 0.0), Vector3(0.6, 5.0, 9.2), _materials["brick_moss"], true)
	_add_box(lh, Vector3(4.6, 2.7, 0.0), Vector3(0.6, 5.0, 9.2), _materials["brick_moss"], true)
	_add_box(lh, Vector3(-3.1, 2.7, 4.5), Vector3(3.0, 5.0, 0.6), _materials["concrete"], true)
	_add_box(lh, Vector3(3.1, 2.7, 4.5), Vector3(3.0, 5.0, 0.6), _materials["concrete"], true)
	_add_box(lh, Vector3(0.0, 4.4, 4.5), Vector3(3.6, 1.4, 0.7), _materials["concrete"], false)
	_add_box(lh, Vector3(0.0, 0.95, -4.5), Vector3(9.2, 1.1, 0.5), _materials["concrete"], true)
	_add_box(lh, Vector3(-3.8, 3.0, -4.5), Vector3(1.6, 3.8, 0.6), _materials["concrete"], true)
	_add_box(lh, Vector3(3.8, 3.0, -4.5), Vector3(1.6, 3.8, 0.6), _materials["concrete"], true)
	_add_box(lh, Vector3(0.0, 4.6, -4.5), Vector3(9.2, 0.9, 0.6), _materials["concrete"], false)
	_add_box(lh, Vector3(0.0, 5.1, 0.0), Vector3(9.8, 0.6, 9.8), _materials["concrete"], false)

	_place_neon_sign(
		"res://assets/textures/signs/neon_lighthouse_radio.png",
		Vector3(0.0, 4.35, -48.62),
		Vector2(3.6, 1.05),
		Vector3(0.0, 0.0, 0.0),
		ThemeHelper.COL_PUZZLE_CYAN,
		2.2,
		0.18
	)

	var inst_path := "res://assets/models/polyhaven/vintage_spacecraft_instrument/vintage_spacecraft_instrument_1k.gltf"
	var radio_ph_path := "res://assets/models/polyhaven/vintage_radio_transceiver/vintage_radio_transceiver_1k.gltf"
	var med_path := "res://assets/models/props/FirstAidKit.glb"
	var lantern_path := "res://assets/models/polyhaven/wooden_lantern_01/wooden_lantern_01_1k.gltf"

	_add_box(lh, Vector3(0.0, 0.88, -1.2), Vector3(3.6, 0.84, 1.2), _materials["wet_steel"], true)
	_place_model(inst_path, Vector3(0.0, 1.56, -1.25), Vector3(0, 0, 0), Vector3.ONE * 2.15, lh)
	_place_model(radio_ph_path, Vector3(-1.35, 1.32, -1.1), Vector3(0, 18, 0), Vector3.ONE * 1.05, lh)
	_place_model(med_path, Vector3(1.30, 1.44, -1.15), Vector3(0, -25, 0), Vector3.ONE * 0.28, lh)
	_place_model(lantern_path, Vector3(-1.60, 1.32, -0.78), Vector3.ZERO, Vector3.ONE * 0.95, lh)

	# Crisp Anti-Glare Arabic Sonar & Radio Frequency Display Screen ("تردّد سالم — أسفل المدينة الغارقة")!
	var sonar_tex := _load_tex("res://assets/textures/signs/sonar_screen.png")
	if sonar_tex:
		_add_box(lh, Vector3(0.0, 1.66, -1.04), Vector3(1.32, 0.68, 0.08), _materials["wet_steel"], false)
		var scr_mi := MeshInstance3D.new()
		var sqm := QuadMesh.new()
		sqm.size = Vector2(1.24, 0.62)
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.albedo_texture = sonar_tex
		smat.albedo_color = Color(0.92, 0.96, 1.0)
		sqm.material = smat
		scr_mi.mesh = sqm
		scr_mi.position = Vector3(0.0, 1.66, -0.99)
		lh.add_child(scr_mi)

	var rr_light := OmniLight3D.new()
	rr_light.position = Vector3(0.0, 3.6, -0.5)
	rr_light.light_color = ThemeHelper.COL_WARM_WHITE
	rr_light.light_energy = 2.0
	rr_light.omni_range = 12.0
	rr_light.omni_attenuation = 1.4
	lh.add_child(rr_light)

	if not is_menu_preview:
		_spawn_interactable("lighthouse_radio", "lighthouse_radio", "فحص جهاز الإرسال في غرفة المنارة", Vector3(0.0, 1.45, -54.0), ThemeHelper.COL_PUZZLE_CYAN, 3.2)

	# === TOWERING 28m COASTAL LIGHTHOUSE TOWER rising directly above Radio Room ===
	var tower := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 2.25
	tm.bottom_radius = 3.65
	tm.height = 20.5
	tm.radial_segments = 20
	tm.material = _materials["concrete"]
	tower.mesh = tm
	tower.position.y = 15.4
	lh.add_child(tower)

	# Dark wet-steel maritime stripe bands on lighthouse tower
	for by in [10.5, 18.2]:
		var band := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		var r := lerpf(3.5, 2.35, (by - 5.0) / 20.5)
		bm.top_radius = r + 0.05
		bm.bottom_radius = r + 0.14
		bm.height = 2.5
		bm.material = _materials["wet_steel"]
		band.mesh = bm
		band.position.y = by
		lh.add_child(band)

	# Gallery Deck & Lantern Room Glass (blinks Emergency Red #C83232 in Menu & early game!)
	var gallery := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 3.05
	gm.bottom_radius = 2.65
	gm.height = 0.7
	gm.material = _materials["wet_steel"]
	gallery.mesh = gm
	gallery.position.y = 26.0
	lh.add_child(gallery)

	lighthouse_glass_mat = StandardMaterial3D.new()
	lighthouse_glass_mat.albedo_color = ThemeHelper.COL_DANGER_RED
	lighthouse_glass_mat.emission_enabled = true
	lighthouse_glass_mat.emission = ThemeHelper.COL_DANGER_RED
	lighthouse_glass_mat.emission_energy_multiplier = 4.2
	var glass := MeshInstance3D.new()
	var glm := CylinderMesh.new()
	glm.top_radius = 1.92
	glm.bottom_radius = 1.92
	glm.height = 2.8
	glm.material = lighthouse_glass_mat
	glass.mesh = glm
	glass.position.y = 27.6
	lh.add_child(glass)

	var dome := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.12
	dm.bottom_radius = 2.35
	dm.height = 2.3
	dm.material = _materials["wet_steel"]
	dome.mesh = dm
	dome.position.y = 30.1
	lh.add_child(dome)

	# Rotating Dual Volumetric Lighthouse Beacon (starts RED #C83232 -> turns Ending Light #D9F3FF on climax!)
	lighthouse_pivot = Node3D.new()
	lighthouse_pivot.position = Vector3(0.0, 27.6, 0.0)
	lh.add_child(lighthouse_pivot)

	lighthouse_spot_a = SpotLight3D.new()
	lighthouse_spot_a.light_color = ThemeHelper.COL_DANGER_RED
	lighthouse_spot_a.light_energy = 14.0
	lighthouse_spot_a.spot_range = 85.0
	lighthouse_spot_a.spot_angle = 26.0
	lighthouse_spot_a.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
	lighthouse_pivot.add_child(lighthouse_spot_a)

	lighthouse_spot_b = SpotLight3D.new()
	lighthouse_spot_b.light_color = ThemeHelper.COL_DANGER_RED
	lighthouse_spot_b.light_energy = 14.0
	lighthouse_spot_b.spot_range = 85.0
	lighthouse_spot_b.spot_angle = 26.0
	lighthouse_spot_b.rotation_degrees = Vector3(-16.0, 180.0, 0.0)
	lighthouse_pivot.add_child(lighthouse_spot_b)

	lighthouse_cone_a = _create_volumetric_cone(6.2, 42.0, Color(0.784, 0.196, 0.196, 0.28))
	lighthouse_cone_a.position = Vector3(0.0, 0.0, -21.0)
	lighthouse_cone_a.rotation_degrees = Vector3(74.0, 0.0, 0.0)
	lighthouse_pivot.add_child(lighthouse_cone_a)

	lighthouse_cone_b = _create_volumetric_cone(6.2, 42.0, Color(0.784, 0.196, 0.196, 0.28))
	lighthouse_cone_b.position = Vector3(0.0, 0.0, 21.0)
	lighthouse_cone_b.rotation_degrees = Vector3(-74.0, 0.0, 0.0)
	lighthouse_pivot.add_child(lighthouse_cone_b)

	# === SUBMERGED LIGHTHOUSE CLIMAX REVEAL STAGE (Z = -62.5 directly north of observation window!) ===
	# Broken flooded foundation pylons & sea rocks framing the dark abyss beneath the lighthouse
	var stone_path := "res://assets/models/polyhaven/stone_01/stone_01_1k.gltf"
	for rspec in [
		[Vector3(-7.5, -0.3, -61.5), Vector3(16, 18, 15), 25.0],
		[Vector3(7.5, -0.3, -61.5), Vector3(16, 18, 15), 110.0],
		[Vector3(-12.0, -0.2, -52.0), Vector3(18, 22, 18), 60.0],
		[Vector3(12.0, -0.2, -52.0), Vector3(18, 22, 18), 160.0],
		[Vector3(-15.0, -0.3, 30.0), Vector3(16, 16, 16), 40.0],
		[Vector3(15.0, -0.3, 30.0), Vector3(16, 16, 16), 130.0],
	]:
		_place_model(stone_path, rspec[0], Vector3(0, rspec[2], 0), rspec[1])

	# Dramatic pale Ending Light (#D9F3FF) angled as rim/back-overhead halo illuminating Al-Ghariq & water ripples!
	ending_spot = SpotLight3D.new()
	ending_spot.name = "EndingRevealSpot"
	ending_spot.position = Vector3(0.0, 11.2, -65.2)
	ending_spot.rotation_degrees = Vector3(-68.0, 180.0, 0.0)
	ending_spot.light_color = ThemeHelper.COL_ENDING_LIGHT
	ending_spot.light_energy = 14.5
	ending_spot.spot_range = 32.0
	ending_spot.spot_angle = 40.0
	ending_spot.visible = false
	add_child(ending_spot)


func _build_street_lighting_and_signs() -> void:
	var lamp_path := "res://assets/models/polyhaven/street_lamp_01/street_lamp_01_1k.gltf"

	# === OVERHEAD STREET GANTRY & NEON ARABIC WARNING SIGNS ===
	# Immediately visible in both Main Menu & Opening Frame!
	_add_box(self, Vector3(-9.0, 2.7, 18.0), Vector3(0.32, 5.4, 0.32), _materials["rust_steel"], true)
	_add_box(self, Vector3(9.0, 2.7, 18.0), Vector3(0.32, 5.4, 0.32), _materials["rust_steel"], true)
	_add_box(self, Vector3(0.0, 5.25, 18.0), Vector3(18.6, 0.30, 0.30), _materials["rust_steel"], false)
	_place_neon_sign(
		"res://assets/textures/signs/neon_warning_flood.png",
		Vector3(-1.35, 4.55, 18.22),
		Vector2(4.4, 1.32),
		Vector3(0.0, 0.0, 0.0),
		ThemeHelper.COL_DANGER_RED,
		2.2,
		0.40
	)

	# Rescue Station Neon Sign (West, facing street +X)
	_place_neon_sign(
		"res://assets/textures/signs/neon_rescue_station.png",
		Vector3(-10.58, 4.25, 10.5),
		Vector2(3.8, 1.15),
		Vector3(0.0, 90.0, 0.0),
		ThemeHelper.COL_PUZZLE_CYAN,
		2.0,
		0.22
	)

	# Generator Substation Neon Sign (East, facing street -X)
	_place_neon_sign(
		"res://assets/textures/signs/neon_generator_zone.png",
		Vector3(10.62, 4.20, 4.0),
		Vector2(3.8, 1.15),
		Vector3(0.0, -90.0, 0.0),
		ThemeHelper.COL_WARN_ORANGE,
		2.0,
		0.28
	)

	# === BROKEN & TILTED STREETLAMPS (using real Poly Haven street_lamp_01, strict light budget!) ===
	var lamp_specs := [
		[Vector3(-9.1, 0.22, 22.5), Vector3(6.0, 90.0, -10.0), true, ThemeHelper.COL_CYAN_MUTED, true],
		[Vector3(9.1, 0.22, 13.5), Vector3(-14.0, -90.0, 14.0), true, ThemeHelper.COL_WARN_ORANGE, true],
		[Vector3(-9.1, 0.22, 4.0), Vector3(0.0, 90.0, 0.0), false, ThemeHelper.COL_CYAN_MUTED, false],
		[Vector3(9.1, 0.22, -5.5), Vector3(8.0, -90.0, -12.0), true, ThemeHelper.COL_CYAN_MUTED, true],
		[Vector3(-6.8, 0.04, -18.5), Vector3(12.0, 90.0, -16.0), false, ThemeHelper.COL_CYAN_MUTED, false],
		[Vector3(6.8, 0.04, -29.5), Vector3(-10.0, -90.0, 12.0), false, ThemeHelper.COL_DANGER_RED, false],
	]

	for sp in lamp_specs:
		var pos: Vector3 = sp[0]
		var rot: Vector3 = sp[1]
		var has_omni: bool = sp[2]
		var col: Color = sp[3]
		var flk: bool = sp[4]

		_place_model(lamp_path, pos, rot, Vector3.ONE * 1.12)
		var cone := _create_volumetric_cone(2.5, 4.1, Color(col.r, col.g, col.b, 0.14))
		cone.position = pos + Vector3(0.0, 2.0, 0.0)
		add_child(cone)

		if has_omni:
			var l := OmniLight3D.new()
			l.position = pos + Vector3(0.0, 4.0, 0.0)
			l.light_color = col
			l.light_energy = 2.6
			l.omni_range = 14.0
			l.omni_attenuation = 1.45
			add_child(l)
			_flicker_lamps.append({
				"light": l,
				"cone": cone,
				"base": 2.6,
				"flicker": flk,
				"phase": randf() * TAU,
			})

	# === HANGING OVERHEAD STORM POWER CABLES strung between coastal facades & generator conduits ===
	var cable_mat := StandardMaterial3D.new()
	cable_mat.albedo_color = Color(0.04, 0.06, 0.08)
	cable_mat.roughness = 0.55
	cable_mat.metallic = 0.30
	for cspan in [
		[Vector3(-9.2, 5.1, 22.5), Vector3(9.2, 4.9, 13.5), 0.72],
		[Vector3(-9.2, 4.9, 13.0), Vector3(9.2, 4.8, 4.0), 0.65],
		[Vector3(9.2, 4.7, 4.0), Vector3(21.2, 4.2, 3.6), 0.50],
		[Vector3(-9.2, 4.8, 4.0), Vector3(9.2, 4.9, -5.5), 0.68],
		[Vector3(-6.8, 4.8, -18.5), Vector3(6.8, 4.6, -29.5), 0.62],
	]:
		_add_sagging_cable(cspan[0], cspan[1], float(cspan[2]), cable_mat)


func _add_sagging_cable(a: Vector3, b: Vector3, sag: float, mat: Material) -> void:
	var segs := 6
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var p0 := a.lerp(b, t0) - Vector3(0.0, sin(t0 * PI) * sag, 0.0)
		var p1 := a.lerp(b, t1) - Vector3(0.0, sin(t1 * PI) * sag, 0.0)
		var seg_vec := p1 - p0
		var seg_len := seg_vec.length()
		if seg_len < 0.01:
			continue
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.024
		cm.bottom_radius = 0.024
		cm.height = seg_len
		cm.radial_segments = 5
		cm.material = mat
		mi.mesh = cm
		mi.position = (p0 + p1) * 0.5
		var up_dir := seg_vec.normalized()
		var ref := Vector3.RIGHT if absf(up_dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
		var x_ax := ref.cross(up_dir).normalized()
		var z_ax := x_ax.cross(up_dir).normalized()
		mi.basis = Basis(x_ax, up_dir, z_ax)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _build_vehicles_debris_and_fog(_is_menu_preview: bool) -> void:
	var police_path := "res://assets/models/vehicles/police.glb"
	var sedan_path := "res://assets/models/vehicles/sedan.glb"
	var suv_path := "res://assets/models/vehicles/suv.glb"
	var van_path := "res://assets/models/vehicles/van.glb"
	var cov_car_path := "res://assets/models/polyhaven/covered_car/covered_car_1k.gltf"
	var barrier_path := "res://assets/models/polyhaven/concrete_road_barrier/concrete_road_barrier_1k.gltf"
	var log_path := "res://assets/models/props/WoodLog.glb"
	var tyre_path := "res://assets/models/polyhaven/old_tyre/old_tyre_1k.gltf"
	var crate_path := "res://assets/models/polyhaven/wooden_crate_01/wooden_crate_01_1k.gltf"
	var barrel_path := "res://assets/models/polyhaven/wooden_barrels_01/wooden_barrels_01_1k.gltf"
	var weed_path := "res://assets/models/polyhaven/weed_plant_02/weed_plant_02_1k.gltf"

	# === ABANDONED VEHICLES IN OPENING FLOODED STREET (Kenney CC0 Car Kit, realistic storm-wet darkened!) ===
	var pol_pos := Vector3(3.4, 0.02, 19.6)
	_place_model(police_path, pol_pos, Vector3(0.0, -28.0, 2.5), Vector3.ONE * 1.44, self, Vector3(2.1, 1.8, 4.3), Color(0.36, 0.42, 0.48))
	police_red_bulb = StandardMaterial3D.new()
	police_red_bulb.albedo_color = ThemeHelper.COL_DANGER_RED
	police_red_bulb.emission_enabled = true
	police_red_bulb.emission = ThemeHelper.COL_DANGER_RED
	police_red_bulb.emission_energy_multiplier = 2.4
	_add_box(self, pol_pos + Vector3(0.0, 1.92, 0.0), Vector3(0.84, 0.12, 0.18), police_red_bulb, false, deg_to_rad(-28.0))

	police_red_light = OmniLight3D.new()
	police_red_light.name = "PoliceEmergencyLight"
	police_red_light.position = pol_pos + Vector3(0.0, 2.45, 0.0)
	police_red_light.light_color = ThemeHelper.COL_DANGER_RED
	police_red_light.light_energy = 3.4
	police_red_light.omni_range = 14.5
	police_red_light.omni_attenuation = 1.4
	add_child(police_red_light)

	_place_model(sedan_path, Vector3(-4.8, 0.02, 15.2), Vector3(0.0, 154.0, -3.5), Vector3.ONE * 1.44, self, Vector3(2.1, 1.7, 3.6), Color(0.36, 0.42, 0.48))
	_place_model(suv_path, Vector3(5.2, 0.02, 8.8), Vector3(0.0, -162.0, 2.0), Vector3.ONE * 1.44, self, Vector3(2.1, 1.8, 3.9), Color(0.34, 0.40, 0.46))
	_place_model(van_path, Vector3(-5.0, 0.02, -5.2), Vector3(0.0, 22.0, -2.5), Vector3.ONE * 1.44, self, Vector3(2.1, 1.8, 3.9), Color(0.38, 0.42, 0.46))
	_place_model(cov_car_path, Vector3(3.1, 0.12, -18.5), Vector3(0.0, -18.0, 3.0), Vector3.ONE, self, Vector3(1.85, 1.4, 4.2))

	# === CONCRETE BARRIERS & STRETCHED ARABIC POLICE TAPE ===
	var tape_tex := _load_tex("res://assets/textures/signs/police_tape.png")
	for bspec in [
		[Vector3(-4.2, 0.0, 22.4), 14.0],
		[Vector3(-6.2, 0.0, 21.8), 6.0],
		[Vector3(4.5, 0.0, 14.5), -18.0],
		[Vector3(-3.8, 0.0, -8.8), 18.0],
	]:
		_place_model(barrier_path, bspec[0], Vector3(0, bspec[1], 0), Vector3.ONE, self, Vector3(1.6, 0.9, 0.7))

	if tape_tex:
		var tmat := StandardMaterial3D.new()
		tmat.albedo_texture = tape_tex
		tmat.emission_enabled = true
		tmat.emission_texture = tape_tex
		tmat.emission_energy_multiplier = 0.50
		tmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		tmat.roughness = 0.38
		for tspec in [
			[Vector3(-5.2, 1.02, 22.1), Vector3(0.0, 10.0, 2.0), Vector2(4.2, 0.24)],
			[Vector3(5.6, 1.02, 14.9), Vector3(0.0, -16.0, -2.0), Vector2(3.6, 0.24)],
			[Vector3(-4.8, 1.05, -8.4), Vector3(0.0, 12.0, 1.5), Vector2(3.4, 0.24)],
		]:
			var mi := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = tspec[2]
			qm.material = tmat
			mi.mesh = qm
			mi.position = tspec[0]
			mi.rotation_degrees = tspec[1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)

	# === FLOATING BOBBING DEBRIS & MOORED HARBOR BOATS ===
	_floating_debris.clear()
	var boat_path := "res://assets/models/props/Lifeboat.glb"
	var trash_path := "res://assets/models/polyhaven/metal_trash_can/metal_trash_can_1k.gltf"
	var debris_specs := [
		[boat_path, Vector3(-7.6, 0.14, 27.6), Vector3(2, 42, -3), Vector3.ONE * 2.8],
		[boat_path, Vector3(6.8, 0.14, -47.8), Vector3(-4, -128, 5), Vector3.ONE * 3.1],
		[log_path, Vector3(-2.1, 0.14, 21.0), Vector3(0, 24, 0), Vector3.ONE * 0.38],
		[tyre_path, Vector3(1.9, 0.14, 16.4), Vector3(88, 15, 0), Vector3.ONE * 1.15],
		[crate_path, Vector3(-2.6, 0.14, 9.6), Vector3(4, 38, -5), Vector3.ONE * 1.0],
		[tyre_path, Vector3(2.4, 0.14, 2.5), Vector3(86, 42, 0), Vector3.ONE * 1.1],
		[log_path, Vector3(-2.8, 0.14, -15.5), Vector3(0, -30, 0), Vector3.ONE * 0.36],
		[crate_path, Vector3(2.6, 0.14, -23.5), Vector3(-5, 22, 4), Vector3.ONE * 1.0],
		[tyre_path, Vector3(-1.4, 0.14, -34.2), Vector3(88, 70, 0), Vector3.ONE * 1.15],
		[log_path, Vector3(2.4, 0.14, -40.5), Vector3(0, 48, 0), Vector3.ONE * 0.34],
	]
	for ds in debris_specs:
		var tint_col := Color(0.36, 0.42, 0.48) if ds[0] == boat_path else Color.WHITE
		var node := _place_model(ds[0], ds[1], ds[2], ds[3], self, Vector3.ZERO, tint_col)
		if node:
			_floating_debris.append({
				"node": node,
				"base_rot": ds[2],
				"phase": randf() * TAU,
			})

	for tp in [Vector3(-8.4, 0.22, 17.0), Vector3(8.5, 0.22, 12.6), Vector3(6.4, 0.05, -22.2)]:
		_place_model(trash_path, tp, Vector3(0, randf_range(0, 360), 0), Vector3.ONE, self, Vector3(0.65, 1.0, 0.65))

	for bp in [Vector3(-8.2, 0.04, 15.8), Vector3(8.2, 0.04, 11.2), Vector3(13.2, 0.24, 7.6), Vector3(6.2, 0.04, -36.8)]:
		_place_model(barrel_path, bp, Vector3(0, randf_range(0, 360), 0), Vector3.ONE, self, Vector3(0.85, 1.0, 0.85))

	for wpos in [
		Vector3(-8.8, 0.22, 23.0), Vector3(8.7, 0.22, 20.5),
		Vector3(-8.7, 0.22, 13.8), Vector3(8.7, 0.22, -2.5),
		Vector3(-6.4, 0.05, -13.2), Vector3(6.2, 0.05, -24.0),
		Vector3(-3.0, 0.46, -46.8), Vector3(3.0, 0.46, -46.8),
	]:
		_place_submesh(weed_path, "weed_plant_02_a_LOD0", wpos, Vector3(0, randf_range(0, 360), 0), Vector3.ONE * 2.6)

	# === VOLUMETRIC-LOOKING BLUE FOG MIST BANKS ===
	_fog_planes.clear()
	var fog_mat := ShaderMaterial.new()
	fog_mat.shader = load("res://shaders/fog_mist.gdshader")
	fog_mat.set_shader_parameter("fog_color", Color(0.443, 0.525, 0.573, 0.20))
	fog_mat.set_shader_parameter("drift_speed", 0.22)

	var fog_coords := [
		Vector3(-2.5, 1.5, 22.0), Vector3(3.2, 1.6, 15.5), Vector3(-1.5, 1.5, 8.0),
		Vector3(2.8, 1.5, 0.5), Vector3(-2.2, 1.6, -7.0), Vector3(0.0, 1.8, -15.5),
		Vector3(-1.8, 1.9, -20.5), Vector3(2.0, 1.9, -24.5), Vector3(0.0, 1.7, -31.5),
		Vector3(-1.6, 1.8, -38.5), Vector3(0.0, 1.9, -45.5), Vector3(0.0, 2.2, -61.0),
	]
	for fc in fog_coords:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(9.5, 3.6)
		qm.material = fog_mat
		mi.mesh = qm
		mi.position = fc
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_fog_planes.append(mi)


func _build_collectible_batteries() -> void:
	var bat_path := "res://assets/models/props/Battery_Big.glb"
	var crate_path := "res://assets/models/polyhaven/wooden_crate_01/wooden_crate_01_1k.gltf"
	var battery_specs := [
		["bat_arrival", Vector3(-3.0, 0.62, 23.0)],
		["bat_station", Vector3(-20.9, 1.15, 11.0)],
		["bat_street", Vector3(6.8, 0.62, 12.2)],
		["bat_generator", Vector3(17.8, 0.62, 8.4)],
		["bat_storage", Vector3(5.6, 0.62, -30.5)],
		["bat_tunnel", Vector3(-5.2, 0.62, -36.2)],
	]
	for bs in battery_specs:
		var bid: String = bs[0]
		var bpos: Vector3 = bs[1]
		if bid != "bat_station":
			_place_model(crate_path, bpos - Vector3(0, 0.50, 0), Vector3(0, randf_range(-20, 20), 0), Vector3.ONE * 0.95)
		var inter := _spawn_interactable(bid, "battery", "التقاط بطارية", bpos, ThemeHelper.COL_PUZZLE_CYAN, 2.5)
		var bat_mesh := _instantiate_model(bat_path)
		if bat_mesh:
			bat_mesh.scale = Vector3.ONE * 0.72
			bat_mesh.position = Vector3(0.0, -0.05, 0.0)
			inter.add_child(bat_mesh)
			inter.visual_root = bat_mesh
		if bid in GameState.collected_batteries:
			inter.is_used = true
			inter.visible = false


func _spawn_interactable(id: String, itype: String, label: String, pos: Vector3, light_col: Color, radius: float) -> Interactable:
	var inter := Interactable.new()
	inter.name = "Interact_" + id
	inter.interact_id = id
	inter.interact_type = itype
	inter.prompt_label = label
	inter.interact_radius = radius
	inter.position = pos

	var col := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = radius
	col.shape = sh
	inter.add_child(col)

	# Sleek subtle glowing locator pin (grounded & refined, never giant white spheres!)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.036
	sm.height = 0.072
	var mat := StandardMaterial3D.new()
	mat.albedo_color = light_col
	mat.emission_enabled = true
	mat.emission = light_col
	mat.emission_energy_multiplier = 1.15
	mat.roughness = 0.2
	sm.material = mat
	orb.mesh = sm
	orb.position = Vector3(0.0, 0.24, 0.0)
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inter.add_child(orb)
	inter.indicator_mesh = orb
	inter.indicator_mat = mat

	add_child(inter)
	return inter


# === DYNAMIC WORLD EVENTS ===
func update_generator_visuals(pressed: Array, solved: bool) -> void:
	var seq_cols := [ThemeHelper.COL_PUZZLE_CYAN, ThemeHelper.COL_WARN_ORANGE, ThemeHelper.COL_DANGER_RED]
	for i in range(_gen_status_mats.size()):
		var mat := _gen_status_mats[i]
		if solved or i < pressed.size():
			var c: Color = ThemeHelper.COL_PUZZLE_CYAN if solved else seq_cols[i]
			mat.albedo_color = c
			mat.emission = c
			mat.emission_energy_multiplier = 1.85
		else:
			mat.albedo_color = Color(0.14, 0.18, 0.22)
			mat.emission = Color(0.06, 0.08, 0.10)
			mat.emission_energy_multiplier = 0.35

	if solved and generator_light:
		generator_light.light_color = ThemeHelper.COL_PUZZLE_CYAN
		generator_light.light_energy = 3.2


func open_floodgate() -> void:
	_gate_opening = true
	if gate_blocker and is_instance_valid(gate_blocker):
		gate_blocker.queue_free()
		gate_blocker = null
	if gate_conduit_mat:
		gate_conduit_mat.albedo_color = ThemeHelper.COL_PUZZLE_CYAN
		gate_conduit_mat.emission = ThemeHelper.COL_PUZZLE_CYAN
		gate_conduit_mat.emission_energy_multiplier = 1.55
	if not (16 in waypoint_edges[6]):
		waypoint_edges[6].append(16)
	set_lighthouse_ending_color(true)


func set_lighthouse_ending_color(cyan_mode: bool) -> void:
	_lighthouse_cyan_mode = cyan_mode
	var col := ThemeHelper.COL_ENDING_LIGHT if cyan_mode else ThemeHelper.COL_DANGER_RED
	if lighthouse_glass_mat:
		lighthouse_glass_mat.albedo_color = col
		lighthouse_glass_mat.emission = col
	if lighthouse_spot_a:
		lighthouse_spot_a.light_color = col
	if lighthouse_spot_b:
		lighthouse_spot_b.light_color = col
	var c_alpha := Color(col.r, col.g, col.b, 0.24)
	for cone in [lighthouse_cone_a, lighthouse_cone_b]:
		if cone and cone.mesh and cone.mesh.surface_get_material(0) is ShaderMaterial:
			(cone.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("beam_color", c_alpha)


func enable_ending_spotlight(enabled: bool) -> void:
	if ending_spot:
		ending_spot.visible = enabled


func trigger_lightning_flash() -> void:
	_lightning_flash = 1.0
	AudioManager.play_thunder()


func apply_brightness(offset: float) -> void:
	if world_env and world_env.environment:
		world_env.environment.tonemap_exposure = clampf(1.18 + offset * 1.4, 0.80, 1.65)


func apply_graphics_quality(level: int) -> void:
	if not world_env or not world_env.environment:
		return
	var env := world_env.environment
	match level:
		0:  # منخفض (Low — maximum FPS)
			env.glow_enabled = false
			if moon_light:
				moon_light.shadow_enabled = false
			for i in range(_fog_planes.size()):
				_fog_planes[i].visible = (i % 2 == 0)
		1:  # متوسط (Medium — balanced mobile)
			env.glow_enabled = true
			env.glow_bloom = 0.12
			if moon_light:
				moon_light.shadow_enabled = false
			for fp in _fog_planes:
				fp.visible = true
		_:  # عالٍ (High — cinematic shadows + crisp bloom)
			env.glow_enabled = true
			env.glow_bloom = 0.18
			if moon_light:
				moon_light.shadow_enabled = true
			for fp in _fog_planes:
				fp.visible = true


func _process(delta: float) -> void:
	_time += delta

	if lighthouse_pivot:
		lighthouse_pivot.rotation.y += delta * (0.72 if _lighthouse_cyan_mode else 0.56)
	if lighthouse_glass_mat and not _lighthouse_cyan_mode:
		var blink := 0.35 + 0.65 * (0.5 + 0.5 * sin(_time * 3.8))
		lighthouse_glass_mat.emission_energy_multiplier = 3.2 * blink

	var red_pulse := 1.0 if sin(_time * 7.8) > 0.0 else 0.14
	if police_red_light:
		police_red_light.light_energy = 3.4 * red_pulse
	if police_red_bulb:
		police_red_bulb.emission_energy_multiplier = 2.4 * red_pulse
	if ambulance_red_bulb:
		ambulance_red_bulb.emission_energy_multiplier = 2.2 * (1.0 if sin(_time * 6.4 + 1.1) > 0.0 else 0.16)

	var target_water := CHASE_WATER_LEVEL if GameState.chase_active else BASE_WATER_LEVEL
	GameState.water_rise_level = move_toward(GameState.water_rise_level, target_water, delta * 0.055)
	if water_mesh:
		water_mesh.position.y = GameState.water_rise_level
	if water_mat:
		water_mat.set_shader_parameter("danger_mix", clampf(GameState.danger_level * 0.85 + (0.45 if GameState.chase_active else 0.0), 0.0, 1.0))

	var alarm_strobe := (0.5 + 0.5 * sin(_time * 9.5)) if GameState.chase_active else 0.0
	for rl in chase_red_lights:
		rl.light_energy = 3.8 * alarm_strobe
	for rm in chase_red_mats:
		rm.emission_energy_multiplier = 0.25 + 2.8 * alarm_strobe

	for d in _floating_debris:
		var node: Node3D = d["node"]
		var ph: float = d["phase"]
		var br: Vector3 = d["base_rot"]
		node.position.y = GameState.water_rise_level + sin(_time * 2.1 + ph) * 0.055
		node.rotation_degrees = Vector3(br.x + sin(_time * 1.6 + ph) * 3.5, br.y, br.z + cos(_time * 1.4 + ph) * 3.5)

	for fl in _flicker_lamps:
		if fl["flicker"]:
			var n := sin(_time * 13.5 + fl["phase"]) * sin(_time * 29.0)
			var factor := 0.28 if n > 0.72 else 1.0
			(fl["light"] as OmniLight3D).light_energy = float(fl["base"]) * factor

	if _gate_opening and _gate_open_progress < 1.0:
		_gate_open_progress = minf(1.0, _gate_open_progress + delta * 0.45)
		var ep := smoothstep(0.0, 1.0, _gate_open_progress)
		if gate_left_pivot:
			gate_left_pivot.rotation.y = lerpf(0.0, -deg_to_rad(104.0), ep)
		if gate_right_pivot:
			gate_right_pivot.rotation.y = lerpf(0.0, deg_to_rad(104.0), ep)

	_lightning_timer -= delta
	if _lightning_timer <= 0.0:
		_lightning_timer = randf_range(16.0, 28.0)
		trigger_lightning_flash()
	var sky_pulse := 0.0
	if _lightning_flash > 0.0 and moon_light:
		_lightning_flash = maxf(0.0, _lightning_flash - delta * 2.9)
		sky_pulse = 1.0 if (_lightning_flash > 0.74 or (_lightning_flash > 0.36 and _lightning_flash < 0.54)) else 0.0
		moon_light.light_energy = 0.96 + sky_pulse * 3.1
	elif moon_light:
		moon_light.light_energy = 0.96
	if _materials.has("sky_mat"):
		(_materials["sky_mat"] as ShaderMaterial).set_shader_parameter("lightning_glow", sky_pulse * 1.4)
