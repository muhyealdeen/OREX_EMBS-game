extends CharacterBody3D
class_name OrexRunner

## 3D OREX Runner character with procedural hoodie, OREX logo on back & chest,
## 3-lane dodging, jump/spin, and low slide/duck animations.

const LANE_X: Array[float] = [-3.0, 0.0, 3.0]
const GRAVITY: float = 32.0
const JUMP_FORCE: float = 12.6
const LANE_LERP_SPEED: float = 30.0
const SLIDE_DURATION: float = 0.65

var current_lane: int = 1
var is_sliding: bool = false
var is_running: bool = false
var run_speed: float = 16.0
var speed_boost_timer: float = 0.0
var magnet_timer: float = 0.0

var _slide_timer: float = 0.0
var _run_cycle: float = 0.0
var _jump_spin: float = 0.0
var _tilt_angle: float = 0.0

var _collision_shape: CollisionShape3D
var _visual_root: Node3D
var _torso_pivot: Node3D
var _head_pivot: Node3D
var _arm_left: Node3D
var _arm_right: Node3D
var _leg_left: Node3D
var _leg_right: Node3D
var _magnet_ring: MeshInstance3D
var _boost_aura: MeshInstance3D


func _ready() -> void:
	_build_collision()
	_build_character_mesh()


func _build_collision() -> void:
	_collision_shape = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.75
	_collision_shape.shape = cap
	_collision_shape.position = Vector3(0.0, 0.88, 0.0)
	add_child(_collision_shape)


