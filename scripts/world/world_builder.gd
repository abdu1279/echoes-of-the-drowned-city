extends Node3D
class_name FloodedCityWorld

const WATER_LEVEL := 0.14

var world_env: WorldEnvironment
var moon_light: DirectionalLight3D
var lighthouse_pivot: Node3D
var lighthouse_spot_a: SpotLight3D
var lighthouse_spot_b: SpotLight3D
var lighthouse_cone_a: MeshInstance3D
var lighthouse_cone_b: MeshInstance3D
var layla_signal_light: OmniLight3D
var layla_signal_bulb: MeshInstance3D

var gate_left_pivot: Node3D
var gate_right_pivot: Node3D
var gate_blocker: StaticBody3D
var escape_boat_root: Node3D
var escape_boat_base_pos: Vector3

var district_lamps: Array[Dictionary] = []
var barrel_ember_light: OmniLight3D
var _lightning_timer: float = 14.0
var _lightning_flash: float = 0.0
var _beacon_active: bool = false
var _gate_opening: bool = false
var _gate_open_progress: float = 0.0
var _boat_departing: bool = false
var _time: float = 0.0

var _materials: Dictionary = {}
var _scene_cache: Dictionary = {}
var _submesh_cache: Dictionary = {}

# Connected 24-node street/alley/courtyard/pier waypoint graph for intelligent Stalker AI
var waypoints: Array[Vector3] = [
	# 0-3: South Main Avenue
	Vector3(0.0, 0.1, 20.0),     # 0: Pier foot
	Vector3(-5.0, 0.1, 14.0),    # 1: South-West Ave
	Vector3(5.5, 0.1, 10.0),     # 2: South-East Ave (by car)
	Vector3(0.0, 0.1, 11.5),     # 3: Center-South Ave
	# 4-8: Central Main Avenue
	Vector3(-5.5, 0.1, 6.0),     # 4: Near Breaker 1
	Vector3(0.0, 0.1, 3.5),      # 5: Central Plaza
	Vector3(6.0, 0.1, 1.5),      # 6: East-Central Ave
	Vector3(-5.5, 0.1, -2.5),    # 7: North-West Ave
	Vector3(4.5, 0.1, -5.5),     # 8: North-East Ave
	# 9-11: North Seawall Plaza
	Vector3(0.0, 0.1, -9.5),     # 9: Plaza North Center
	Vector3(-5.0, 0.1, -11.5),   # 10: Near Layla Note
	Vector3(4.2, 0.1, -11.8),    # 11: Near Gate Terminal
	# 12-16: West Alleyway Loop
	Vector3(-14.5, 0.1, 11.5),   # 12: West South Arch
	Vector3(-21.5, 0.1, 10.0),   # 13: West South Corner
	Vector3(-22.5, 0.1, 2.5),    # 14: Near Breaker 2
	Vector3(-21.5, 0.1, -6.0),   # 15: West North Corner
	Vector3(-14.5, 0.1, -6.0),   # 16: West North Arch
	# 17-21: East Pumping Courtyard Loop
	Vector3(14.5, 0.1, 11.5),    # 17: East South Arch
	Vector3(21.0, 0.1, 9.0),     # 18: East South Corner
	Vector3(22.5, 0.1, 1.5),     # 19: Near Breaker 3 / Stove
	Vector3(21.0, 0.1, -6.0),    # 20: East North Corner
	Vector3(14.5, 0.1, -6.0),    # 21: East North Arch
	# 22-24: Northern Lighthouse Escape Pier (unlocked when gate opens!)
	Vector3(0.0, 0.5, -18.0),    # 22: Just past Seawall Gate
	Vector3(0.0, 0.5, -31.0),    # 23: Mid Lighthouse Pier
	Vector3(0.0, 0.5, -42.5),    # 24: Tip of Pier before Escape Boat
]

var waypoint_edges: Dictionary = {
	0: [1, 3, 2],
	1: [0, 3, 4, 12],
	2: [0, 3, 6, 17],
	3: [0, 1, 2, 5],
	4: [1, 5, 7],
	5: [3, 4, 6, 7, 8, 9],
	6: [2, 5, 8],
	7: [4, 5, 9, 10, 16],
	8: [5, 6, 9, 11, 21],
	9: [5, 7, 8, 10, 11],
	10: [7, 9, 11],
	11: [8, 9, 10],
	12: [1, 13],
	13: [12, 14],
	14: [13, 15],
	15: [14, 16],
	16: [15, 7],
	17: [2, 18],
	18: [17, 19],
	19: [18, 20],
	20: [19, 21],
	21: [20, 8],
	22: [9, 23],
	23: [22, 24],
	24: [23],
}


func build_world(is_menu_preview: bool = false) -> void:
	_build_pbr_materials()
	_setup_environment_and_sky()
	_build_floodwater_basin()
	_build_terrain_and_roads()
	_build_coastal_architecture()
	_build_seawall_and_gate()
	_build_lighthouse()
	_build_street_lighting()
	_build_props_and_storytelling()
	if not is_menu_preview:
		_build_gameplay_interactables()
	else:
		# Place boat & beacon glowing dramatically for the live 3D main menu backdrop
		_build_escape_boat(false)
		_beacon_active = true
		if lighthouse_spot_a:
			lighthouse_spot_a.visible = true
			lighthouse_spot_b.visible = true
			lighthouse_cone_a.visible = true
			lighthouse_cone_b.visible = true
	apply_graphics_quality(GameState.graphics_quality)


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	return null


func _make_pbr(tex_folder: String, tint: Color, uv_scale: Vector3, rough_mult: float = 1.0, metal: float = 0.0) -> StandardMaterial3D:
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
	_materials["asphalt"] = _make_pbr("asphalt_02", Color(0.55, 0.60, 0.66), Vector3(0.22, 0.22, 0.22), 0.34, 0.06)
	_materials["brick_moss"] = _make_pbr("brick_moss_001", Color(0.62, 0.68, 0.65), Vector3(0.32, 0.32, 0.32), 0.58, 0.02)
	_materials["concrete"] = _make_pbr("anti_slip_concrete", Color(0.58, 0.64, 0.68), Vector3(0.26, 0.26, 0.26), 0.52, 0.04)
	_materials["plaster_blue"] = _make_pbr("blue_plaster_weathered", Color(0.54, 0.63, 0.68), Vector3(0.24, 0.24, 0.24), 0.64, 0.02)
	_materials["plaster_warm"] = _make_pbr("blue_plaster_weathered", Color(0.66, 0.60, 0.52), Vector3(0.24, 0.24, 0.24), 0.66, 0.02)
	_materials["metal_sheet"] = _make_pbr("box_profile_metal_sheet", Color(0.50, 0.55, 0.58), Vector3(0.35, 0.35, 0.35), 0.42, 0.48)
	_materials["wood_planks"] = _make_pbr("black_painted_planks", Color(0.64, 0.58, 0.52), Vector3(0.40, 0.40, 0.40), 0.46, 0.02)

	var win_dark := StandardMaterial3D.new()
	win_dark.albedo_color = Color(0.05, 0.09, 0.12)
	win_dark.roughness = 0.12
	win_dark.metallic = 0.45
	_materials["window_dark"] = win_dark

	var win_warm := StandardMaterial3D.new()
	win_warm.albedo_color = Color(0.85, 0.64, 0.36)
	win_warm.emission_enabled = true
	win_warm.emission = Color(0.95, 0.68, 0.32)
	win_warm.emission_energy_multiplier = 1.6
	_materials["window_warm"] = win_warm


