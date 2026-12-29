extends RefCounted
class_name CharacterRigHelper

const FEMALE_CHAR_PATH := "res://assets/characters/quaternius/Superhero_Female_FullBody.gltf"
const MALE_CHAR_PATH := "res://assets/characters/quaternius/Superhero_Male_FullBody.gltf"
const UAL1_PATH := "res://assets/characters/quaternius/UAL1_Standard.glb"
const UAL2_PATH := "res://assets/characters/quaternius/UAL2_Standard.glb"
const FLASHLIGHT_PATH := "res://assets/models/polyhaven/vintage_flashlight/vintage_flashlight_1k.gltf"
const DIVE_TANK_PATH := "res://assets/models/polyhaven/small_lpg_tank/small_lpg_tank_1k.gltf"
const BACKPACK_PATH := "res://assets/models/props/Backpack.glb"
const LAYAN_SUIT_TEX := "res://assets/characters/quaternius/T_Layan_DiveSuit.png"
const MOSS_NORMAL_PATH := "res://assets/textures/brick_moss_001/normal.jpg"
const SOFT_SPLASH_TEX := "res://assets/textures/fx/soft_splash.png"

const LOOP_ANIMS := [
	"Idle", "Idle_Torch", "Idle_Lantern", "Idle_Talking",
	"Walk", "Walk_Formal", "Jog_Fwd", "Sprint",
	"Crouch_Idle", "Crouch_Fwd", "Fixing_Kneeling",
	"Swim_Idle", "Swim_Fwd", "Zombie_Idle", "Zombie_Walk_Fwd"
]

static var _cached_anim_lib: AnimationLibrary = null


static func clear_cache() -> void:
	_cached_anim_lib = null


static func get_shared_animation_library() -> AnimationLibrary:
	if _cached_anim_lib != null:
		return _cached_anim_lib
	var lib := AnimationLibrary.new()
	for path in [UAL1_PATH, UAL2_PATH]:
		if not ResourceLoader.exists(path):
			continue
		var sc: PackedScene = load(path)
		if not sc:
			continue
		var inst := sc.instantiate()
		var ap := _find_anim_player(inst)
		if ap:
			for anim_name in ap.get_animation_list():
				if lib.has_animation(anim_name):
					continue
				var anim: Animation = ap.get_animation(anim_name).duplicate(true)
				if anim_name in LOOP_ANIMS:
					anim.loop_mode = Animation.LOOP_LINEAR
				else:
					anim.loop_mode = Animation.LOOP_NONE
				lib.add_animation(anim_name, anim)
		inst.free()
	_cached_anim_lib = lib
	return lib


static func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found:
			return found
	return null


static func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var found := _find_skeleton(c)
		if found:
			return found
	return null


static func _find_mesh(node: Node, target_name: String) -> MeshInstance3D:
	if node is MeshInstance3D and node.name == target_name:
		return node
	for c in node.get_children():
		var found := _find_mesh(c, target_name)
		if found:
			return found
	return null


