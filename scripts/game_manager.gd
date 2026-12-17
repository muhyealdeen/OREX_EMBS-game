extends Node3D
class_name GameManager

## Main gameplay loop for OREX Amman Runner:
## - Warm golden Amman environment, sun, and distance fog
## - 3rd-person chase camera framing the OREX hoodie logo
## - Procedural road chunk pooling, Coaster bus & obstacle waves, coins & power-ups
## - Score, multiplier, persistent HighScoreSave (ConfigFile), and stylized HUD

const CHUNK_LEN: float = 30.0
const NUM_CHUNKS: int = 6
const LANE_X: Array[float] = [-3.0, 0.0, 3.0]
const HIGHSCORE_PATH: String = "user://highscore.cfg"
const TELEMETRY_PORT: int = 4245

enum GameState { TITLE, PLAYING, GAME_OVER }

var state: GameState = GameState.TITLE
var base_speed: float = 12.5
var current_speed: float = 12.5
var distance_score: float = 0.0
var coins_collected: int = 0
var multiplier: int = 1
var high_score: int = 0
var player_name: String = "Player"
var _is_new_high: bool = false
var _tracker_connected: bool = false
var _tracker_lane: String = "CENTER"
var _telemetry_timer: float = 0.0
var _telemetry_udp := PacketPeerUDP.new()
var _leaderboard: Array = []

var _runner: OrexRunner
var _udp: UdpController
var _camera: Camera3D
var _chunks: Array[Node3D] = []
var _obstacles: Array[Node3D] = []
var _items: Array[Node3D] = []
var _spawn_timer: float = 0.0
var _chunk_counter: int = 0
var _rng := RandomNumberGenerator.new()

# HUD nodes
var _score_label: Label
var _coins_label: Label
var _high_label: Label
var _tracker_label: Label
var _powerup_label: Label
var _cam_panel: PanelContainer
var _cam_rect: TextureRect
var _center_panel: PanelContainer
var _title_label: Label
var _subtitle_label: Label
var _name_input: LineEdit
var _start_button: Button
var _leaderboard_label: Label
var _action_hint_label: Label


func _ready() -> void:
	_rng.randomize()
	_load_high_score()
	_load_leaderboard()
	_setup_environment()
	_setup_floor_collider()
	_setup_runner_and_camera()
	_setup_udp()
	_setup_hud()
	_init_road_chunks()
	_show_title_screen()


func _get_leaderboard_file_path() -> String:
	var global_res: String = ProjectSettings.globalize_path("res://leaderboard.json")
	if not global_res.is_empty() and not global_res.begins_with("res://"):
		return global_res
	return "user://leaderboard.json"


func _load_leaderboard() -> void:
	var path: String = _get_leaderboard_file_path()
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_ARRAY:
				_leaderboard = parsed


func _record_leaderboard_entry(p_name: String, p_score: int, p_organs: int) -> void:
	if p_score <= 0:
		return
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	var date_str: String = "%04d-%02d-%02d %02d:%02d" % [dt["year"], dt["month"], dt["day"], dt["hour"], dt["minute"]]
	_leaderboard.append({
		"name": p_name,
		"score": p_score,
		"organs": p_organs,
		"date": date_str,
	})
	_leaderboard.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("score", 0)) > int(b.get("score", 0))
	)
	if _leaderboard.size() > 20:
		_leaderboard.resize(20)
	var path: String = _get_leaderboard_file_path()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_leaderboard, "  "))


func _format_top_leaderboard() -> String:
	if _leaderboard.is_empty():
		return "LEADERBOARD: No runs yet — be #1!"
	var lines: PackedStringArray = ["TOP 5 LEADERBOARD:"]
	var count: int = min(5, _leaderboard.size())
	for i in range(count):
		var row: Dictionary = _leaderboard[i]
		lines.append("#%d  %s  —  %d pts (%d organs)" % [i + 1, str(row.get("name", "Player")), int(row.get("score", 0)), int(row.get("organs", 0))])
	return "\n".join(lines)


func _send_telemetry() -> void:
	var state_str: String = "TITLE"
	if state == GameState.PLAYING:
		state_str = "PLAYING"
	elif state == GameState.GAME_OVER:
		state_str = "GAME_OVER"
	var live_score: int = int(distance_score) + coins_collected * 10
	var payload := {
		"player": player_name,
		"state": state_str,
		"score": live_score,
		"organs": coins_collected,
		"multiplier": multiplier,
		"speed": current_speed if state == GameState.PLAYING else 0.0,
		"lane": _runner.current_lane if _runner != null else 1,
		"tracker_connected": _tracker_connected,
		"tracker_lane": _tracker_lane,
	}
	_telemetry_udp.set_dest_address("127.0.0.1", TELEMETRY_PORT)
	_telemetry_udp.put_packet(JSON.stringify(payload).to_utf8_buffer())