func _setup_environment_and_sky() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var hdr_path := "res://assets/hdri/zwinger_night_1k.hdr"
	if ResourceLoader.exists(hdr_path):
		var pmat := PanoramaSkyMaterial.new()
		pmat.panorama = load(hdr_path)
		pmat.energy_multiplier = 0.24
		sky.sky_material = pmat
	else:
		var psky := ProceduralSkyMaterial.new()
		psky.sky_top_color = Color(0.02, 0.04, 0.07)
		psky.sky_horizon_color = Color(0.06, 0.11, 0.15)
		sky.sky_material = psky
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.20, 0.34, 0.44)
	env.ambient_light_energy = 0.94
	env.ambient_light_sky_contribution = 0.45

	# Deep moody coastal storm fog (blends ocean horizon cleanly into dark mist)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.075, 0.145, 0.195)
	env.fog_light_energy = 1.0
	env.fog_density = 0.022
	env.fog_sky_affect = 0.90

	# Cinematic Glow/Bloom + ACES Filmic tone mapping
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.24
	env.glow_enabled = true
	env.glow_intensity = 0.68
	env.glow_strength = 0.92
	env.glow_bloom = 0.24
	env.glow_hdr_threshold = 0.88
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 0.94

	world_env.environment = env
	add_child(world_env)

	# Stormy cold blue-silver Moonlight (no shadow map on directional -> keeps GLES3 mobile 60fps while flashlight casts crisp dynamic shadows!)
	moon_light = DirectionalLight3D.new()
	moon_light.name = "MoonLight"
	moon_light.light_color = Color(0.62, 0.78, 0.94)
	moon_light.light_energy = 0.95
	moon_light.shadow_enabled = false
	moon_light.rotation_degrees = Vector3(-40.0, -32.0, 0.0)
	add_child(moon_light)


func _build_floodwater_basin() -> void:
	var water := MeshInstance3D.new()
	water.name = "FloodWaterSurface"
	var pm := PlaneMesh.new()
	pm.size = Vector2(260.0, 260.0)
	pm.subdivide_width = 64
	pm.subdivide_depth = 64
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/water_flood.gdshader")
	pm.material = sm
	water.mesh = pm
	water.position = Vector3(0.0, WATER_LEVEL, -6.0)
	add_child(water)

	# Dark abyssal seabed underneath so water always has deep contrast
	var seabed := MeshInstance3D.new()
	var sbm := PlaneMesh.new()
	sbm.size = Vector2(260.0, 260.0)
	var sbmat := StandardMaterial3D.new()
	sbmat.albedo_color = Color(0.012, 0.024, 0.032)
	sbmat.roughness = 0.95
	sbm.material = sbmat
	seabed.mesh = sbm
	seabed.position = Vector3(0.0, -1.6, -6.0)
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


func _place_model(path: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, parent: Node = null, collider_size: Vector3 = Vector3.ZERO) -> Node3D:
	var inst := _instantiate_model(path)
	if not inst:
		return null
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = scl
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


