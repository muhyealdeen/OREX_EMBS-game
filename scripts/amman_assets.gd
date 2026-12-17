extends RefCounted
class_name AmmanAssets

## Procedural 3D asset factory for Amman, Jordan endless runner:
## - Jordanian Coaster Buses (باصات كوستر) with Arabic route placards
## - Obstacles (barricades, concrete dividers, low overhead signs)
## - Collectibles (Jordanian Dinar coins, Turkish Coffee & Falafel power-ups)
## - Amman road chunks with terraced limestone Jabals, flags, yellow taxis, and olive/palm trees.

const ROUTE_PLACARDS: Array[String] = [
	"صويلح",
	"وسط البلد",
	"الجامعة الأردنية",
	"الدوار السابع",
]

static var _arabic_font: SystemFont = null
static var _mat_cache: Dictionary = {}


static func _get_arabic_font() -> Font:
	if _arabic_font == null:
		_arabic_font = SystemFont.new()
		_arabic_font.font_names = PackedStringArray(["Tahoma", "Segoe UI", "Arial"])
	return _arabic_font


static func _get_mat(key: String, color: Color, roughness: float = 0.75, metallic: float = 0.0, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	_mat_cache[key] = mat
	return mat


static func create_coaster_bus(variant: int = 0) -> Node3D:
	var bus := Node3D.new()
	bus.name = "CoasterBus"

	var stripe_colors: Array[Color] = [
		Color(0.78, 0.14, 0.14), # Classic Red
		Color(0.10, 0.36, 0.72), # Amman Blue
		Color(0.14, 0.50, 0.27), # Green
	]
	var stripe_color: Color = stripe_colors[variant % stripe_colors.size()]
	var route_text: String = ROUTE_PLACARDS[variant % ROUTE_PLACARDS.size()]

	var white_mat := _get_mat("coaster_white", Color(0.95, 0.94, 0.90), 0.35, 0.1)
	var stripe_mat := _get_mat("coaster_stripe_%d" % (variant % 3), stripe_color, 0.4, 0.1)
	var glass_mat := _get_mat("coaster_glass", Color(0.08, 0.12, 0.16), 0.12, 0.35)
	var bumper_mat := _get_mat("coaster_bumper", Color(0.16, 0.17, 0.19), 0.65, 0.2)
	var tire_mat := _get_mat("tire", Color(0.09, 0.09, 0.10), 0.85)
	var rim_mat := _get_mat("rim", Color(0.75, 0.78, 0.82), 0.3, 0.8)
	var head_mat := _get_mat("headlight", Color(1.0, 0.95, 0.75), 0.2, 0.0, Color(1.0, 0.92, 0.65), 1.8)
	var tail_mat := _get_mat("taillight", Color(0.95, 0.15, 0.1), 0.2, 0.0, Color(0.95, 0.1, 0.08), 1.4)
	var placard_bg_mat := _get_mat("placard_bg", Color(0.98, 0.96, 0.84), 0.5)

	# Main lower & upper body (2.15m W x 2.35m H x 6.6m L)
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(2.15, 2.10, 6.50)
	var body_inst := MeshInstance3D.new()
	body_inst.mesh = body_mesh
	body_inst.material_override = white_mat
	body_inst.position = Vector3(0.0, 1.38, 0.0)
	bus.add_child(body_inst)

	# Roof cap + AC unit
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(1.98, 0.18, 6.10)
	var roof_inst := MeshInstance3D.new()
	roof_inst.mesh = roof_mesh
	roof_inst.material_override = white_mat
	roof_inst.position = Vector3(0.0, 2.50, 0.0)
	bus.add_child(roof_inst)

	var ac_mesh := BoxMesh.new()
	ac_mesh.size = Vector3(1.20, 0.22, 1.80)
	var ac_inst := MeshInstance3D.new()
	ac_inst.mesh = ac_mesh
	ac_inst.material_override = white_mat
	ac_inst.position = Vector3(0.0, 2.66, -0.3)
	bus.add_child(ac_inst)

	# Colored Coaster side stripe
	var stripe_mesh := BoxMesh.new()
	stripe_mesh.size = Vector3(2.18, 0.26, 6.52)
	var stripe_inst := MeshInstance3D.new()
	stripe_inst.mesh = stripe_mesh
	stripe_inst.material_override = stripe_mat
	stripe_inst.position = Vector3(0.0, 1.15, 0.0)
	bus.add_child(stripe_inst)

	# Dark tinted side windows band
	var side_win_mesh := BoxMesh.new()
	side_win_mesh.size = Vector3(2.17, 0.72, 5.40)
	var side_win := MeshInstance3D.new()
	side_win.mesh = side_win_mesh
	side_win.material_override = glass_mat
	side_win.position = Vector3(0.0, 1.85, -0.10)
	bus.add_child(side_win)

	# Front windshield (+Z faces the player when oncoming)
	var front_win_mesh := BoxMesh.new()
	front_win_mesh.size = Vector3(1.96, 0.85, 0.08)
	var front_win := MeshInstance3D.new()
	front_win.mesh = front_win_mesh
	front_win.material_override = glass_mat
	front_win.position = Vector3(0.0, 1.84, 3.24)
	front_win.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
	bus.add_child(front_win)

	# Rear windshield (-Z)
	var rear_win := MeshInstance3D.new()
	rear_win.mesh = front_win_mesh
	rear_win.material_override = glass_mat
	rear_win.position = Vector3(0.0, 1.84, -3.24)
	bus.add_child(rear_win)

	# Bumpers
	var bumper_mesh := BoxMesh.new()
	bumper_mesh.size = Vector3(2.20, 0.26, 0.20)
	for bz in [3.26, -3.26]:
		var bmp := MeshInstance3D.new()
		bmp.mesh = bumper_mesh
		bmp.material_override = bumper_mat
		bmp.position = Vector3(0.0, 0.45, bz)
		bus.add_child(bmp)

	# Headlights (+Z) and Taillights (-Z)
	var lamp_mesh := BoxMesh.new()
	lamp_mesh.size = Vector3(0.32, 0.16, 0.06)
	for lx in [-0.76, 0.76]:
		var hl := MeshInstance3D.new()
		hl.mesh = lamp_mesh
		hl.material_override = head_mat
		hl.position = Vector3(lx, 0.74, 3.26)
		bus.add_child(hl)

		var tl := MeshInstance3D.new()
		tl.mesh = lamp_mesh
		tl.material_override = tail_mat
		tl.position = Vector3(lx, 0.78, -3.26)
		bus.add_child(tl)

	# 4 Wheels
	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = 0.42
	wheel_mesh.bottom_radius = 0.42
	wheel_mesh.height = 0.28
	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = 0.22
	rim_mesh.bottom_radius = 0.22
	rim_mesh.height = 0.30

	for wx in [-1.02, 1.02]:
		for wz in [-2.0, 2.0]:
			var w_inst := MeshInstance3D.new()
			w_inst.mesh = wheel_mesh
			w_inst.material_override = tire_mat
			w_inst.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			w_inst.position = Vector3(wx, 0.42, wz)
			bus.add_child(w_inst)

			var r_inst := MeshInstance3D.new()
			r_inst.mesh = rim_mesh
			r_inst.material_override = rim_mat
			r_inst.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			r_inst.position = Vector3(wx, 0.42, wz)
			bus.add_child(r_inst)

	# Arabic Route Placard on Front Windshield (+Z) and Rear (-Z)
	var placard_mesh := BoxMesh.new()
	placard_mesh.size = Vector3(1.25, 0.30, 0.04)
	for side_dir in [1.0, -1.0]:
		var placard := MeshInstance3D.new()
		placard.mesh = placard_mesh
		placard.material_override = placard_bg_mat
		placard.position = Vector3(0.0, 2.34, 3.27 * side_dir)
		bus.add_child(placard)

		var lbl := Label3D.new()
		lbl.text = route_text
		lbl.font = _get_arabic_font()
		lbl.font_size = 44
		lbl.outline_size = 4
		lbl.modulate = Color(0.05, 0.12, 0.30)
		lbl.outline_modulate = Color.WHITE
		lbl.pixel_size = 0.0045
		lbl.position = Vector3(0.0, 2.34, 3.30 * side_dir)
		if side_dir < 0.0:
			lbl.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		bus.add_child(lbl)

	# Metadata for gameplay collision
	bus.set_meta("obs_type", "bus")
	bus.set_meta("half_extents", Vector3(1.08, 1.30, 3.25))
	bus.set_meta("top_y", 2.60)
	return bus


static func create_barricade() -> Node3D:
	var node := Node3D.new()
	node.name = "Barricade"

	var orange_mat := _get_mat("barricade_orange", Color(0.95, 0.42, 0.05), 0.5)
	var white_mat := _get_mat("barricade_white", Color(0.96, 0.96, 0.96), 0.5)
	var leg_mat := _get_mat("barricade_leg", Color(0.22, 0.22, 0.24), 0.8)
	var beacon_mat := _get_mat("barricade_beacon", Color(1.0, 0.7, 0.05), 0.2, 0.0, Color(1.0, 0.6, 0.0), 2.2)

	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(2.2, 0.42, 0.14)
	var board := MeshInstance3D.new()
	board.mesh = board_mesh
	board.material_override = orange_mat
	board.position = Vector3(0.0, 0.78, 0.0)
	node.add_child(board)

	var stripe_mesh := BoxMesh.new()
	stripe_mesh.size = Vector3(0.32, 0.43, 0.16)
	for sx in [-0.65, 0.0, 0.65]:
		var st := MeshInstance3D.new()
		st.mesh = stripe_mesh
		st.material_override = white_mat
		st.position = Vector3(sx, 0.78, 0.0)
		node.add_child(st)

	var leg_mesh := BoxMesh.new()
	leg_mesh.size = Vector3(0.12, 0.95, 0.55)
	for lx in [-0.88, 0.88]:
		var leg := MeshInstance3D.new()
		leg.mesh = leg_mesh
		leg.material_override = leg_mat
		leg.position = Vector3(lx, 0.47, 0.0)
		node.add_child(leg)

	var beacon_mesh := SphereMesh.new()
	beacon_mesh.radius = 0.09
	beacon_mesh.height = 0.18
	for bx in [-0.85, 0.85]:
		var bc := MeshInstance3D.new()
		bc.mesh = beacon_mesh
		bc.material_override = beacon_mat
		bc.position = Vector3(bx, 1.08, 0.0)
		node.add_child(bc)

	node.set_meta("obs_type", "low")
	node.set_meta("half_extents", Vector3(1.10, 0.52, 0.30))
	return node


static func create_concrete_divider() -> Node3D:
	var node := Node3D.new()
	node.name = "ConcreteDivider"

	var concrete_mat := _get_mat("concrete", Color(0.76, 0.74, 0.70), 0.92)
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(2.2, 0.35, 0.75)
	var base := MeshInstance3D.new()
	base.mesh = base_mesh
	base.material_override = concrete_mat
	base.position = Vector3(0.0, 0.175, 0.0)
	node.add_child(base)

	var top_mesh := BoxMesh.new()
	top_mesh.size = Vector3(2.2, 0.65, 0.38)
	var top := MeshInstance3D.new()
	top.mesh = top_mesh
	top.material_override = concrete_mat
	top.position = Vector3(0.0, 0.65, 0.0)
	node.add_child(top)

	node.set_meta("obs_type", "low")
	node.set_meta("half_extents", Vector3(1.10, 0.50, 0.38))
	return node


static func create_overhead_sign() -> Node3D:
	var node := Node3D.new()
	node.name = "OverheadSign"

	var pole_mat := _get_mat("sign_pole", Color(0.55, 0.57, 0.60), 0.4, 0.6)
	var sign_mat := _get_mat("sign_green", Color(0.06, 0.36, 0.22), 0.45)
	var warn_mat := _get_mat("sign_warn", Color(0.95, 0.75, 0.1), 0.4)

	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.09
	pole_mesh.bottom_radius = 0.11
	pole_mesh.height = 2.8
	for px in [-1.22, 1.22]:
		var pole := MeshInstance3D.new()
		pole.mesh = pole_mesh
		pole.material_override = pole_mat
		pole.position = Vector3(px, 1.4, 0.0)
		node.add_child(pole)

	# Low hanging sign board (bottom at y = 1.15m -> must DUCK/SLIDE!)
	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(2.55, 1.05, 0.16)
	var board := MeshInstance3D.new()
	board.mesh = board_mesh
	board.material_override = sign_mat
	board.position = Vector3(0.0, 1.68, 0.0)
	node.add_child(board)

	var strip_mesh := BoxMesh.new()
	strip_mesh.size = Vector3(2.55, 0.14, 0.18)
	var strip := MeshInstance3D.new()
	strip.mesh = strip_mesh
	strip.material_override = warn_mat
	strip.position = Vector3(0.0, 1.18, 0.0)
	node.add_child(strip)

	var lbl := Label3D.new()
	lbl.text = "انحنِ • DUCK"
	lbl.font = _get_arabic_font()
	lbl.font_size = 48
	lbl.modulate = Color.WHITE
	lbl.pixel_size = 0.0055
	lbl.position = Vector3(0.0, 1.72, 0.10)
	node.add_child(lbl)

	node.set_meta("obs_type", "overhead")
	node.set_meta("half_extents", Vector3(1.15, 0.65, 0.25))
	node.set_meta("bottom_y", 1.12)
	return node


static var _organ_counter: int = 0


static func create_coin() -> Node3D:
	var kind_idx: int = _organ_counter % 4
	_organ_counter += 1
	var organ := Node3D.new()
	organ.name = "OrganCollectible"

	match kind_idx:
		0:
			# Human Heart: two rounded upper lobes, tapered lower apex, aortic arch
			var heart_mat := _get_mat("organ_heart", Color(0.82, 0.14, 0.18), 0.35, 0.05)
			var vessel_mat := _get_mat("organ_vessel", Color(0.70, 0.10, 0.14), 0.4)

			var lobe_m := SphereMesh.new()
			lobe_m.radius = 0.18
			lobe_m.height = 0.36
			for lx in [-0.11, 0.11]:
				var lobe := MeshInstance3D.new()
				lobe.mesh = lobe_m
				lobe.material_override = heart_mat
				lobe.position = Vector3(lx, 0.08, 0.0)
				organ.add_child(lobe)

			var apex_m := SphereMesh.new()
			apex_m.radius = 0.21
			apex_m.height = 0.44
			var apex := MeshInstance3D.new()
			apex.mesh = apex_m
			apex.material_override = heart_mat
			apex.scale = Vector3(1.0, 1.15, 0.85)
			apex.position = Vector3(0.02, -0.08, 0.0)
			organ.add_child(apex)

			var aorta_m := CylinderMesh.new()
			aorta_m.top_radius = 0.055
			aorta_m.bottom_radius = 0.065
			aorta_m.height = 0.20
			var aorta := MeshInstance3D.new()
			aorta.mesh = aorta_m
			aorta.material_override = vessel_mat
			aorta.position = Vector3(0.0, 0.26, 0.0)
			aorta.rotation_degrees = Vector3(0.0, 0.0, -12.0)
			organ.add_child(aorta)
		1:
			# Human Lungs: paired coral-pink lung lobes + pale trachea
			var lung_mat := _get_mat("organ_lung", Color(0.92, 0.54, 0.56), 0.48)
			var trachea_mat := _get_mat("organ_trachea", Color(0.92, 0.86, 0.82), 0.5)

			var lung_m := CapsuleMesh.new()
			lung_m.radius = 0.14
			lung_m.height = 0.48
			for side in [-1.0, 1.0]:
				var lobe := MeshInstance3D.new()
				lobe.mesh = lung_m
				lobe.material_override = lung_mat
				lobe.scale = Vector3(1.0, 1.0, 0.72)
				lobe.position = Vector3(side * 0.16, -0.02, 0.0)
				lobe.rotation_degrees = Vector3(0.0, 0.0, side * -8.0)
				organ.add_child(lobe)

			var trac_m := CylinderMesh.new()
			trac_m.top_radius = 0.04
			trac_m.bottom_radius = 0.045
			trac_m.height = 0.28
			var trac := MeshInstance3D.new()
			trac.mesh = trac_m
			trac.material_override = trachea_mat
			trac.position = Vector3(0.0, 0.22, 0.0)
			organ.add_child(trac)
		2:
			# Human Brain: two rounded hemispheres side-by-side
			var brain_mat := _get_mat("organ_brain", Color(0.92, 0.73, 0.71), 0.52)
			var hemi_m := SphereMesh.new()
			hemi_m.radius = 0.18
			hemi_m.height = 0.34
			for hx in [-0.11, 0.11]:
				var hemi := MeshInstance3D.new()
				hemi.mesh = hemi_m
				hemi.material_override = brain_mat
				hemi.scale = Vector3(0.85, 0.95, 1.25)
				hemi.position = Vector3(hx, 0.02, 0.0)
				organ.add_child(hemi)
		_:
			# Human Kidney: clean bean-shaped organ with ureter stem
			var kidney_mat := _get_mat("organ_kidney", Color(0.70, 0.23, 0.20), 0.42)
			var stem_mat := _get_mat("organ_stem", Color(0.92, 0.85, 0.78), 0.5)

			var k_m := CapsuleMesh.new()
			k_m.radius = 0.15
			k_m.height = 0.44
			var k_inst := MeshInstance3D.new()
			k_inst.mesh = k_m
			k_inst.material_override = kidney_mat
			k_inst.scale = Vector3(1.0, 1.0, 0.7)
			k_inst.rotation_degrees = Vector3(0.0, 0.0, 22.0)
			organ.add_child(k_inst)

			var s_m := CylinderMesh.new()
			s_m.top_radius = 0.03
			s_m.bottom_radius = 0.025
			s_m.height = 0.22
			var s_inst := MeshInstance3D.new()
			s_inst.mesh = s_m
			s_inst.material_override = stem_mat
			s_inst.position = Vector3(0.08, -0.16, 0.0)
			organ.add_child(s_inst)

	organ.scale = Vector3(0.58, 0.58, 0.58)
	organ.set_meta("item_type", "coin")
	return organ


static func create_powerup(kind: String) -> Node3D:
	var node := Node3D.new()
	node.name = "PowerUp_" + kind

	if kind == "coffee":
		var cup_mat := _get_mat("coffee_brass", Color(0.85, 0.60, 0.20), 0.25, 0.8, Color(0.9, 0.55, 0.1), 0.45)
		var cup_mesh := CylinderMesh.new()
		cup_mesh.top_radius = 0.32
		cup_mesh.bottom_radius = 0.22
		cup_mesh.height = 0.55
		var cup := MeshInstance3D.new()
		cup.mesh = cup_mesh
		cup.material_override = cup_mat
		node.add_child(cup)
		node.set_meta("item_type", "coffee")
	else:
		var falafel_mat := _get_mat("falafel_green", Color(0.20, 0.85, 0.45), 0.35, 0.2, Color(0.1, 0.85, 0.9), 0.55)
		var wrap_mesh := CapsuleMesh.new()
		wrap_mesh.radius = 0.24
		wrap_mesh.height = 0.62
		var falafel_wrap := MeshInstance3D.new()
		falafel_wrap.mesh = wrap_mesh
		falafel_wrap.material_override = falafel_mat
		falafel_wrap.rotation_degrees = Vector3(0.0, 0.0, 25.0)
		node.add_child(falafel_wrap)
		node.set_meta("item_type", "falafel")

	return node


static func create_road_chunk(chunk_len: float, seed_idx: int) -> Node3D:
	var chunk := Node3D.new()
	chunk.name = "AmmanChunk_%d" % seed_idx

	var asphalt_mat := _get_mat("asphalt", Color(0.18, 0.19, 0.21), 0.92)
	var line_mat := _get_mat("road_line", Color(0.94, 0.93, 0.88), 0.65)
	var curb_mat := _get_mat("curb_yellow", Color(0.88, 0.70, 0.18), 0.78)
	var sidewalk_mat := _get_mat("sidewalk", Color(0.79, 0.74, 0.64), 0.9)
	var limestone_a := _get_mat("limestone_a", Color(0.92, 0.87, 0.76), 0.88)
	var limestone_b := _get_mat("limestone_b", Color(0.85, 0.79, 0.68), 0.90)
	var window_mat := _get_mat("bldg_win", Color(0.16, 0.20, 0.25), 0.25, 0.3)
	var tank_mat := _get_mat("water_tank", Color(0.92, 0.94, 0.96), 0.4)
	var taxi_mat := _get_mat("amman_taxi", Color(0.96, 0.76, 0.08), 0.35, 0.2)
	var trunk_mat := _get_mat("olive_trunk", Color(0.38, 0.29, 0.20), 0.95)
	var leaf_mat := _get_mat("olive_leaf", Color(0.34, 0.45, 0.25), 0.85)

	# Road surface (10.6m wide)
	var road_mesh := BoxMesh.new()
	road_mesh.size = Vector3(10.6, 0.2, chunk_len)
	var road := MeshInstance3D.new()
	road.mesh = road_mesh
	road.material_override = asphalt_mat
	road.position = Vector3(0.0, -0.1, 0.0)
	chunk.add_child(road)

	# Dashed lane lines between Left/Center (-1.5) and Center/Right (+1.5)
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(0.14, 0.02, 2.2)
	var num_dashes: int = int(chunk_len / 5.0)
	for i in range(num_dashes):
		var dz: float = -chunk_len * 0.5 + 2.5 + float(i) * 5.0
		for lx in [-1.5, 1.5]:
			var dash := MeshInstance3D.new()
			dash.mesh = dash_mesh
			dash.material_override = line_mat
			dash.position = Vector3(lx, 0.01, dz)
			chunk.add_child(dash)

	# Curbs and Sidewalks on both sides
	var curb_mesh := BoxMesh.new()
	curb_mesh.size = Vector3(0.35, 0.22, chunk_len)
	var sw_mesh := BoxMesh.new()
	sw_mesh.size = Vector3(4.5, 0.22, chunk_len)
	for side in [-1.0, 1.0]:
		var curb := MeshInstance3D.new()
		curb.mesh = curb_mesh
		curb.material_override = curb_mat
		curb.position = Vector3(side * 5.45, 0.05, 0.0)
		chunk.add_child(curb)

		var sw := MeshInstance3D.new()
		sw.mesh = sw_mesh
		sw.material_override = sidewalk_mat
		sw.position = Vector3(side * 7.85, 0.04, 0.0)
		chunk.add_child(sw)

	# Terraced Amman Jabals (stacked limestone buildings) on both sides
	var rng := RandomNumberGenerator.new()
	rng.seed = 1042 + seed_idx * 37

	for side in [-1.0, 1.0]:
		# Retaining hill terrace
		var terrace_mesh := BoxMesh.new()
		terrace_mesh.size = Vector3(24.0, 3.0, chunk_len)
		var terrace := MeshInstance3D.new()
		terrace.mesh = terrace_mesh
		terrace.material_override = limestone_b
		terrace.position = Vector3(side * 22.0, 1.2, 0.0)
		chunk.add_child(terrace)

		# Foreground + Background stacked limestone buildings
		var z_cursor: float = -chunk_len * 0.5 + 3.5
		while z_cursor < chunk_len * 0.5 - 2.5:
			var bw: float = rng.randf_range(4.5, 6.8)
			var bd: float = rng.randf_range(5.0, 7.5)
			var bh: float = rng.randf_range(5.5, 11.5)
			var b_mat: Material = limestone_a if rng.randf() > 0.4 else limestone_b

			var b_mesh := BoxMesh.new()
			b_mesh.size = Vector3(bw, bh, bd)
			var bldg := MeshInstance3D.new()
			bldg.mesh = b_mesh
			bldg.material_override = b_mat
			bldg.position = Vector3(side * (12.8 + rng.randf_range(0.0, 1.5)), bh * 0.5, z_cursor)
			chunk.add_child(bldg)

			# Windows band
			var win_mesh := BoxMesh.new()
			win_mesh.size = Vector3(bw + 0.06, 0.85, bd * 0.65)
			for wy in range(1, int(bh / 2.6)):
				var w_inst := MeshInstance3D.new()
				w_inst.mesh = win_mesh
				w_inst.material_override = window_mat
				w_inst.position = Vector3(bldg.position.x, float(wy) * 2.4, z_cursor)
				chunk.add_child(w_inst)

			# Classic Amman rooftop water tank
			if rng.randf() > 0.35:
				var tank_mesh := CylinderMesh.new()
				tank_mesh.top_radius = 0.45
				tank_mesh.bottom_radius = 0.45
				tank_mesh.height = 1.1
				var tank := MeshInstance3D.new()
				tank.mesh = tank_mesh
				tank.material_override = tank_mat
				tank.position = Vector3(bldg.position.x, bh + 0.55, z_cursor)
				chunk.add_child(tank)

			# Upper Jabal tier building behind it
			var uh: float = rng.randf_range(7.0, 15.0)
			var ub_mesh := BoxMesh.new()
			ub_mesh.size = Vector3(6.5, uh, bd * 1.1)
			var ubldg := MeshInstance3D.new()
			ubldg.mesh = ub_mesh
			ubldg.material_override = limestone_a
			ubldg.position = Vector3(side * (20.5 + rng.randf_range(0.0, 3.0)), 2.5 + uh * 0.5, z_cursor)
			chunk.add_child(ubldg)

			z_cursor += bd + rng.randf_range(1.2, 2.8)

		# Olive / Palm tree along sidewalk
		var tree_z: float = rng.randf_range(-chunk_len * 0.35, chunk_len * 0.35)
		var trunk_m := CylinderMesh.new()
		trunk_m.top_radius = 0.14
		trunk_m.bottom_radius = 0.20
		trunk_m.height = 2.6
		var trunk := MeshInstance3D.new()
		trunk.mesh = trunk_m
		trunk.material_override = trunk_mat
		trunk.position = Vector3(side * 6.8, 1.3, tree_z)
		chunk.add_child(trunk)

		var crown_m := SphereMesh.new()
		crown_m.radius = 1.25
		crown_m.height = 1.7
		var crown := MeshInstance3D.new()
		crown.mesh = crown_m
		crown.material_override = leaf_mat
		crown.position = Vector3(side * 6.8, 2.9, tree_z)
		chunk.add_child(crown)

	# Occasional parked Yellow Amman Taxi on the shoulder
	if seed_idx % 2 == 0:
		var side_t: float = -1.0 if (seed_idx % 4 == 0) else 1.0
		var taxi := Node3D.new()
		var t_body := BoxMesh.new()
		t_body.size = Vector3(1.75, 0.95, 4.1)
		var tb := MeshInstance3D.new()
		tb.mesh = t_body
		tb.material_override = taxi_mat
		tb.position = Vector3(0.0, 0.65, 0.0)
		taxi.add_child(tb)
		var t_cabin := BoxMesh.new()
		t_cabin.size = Vector3(1.55, 0.65, 2.1)
		var tc := MeshInstance3D.new()
		tc.mesh = t_cabin
		tc.material_override = taxi_mat
		tc.position = Vector3(0.0, 1.35, -0.1)
		taxi.add_child(tc)
		taxi.position = Vector3(side_t * 6.6, 0.1, rng.randf_range(-8.0, 8.0))
		chunk.add_child(taxi)

	# Occasional Jordanian Flag pole on sidewalk
	if seed_idx % 3 == 0:
		var flag_node := _create_jordan_flag()
		flag_node.position = Vector3(-6.2, 0.15, 0.0)
		chunk.add_child(flag_node)

	return chunk


static func _get_jordan_flag_material() -> StandardMaterial3D:
	if _mat_cache.has("jordan_flag_mat"):
		return _mat_cache["jordan_flag_mat"]

	var w: int = 256
	var h: int = 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)

	var c_black := Color(0.05, 0.05, 0.05)
	var c_white := Color(0.98, 0.98, 0.98)
	var c_green := Color(0.0, 0.48, 0.24)
	var c_red := Color(0.81, 0.07, 0.15)

	var star_cx: float = 42.0
	var star_cy: float = 64.0
	var r_outer: float = 13.0
	var r_inner: float = 5.5

	for y in range(h):
		var stripe_color: Color = c_black
		if y >= h / 3 and y < (2 * h) / 3:
			stripe_color = c_white
		elif y >= (2 * h) / 3:
			stripe_color = c_green

		var dy_from_mid: float = absf(float(y) - float(h) * 0.5)
		var tri_max_x: float = (1.0 - (dy_from_mid / (float(h) * 0.5))) * (float(w) * 0.5)

		for x in range(w):
			var col: Color = stripe_color
			if float(x) <= tri_max_x:
				col = c_red
				# 7-pointed star centered at (star_cx, star_cy)
				var dx: float = float(x) - star_cx
				var dy: float = float(y) - star_cy
				var dist: float = sqrt(dx * dx + dy * dy)
				if dist <= r_outer:
					var angle: float = atan2(dy, dx) + PI * 0.5
					var sector: float = fposmod(angle, TAU / 7.0) / (TAU / 7.0)
					var tri_wave: float = absf(sector - 0.5) * 2.0
					var star_r: float = lerpf(r_outer, r_inner, tri_wave)
					if dist <= star_r:
						col = c_white
			img.set_pixel(x, y, col)

	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.75
	_mat_cache["jordan_flag_mat"] = mat
	return mat


static func _create_jordan_flag() -> Node3D:
	var node := Node3D.new()
	var pole_mat := _get_mat("flag_pole", Color(0.85, 0.85, 0.88), 0.3, 0.7)

	var pole_m := CylinderMesh.new()
	pole_m.top_radius = 0.04
	pole_m.bottom_radius = 0.05
	pole_m.height = 5.2
	var pole := MeshInstance3D.new()
	pole.mesh = pole_m
	pole.material_override = pole_mat
	pole.position = Vector3(0.0, 2.6, 0.0)
	node.add_child(pole)

	var flag_mesh := QuadMesh.new()
	flag_mesh.size = Vector2(1.8, 0.9)
	var flag_inst := MeshInstance3D.new()
	flag_inst.mesh = flag_mesh
	flag_inst.material_override = _get_jordan_flag_material()
	flag_inst.position = Vector3(0.9, 4.65, 0.0)
	node.add_child(flag_inst)

	return node