func _load_high_score() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(HIGHSCORE_PATH) == OK:
		high_score = int(cfg.get_value("HighScoreSave", "best_score", 0))
		player_name = str(cfg.get_value("HighScoreSave", "player_name", "Player"))


func _save_high_score(new_best: int) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("HighScoreSave", "best_score", new_best)
	cfg.set_value("HighScoreSave", "player_name", player_name)
	cfg.save(HIGHSCORE_PATH)


func _setup_environment() -> void:
	# Warm dusty-golden Amman sky + distance fog
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.24, 0.50, 0.82)
	sky_mat.sky_horizon_color = Color(0.95, 0.82, 0.62)
	sky_mat.ground_bottom_color = Color(0.45, 0.38, 0.28)
	sky_mat.ground_horizon_color = Color(0.95, 0.82, 0.62)
	sky_mat.sun_angle_max = 35.0

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color(0.92, 0.81, 0.65)
	env.fog_density = 0.0085

	var we := WorldEnvironment.new()
	we.name = "AmmanEnvironment"
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "AmmanSun"
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 75.0
	sun.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	add_child(sun)


func _setup_floor_collider() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.name = "GroundCollider"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20.0, 1.0, 60.0)
	shape.shape = box
	shape.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(shape)
	add_child(floor_body)


func _setup_runner_and_camera() -> void:
	_runner = OrexRunner.new()
	_runner.name = "OrexRunner"
	_runner.position = Vector3(0.0, 0.0, 0.0)
	add_child(_runner)

	# 3rd-person chase camera positioned behind (+Z) & slightly above,
	# framing the large OREX logo on the back of the runner's hoodie.
	_camera = Camera3D.new()
	_camera.name = "ChaseCamera"
	_camera.fov = 64.0
	_camera.position = Vector3(0.0, 3.15, 5.2)
	_camera.rotation_degrees = Vector3(-13.5, 0.0, 0.0)
	add_child(_camera)


func _setup_udp() -> void:
	_udp = UdpController.new()
	_udp.name = "UdpController"
	add_child(_udp)
	_udp.lane_requested.connect(_on_lane_requested)
	_udp.jump_requested.connect(_on_jump_requested)
	_udp.duck_requested.connect(_on_duck_requested)
	_udp.tracker_status_updated.connect(_on_tracker_status_updated)
	_udp.camera_frame_updated.connect(_on_camera_frame_updated)