func _place_submesh(gltf_path: String, node_name: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var m := _get_modular_mesh(gltf_path, node_name)
	if not m:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	add_child(mi)
	return mi


func _build_terrain_and_roads() -> void:
	# Main flooded coastal street & courtyard ground slab (top at Y=0.0, submerged under 14cm water)
	_add_box(self, Vector3(0.0, -0.5, 4.0), Vector3(64.0, 1.0, 44.0), _materials["asphalt"], true, 0.0, "FloodedCityGround")

	# Raised mossy sidewalks framing the Main Avenue (Y top = 0.32, dry wet stone curbs above floodwater)
	_add_box(self, Vector3(-10.8, 0.16, 17.5), Vector3(3.0, 0.32, 9.0), _materials["concrete"], true)
	_add_box(self, Vector3(-10.8, 0.16, 2.5), Vector3(3.0, 0.32, 13.0), _materials["concrete"], true)
	_add_box(self, Vector3(-10.8, 0.16, -11.5), Vector3(3.0, 0.32, 6.5), _materials["concrete"], true)

	_add_box(self, Vector3(10.8, 0.16, 17.5), Vector3(3.0, 0.32, 9.0), _materials["concrete"], true)
	_add_box(self, Vector3(10.8, 0.16, 2.5), Vector3(3.0, 0.32, 13.0), _materials["concrete"], true)
	_add_box(self, Vector3(10.8, 0.16, -11.5), Vector3(3.0, 0.32, 6.5), _materials["concrete"], true)

	# South Arrival Wooden Pier (Z: 24..36, top Y = 0.44)
	_add_box(self, Vector3(0.0, 0.22, 30.0), Vector3(7.4, 0.44, 12.2), _materials["wood_planks"], true, 0.0, "ArrivalPierDeck")
	# Smooth ramp steps from Arrival Pier down to Flooded Avenue (Z: 21.8..24.0)
	_add_box(self, Vector3(0.0, 0.16, 23.4), Vector3(6.8, 0.32, 1.3), _materials["concrete"], true)
	_add_box(self, Vector3(0.0, 0.08, 22.2), Vector3(6.8, 0.16, 1.3), _materials["concrete"], true)

	# Real Poly Haven modular wooden pier pilings flanking Arrival Pier
	var pier_path := "res://assets/models/polyhaven/modular_wooden_pier/modular_wooden_pier_1k.gltf"
	for z in [25.5, 29.0, 32.5, 35.5]:
		_place_submesh(pier_path, "modular_wooden_pier_poles", Vector3(-4.0, -0.5, z), Vector3(0, 90, 0), Vector3(0.75, 0.65, 0.75))
		_place_submesh(pier_path, "modular_wooden_pier_poles", Vector3(4.0, -0.5, z), Vector3(0, -90, 0), Vector3(0.75, 0.65, 0.75))

	# Guardrails/invisible water edges on Arrival Pier so player cannot fall off into ocean
	_add_invisible_wall(Vector3(-4.0, 1.5, 30.0), Vector3(0.6, 3.0, 13.0))
	_add_invisible_wall(Vector3(4.0, 1.5, 30.0), Vector3(0.6, 3.0, 13.0))
	_add_invisible_wall(Vector3(0.0, 1.5, 36.2), Vector3(8.5, 3.0, 0.6))

	# Northern Lighthouse Escape Pier (Z: -16..-47, top Y = 0.44)
	_add_box(self, Vector3(0.0, 0.22, -31.5), Vector3(7.6, 0.44, 31.0), _materials["concrete"], true, 0.0, "LighthousePierBase")
	_add_box(self, Vector3(0.0, 0.45, -31.5), Vector3(6.4, 0.04, 30.4), _materials["wood_planks"], false)
	# Smooth ramp from Flooded Square up onto North Pier
	_add_box(self, Vector3(0.0, 0.14, -15.2), Vector3(6.2, 0.28, 1.8), _materials["concrete"], true)
	# Pier pilings & low stone bollards along escape pier
	for z in [-19.0, -24.0, -29.0, -34.0, -39.0, -44.0]:
		_place_submesh(pier_path, "modular_wooden_pier_poles", Vector3(-4.1, -0.5, z), Vector3(0, 90, 0), Vector3(0.75, 0.65, 0.75))
		_place_submesh(pier_path, "modular_wooden_pier_poles", Vector3(4.1, -0.5, z), Vector3(0, -90, 0), Vector3(0.75, 0.65, 0.75))
		_add_box(self, Vector3(-3.3, 0.72, z), Vector3(0.42, 0.56, 0.42), _materials["concrete"], false)
		_add_box(self, Vector3(3.3, 0.72, z), Vector3(0.42, 0.56, 0.42), _materials["concrete"], false)
	_add_invisible_wall(Vector3(-3.9, 1.5, -31.5), Vector3(0.6, 3.0, 32.0))
	_add_invisible_wall(Vector3(3.9, 1.5, -31.5), Vector3(0.6, 3.0, 32.0))
	_add_invisible_wall(Vector3(0.0, 1.5, -47.2), Vector3(8.5, 3.0, 0.6))

	# South waterfront quay edge behind Arrival Pier
	_add_box(self, Vector3(-16.0, 0.4, 24.5), Vector3(24.0, 1.2, 2.2), _materials["brick_moss"], true)
	_add_box(self, Vector3(16.0, 0.4, 24.5), Vector3(24.0, 1.2, 2.2), _materials["brick_moss"], true)


func _build_coastal_architecture() -> void:
	var apt_path := "res://assets/models/polyhaven/modular_urban_apartments_facade/modular_urban_apartments_facade_1k.gltf"
	var fac_path := "res://assets/models/polyhaven/modular_factory_facade/modular_factory_facade_1k.gltf"

	# === CENTRAL BLOCKS separating Main Avenue from West Alley & East Courtyard ===
	# Left-Center Coastal Apartment Block (X: -14.5..-10.5, Z: -3.5..9.5) — leaves wide arches at Z=10..15 and Z=-9..-4!
	_build_apartment_building(Vector3(-14.5, 0.0, 3.0), Vector3(5.6, 11.0, 12.2), _materials["plaster_blue"], apt_path, true)
	# Right-Center Coastal Building (X: 10.5..16.5, Z: -3.5..9.5)
	_build_apartment_building(Vector3(14.5, 0.0, 3.0), Vector3(5.6, 10.5, 12.2), _materials["plaster_warm"], apt_path, false)

	# === OUTER WEST WALLS (framing the West Alleyway at X = -29) ===
	_build_apartment_building(Vector3(-30.5, 0.0, 11.0), Vector3(6.0, 13.5, 14.0), _materials["brick_moss"], apt_path, true)
	_build_apartment_building(Vector3(-30.5, 0.0, -4.5), Vector3(6.0, 12.0, 15.0), _materials["plaster_blue"], apt_path, true)
	# South-West corner building closing south end of West Alley
	_build_apartment_building(Vector3(-21.0, 0.0, 20.0), Vector3(15.0, 10.0, 8.0), _materials["plaster_warm"], apt_path, false)
	# North-West corner building closing north end of West Alley
	_build_apartment_building(Vector3(-21.0, 0.0, -14.0), Vector3(15.0, 11.5, 6.0), _materials["brick_moss"], apt_path, false)

	# === OUTER EAST WALLS (Coastal Pumping Station Warehouse at X = +29) ===
	_build_warehouse_building(Vector3(31.0, 0.0, 2.5), Vector3(6.5, 10.5, 28.0), fac_path)
	# South-East & North-East perimeter blocks closing East Courtyard cleanly
	_build_apartment_building(Vector3(21.0, 0.0, 20.0), Vector3(15.0, 9.5, 8.0), _materials["concrete"], apt_path, false)
	_build_apartment_building(Vector3(21.0, 0.0, -14.0), Vector3(15.0, 10.0, 6.0), _materials["concrete"], apt_path, false)

	# === DISTANT FLOODED CITY SILHOUETTE TOWERS (half-submerged in ocean fog for breathtaking scale!) ===
	var silhouette_specs := [
		[Vector3(-42, -1.5, -28), Vector3(12, 18, 11), "plaster_blue"],
		[Vector3(-36, -2.0, -52), Vector3(14, 24, 12), "concrete"],
		[Vector3(36, -1.5, -30), Vector3(13, 21, 11), "brick_moss"],
		[Vector3(44, -2.0, -56), Vector3(15, 27, 13), "plaster_warm"],
		[Vector3(-38, -2.0, 32), Vector3(12, 16, 12), "concrete"],
		[Vector3(38, -2.0, 32), Vector3(13, 19, 12), "plaster_blue"],
	]
	for spec in silhouette_specs:
		_add_box(self, spec[0] + Vector3(0, spec[1].y * 0.5, 0), spec[1], _materials[spec[2]], false)
		# Tiny lonely lit attic window in 2 distant towers for depth
		if spec[0].z < -25.0:
			_add_box(self, spec[0] + Vector3(0, spec[1].y * 0.72, spec[1].z * 0.51), Vector3(1.4, 1.8, 0.12), _materials["window_warm"], false)


func _build_apartment_building(base_pos: Vector3, sz: Vector3, wall_mat: Material, apt_path: String, face_east: bool) -> void:
	# Solid architectural core with roof ledge
	_add_box(self, base_pos + Vector3(0, sz.y * 0.5, 0), sz, wall_mat, true, 0.0, "CoastalBuilding")
	_add_box(self, base_pos + Vector3(0, sz.y + 0.25, 0), Vector3(sz.x + 0.45, 0.5, sz.z + 0.45), _materials["concrete"], false)
	# Damp mossy waterline plinth along bottom
	_add_box(self, base_pos + Vector3(0, 0.7, 0), Vector3(sz.x + 0.14, 1.4, sz.z + 0.14), _materials["brick_moss"], false)

	# Stamp real Poly Haven apartment door & window facade modules along the street-facing wall
	var dir_x := 1.0 if face_east else -1.0
	var rot_y := 90.0 if face_east else -90.0
	var wall_x := base_pos.x + dir_x * (sz.x * 0.5 + 0.08)
	var span_z := int(floor(sz.z / 3.8))
	for i in range(span_z):
		var z := base_pos.z - sz.z * 0.5 + 2.0 + i * 3.8
		# Ground floor real Poly Haven doorway / shop window
		var mesh_name := "door_centered_large_01" if i % 2 == 0 else "door_window_small_03"
		_place_submesh(apt_path, mesh_name, Vector3(wall_x, 0.32, z), Vector3(0, rot_y, 0))
		# Upper story windows
		for floor_y in [4.3, 7.6]:
			if floor_y + 1.8 < sz.y:
				var wmat: Material = _materials["window_warm"] if ((i + int(floor_y)) % 7 == 0) else _materials["window_dark"]
				_add_box(self, Vector3(wall_x + dir_x * 0.04, floor_y, z), Vector3(0.14, 1.9, 1.35), wmat, false)
				_add_box(self, Vector3(wall_x + dir_x * 0.12, floor_y - 1.02, z), Vector3(0.28, 0.16, 1.6), _materials["concrete"], false)

	# Also dress South (+Z) end-wall with coastal shuttered windows & balcony sill!
	var south_z := base_pos.z + sz.z * 0.5 + 0.06
	for floor_y in [4.3, 7.6]:
		if floor_y + 1.8 < sz.y:
			for wx_off in [-1.25, 1.25]:
				if absf(wx_off) + 0.9 < sz.x * 0.5:
					var wm: Material = _materials["window_warm"] if (floor_y > 7.0 and wx_off > 0 and base_pos.x < 0) else _materials["window_dark"]
					_add_box(self, Vector3(base_pos.x + wx_off, floor_y, south_z), Vector3(1.15, 1.85, 0.14), wm, false)
					_add_box(self, Vector3(base_pos.x + wx_off, floor_y - 1.0, south_z + 0.08), Vector3(1.4, 0.16, 0.26), _materials["concrete"], false)


func _build_warehouse_building(base_pos: Vector3, sz: Vector3, fac_path: String) -> void:
	_add_box(self, base_pos + Vector3(0, sz.y * 0.5, 0), sz, _materials["concrete"], true, 0.0, "PumpingWarehouse")
	_add_box(self, base_pos + Vector3(0, sz.y + 0.4, 0), Vector3(sz.x + 0.5, 0.8, sz.z + 0.5), _materials["metal_sheet"], false)
	var wall_x := base_pos.x - sz.x * 0.5 - 0.06
	for z in [-8.0, -2.5, 3.0, 8.5]:
		_place_submesh(fac_path, "window_centered_medium_02", Vector3(wall_x, 4.2, z), Vector3(0, -90, 0), Vector3(1.25, 1.25, 1.25))
		_place_submesh(fac_path, "cornice02_standard_standard_01", Vector3(wall_x - 0.08, 8.2, z), Vector3(0, -90, 0), Vector3(1.4, 1.4, 1.4))


func _build_seawall_and_gate() -> void:
	# Heavy mossy stone Seawall across Z = -15.6 with central 6m arched gate opening
	_add_box(self, Vector3(-10.5, 2.2, -15.6), Vector3(15.0, 4.4, 1.4), _materials["brick_moss"], true, 0.0, "SeawallWest")
	_add_box(self, Vector3(10.5, 2.2, -15.6), Vector3(15.0, 4.4, 1.4), _materials["brick_moss"], true, 0.0, "SeawallEast")
	# Gate stone pillars & lintel beam
	_add_box(self, Vector3(-3.3, 2.5, -15.6), Vector3(1.0, 5.0, 1.8), _materials["concrete"], true)
	_add_box(self, Vector3(3.3, 2.5, -15.6), Vector3(1.0, 5.0, 1.8), _materials["concrete"], true)
	_add_box(self, Vector3(0.0, 4.7, -15.6), Vector3(7.6, 0.9, 1.7), _materials["concrete"], false)

	# Chainlink quarantine fencing topping the seawall
	var fence_path := "res://assets/models/polyhaven/modular_chainlink_fence/modular_chainlink_fence_1k.gltf"
	for x in [-11.0, -7.5, 7.5, 11.0]:
		_place_submesh(fence_path, "modular_chainlink_fence_door_frame", Vector3(x, 4.4, -15.6), Vector3.ZERO, Vector3(1.4, 0.9, 1.0))

	# Hinged Real Poly Haven Large Iron Gate (two leaves meeting in the center)
	var gate_path := "res://assets/models/polyhaven/large_iron_gate/large_iron_gate_1k.gltf"
	gate_left_pivot = Node3D.new()
	gate_left_pivot.name = "SeawallGateLeft"
	gate_left_pivot.position = Vector3(-2.85, 0.28, -15.6)
	add_child(gate_left_pivot)
	var g_left := _instantiate_model(gate_path)
	if g_left:
		g_left.position = Vector3(1.42, 0.0, 0.0)
		g_left.scale = Vector3(0.96, 1.32, 1.0)
		gate_left_pivot.add_child(g_left)

	gate_right_pivot = Node3D.new()
	gate_right_pivot.name = "SeawallGateRight"
	gate_right_pivot.position = Vector3(2.85, 0.28, -15.6)
	add_child(gate_right_pivot)
	var g_right := _instantiate_model(gate_path)
	if g_right:
		g_right.position = Vector3(-1.42, 0.0, 0.0)
		g_right.scale = Vector3(0.96, 1.32, 1.0)
		gate_right_pivot.add_child(g_right)

	# Solid physics blocker across gate until unlocked
	gate_blocker = StaticBody3D.new()
	gate_blocker.name = "GateBlocker"
	gate_blocker.collision_layer = 1
	gate_blocker.position = Vector3(0.0, 2.0, -15.6)
	var gcol := CollisionShape3D.new()
	var gsh := BoxShape3D.new()
	gsh.size = Vector3(6.0, 4.2, 0.9)
	gcol.shape = gsh
	gate_blocker.add_child(gcol)
	add_child(gate_blocker)


func _build_lighthouse() -> void:
	var lh := Node3D.new()
	lh.name = "CoastalLighthouse"
	lh.position = Vector3(-11.2, 0.0, -34.0)
	add_child(lh)

	# Rocky concrete island plinth
	var plinth := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 4.6
	pm.bottom_radius = 6.2
	pm.height = 3.4
	pm.material = _materials["brick_moss"]
	plinth.mesh = pm
	plinth.position.y = 0.6
	lh.add_child(plinth)

	# Main tapered coastal stone/concrete Lighthouse Tower (24m tall!)
	var tower := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 2.35
	tm.bottom_radius = 3.7
	tm.height = 22.0
	tm.radial_segments = 20
	tm.material = _materials["concrete"]
	tower.mesh = tm
	tower.position.y = 12.6
	lh.add_child(tower)

	# Dark coastal stripe bands on tower for classic maritime silhouette
	for band_y in [8.5, 16.0]:
		var band := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		var r := lerpf(3.55, 2.5, (band_y - 2.0) / 22.0)
		bm.top_radius = r + 0.05
		bm.bottom_radius = r + 0.14
		bm.height = 2.8
		bm.material = _materials["metal_sheet"]
		band.mesh = bm
		band.position.y = band_y
		lh.add_child(band)

	# Iron gallery walkway deck
	var gallery := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 3.1
	gm.bottom_radius = 2.7
	gm.height = 0.7
	gm.material = _materials["metal_sheet"]
	gallery.mesh = gm
	gallery.position.y = 23.8
	lh.add_child(gallery)

	# Glass Lantern Room housing
	var glass := MeshInstance3D.new()
	var glm := CylinderMesh.new()
	glm.top_radius = 1.95
	glm.bottom_radius = 1.95
	glm.height = 2.8
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.95, 0.86, 0.62, 0.85)
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.84, 0.52)
	gmat.emission_energy_multiplier = 2.6
	glm.material = gmat
	glass.mesh = glm
	glass.position.y = 25.5
	lh.add_child(glass)

	# Copper conical dome roof
	var dome := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.12
	dm.bottom_radius = 2.4
	dm.height = 2.4
	dm.material = _materials["metal_sheet"]
	dome.mesh = dm
	dome.position.y = 28.0
	lh.add_child(dome)

	# Rotating Dual-Beam Volumetric Lighthouse Beacon!
	lighthouse_pivot = Node3D.new()
	lighthouse_pivot.name = "LighthouseBeaconPivot"
	lighthouse_pivot.position = Vector3(0.0, 25.5, 0.0)
	lh.add_child(lighthouse_pivot)

	lighthouse_spot_a = SpotLight3D.new()
	lighthouse_spot_a.light_color = Color(1.0, 0.88, 0.64)
	lighthouse_spot_a.light_energy = 14.0
	lighthouse_spot_a.spot_range = 75.0
	lighthouse_spot_a.spot_angle = 24.0
	lighthouse_spot_a.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
	lighthouse_spot_a.visible = false
	lighthouse_pivot.add_child(lighthouse_spot_a)

	lighthouse_spot_b = SpotLight3D.new()
	lighthouse_spot_b.light_color = Color(1.0, 0.88, 0.64)
	lighthouse_spot_b.light_energy = 14.0
	lighthouse_spot_b.spot_range = 75.0
	lighthouse_spot_b.spot_angle = 24.0
	lighthouse_spot_b.rotation_degrees = Vector3(-18.0, 180.0, 0.0)
	lighthouse_spot_b.visible = false
	lighthouse_pivot.add_child(lighthouse_spot_b)

	lighthouse_cone_a = _create_volumetric_cone(5.5, 38.0, Color(1.0, 0.90, 0.66, 0.24))
	lighthouse_cone_a.position = Vector3(0.0, 0.0, -19.0)
	lighthouse_cone_a.rotation_degrees = Vector3(72.0, 0.0, 0.0)
	lighthouse_cone_a.visible = false
	lighthouse_pivot.add_child(lighthouse_cone_a)

	lighthouse_cone_b = _create_volumetric_cone(5.5, 38.0, Color(1.0, 0.90, 0.66, 0.24))
	lighthouse_cone_b.position = Vector3(0.0, 0.0, 19.0)
	lighthouse_cone_b.rotation_degrees = Vector3(-72.0, 0.0, 0.0)
	lighthouse_cone_b.visible = false
	lighthouse_pivot.add_child(lighthouse_cone_b)

	# Layla's warm rescue signal lantern on the gallery railing (flashes Morse-like in Ending!)
	layla_signal_bulb = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.28
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(1.0, 0.72, 0.30)
	smat.emission_enabled = true
	smat.emission = Color(1.0, 0.66, 0.22)
	smat.emission_energy_multiplier = 5.0
	sm.material = smat
	layla_signal_bulb.mesh = sm
	layla_signal_bulb.position = Vector3(2.8, 24.4, 0.4)
	lh.add_child(layla_signal_bulb)

	layla_signal_light = OmniLight3D.new()
	layla_signal_light.light_color = Color(1.0, 0.70, 0.32)
	layla_signal_light.light_energy = 2.8
	layla_signal_light.omni_range = 14.0
	layla_signal_light.position = Vector3(3.1, 24.5, 0.4)
	lh.add_child(layla_signal_light)