func _build_character_mesh() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	# Materials
	var hoodie_mat := StandardMaterial3D.new()
	hoodie_mat.albedo_color = Color(0.09, 0.12, 0.19) # Deep OREX dark navy/charcoal
	hoodie_mat.roughness = 0.72

	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = Color(0.07, 0.54, 0.94) # OREX electric blue
	accent_mat.roughness = 0.4

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.84, 0.67, 0.54)
	skin_mat.roughness = 0.65

	var pants_mat := StandardMaterial3D.new()
	pants_mat.albedo_color = Color(0.14, 0.15, 0.18)
	pants_mat.roughness = 0.82

	var shoe_mat := StandardMaterial3D.new()
	shoe_mat.albedo_color = Color(0.95, 0.96, 0.98)
	shoe_mat.roughness = 0.45

	var hair_mat := StandardMaterial3D.new()
	hair_mat.albedo_color = Color(0.08, 0.07, 0.07)
	hair_mat.roughness = 0.8

	# Torso Pivot
	_torso_pivot = Node3D.new()
	_torso_pivot.position = Vector3(0.0, 0.95, 0.0)
	_visual_root.add_child(_torso_pivot)

	# Hoodie torso box (rounded feel via proportions)
	var torso_mesh := BoxMesh.new()
	torso_mesh.size = Vector3(0.56, 0.66, 0.32)
	var torso_inst := MeshInstance3D.new()
	torso_inst.mesh = torso_mesh
	torso_inst.material_override = hoodie_mat
	torso_inst.position = Vector3(0.0, 0.25, 0.0)
	_torso_pivot.add_child(torso_inst)

	# Hoodie front kangaroo pocket
	var pocket_mesh := BoxMesh.new()
	pocket_mesh.size = Vector3(0.36, 0.18, 0.04)
	var pocket_inst := MeshInstance3D.new()
	pocket_inst.mesh = pocket_mesh
	pocket_inst.material_override = hoodie_mat
	pocket_inst.position = Vector3(0.0, 0.04, -0.165)
	_torso_pivot.add_child(pocket_inst)

	# Hoodie drawstrings (front)
	for side_x in [-0.07, 0.07]:
		var cord_mesh := CylinderMesh.new()
		cord_mesh.top_radius = 0.012
		cord_mesh.bottom_radius = 0.012
		cord_mesh.height = 0.22
		var cord_inst := MeshInstance3D.new()
		cord_inst.mesh = cord_mesh
		cord_inst.material_override = accent_mat
		cord_inst.position = Vector3(side_x, 0.42, -0.168)
		_torso_pivot.add_child(cord_inst)

	# Hood resting on upper back
	var hood_mesh := BoxMesh.new()
	hood_mesh.size = Vector3(0.36, 0.18, 0.16)
	var hood_inst := MeshInstance3D.new()
	hood_inst.mesh = hood_mesh
	hood_inst.material_override = hoodie_mat
	hood_inst.position = Vector3(0.0, 0.56, 0.14)
	hood_inst.rotation_degrees = Vector3(20.0, 0.0, 0.0)
	_torso_pivot.add_child(hood_inst)

	# === OREX LOGO APPLICATION ===
	var logo_tex: Texture2D = load("res://assets/textures/orex_logo.png")
	if logo_tex != null:
		var logo_mat := StandardMaterial3D.new()
		logo_mat.albedo_texture = logo_tex
		logo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		logo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
		logo_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		logo_mat.roughness = 0.42
		logo_mat.emission_enabled = true
		logo_mat.emission_texture = logo_tex
		logo_mat.emission_energy_multiplier = 0.22

		# 1) Large centered OREX logo on the BACK of the hoodie (facing +Z toward chase camera)
		var back_logo_mesh := QuadMesh.new()
		# Preserve 207:273 (~0.758) aspect ratio so logo is never stretched
		back_logo_mesh.size = Vector2(0.37, 0.488)
		var back_logo := MeshInstance3D.new()
		back_logo.name = "OrexBackLogo"
		back_logo.mesh = back_logo_mesh
		back_logo.material_override = logo_mat
		back_logo.position = Vector3(0.0, 0.24, 0.165)
		_torso_pivot.add_child(back_logo)

		# 2) Small embroidered OREX logo on the FRONT-LEFT chest (facing -Z)
		var chest_logo_mesh := QuadMesh.new()
		chest_logo_mesh.size = Vector2(0.095, 0.125)
		var chest_logo := MeshInstance3D.new()
		chest_logo.name = "OrexChestLogo"
		chest_logo.mesh = chest_logo_mesh
		chest_logo.material_override = logo_mat
		chest_logo.position = Vector3(-0.13, 0.36, -0.165)
		chest_logo.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		_torso_pivot.add_child(chest_logo)

	# Head Pivot
	_head_pivot = Node3D.new()
	_head_pivot.position = Vector3(0.0, 0.64, 0.0)
	_torso_pivot.add_child(_head_pivot)

	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.175
	head_mesh.height = 0.36
	var head_inst := MeshInstance3D.new()
	head_inst.mesh = head_mesh
	head_inst.material_override = skin_mat
	head_inst.position = Vector3(0.0, 0.16, 0.0)
	_head_pivot.add_child(head_inst)

	# Stylized cap (OREX blue visor)
	var cap_crown := SphereMesh.new()
	cap_crown.radius = 0.185
	cap_crown.height = 0.22
	var cap_inst := MeshInstance3D.new()
	cap_inst.mesh = cap_crown
	cap_inst.material_override = hair_mat
	cap_inst.position = Vector3(0.0, 0.24, 0.01)
	_head_pivot.add_child(cap_inst)

	var visor_mesh := BoxMesh.new()
	visor_mesh.size = Vector3(0.24, 0.03, 0.16)
	var visor_inst := MeshInstance3D.new()
	visor_inst.mesh = visor_mesh
	visor_inst.material_override = accent_mat
	visor_inst.position = Vector3(0.0, 0.23, -0.15)
	_head_pivot.add_child(visor_inst)

	# Arms
	_arm_left = _create_limb(Vector3(-0.35, 0.52, 0.0), Vector3(0.14, 0.52, 0.14), hoodie_mat, skin_mat, true)
	_arm_right = _create_limb(Vector3(0.35, 0.52, 0.0), Vector3(0.14, 0.52, 0.14), hoodie_mat, skin_mat, true)
	_torso_pivot.add_child(_arm_left)
	_torso_pivot.add_child(_arm_right)

	# Legs
	_leg_left = _create_limb(Vector3(-0.15, 0.92, 0.0), Vector3(0.18, 0.72, 0.18), pants_mat, shoe_mat, false)
	_leg_right = _create_limb(Vector3(0.15, 0.92, 0.0), Vector3(0.18, 0.72, 0.18), pants_mat, shoe_mat, false)
	_visual_root.add_child(_leg_left)
	_visual_root.add_child(_leg_right)

	# Power-up visual rings
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.65
	ring_mesh.outer_radius = 0.74
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.1, 0.85, 1.0, 0.75)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.1, 0.85, 1.0)
	ring_mat.emission_energy_multiplier = 1.6
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_magnet_ring = MeshInstance3D.new()
	_magnet_ring.mesh = ring_mesh
	_magnet_ring.material_override = ring_mat
	_magnet_ring.position = Vector3(0.0, 0.18, 0.0)
	_magnet_ring.visible = false
	_visual_root.add_child(_magnet_ring)

	var aura_mat := StandardMaterial3D.new()
	aura_mat.albedo_color = Color(1.0, 0.65, 0.1, 0.65)
	aura_mat.emission_enabled = true
	aura_mat.emission = Color(1.0, 0.55, 0.05)
	aura_mat.emission_energy_multiplier = 2.0
	aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_boost_aura = MeshInstance3D.new()
	_boost_aura.mesh = ring_mesh
	_boost_aura.material_override = aura_mat
	_boost_aura.position = Vector3(0.0, 0.95, 0.0)
	_boost_aura.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_boost_aura.visible = false
	_visual_root.add_child(_boost_aura)


