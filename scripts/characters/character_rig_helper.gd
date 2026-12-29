extends RefCounted
class_name CharacterRigHelper

const BASE_CHAR_PATH := "res://assets/characters/quaternius/Superhero_Male_FullBody.gltf"
const UAL1_PATH := "res://assets/characters/quaternius/UAL1_Standard.glb"
const UAL2_PATH := "res://assets/characters/quaternius/UAL2_Standard.glb"
const FLASHLIGHT_PATH := "res://assets/models/polyhaven/vintage_flashlight/vintage_flashlight_1k.gltf"
const BACKPACK_PATH := "res://assets/models/props/Backpack.glb"
const MOSS_NORMAL_PATH := "res://assets/textures/brick_moss_001/normal.jpg"

const LOOP_ANIMS := [
	"Idle", "Idle_Torch", "Idle_Lantern", "Idle_Talking",
	"Walk", "Walk_Formal", "Jog_Fwd", "Sprint",
	"Crouch_Idle", "Crouch_Fwd", "Fixing_Kneeling",
	"Swim_Idle", "Swim_Fwd", "Zombie_Idle", "Zombie_Walk_Fwd"
]

static var _cached_anim_lib: AnimationLibrary = null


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
	var sc: PackedScene = load(BASE_CHAR_PATH)
	var root := sc.instantiate()
	root.name = "TariqModel"
	# Face -Z forward in Godot character space (Quaternius faces +Z by default)
	root.rotation.y = PI

	var skel := _find_skeleton(root)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", get_shared_animation_library())

	# Style Tariq's outfit as rain-drenched dark coastal rescue wetsuit & storm gear
	var suit_tex_path := "res://assets/characters/quaternius/T_Tariq_RescueSuit.png"
	var suit_tex: Texture2D = load(suit_tex_path) if ResourceLoader.exists(suit_tex_path) else null
	var body_mesh := _find_mesh(root, "SuperHero_Male")
	if body_mesh and body_mesh.mesh:
		for s in range(body_mesh.mesh.get_surface_count()):
			var mat := body_mesh.get_active_material(s)
			if mat is StandardMaterial3D:
				var m: StandardMaterial3D = mat.duplicate()
				if suit_tex:
					m.albedo_texture = suit_tex
					m.albedo_color = Color(0.92, 0.94, 0.96)
				else:
					m.albedo_color = Color(0.32, 0.38, 0.44)
				m.roughness = 0.38  # Wet neoprene/raincoat sheen under streetlamps
				m.metallic = 0.10
				body_mesh.set_surface_override_material(s, m)

	var flashlight_spot: SpotLight3D = null
	var flashlight_cone: MeshInstance3D = null

	if skel:
		# Attach real Poly Haven CC0 vintage_flashlight to right hand bone
		var hand_att := BoneAttachment3D.new()
		hand_att.name = "RightHandAttachment"
		hand_att.bone_name = "hand_r"
		skel.add_child(hand_att)

		if ResourceLoader.exists(FLASHLIGHT_PATH):
			var fl_sc: PackedScene = load(FLASHLIGHT_PATH)
			var fl := fl_sc.instantiate()
			fl.scale = Vector3.ONE * 0.85
			fl.position = Vector3(0.02, 0.08, 0.04)
			fl.rotation_degrees = Vector3(90, 0, 0)
			hand_att.add_child(fl)

		# Attach real Quaternius CC0 Survival Backpack to upper back bone
		if ResourceLoader.exists(BACKPACK_PATH):
			var bp_att := BoneAttachment3D.new()
			bp_att.name = "BackAttachment"
			bp_att.bone_name = "spine_03"
			skel.add_child(bp_att)
			var bp_sc: PackedScene = load(BACKPACK_PATH)
			var bp := bp_sc.instantiate()
			bp.scale = Vector3.ONE * 0.13
			bp.position = Vector3(0.0, 0.04, -0.15)
			bp.rotation_degrees = Vector3(0, 180, 0)
			# Darken backpack to storm-weathered canvas
			_tint_all_meshes(bp, Color(0.32, 0.35, 0.34), 0.55)
			bp_att.add_child(bp)

	return {
		"root": root,
		"anim_player": ap,
		"skeleton": skel,
		"flashlight_spot": flashlight_spot,
		"flashlight_cone": flashlight_cone,
	}