func _create_volumetric_cone(radius: float, height: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 16
	cm.cap_top = false
	cm.cap_bottom = false
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/light_cone.gdshader")
	sm.set_shader_parameter("beam_color", col)
	cm.material = sm
	mi.mesh = cm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_street_lighting() -> void:
	var lamp_path := "res://assets/models/polyhaven/street_lamp_01/street_lamp_01_1k.gltf"
	var lantern_path := "res://assets/models/polyhaven/wooden_lantern_01/wooden_lantern_01_1k.gltf"

	# [position, rot_y_deg, required_breakers_to_turn_on, color, flicker]
	var lamp_specs := [
		[Vector3(-9.3, 0.32, 18.0), 90.0, 0, Color(1.0, 0.72, 0.38), true],   # Warm flickering arrival lamp
		[Vector3(9.3, 0.32, 10.5), -90.0, 0, Color(1.0, 0.70, 0.36), false],  # Avenue south-east lamp
		[Vector3(-9.3, 0.32, 2.0), 90.0, 1, Color(1.0, 0.74, 0.42), false],   # Powers on at Breaker 1!
		[Vector3(-21.5, 0.32, 2.5), 0.0, 1, Color(0.75, 0.85, 1.0), true],    # West Alley cold lamp
		[Vector3(9.3, 0.32, -6.5), -90.0, 2, Color(1.0, 0.76, 0.44), false],  # Powers on at Breaker 2!
		[Vector3(21.5, 0.32, 3.0), 180.0, 2, Color(1.0, 0.72, 0.38), false],  # East Pumping Courtyard
		[Vector3(-5.0, 0.32, -13.2), 0.0, 3, Color(1.0, 0.82, 0.50), false],  # Seawall Gate Flood West
		[Vector3(5.0, 0.32, -13.2), 0.0, 3, Color(1.0, 0.82, 0.50), false],   # Seawall Gate Flood East
	]

	for spec in lamp_specs:
		var pos: Vector3 = spec[0]
		var rot_y: float = spec[1]
		var req: int = spec[2]
		var col: Color = spec[3]
		var flk: bool = spec[4]

		_place_model(lamp_path, pos, Vector3(0, rot_y, 0), Vector3.ONE * 1.12)
		var l_node := OmniLight3D.new()
		l_node.position = pos + Vector3(0.0, 4.15, 0.0)
		l_node.light_color = col
		l_node.light_energy = 3.2 if req == 0 else 0.0
		l_node.omni_range = 13.5
		l_node.omni_attenuation = 1.45
		l_node.shadow_enabled = false
		add_child(l_node)

		var cone := _create_volumetric_cone(2.6, 4.2, Color(col.r, col.g, col.b, 0.14))
		cone.position = pos + Vector3(0.0, 2.05, 0.0)
		cone.visible = (req == 0)
		add_child(cone)

		district_lamps.append({
			"light": l_node,
			"cone": cone,
			"req": req,
			"flicker": flk,
			"base_energy": 3.2,
			"phase": randf() * TAU,
		})

	# Warm cozy/eerie maritime lanterns along Arrival Pier and Escape Pier
	for lpos in [
		Vector3(3.1, 0.95, 32.5),
		Vector3(-3.1, 0.95, 26.0),
		Vector3(-3.1, 1.05, -21.0),
		Vector3(3.1, 1.05, -31.0),
		Vector3(-3.1, 1.05, -41.0),
	]:
		_place_model(lantern_path, lpos, Vector3.ZERO, Vector3.ONE * 1.15)
		var ol := OmniLight3D.new()
		ol.position = lpos + Vector3(0, 0.25, 0)
		ol.light_color = Color(1.0, 0.68, 0.30)
		ol.light_energy = 1.85
		ol.omni_range = 8.5
		add_child(ol)


func _build_props_and_storytelling() -> void:
	var car_path := "res://assets/models/polyhaven/covered_car/covered_car_1k.gltf"
	var barrier_path := "res://assets/models/polyhaven/concrete_road_barrier/concrete_road_barrier_1k.gltf"
	var crate_path := "res://assets/models/polyhaven/wooden_crate_01/wooden_crate_01_1k.gltf"
	var barrel_path := "res://assets/models/polyhaven/wooden_barrels_01/wooden_barrels_01_1k.gltf"
	var trash_path := "res://assets/models/polyhaven/metal_trash_can/metal_trash_can_1k.gltf"
	var stove_path := "res://assets/models/polyhaven/barrel_stove/barrel_stove_1k.gltf"
	var stone_path := "res://assets/models/polyhaven/stone_01/stone_01_1k.gltf"
	var sec_light_path := "res://assets/models/polyhaven/security_light/security_light_1k.gltf"

	# Half-submerged abandoned covered car in Main Flooded Avenue
	_place_model(car_path, Vector3(3.8, 0.26, 13.5), Vector3(0, -22, 3), Vector3.ONE, self, Vector3(1.85, 1.5, 4.3))

	# Flooded evacuation concrete barriers
	_place_model(barrier_path, Vector3(-4.2, 0.0, 15.2), Vector3(0, 18, 0), Vector3.ONE, self, Vector3(1.6, 0.9, 0.7))
	_place_model(barrier_path, Vector3(-6.0, 0.0, 14.6), Vector3(0, 8, 0), Vector3.ONE, self, Vector3(1.6, 0.9, 0.7))
	_place_model(barrier_path, Vector3(5.6, 0.0, 4.2), Vector3(0, -14, 0), Vector3.ONE, self, Vector3(1.6, 0.9, 0.7))
	_place_model(barrier_path, Vector3(-5.0, 0.0, -3.5), Vector3(0, 24, 0), Vector3.ONE, self, Vector3(1.6, 0.9, 0.7))

	# Atmospheric crates, maritime barrels, trash cans
	for cpos in [
		[Vector3(-2.4, 0.45, 28.5), 15.0],
		[Vector3(2.8, 0.45, 27.2), -25.0],
		[Vector3(5.6, 0.05, 13.2), 10.0],
		[Vector3(-24.0, 0.05, 7.5), 32.0],
		[Vector3(18.0, 0.05, 3.8), -18.0],
		[Vector3(-3.8, 0.34, -14.0), 12.0],
		[Vector3(-2.6, 0.45, -26.0), 8.0],
		[Vector3(2.5, 0.45, -35.5), -14.0],
	]:
		_place_model(crate_path, cpos[0], Vector3(0, cpos[1], 0), Vector3.ONE * 1.15, self, Vector3(0.9, 0.45, 0.5))

	for bpos in [
		Vector3(-8.4, 0.05, 12.0),
		Vector3(-24.8, 0.05, -2.5),
		Vector3(24.0, 0.05, 5.2),
		Vector3(23.2, 0.05, -5.8),
		Vector3(-7.8, 0.05, -8.5),
	]:
		_place_model(barrel_path, bpos, Vector3(0, randf_range(0, 360), 0), Vector3.ONE, self, Vector3(0.85, 1.0, 0.85))

	for tpos in [Vector3(-19.5, 0.05, 6.2), Vector3(-25.8, 0.05, 11.2), Vector3(8.8, 0.32, -1.5)]:
		_place_model(trash_path, tpos, Vector3(0, randf_range(0, 360), 0), Vector3.ONE, self, Vector3(0.65, 1.0, 0.65))

	# Dying warm ember barrel stove in East Pumping Courtyard
	_place_model(stove_path, Vector3(19.5, 0.05, 3.0), Vector3.ZERO, Vector3.ONE * 1.15, self, Vector3(0.7, 1.0, 0.7))
	barrel_ember_light = OmniLight3D.new()
	barrel_ember_light.position = Vector3(19.5, 1.25, 3.0)
	barrel_ember_light.light_color = Color(1.0, 0.45, 0.16)
	barrel_ember_light.light_energy = 2.6
	barrel_ember_light.omni_range = 10.5
	add_child(barrel_ember_light)

	# Warehouse security lights
	_place_model(sec_light_path, Vector3(27.6, 5.4, 3.0), Vector3(0, -90, 0), Vector3.ONE * 1.5)
	_place_model(sec_light_path, Vector3(0.0, 4.9, -14.8), Vector3(0, 0, 0), Vector3.ONE * 1.6)

	# Breakwater sea rocks emerging from the flooded outer harbor around pier & lighthouse
	for rspec in [
		[Vector3(-12.0, -0.2, 29.0), Vector3(16, 18, 16), 20.0],
		[Vector3(11.5, -0.2, 31.0), Vector3(18, 15, 18), 75.0],
		[Vector3(-16.5, -0.1, -24.0), Vector3(22, 24, 20), 130.0],
		[Vector3(12.5, -0.1, -28.0), Vector3(20, 22, 18), 45.0],
		[Vector3(-15.5, -0.1, -43.0), Vector3(24, 26, 22), 190.0],
		[Vector3(13.5, -0.1, -45.0), Vector3(20, 20, 20), 110.0],
	]:
		_place_model(stone_path, rspec[0], Vector3(0, rspec[2], 0), rspec[1])


func _build_gameplay_interactables() -> void:
	var radio_path := "res://assets/models/polyhaven/vintage_radio_transceiver/vintage_radio_transceiver_1k.gltf"
	var ubox1_path := "res://assets/models/polyhaven/utility_box_01/utility_box_01_1k.gltf"
	var ubox2_path := "res://assets/models/polyhaven/utility_box_02/utility_box_02_1k.gltf"
	var cab_path := "res://assets/models/polyhaven/vintage_cabinet_01/vintage_cabinet_01_1k.gltf"
	var lantern_path := "res://assets/models/polyhaven/wooden_lantern_01/wooden_lantern_01_1k.gltf"

	# === 4 LORE CLUES ===
	# Clue 1: Distress Radio on Arrival Pier crate
	_place_model(radio_path, Vector3(-2.4, 0.92, 28.5), Vector3(0, 35, 0), Vector3.ONE * 1.1)
	_spawn_interactable("radio_distress", "clue", "فحص جهاز اللاسلكي", Vector3(-2.4, 1.0, 28.5), Color(0.35, 0.95, 0.78), 2.7)

	# Clue 2: Harbor Watchman's Log beside Abandoned Car
	_spawn_clue_dossier(Vector3(5.6, 0.50, 13.2), lantern_path)
	_spawn_interactable("watchman_log", "clue", "قراءة دفتر حارس المرفأ", Vector3(5.6, 0.85, 13.2), Color(1.0, 0.82, 0.36), 2.7)

	# Clue 3: Pumping Station Report in East Courtyard
	_spawn_clue_dossier(Vector3(18.0, 0.50, 3.8), lantern_path)
	_spawn_interactable("pumping_report", "clue", "قراءة تقرير محطة الضخ", Vector3(18.0, 0.85, 3.8), Color(1.0, 0.82, 0.36), 2.7)

	# Clue 4: Layla's Final Note by Seawall Gate
	_spawn_clue_dossier(Vector3(-3.8, 0.78, -14.0), lantern_path)
	_spawn_interactable("layla_note", "clue", "قراءة رسالة ليلى الأخيرة", Vector3(-3.8, 1.05, -14.0), Color(1.0, 0.78, 0.34), 2.8)

	# === 3 FLOODED POWER BREAKERS ===
	var breaker_specs := [
		["breaker_square", "قاطع الساحة الغارقة", ubox1_path, Vector3(-9.7, 0.32, 6.5), 90.0],
		["breaker_alley", "قاطع الزقاق الغربي", ubox2_path, Vector3(-26.9, 0.05, 2.5), 90.0],
		["breaker_pump", "قاطع محطة الضخ", ubox2_path, Vector3(26.9, 0.05, -1.5), -90.0],
	]
	for b in breaker_specs:
		_place_model(b[2], b[3], Vector3(0, b[4], 0), Vector3.ONE * 1.18, self, Vector3(0.7, 1.4, 0.6))
		_spawn_interactable(b[0], "breaker", b[1], b[3] + Vector3(0, 1.25, 0), Color(1.0, 0.25, 0.16), 2.9)

	# === 4 WALK-IN HIDING CABINETS ===
	# [id, pos, rot_y_deg (cabinet faces +Z locally -> rotated by rot_y)]
	var hide_specs := [
		["hide_south", Vector3(10.6, 0.50, 16.5), -90.0],
		["hide_center", Vector3(-10.6, 0.50, -4.5), 90.0],
		["hide_west", Vector3(-25.5, 0.35, -9.2), 0.0],
		["hide_east", Vector3(25.2, 0.35, 9.8), -90.0],
	]
	for h in hide_specs:
		var pos: Vector3 = h[1]
		var rot_y: float = h[2]
		_place_model(cab_path, pos, Vector3(0, rot_y, 0), Vector3(0.95, 1.0, 1.25), self, Vector3(1.9, 2.4, 0.85))
		var fwd := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(rot_y))
		var inter := _spawn_interactable(h[0], "hiding_spot", "اختبئ داخل الخزانة", pos + fwd * 0.85 + Vector3(0, 1.0, 0), Color(0.45, 0.72, 0.86), 2.7)
		inter.hide_camera_pos = pos + fwd * 0.18 + Vector3(0, 1.45, 0)
		inter.hide_camera_yaw = deg_to_rad(rot_y) + PI
		inter.hide_exit_pos = pos + fwd * 1.55 + Vector3(0, 0.25, 0)

	# === SEAWALL GATE EMERGENCY KEYPAD TERMINAL ===
	_place_model(ubox1_path, Vector3(3.6, 0.32, -14.2), Vector3(0, 0, 0), Vector3.ONE * 1.05, self, Vector3(0.6, 1.2, 0.5))
	_spawn_interactable("gate_terminal", "gate_terminal", "لوحة بوابة المنارة", Vector3(3.6, 1.25, -13.9), Color(0.95, 0.22, 0.20), 2.9)

	# === ESCAPE BOAT AT NORTH PIER TIP ===
	_build_escape_boat(true)