func _create_limb(pivot_pos: Vector3, size: Vector3, main_mat: Material, tip_mat: Material, is_arm: bool) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pivot_pos

	var limb_mesh := BoxMesh.new()
	limb_mesh.size = size
	var limb_inst := MeshInstance3D.new()
	limb_inst.mesh = limb_mesh
	limb_inst.material_override = main_mat
	limb_inst.position = Vector3(0.0, -size.y * 0.45, 0.0)
	pivot.add_child(limb_inst)

	if is_arm:
		var hand_mesh := SphereMesh.new()
		hand_mesh.radius = 0.075
		hand_mesh.height = 0.15
		var hand_inst := MeshInstance3D.new()
		hand_inst.mesh = hand_mesh
		hand_inst.material_override = tip_mat
		hand_inst.position = Vector3(0.0, -size.y * 0.95, 0.0)
		pivot.add_child(hand_inst)
	else:
		var shoe_mesh := BoxMesh.new()
		shoe_mesh.size = Vector3(0.20, 0.14, 0.32)
		var shoe_inst := MeshInstance3D.new()
		shoe_inst.mesh = shoe_mesh
		shoe_inst.material_override = tip_mat
		shoe_inst.position = Vector3(0.0, -size.y - 0.04, -0.05)
		pivot.add_child(shoe_inst)

	return pivot


func set_lane_command(cmd: int) -> void:
	if not is_running:
		return
	var prev_lane: int = current_lane
	if cmd == -1:
		current_lane = max(0, current_lane - 1)
	elif cmd == -2:
		current_lane = min(2, current_lane + 1)
	elif cmd >= 0 and cmd <= 2:
		current_lane = cmd

	if current_lane != prev_lane:
		_tilt_angle = -0.35 if current_lane > prev_lane else 0.35


func trigger_jump() -> void:
	if not is_running:
		return
	if is_on_floor():
		if is_sliding:
			_end_slide()
		velocity.y = JUMP_FORCE
		_jump_spin = 0.01