func _setup_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HUD"
	add_child(canvas)

	# Top-left Score Panel
	var tl_panel := PanelContainer.new()
	tl_panel.position = Vector2(18, 16)
	var tl_style := StyleBoxFlat.new()
	tl_style.bg_color = Color(0.06, 0.09, 0.14, 0.78)
	tl_style.corner_radius_top_left = 10
	tl_style.corner_radius_top_right = 10
	tl_style.corner_radius_bottom_left = 10
	tl_style.corner_radius_bottom_right = 10
	tl_style.content_margin_left = 16
	tl_style.content_margin_right = 16
	tl_style.content_margin_top = 10
	tl_style.content_margin_bottom = 10
	tl_panel.add_theme_stylebox_override("panel", tl_style)
	canvas.add_child(tl_panel)

	var tl_vbox := VBoxContainer.new()
	tl_panel.add_child(tl_vbox)

	_score_label = Label.new()
	_score_label.text = "SCORE: 0  (x1)"
	_score_label.add_theme_font_size_override("font_size", 24)
	_score_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.85))
	tl_vbox.add_child(_score_label)

	_coins_label = Label.new()
	_coins_label.text = "ORGANS: 0"
	_coins_label.add_theme_font_size_override("font_size", 18)
	_coins_label.add_theme_color_override("font_color", Color(1.0, 0.62, 0.66))
	tl_vbox.add_child(_coins_label)

	_high_label = Label.new()
	_high_label.text = "BEST: %d" % high_score
	_high_label.add_theme_font_size_override("font_size", 16)
	_high_label.add_theme_color_override("font_color", Color(0.65, 0.85, 1.0))
	tl_vbox.add_child(_high_label)

	# Top-right Tracker & Power-up Panel
	var tr_vbox := VBoxContainer.new()
	tr_vbox.anchor_left = 1.0
	tr_vbox.anchor_right = 1.0
	tr_vbox.offset_left = -330
	tr_vbox.offset_right = -18
	tr_vbox.offset_top = 16
	canvas.add_child(tr_vbox)

	var tr_panel := PanelContainer.new()
	tr_panel.add_theme_stylebox_override("panel", tl_style)
	tr_vbox.add_child(tr_panel)

	var tr_inner := VBoxContainer.new()
	tr_panel.add_child(tr_inner)

	_tracker_label = Label.new()
	_tracker_label.text = "INPUT: KEYBOARD (Arrows / WASD)"
	_tracker_label.add_theme_font_size_override("font_size", 15)
	_tracker_label.add_theme_color_override("font_color", Color(0.45, 0.90, 1.0))
	tr_inner.add_child(_tracker_label)

	_powerup_label = Label.new()
	_powerup_label.text = ""
	_powerup_label.add_theme_font_size_override("font_size", 15)
	_powerup_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25))
	tr_inner.add_child(_powerup_label)

	# In-game PiP Webcam Feed (right under the status badge)
	_cam_panel = PanelContainer.new()
	var cam_style := StyleBoxFlat.new()
	cam_style.bg_color = Color(0.05, 0.08, 0.14, 0.85)
	cam_style.border_color = Color(0.07, 0.54, 0.94)
	cam_style.set_border_width_all(2)
	cam_style.set_corner_radius_all(8)
	cam_style.set_content_margin_all(4)
	_cam_panel.add_theme_stylebox_override("panel", cam_style)
	_cam_panel.visible = false
	tr_vbox.add_child(_cam_panel)

	_cam_rect = TextureRect.new()
	_cam_rect.custom_minimum_size = Vector2(240, 180)
	_cam_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cam_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_cam_panel.add_child(_cam_rect)

	# Center Overlay Panel (Title / Game Over + Player Name + Leaderboard)
	_center_panel = PanelContainer.new()
	_center_panel.anchor_left = 0.5
	_center_panel.anchor_top = 0.5
	_center_panel.anchor_right = 0.5
	_center_panel.anchor_bottom = 0.5
	_center_panel.offset_left = -300
	_center_panel.offset_top = -215
	_center_panel.offset_right = 300
	_center_panel.offset_bottom = 215
	var c_style := StyleBoxFlat.new()
	c_style.bg_color = Color(0.05, 0.08, 0.14, 0.90)
	c_style.border_color = Color(0.07, 0.54, 0.94)
	c_style.set_border_width_all(2)
	c_style.set_corner_radius_all(14)
	c_style.set_content_margin_all(22)
	_center_panel.add_theme_stylebox_override("panel", c_style)
	canvas.add_child(_center_panel)

	var c_vbox := VBoxContainer.new()
	c_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	c_vbox.add_theme_constant_override("separation", 10)
	_center_panel.add_child(c_vbox)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 30)
	_title_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))
	c_vbox.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.add_theme_font_size_override("font_size", 15)
	_subtitle_label.add_theme_color_override("font_color", Color(0.80, 0.88, 0.96))
	c_vbox.add_child(_subtitle_label)

	var name_hbox := HBoxContainer.new()
	name_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	name_hbox.add_theme_constant_override("separation", 10)
	c_vbox.add_child(name_hbox)

	var name_lbl := Label.new()
	name_lbl.text = "Player Name:"
	name_lbl.add_theme_font_size_override("font_size", 16)
	name_hbox.add_child(name_lbl)

	_name_input = LineEdit.new()
	_name_input.text = player_name
	_name_input.placeholder_text = "Enter your name..."
	_name_input.custom_minimum_size = Vector2(210, 34)
	_name_input.max_length = 18
	_name_input.text_submitted.connect(func(_t: String) -> void:
		_start_game()
	)
	name_hbox.add_child(_name_input)

	_start_button = Button.new()
	_start_button.text = "START RUN"
	_start_button.custom_minimum_size = Vector2(130, 34)
	_start_button.pressed.connect(_start_game)
	name_hbox.add_child(_start_button)

	_leaderboard_label = Label.new()
	_leaderboard_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_leaderboard_label.add_theme_font_size_override("font_size", 14)
	_leaderboard_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.48))
	c_vbox.add_child(_leaderboard_label)

	_action_hint_label = Label.new()
	_action_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_action_hint_label.add_theme_font_size_override("font_size", 16)
	_action_hint_label.add_theme_color_override("font_color", Color(0.15, 0.78, 1.0))
	c_vbox.add_child(_action_hint_label)