func _spawn_clue_dossier(pos: Vector3, lantern_path: String) -> void:
	# Waterproof glowing dossier folder + coastal lantern next to it
	var page := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.36, 0.03, 0.28)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.88, 0.82, 0.68)
	mat.emission_enabled = true
	mat.emission = Color(0.92, 0.78, 0.48)
	mat.emission_energy_multiplier = 0.55
	pm.material = mat
	page.mesh = pm
	page.position = pos + Vector3(0.0, 0.04, 0.0)
	page.rotation.y = 0.25
	add_child(page)
	_place_model(lantern_path, pos + Vector3(0.32, 0.15, -0.1), Vector3.ZERO, Vector3.ONE * 0.8)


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

	# Glowing emissive indicator beacon (zero GPU light shader overhead, blooms beautifully!)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.09 if itype == "breaker" or itype == "gate_terminal" else 0.065
	sm.height = sm.radius * 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = light_col
	mat.emission_enabled = true
	mat.emission = light_col
	mat.emission_energy_multiplier = 2.0
	mat.roughness = 0.2
	sm.material = mat
	orb.mesh = sm
	orb.position = Vector3(0, 0.28, 0)
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inter.add_child(orb)
	inter.indicator_mesh = orb
	inter.indicator_mat = mat

	add_child(inter)
	return inter