static func build_protagonist_rig() -> Dictionary:
	# Layan (ليان) — Female Rescue Diver (Quaternius CC0 Superhero_Female_FullBody)
	var char_path := FEMALE_CHAR_PATH if ResourceLoader.exists(FEMALE_CHAR_PATH) else MALE_CHAR_PATH
	var sc: PackedScene = load(char_path)
	var root := sc.instantiate()
	root.name = "LayanModel"
	root.rotation.y = PI

	var skel := _find_skeleton(root)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", get_shared_animation_library())

	# Realistic matte tactical storm-wet dark navy rescue wetsuit
	var suit_tex: Texture2D = load(LAYAN_SUIT_TEX) if ResourceLoader.exists(LAYAN_SUIT_TEX) else null
	var body_mesh := _find_mesh(root, "Superhero_Female")
	if not body_mesh:
		body_mesh = _find_mesh(root, "SuperHero_Male")
	if body_mesh and body_mesh.mesh:
		for s in range(body_mesh.mesh.get_surface_count()):
			var base: Material = body_mesh.get_active_material(s)
			var m: StandardMaterial3D = base.duplicate() if base is StandardMaterial3D else StandardMaterial3D.new()
			if suit_tex:
				m.albedo_texture = suit_tex
				m.albedo_color = Color(0.92, 0.94, 0.96)
			else:
				m.albedo_color = ThemeHelper.COL_MIDNIGHT
			m.roughness_texture = null
			m.metallic_texture = null
			m.roughness = 0.72  # Authentic matte damp neoprene wetsuit
			m.metallic = 0.04
			body_mesh.set_surface_override_material(s, m)

	if skel:
		# 1. Right Hand: Poly Haven CC0 vintage_flashlight
		var hand_att := BoneAttachment3D.new()
		hand_att.name = "RightHandAttachment"
		hand_att.bone_name = "hand_r"
		skel.add_child(hand_att)
		if ResourceLoader.exists(FLASHLIGHT_PATH):
			var fl_sc: PackedScene = load(FLASHLIGHT_PATH)
			var fl := fl_sc.instantiate()
			fl.scale = Vector3.ONE * 0.84
			fl.position = Vector3(0.02, 0.08, 0.04)
			fl.rotation_degrees = Vector3(90, 0, 0)
			hand_att.add_child(fl)

		# 2. Upper Back: Rescue Diver Oxygen Tank (Poly Haven small_lpg_tank) + Calibrated Cyan Band & Orange Strobe
		var back_att := BoneAttachment3D.new()
		back_att.name = "DivePackAttachment"
		back_att.bone_name = "spine_03"
		skel.add_child(back_att)

		if ResourceLoader.exists(DIVE_TANK_PATH):
			var tank_sc: PackedScene = load(DIVE_TANK_PATH)
			var tank := tank_sc.instantiate()
			tank.scale = Vector3(0.40, 0.70, 0.40)
			tank.position = Vector3(0.0, -0.22, -0.17)
			_tint_all_meshes(tank, Color(0.24, 0.30, 0.36), 0.42, 0.50)
			back_att.add_child(tank)

			# Subtle cyan dive-collar reflector (zero bloom blowout!)
			var band := MeshInstance3D.new()
			var bmesh := CylinderMesh.new()
			bmesh.top_radius = 0.088
			bmesh.bottom_radius = 0.088
			bmesh.height = 0.042
			bmesh.radial_segments = 14
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = ThemeHelper.COL_CYAN_MUTED
			bmat.emission_enabled = true
			bmat.emission = ThemeHelper.COL_PUZZLE_CYAN
			bmat.emission_energy_multiplier = 0.52
			bmat.roughness = 0.35
			bmesh.material = bmat
			band.mesh = bmesh
			band.position = Vector3(0.0, 0.12, -0.17)
			back_att.add_child(band)
		elif ResourceLoader.exists(BACKPACK_PATH):
			var bp_sc: PackedScene = load(BACKPACK_PATH)
			var bp := bp_sc.instantiate()
			bp.scale = Vector3.ONE * 0.12
			bp.position = Vector3(0.0, 0.02, -0.15)
			bp.rotation_degrees = Vector3(0, 180, 0)
			_tint_all_meshes(bp, ThemeHelper.COL_COLD_OCEAN, 0.52, 0.08)
			back_att.add_child(bp)

		# Subtle warm-orange rescue diver shoulder locator beacon
		var strobe := MeshInstance3D.new()
		var smesh := BoxMesh.new()
		smesh.size = Vector3(0.055, 0.022, 0.036)
		var smat := StandardMaterial3D.new()
		smat.albedo_color = ThemeHelper.COL_WARN_ORANGE
		smat.emission_enabled = true
		smat.emission = ThemeHelper.COL_WARN_ORANGE
		smat.emission_energy_multiplier = 0.65
		smesh.material = smat
		strobe.mesh = smesh
		strobe.position = Vector3(-0.14, 0.15, -0.05)
		back_att.add_child(strobe)

		# 3. Head: Sculpted wet dark hair crown + braided ponytail + rescue dive goggles on forehead!
		var head_att := BoneAttachment3D.new()
		head_att.name = "DiveGearHead"
		head_att.bone_name = "Head"
		skel.add_child(head_att)

		var hair_mat := StandardMaterial3D.new()
		hair_mat.albedo_color = Color(0.05, 0.045, 0.05)  # Matte dark wet hair
		hair_mat.roughness = 0.82
		hair_mat.metallic = 0.0

		var hair_cap := MeshInstance3D.new()
		var hcm := SphereMesh.new()
		hcm.radius = 0.102
		hcm.height = 0.186
		hcm.radial_segments = 16
		hcm.rings = 10
		hcm.material = hair_mat
		hair_cap.mesh = hcm
		hair_cap.position = Vector3(0.0, 0.104, -0.014)
		hair_cap.scale = Vector3(0.96, 0.98, 1.03)
		head_att.add_child(hair_cap)

		# Practical tucked rescue diver hair bun & ponytail behind collar
		var bun := MeshInstance3D.new()
		var bunm := SphereMesh.new()
		bunm.radius = 0.046
		bunm.height = 0.088
		bunm.material = hair_mat
		bun.mesh = bunm
		bun.position = Vector3(0.0, 0.068, -0.125)
		head_att.add_child(bun)

		var tail := MeshInstance3D.new()
		var tailm := CapsuleMesh.new()
		tailm.radius = 0.026
		tailm.height = 0.165
		tailm.material = hair_mat
		tail.mesh = tailm
		tail.position = Vector3(0.0, -0.010, -0.142)
		tail.rotation_degrees = Vector3(20.0, 0.0, 0.0)
		head_att.add_child(tail)

		# Pushed-up tactical rescue dive mask on forehead + strap
		var goggle_frame := MeshInstance3D.new()
		var gfm := BoxMesh.new()
		gfm.size = Vector3(0.165, 0.058, 0.042)
		var gfmat := StandardMaterial3D.new()
		gfmat.albedo_color = Color(0.05, 0.09, 0.14)
		gfmat.roughness = 0.35
		gfmat.metallic = 0.18
		gfm.material = gfmat
		goggle_frame.mesh = gfm
		goggle_frame.position = Vector3(0.0, 0.148, 0.096)
		goggle_frame.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
		head_att.add_child(goggle_frame)

		var goggle_glass := MeshInstance3D.new()
		var ggm := BoxMesh.new()
		ggm.size = Vector3(0.14, 0.040, 0.014)
		var ggmat := StandardMaterial3D.new()
		ggmat.albedo_color = ThemeHelper.COL_CYAN_MUTED
		ggmat.roughness = 0.10
		ggmat.metallic = 0.60
		ggmat.emission_enabled = true
		ggmat.emission = ThemeHelper.COL_COLD_OCEAN
		ggmat.emission_energy_multiplier = 0.35
		ggm.material = ggmat
		goggle_glass.mesh = ggm
		goggle_glass.position = Vector3(0.0, 0.152, 0.115)
		goggle_glass.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
		head_att.add_child(goggle_glass)

	return {
		"root": root,
		"anim_player": ap,
		"skeleton": skel,
	}