func trigger_duck() -> void:
	if not is_running:
		return
	if not is_on_floor():
		# Fast-fall slam into slide!
		velocity.y = min(velocity.y, -18.0)
	if not is_sliding:
		is_sliding = true
		_slide_timer = SLIDE_DURATION
		var cap: CapsuleShape3D = _collision_shape.shape as CapsuleShape3D
		cap.height = 0.85
		_collision_shape.position.y = 0.44


func _end_slide() -> void:
	is_sliding = false
	var cap: CapsuleShape3D = _collision_shape.shape as CapsuleShape3D
	cap.height = 1.75
	_collision_shape.position.y = 0.88


func reset_runner() -> void:
	current_lane = 1
	position = Vector3(LANE_X[1], 0.0, 0.0)
	velocity = Vector3.ZERO
	speed_boost_timer = 0.0
	magnet_timer = 0.0
	_jump_spin = 0.0
	_tilt_angle = 0.0
	_end_slide()
	_visual_root.rotation = Vector3.ZERO
	_visual_root.position = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if not is_running:
		# Idle breathing on start screen
		_run_cycle += delta * 2.5
		_torso_pivot.position.y = 0.95 + sin(_run_cycle) * 0.02
		return

	# Gravity
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		if velocity.y < 0.0:
			velocity.y = 0.0
		_jump_spin = 0.0

	# Lateral lane movement
	var target_x: float = LANE_X[current_lane]
	var dx: float = target_x - position.x
	velocity.x = dx * LANE_LERP_SPEED
	move_and_slide()

	# Timers
	if speed_boost_timer > 0.0:
		speed_boost_timer = max(0.0, speed_boost_timer - delta)
	if magnet_timer > 0.0:
		magnet_timer = max(0.0, magnet_timer - delta)

	_magnet_ring.visible = magnet_timer > 0.0
	_magnet_ring.rotate_y(delta * 4.5)
	_boost_aura.visible = speed_boost_timer > 0.0
	_boost_aura.rotate_z(delta * 6.0)

	if is_sliding:
		_slide_timer -= delta
		if _slide_timer <= 0.0:
			_end_slide()

	_animate_runner(delta)


func _animate_runner(delta: float) -> void:
	_tilt_angle = lerpf(_tilt_angle, 0.0, delta * 10.0)

	if is_sliding:
		_visual_root.rotation.x = lerpf(_visual_root.rotation.x, 1.05, delta * 16.0)
		_visual_root.position.y = lerpf(_visual_root.position.y, -0.35, delta * 16.0)
		_visual_root.rotation.z = _tilt_angle
		return

	_visual_root.rotation.x = lerpf(_visual_root.rotation.x, 0.08, delta * 14.0)
	_visual_root.position.y = lerpf(_visual_root.position.y, 0.0, delta * 14.0)
	_visual_root.rotation.z = _tilt_angle

	if not is_on_floor():
		# Airborne leap + optional spin
		if _jump_spin > 0.0 and _jump_spin < TAU:
			_jump_spin = min(TAU, _jump_spin + delta * 11.0)
			_visual_root.rotation.y = _jump_spin
		else:
			_visual_root.rotation.y = lerpf(_visual_root.rotation.y, 0.0, delta * 12.0)
		_leg_left.rotation.x = 0.65
		_leg_right.rotation.x = -0.45
		_arm_left.rotation.x = -0.9
		_arm_right.rotation.x = 0.6
	else:
		_visual_root.rotation.y = lerpf(_visual_root.rotation.y, 0.0, delta * 16.0)
		_run_cycle += delta * (run_speed * 0.85)
		var swing: float = sin(_run_cycle) * 0.85
		_leg_left.rotation.x = swing
		_leg_right.rotation.x = -swing
		_arm_left.rotation.x = -swing * 0.85
		_arm_right.rotation.x = swing * 0.85
		_torso_pivot.position.y = 0.95 + absf(cos(_run_cycle)) * 0.07