func _build_escape_boat(with_interactable: bool) -> void:
	escape_boat_root = Node3D.new()
	escape_boat_root.name = "EscapeBoat"
	escape_boat_base_pos = Vector3(0.0, 0.16, -49.2)
	escape_boat_root.position = escape_boat_base_pos
	add_child(escape_boat_root)

	var boat := _instantiate_model("res://assets/models/props/Lifeboat.glb")
	if boat:
		# Quaternius Lifeboat.glb has 0.01m mesh unit; normalize to ~4.6m realistic escape launch
		boat.scale = Vector3.ONE * 3.6
		boat.rotation_degrees = Vector3(0, 90, 0)
		CharacterRigHelper._tint_all_meshes(boat, Color(0.46, 0.49, 0.52), 0.48)
		escape_boat_root.add_child(boat)
	else:
		_add_box(escape_boat_root, Vector3.ZERO, Vector3(2.2, 0.8, 4.6), _materials["wood_planks"], false)

	var boat_lantern := OmniLight3D.new()
	boat_lantern.light_color = Color(0.42, 0.96, 0.78)
	boat_lantern.light_energy = 2.5
	boat_lantern.omni_range = 11.0
	boat_lantern.position = Vector3(0, 1.3, 1.2)
	escape_boat_root.add_child(boat_lantern)

	if with_interactable:
		_spawn_interactable("escape_boat", "escape_boat", "تشغيل قارب النجاة والهروب!", Vector3(0.0, 1.0, -45.6), Color(0.35, 0.98, 0.78), 3.6)