func _init_road_chunks() -> void:
	for c in _chunks:
		c.queue_free()
	_chunks.clear()

	for i in range(NUM_CHUNKS):
		_chunk_counter += 1
		var chunk := AmmanAssets.create_road_chunk(CHUNK_LEN, _chunk_counter)
		chunk.position = Vector3(0.0, 0.0, -float(i) * CHUNK_LEN + 10.0)
		add_child(chunk)
		_chunks.append(chunk)


func _show_title_screen() -> void:
	state = GameState.TITLE
	_runner.is_running = false
	_runner.reset_runner()
	_center_panel.visible = true
	_title_label.text = "OREX AMMAN RUNNER"
	_subtitle_label.text = "Lean Left/Right to Dodge • Head Up = Jump • Head Down = Duck"
	_leaderboard_label.text = _format_top_leaderboard()
	_start_button.text = "START RUN"
	_action_hint_label.text = "Dashboard: http://127.0.0.1:8080  |  Press SPACE or click START"
	_send_telemetry()


func _start_game() -> void:
	var entered: String = _name_input.text.strip_edges()
	player_name = entered if not entered.is_empty() else "Player"
	_name_input.release_focus()
	_save_high_score(high_score)

	for obs in _obstacles:
		obs.queue_free()
	_obstacles.clear()
	for it in _items:
		it.queue_free()
	_items.clear()

	distance_score = 0.0
	coins_collected = 0
	multiplier = 1
	base_speed = 12.5
	current_speed = base_speed
	_spawn_timer = 1.6
	_is_new_high = false

	_runner.reset_runner()
	_runner.is_running = true
	_center_panel.visible = false
	state = GameState.PLAYING
	_send_telemetry()


func _trigger_game_over() -> void:
	state = GameState.GAME_OVER
	_runner.is_running = false
	var final_score: int = int(distance_score) + coins_collected * 10
	if final_score > high_score:
		high_score = final_score
		_is_new_high = true
		_save_high_score(high_score)
		_high_label.text = "BEST: %d" % high_score

	_record_leaderboard_entry(player_name, final_score, coins_collected)
	_center_panel.visible = true
	_title_label.text = "GAME OVER!" if not _is_new_high else "NEW HIGH SCORE!"
	_subtitle_label.text = "%s  |  Score: %d  |  Organs: %d  |  Best: %d" % [player_name, final_score, coins_collected, high_score]
	_leaderboard_label.text = _format_top_leaderboard()
	_start_button.text = "RUN AGAIN"
	_action_hint_label.text = "Press SPACE or click RUN AGAIN"
	_send_telemetry()


func _unhandled_input(event: InputEvent) -> void:
	if _name_input != null and _name_input.has_focus():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: InputEventKey = event
		if state == GameState.TITLE and (k.keycode == KEY_SPACE or k.keycode == KEY_ENTER):
			_start_game()
		elif state == GameState.GAME_OVER and (k.keycode == KEY_SPACE or k.keycode == KEY_ENTER or k.keycode == KEY_R):
			_start_game()


func _on_lane_requested(lane_index: int) -> void:
	if state == GameState.PLAYING:
		_runner.set_lane_command(lane_index)


func _on_jump_requested() -> void:
	if state == GameState.TITLE:
		_start_game()
	elif state == GameState.PLAYING:
		_runner.trigger_jump()


func _on_duck_requested() -> void:
	if state == GameState.PLAYING:
		_runner.trigger_duck()


func _on_tracker_status_updated(connected: bool, calibrated: bool, lane_name: String, action_name: String) -> void:
	_tracker_connected = connected
	_tracker_lane = lane_name
	if not connected:
		_tracker_label.text = "INPUT: KEYBOARD (Arrows / WASD)"
		_tracker_label.add_theme_color_override("font_color", Color(0.45, 0.90, 1.0))
		_cam_panel.visible = false
	elif not calibrated:
		_tracker_label.text = "WEBCAM: CALIBRATING... Look straight"
		_tracker_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	else:
		_tracker_label.text = "WEBCAM: %s | %s  ([C] Recalib)" % [lane_name, action_name]
		_tracker_label.add_theme_color_override("font_color", Color(0.3, 1.0, 0.55))