static func build_stalker_rig() -> Dictionary:
	var sc: PackedScene = load(BASE_CHAR_PATH)
	var root := sc.instantiate()
	root.name = "DrownedStalkerModel"
	root.rotation.y = PI
	# Tall, gaunt, unsettling drowned-corpse silhouette
	root.scale = Vector3(0.92, 1.15, 0.92)

	var skel := _find_skeleton(root)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", get_shared_animation_library())

	var moss_nor: Texture2D = load(MOSS_NORMAL_PATH) if ResourceLoader.exists(MOSS_NORMAL_PATH) else null

	# Bloated wet pale drowned-abyssal skin material
	var body_mesh := _find_mesh(root, "SuperHero_Male")
	if body_mesh and body_mesh.mesh:
		for s in range(body_mesh.mesh.get_surface_count()):
			var m := StandardMaterial3D.new()
			if s == 0:
				# Drenched dark abyssal tattered diving remnants + cold wet skin
				m.albedo_color = Color(0.24, 0.31, 0.30)
			else:
				m.albedo_color = Color(0.38, 0.46, 0.44)
			m.roughness = 0.19
			m.metallic = 0.06
			if moss_nor:
				m.normal_enabled = true
				m.normal_texture = moss_nor
				m.normal_scale = 0.85
				m.uv1_scale = Vector3(3.0, 3.0, 3.0)
			m.emission_enabled = true
			m.emission = Color(0.03, 0.09, 0.09)
			m.emission_energy_multiplier = 0.5
			body_mesh.set_surface_override_material(s, m)

	# Hide eyebrows for unnatural sunken horror face
	var brows := _find_mesh(root, "Eyebrows")
	if brows:
		brows.visible = false

	# Bioluminescent abyssal glowing eyes cutting through the coastal fog
	var eyes := _find_mesh(root, "Eyes")
	if eyes and eyes.mesh:
		var eye_mat := StandardMaterial3D.new()
		eye_mat.albedo_color = Color(0.65, 1.0, 0.92)
		eye_mat.emission_enabled = true
		eye_mat.emission = Color(0.32, 0.98, 0.86)
		eye_mat.emission_energy_multiplier = 4.5
		eye_mat.roughness = 0.1
		for s in range(eyes.mesh.get_surface_count()):
			eyes.set_surface_override_material(s, eye_mat)

	var eye_light: OmniLight3D = null
	if skel:
		var head_att := BoneAttachment3D.new()
		head_att.name = "HeadGlowAttachment"
		head_att.bone_name = "Head"
		skel.add_child(head_att)

		eye_light = OmniLight3D.new()
		eye_light.light_color = Color(0.28, 0.88, 0.82)
		eye_light.light_energy = 1.15
		eye_light.omni_range = 4.5
		eye_light.omni_attenuation = 1.8
		eye_light.position = Vector3(0, 0.05, 0.16)
		head_att.add_child(eye_light)

		# Eerie black sea-mist dripping particles from torso
		var mist_att := BoneAttachment3D.new()
		mist_att.name = "MistAttachment"
		mist_att.bone_name = "spine_02"
		skel.add_child(mist_att)

		var particles := CPUParticles3D.new()
		particles.amount = 18
		particles.lifetime = 1.4
		particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		particles.emission_sphere_radius = 0.35
		particles.direction = Vector3(0, -1, 0)
		particles.spread = 35.0
		particles.gravity = Vector3(0, -2.5, 0)
		particles.initial_velocity_min = 0.2
		particles.initial_velocity_max = 0.7
		var pmesh := QuadMesh.new()
		pmesh.size = Vector2(0.14, 0.28)
		var pmat := StandardMaterial3D.new()
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		pmat.albedo_color = Color(0.06, 0.16, 0.17, 0.45)
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmesh.material = pmat
		particles.mesh = pmesh
		mist_att.add_child(particles)

	return {
		"root": root,
		"anim_player": ap,
		"skeleton": skel,
		"eye_light": eye_light,
	}


static func _tint_all_meshes(node: Node, col: Color, rough: float) -> void:
	if node is MeshInstance3D and node.mesh:
		for s in range(node.mesh.get_surface_count()):
			var base: Material = node.get_active_material(s)
			var m: StandardMaterial3D = base.duplicate() if base is StandardMaterial3D else StandardMaterial3D.new()
			m.albedo_color = m.albedo_color * col
			m.roughness = rough
			node.set_surface_override_material(s, m)
	for c in node.get_children():
		_tint_all_meshes(c, col, rough)