func power_on_district(repaired_count: int) -> void:
	for d in district_lamps:
		if d["req"] <= repaired_count:
			var l: OmniLight3D = d["light"]
			var c: MeshInstance3D = d["cone"]
			l.light_energy = d["base_energy"]
			c.visible = true
	if repaired_count >= GameState.TOTAL_BREAKERS:
		trigger_lighthouse_beacon()


func trigger_lighthouse_beacon() -> void:
	_beacon_active = true
	if lighthouse_spot_a:
		lighthouse_spot_a.visible = true
		lighthouse_spot_b.visible = true
		lighthouse_cone_a.visible = true
		lighthouse_cone_b.visible = true


func open_seawall_gate() -> void:
	_gate_opening = true
	if gate_blocker and is_instance_valid(gate_blocker):
		gate_blocker.queue_free()
		gate_blocker = null
	# Unlock northern pier connection in Stalker AI graph!
	if not (22 in waypoint_edges[9]):
		waypoint_edges[9].append(22)
	trigger_lighthouse_beacon()


func start_boat_departure() -> void:
	_boat_departing = true


func apply_graphics_quality(level: int) -> void:
	if not world_env or not world_env.environment:
		return
	var env := world_env.environment
	match level:
		0:  # Low (Maximum FPS)
			env.glow_enabled = false
			if moon_light:
				moon_light.shadow_enabled = false
		1:  # Medium (Balanced - fast mobile 60fps)
			env.glow_enabled = true
			env.glow_bloom = 0.20
			if moon_light:
				moon_light.shadow_enabled = false
		_:  # High (Cinematic)
			env.glow_enabled = true
			env.glow_bloom = 0.28
			if moon_light:
				moon_light.shadow_enabled = true