func _on_camera_frame_updated(tex: Texture2D) -> void:
	_cam_rect.texture = tex
	_cam_panel.visible = true


func _process(delta: float) -> void:
	_telemetry_timer += delta
	if _telemetry_timer >= 0.12:
		_telemetry_timer = 0.0
		_send_telemetry()

	if state != GameState.PLAYING:
		return

	# Ramp difficulty smoothly
	base_speed = min(26.0, base_speed + delta * 0.14)
	var boost_mult: float = 1.45 if _runner.speed_boost_timer > 0.0 else 1.0
	current_speed = base_speed * boost_mult
	_runner.run_speed = current_speed

	# Camera follow + dynamic FOV
	_camera.position.x = lerpf(_camera.position.x, _runner.position.x * 0.55, delta * 7.0)
	_camera.position.y = lerpf(_camera.position.y, 3.15 + _runner.position.y * 0.45, delta * 6.0)
	var target_fov: float = 73.0 if _runner.speed_boost_timer > 0.0 else 64.0
	_camera.fov = lerpf(_camera.fov, target_fov, delta * 5.0)

	# Scroll road chunks toward +Z (behind player)
	var move_z: float = current_speed * delta
	var min_z: float = 0.0
	for c in _chunks:
		c.position.z += move_z
		if c.position.z < min_z:
			min_z = c.position.z

	for i in range(_chunks.size()):
		var c: Node3D = _chunks[i]
		if c.position.z > CHUNK_LEN + 12.0:
			_chunk_counter += 1
			var new_z: float = min_z - CHUNK_LEN
			min_z = new_z
			c.queue_free()
			var fresh := AmmanAssets.create_road_chunk(CHUNK_LEN, _chunk_counter)
			fresh.position = Vector3(0.0, 0.0, new_z)
			add_child(fresh)
			_chunks[i] = fresh

	# Spawn obstacle & coin waves
	_spawn_timer -= delta * (current_speed / 13.5)
	if _spawn_timer <= 0.0:
		_spawn_wave()
		_spawn_timer = _rng.randf_range(1.45, 2.15)

	# Update & check obstacles
	_update_obstacles(delta, move_z)
	_update_items(delta, move_z)

	# Update score & HUD
	distance_score += move_z * 0.8 * float(multiplier)
	multiplier = min(5, 1 + int(float(coins_collected) / 15.0))
	var total_score: int = int(distance_score) + coins_collected * 10
	_score_label.text = "SCORE: %d  (x%d)" % [total_score, multiplier]
	_coins_label.text = "ORGANS: %d" % coins_collected

	var p_texts: PackedStringArray = []
	if _runner.speed_boost_timer > 0.0:
		p_texts.append("COFFEE BOOST: %.1fs" % _runner.speed_boost_timer)
	if _runner.magnet_timer > 0.0:
		p_texts.append("FALAFEL MAGNET: %.1fs" % _runner.magnet_timer)
	_powerup_label.text = " | ".join(p_texts)


func _spawn_wave() -> void:
	var spawn_z: float = -135.0
	var pattern: int = _rng.randi_range(0, 4)

	if pattern <= 2:
		# 1 or 2 Coaster buses (leave at least 1 lane open!)
		var bus_count: int = 1 if _rng.randf() < 0.72 else 2
		var lanes: Array[int] = [0, 1, 2]
		lanes.shuffle()
		for i in range(bus_count):
			var lane_idx: int = lanes[i]
			var bus := AmmanAssets.create_coaster_bus(_rng.randi_range(0, 3))
			var is_moving: bool = _rng.randf() < 0.30
			bus.set_meta("extra_speed", 4.5 if is_moving else 0.0)
			bus.position = Vector3(LANE_X[lane_idx], 0.0, spawn_z - float(i) * 4.0)
			add_child(bus)
			_obstacles.append(bus)

		# Spawn coins in the open lane (or on top of the first bus!)
		var open_lane: int = lanes[2]
		_spawn_coin_line(LANE_X[open_lane], 0.85, spawn_z, 5, 2.2)
		if _rng.randf() < 0.28:
			var kind: String = "coffee" if _rng.randf() < 0.5 else "falafel"
			var p := AmmanAssets.create_powerup(kind)
			p.position = Vector3(LANE_X[open_lane], 0.95, spawn_z - 12.5)
			add_child(p)
			_items.append(p)
	elif pattern == 3:
		# Low barricades / concrete dividers + coin arch
		var lane_a: int = _rng.randi_range(0, 2)
		var obs: Node3D = AmmanAssets.create_barricade() if _rng.randf() < 0.5 else AmmanAssets.create_concrete_divider()
		obs.set_meta("extra_speed", 0.0)
		obs.position = Vector3(LANE_X[lane_a], 0.0, spawn_z)
		add_child(obs)
		_obstacles.append(obs)
		_spawn_coin_arch(LANE_X[lane_a], spawn_z)
	else:
		# Low overhead sign (DUCK) in one lane + barricade in another
		var lane_sign: int = _rng.randi_range(0, 2)
		var sign_obs := AmmanAssets.create_overhead_sign()
		sign_obs.set_meta("extra_speed", 0.0)
		sign_obs.position = Vector3(LANE_X[lane_sign], 0.0, spawn_z)
		add_child(sign_obs)
		_obstacles.append(sign_obs)
		_spawn_coin_line(LANE_X[lane_sign], 0.55, spawn_z - 2.0, 4, 2.0)