static func build_stalker_rig() -> Dictionary:
	# Al-Ghariq (الغارق) — Tall, Distorted Aquatic Supernatural Creature
	# Pitch-black wet obsidian-abyssal anatomy + deep red eyes #D91F3D + soft volumetric mist & spray
	var sc: PackedScene = load(MALE_CHAR_PATH)
	var root := sc.instantiate()
	root.name = "AlGhariqModel"
	root.rotation.y = PI
	root.scale = Vector3(0.84, 1.29, 0.86)

	var skel := _find_skeleton(root)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", get_shared_animation_library())

	var moss_nor: Texture2D = load(MOSS_NORMAL_PATH) if ResourceLoader.exists(MOSS_NORMAL_PATH) else null
	var splash_tex: Texture2D = load(SOFT_SPLASH_TEX) if ResourceLoader.exists(SOFT_SPLASH_TEX) else null

	# Wet pitch-black abyssal flesh with subtle dark crimson veins (matte wet chitin, zero glossy highlight dots!)
	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.020, 0.032, 0.046)
	skin_mat.roughness = 0.44
	skin_mat.metallic = 0.08
	if moss_nor:
		skin_mat.normal_enabled = true
		skin_mat.normal_texture = moss_nor
		skin_mat.normal_scale = 1.2
		skin_mat.uv1_scale = Vector3(3.5, 3.5, 3.5)
	skin_mat.emission_enabled = true
	skin_mat.emission = Color(0.14, 0.015, 0.025)
	skin_mat.emission_energy_multiplier = 0.34

	# Organic dark obsidian aquatic fin spines (menacing dark wet chitin, subtle crimson edge sheen!)
	var fin_mat := StandardMaterial3D.new()
	fin_mat.albedo_color = Color(0.022, 0.018, 0.026)
	fin_mat.roughness = 0.24
	fin_mat.metallic = 0.20
	if moss_nor:
		fin_mat.normal_enabled = true
		fin_mat.normal_texture = moss_nor
		fin_mat.normal_scale = 0.9
	fin_mat.emission_enabled = true
	fin_mat.emission = Color(0.24, 0.02, 0.04)
	fin_mat.emission_energy_multiplier = 0.32

	var body_mesh := _find_mesh(root, "SuperHero_Male")
	if body_mesh and body_mesh.mesh:
		for s in range(body_mesh.mesh.get_surface_count()):
			body_mesh.set_surface_override_material(s, skin_mat)

	var brows := _find_mesh(root, "Eyebrows")
	if brows:
		brows.visible = false

	# Piercing Deep Red Glowing Eyes (#D91F3D) calibrated for saturated crimson glow (never clipped white!)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = ThemeHelper.COL_CREATURE_EYE
	eye_mat.emission_enabled = true
	eye_mat.emission = ThemeHelper.COL_CREATURE_EYE
	eye_mat.emission_energy_multiplier = 2.65
	eye_mat.roughness = 0.12

	var eyes := _find_mesh(root, "Eyes")
	if eyes and eyes.mesh:
		for s in range(eyes.mesh.get_surface_count()):
			eyes.set_surface_override_material(s, eye_mat)

	var eye_light: OmniLight3D = null
	var shadow_particles: CPUParticles3D = null
	var splash_particles: CPUParticles3D = null
	var bone_ids: Dictionary = {}

	if skel:
		for bn in ["spine_01", "spine_02", "spine_03", "neck_01", "Head", "upperarm_l", "upperarm_r"]:
			bone_ids[bn] = skel.find_bone(bn)

		# === HEAD: Piercing #D91F3D red eyes + slender organic tapered deep-sea gill spines ===
		var head_att := BoneAttachment3D.new()
		head_att.name = "HeadCreatureAttachment"
		head_att.bone_name = "Head"
		skel.add_child(head_att)

		for side in [-1.0, 1.0]:
			var orb := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.023
			sm.height = 0.032
			sm.material = eye_mat
			orb.mesh = sm
			orb.position = Vector3(side * 0.042, 0.068, 0.118)
			orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			head_att.add_child(orb)

			# Slender curved needle-like aquatic gill spines (tapered cylinders -> organic silhouette!)
			for gi in range(3):
				var gill := _make_tapered_spine(0.022, 0.24 - gi * 0.04, fin_mat)
				gill.position = Vector3(side * (0.10 + gi * 0.015), 0.11 - gi * 0.045, -0.02 - gi * 0.02)
				gill.rotation_degrees = Vector3(-48.0 - gi * 10.0, side * 28.0, side * -52.0)
				head_att.add_child(gill)

		# Central curved dorsal head crest spine
		var crown := _make_tapered_spine(0.028, 0.30, fin_mat)
		crown.position = Vector3(0.0, 0.22, -0.05)
		crown.rotation_degrees = Vector3(-42.0, 0.0, 0.0)
		head_att.add_child(crown)

		eye_light = OmniLight3D.new()
		eye_light.light_color = ThemeHelper.COL_CREATURE_EYE
		eye_light.light_energy = 2.4
		eye_light.omni_range = 7.5
		eye_light.omni_attenuation = 1.6
		eye_light.position = Vector3(0.0, 0.08, 0.42)
		head_att.add_child(eye_light)

		# === SPINE: Organic tapered curved obsidian aquatic dorsal spines along hunched back ===
		var spine_specs := [
			["spine_03", Vector3(0.0, 0.12, -0.17), 0.032, 0.52, Vector3(-56.0, 0.0, 0.0)],
			["spine_02", Vector3(0.0, 0.05, -0.18), 0.028, 0.44, Vector3(-64.0, 0.0, 0.0)],
			["spine_01", Vector3(0.0, 0.02, -0.16), 0.024, 0.34, Vector3(-70.0, 0.0, 0.0)],
		]
		for sp in spine_specs:
			var satt := BoneAttachment3D.new()
			satt.bone_name = sp[0]
			skel.add_child(satt)
			var spine_fin := _make_tapered_spine(float(sp[2]), float(sp[3]), fin_mat)
			spine_fin.position = sp[1]
			spine_fin.rotation_degrees = sp[4]
			satt.add_child(spine_fin)

			if sp[0] == "spine_03":
				for side in [-1.0, 1.0]:
					var shoulder_fin := _make_tapered_spine(0.026, 0.38, fin_mat)
					shoulder_fin.position = Vector3(side * 0.20, 0.14, -0.12)
					shoulder_fin.rotation_degrees = Vector3(-50.0, side * 18.0, side * -36.0)
					satt.add_child(shoulder_fin)

		# === HANDS: Elongated razor aquatic claws ===
		for h_bone in ["hand_l", "hand_r"]:
			var hatt := BoneAttachment3D.new()
			hatt.bone_name = h_bone
			skel.add_child(hatt)
			for ci in range(3):
				var claw := _make_tapered_spine(0.012, 0.24, fin_mat)
				claw.position = Vector3((ci - 1) * 0.030, 0.15, 0.025)
				claw.rotation_degrees = Vector3(15.0, 0.0, (ci - 1) * -8.0)
				hatt.add_child(claw)

		# === DARK-RED & BLACK FEATHERED SHADOW-MIST AURA (soft radial sprite — zero squares!) ===
		var aura_att := BoneAttachment3D.new()
		aura_att.name = "ShadowAuraAttachment"
		aura_att.bone_name = "spine_02"
		skel.add_child(aura_att)

		shadow_particles = CPUParticles3D.new()
		shadow_particles.amount = 22
		shadow_particles.lifetime = 1.4
		shadow_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		shadow_particles.emission_sphere_radius = 0.50
		shadow_particles.direction = Vector3(0, 0.35, 0)
		shadow_particles.spread = 80.0
		shadow_particles.gravity = Vector3(0, -0.8, 0)
		shadow_particles.initial_velocity_min = 0.15
		shadow_particles.initial_velocity_max = 0.55
		var pmesh := QuadMesh.new()
		pmesh.size = Vector2(0.55, 0.65)
		var pmat := StandardMaterial3D.new()
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.albedo_color = Color(0.22, 0.02, 0.04, 0.42)
		if splash_tex:
			pmat.albedo_texture = splash_tex
		pmesh.material = pmat
		shadow_particles.mesh = pmesh
		aura_att.add_child(shadow_particles)

	# === SOFT FEATHERED WATER SPLASH / WAKE PARTICLES at creature feet ===
	splash_particles = CPUParticles3D.new()
	splash_particles.name = "WaterWakeParticles"
	splash_particles.position = Vector3(0.0, 0.16, 0.0)
	splash_particles.amount = 20
	splash_particles.lifetime = 0.70
	splash_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	splash_particles.emission_ring_radius = 0.44
	splash_particles.emission_ring_inner_radius = 0.16
	splash_particles.emission_ring_height = 0.06
	splash_particles.direction = Vector3(0, 1.0, 0)
	splash_particles.spread = 52.0
	splash_particles.gravity = Vector3(0, -5.5, 0)
	splash_particles.initial_velocity_min = 0.6
	splash_particles.initial_velocity_max = 1.6
	var sp_mesh := QuadMesh.new()
	sp_mesh.size = Vector2(0.28, 0.28)
	var sp_mat := StandardMaterial3D.new()
	sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sp_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_mat.albedo_color = Color(0.30, 0.61, 0.71, 0.42)
	if splash_tex:
		sp_mat.albedo_texture = splash_tex
	sp_mesh.material = sp_mat
	splash_particles.mesh = sp_mesh
	root.add_child(splash_particles)

	return {
		"root": root,
		"anim_player": ap,
		"skeleton": skel,
		"eye_light": eye_light,
		"bone_ids": bone_ids,
		"shadow_particles": shadow_particles,
		"splash_particles": splash_particles,
	}


static func _make_tapered_spine(base_r: float, height: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.002
	cm.bottom_radius = base_r
	cm.height = height
	cm.radial_segments = 8
	cm.material = mat
	mi.mesh = cm
	return mi


static func _tint_all_meshes(node: Node, col: Color, rough: float, metal: float = -1.0) -> void:
	if node is MeshInstance3D and node.mesh:
		for s in range(node.mesh.get_surface_count()):
			var base: Material = node.get_active_material(s)
			var m: StandardMaterial3D = base.duplicate() if base is StandardMaterial3D else StandardMaterial3D.new()
			var mname := base.resource_name.to_lower() if base else ""
			var orig_c := m.albedo_color
			var is_glass := ("window" in mname or "glass" in mname or (orig_c.b > 0.65 and orig_c.g > 0.55 and orig_c.r < 0.72))
			if is_glass:
				m.albedo_color = Color(0.035, 0.078, 0.125)
				m.roughness = 0.14
				m.metallic = 0.48
			else:
				m.albedo_color = orig_c * col
				m.roughness = rough
				if metal >= 0.0:
					m.metallic = metal
			node.set_surface_override_material(s, m)
	for c in node.get_children():
		_tint_all_meshes(c, col, rough, metal)