func _process(delta: float) -> void:
	_time += delta

	# Rotating Coastal Lighthouse Beacon
	if _beacon_active and lighthouse_pivot:
		lighthouse_pivot.rotation.y += delta * 0.62

	# Layla's SOS lantern signal from top of Lighthouse
	if layla_signal_light:
		var morse := 1.0 if (fmod(_time, 2.4) < 0.35 or (fmod(_time, 2.4) > 0.6 and fmod(_time, 2.4) < 0.95)) else 0.18
		layla_signal_light.light_energy = 3.2 * morse

	# Flickering coastal streetlamps & barrel fire embers
	for d in district_lamps:
		var l: OmniLight3D = d["light"]
		if l.light_energy > 0.01 and d["flicker"]:
			var n := sin(_time * 13.0 + d["phase"]) * sin(_time * 29.0)
			l.light_energy = d["base_energy"] * (0.35 if n > 0.72 else 1.0)
	if barrel_ember_light:
		barrel_ember_light.light_energy = 2.4 + 0.55 * sin(_time * 9.3) * cos(_time * 5.7)

	# Swinging open the heavy Seawall Iron Gate
	if _gate_opening and _gate_open_progress < 1.0:
		_gate_open_progress = minf(1.0, _gate_open_progress + delta * 0.45)
		var ease_p := smoothstep(0.0, 1.0, _gate_open_progress)
		if gate_left_pivot:
			gate_left_pivot.rotation.y = lerpf(0.0, -deg_to_rad(102.0), ease_p)
		if gate_right_pivot:
			gate_right_pivot.rotation.y = lerpf(0.0, deg_to_rad(102.0), ease_p)

	# Escape boat gentle harbor bobbing / departure into the night sea
	if escape_boat_root:
		if _boat_departing:
			escape_boat_root.position.z -= delta * 5.8
			escape_boat_root.position.x += sin(_time * 0.9) * delta * 0.8
			escape_boat_root.position.y = escape_boat_base_pos.y + sin(_time * 2.5) * 0.12
			escape_boat_root.rotation.z = sin(_time * 2.0) * 0.06
		else:
			escape_boat_root.position.y = escape_boat_base_pos.y + sin(_time * 1.9) * 0.08
			escape_boat_root.rotation.z = sin(_time * 1.4) * 0.035

	# Periodic cinematic storm lightning + rolling thunder
	_lightning_timer -= delta
	if _lightning_timer <= 0.0:
		_lightning_timer = randf_range(17.0, 31.0)
		_lightning_flash = 1.0
		AudioManager.play_thunder()
	if _lightning_flash > 0.0 and moon_light:
		_lightning_flash = maxf(0.0, _lightning_flash - delta * 2.8)
		var pulse := 1.0 if (_lightning_flash > 0.72 or (_lightning_flash > 0.35 and _lightning_flash < 0.52)) else 0.0
		moon_light.light_energy = 0.95 + pulse * 2.6
	elif moon_light:
		moon_light.light_energy = 0.95