func _spawn_coin_line(x: float, y: float, start_z: float, count: int, spacing: float) -> void:
	for i in range(count):
		var c := AmmanAssets.create_coin()
		c.position = Vector3(x, y, start_z - float(i) * spacing)
		add_child(c)
		_items.append(c)


func _spawn_coin_arch(x: float, center_z: float) -> void:
	for i in range(-2, 3):
		var c := AmmanAssets.create_coin()
		var h: float = 2.35 - absf(float(i)) * 0.42
		c.position = Vector3(x, h, center_z + float(i) * 1.4)
		add_child(c)
		_items.append(c)


func _update_obstacles(delta: float, move_z: float) -> void:
	var px: float = _runner.position.x
	var py: float = _runner.position.y
	var pz: float = _runner.position.z
	var player_top: float = py + (0.85 if _runner.is_sliding else 1.72)

	var keep: Array[Node3D] = []
	for obs in _obstacles:
		var extra: float = float(obs.get_meta("extra_speed", 0.0))
		obs.position.z += move_z + extra * delta

		if obs.position.z > 12.0:
			obs.queue_free()
			continue

		# AABB collision check (skip if invincible from Turkish coffee boost)
		if _runner.speed_boost_timer <= 0.0:
			var ext: Vector3 = obs.get_meta("half_extents", Vector3(1.0, 0.8, 1.0))
			var obs_type: String = str(obs.get_meta("obs_type", "low"))
			var dx: float = absf(px - obs.position.x)
			var dz: float = absf(pz - obs.position.z)

			if dx < (ext.x * 0.88 + 0.12) and dz < (ext.z * 0.92 + 0.12):
				if obs_type == "overhead":
					var bottom_y: float = float(obs.get_meta("bottom_y", 1.12))
					if player_top > bottom_y:
						_trigger_game_over()
						return
				elif obs_type == "bus":
					var top_y: float = float(obs.get_meta("top_y", 2.60))
					if py < top_y - 0.15:
						_trigger_game_over()
						return
				else:
					# Low obstacle (barricade / divider)
					if py < ext.y * 2.0 - 0.1:
						_trigger_game_over()
						return

		keep.append(obs)
	_obstacles = keep


func _update_items(delta: float, move_z: float) -> void:
	var px: float = _runner.position.x
	var py: float = _runner.position.y + 0.85
	var pz: float = _runner.position.z

	var keep: Array[Node3D] = []
	for it in _items:
		it.position.z += move_z
		it.rotate_y(delta * 3.2)

		if it.position.z > 10.0:
			it.queue_free()
			continue

		# Magnet pull for organs (pull cleanly to front/chest & shrink so they never bunch behind runner)
		var kind: String = str(it.get_meta("item_type", "coin"))
		if kind == "coin" and _runner.magnet_timer > 0.0:
			var target_pos := Vector3(px, py + 0.1, pz - 0.35)
			var dist_sq: float = it.position.distance_squared_to(target_pos)
			if dist_sq < 64.0:
				it.position = it.position.lerp(target_pos, delta * 14.0)
				it.scale = it.scale.lerp(Vector3(0.35, 0.35, 0.35), delta * 8.0)

		if it.position.distance_to(Vector3(px, py, pz)) < 1.35:
			if kind == "coin":
				coins_collected += 1
			elif kind == "coffee":
				_runner.speed_boost_timer = 5.0
			elif kind == "falafel":
				_runner.magnet_timer = 8.0
			it.queue_free()
			continue

		keep.append(it)
	_items = keep
