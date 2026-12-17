extends Node
class_name UdpController

## Receives real-time face-tracking commands over UDP (127.0.0.1:4242)
## and live PiP webcam JPEG frames over UDP (127.0.0.1:4243),
## with seamless keyboard fallback (Arrow keys / WASD / Space).

signal lane_requested(lane_index: int)
signal jump_requested
signal duck_requested
signal tracker_status_updated(connected: bool, calibrated: bool, lane_name: String, action_name: String)
signal camera_frame_updated(texture: Texture2D)

const LISTEN_PORT: int = 4242
const VIDEO_PORT: int = 4243
const CMD_PORT: int = 4244
const TIMEOUT_SEC: float = 1.5

var _udp: PacketPeerUDP = PacketPeerUDP.new()
var _video_udp: PacketPeerUDP = PacketPeerUDP.new()
var _cmd_udp: PacketPeerUDP = PacketPeerUDP.new()
var _listening: bool = false
var _video_listening: bool = false
var _last_packet_time: float = -10.0
var _last_udp_lane: String = "CENTER"
var _is_connected: bool = false
var _is_calibrated: bool = false

var _cam_image: Image = Image.new()
var _cam_texture: ImageTexture = null


func _ready() -> void:
	var err: Error = _udp.bind(LISTEN_PORT, "127.0.0.1")
	if err == OK:
		_listening = true
		print("[UDP] Listening on 127.0.0.1:%d" % LISTEN_PORT)
	else:
		push_warning("[UDP] Failed to bind port %d (err=%d). Keyboard fallback active." % [LISTEN_PORT, err])

	var verr: Error = _video_udp.bind(VIDEO_PORT, "127.0.0.1")
	if verr == OK:
		_video_listening = true
		print("[UDP] Video PiP listening on 127.0.0.1:%d" % VIDEO_PORT)


func _exit_tree() -> void:
	if _listening:
		_udp.close()
	if _video_listening:
		_video_udp.close()
	_cmd_udp.close()


func send_recalibrate() -> void:
	_cmd_udp.set_dest_address("127.0.0.1", CMD_PORT)
	_cmd_udp.put_packet("RECALIBRATE".to_utf8_buffer())


func _process(_delta: float) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0

	if _listening:
		while _udp.get_available_packet_count() > 0:
			var pkt: PackedByteArray = _udp.get_packet()
			var text: String = pkt.get_string_from_utf8().strip_edges()
			_last_packet_time = now
			if not _is_connected:
				_is_connected = true
			_handle_packet(text)

	if _video_listening:
		var latest_frame: PackedByteArray = PackedByteArray()
		while _video_udp.get_available_packet_count() > 0:
			latest_frame = _video_udp.get_packet()
		if not latest_frame.is_empty():
			if _cam_image.load_jpg_from_buffer(latest_frame) == OK:
				if _cam_texture == null:
					_cam_texture = ImageTexture.create_from_image(_cam_image)
				else:
					_cam_texture.update(_cam_image)
				camera_frame_updated.emit(_cam_texture)

	if _is_connected and (now - _last_packet_time) > TIMEOUT_SEC:
		_is_connected = false
		_is_calibrated = false
		tracker_status_updated.emit(false, false, "KEYBOARD", "NONE")


func _handle_packet(text: String) -> void:
	if text.begins_with("{"):
		var parsed: Variant = JSON.parse_string(text)
		if typeof(parsed) == TYPE_DICTIONARY:
			var data: Dictionary = parsed
			var lane_str: String = str(data.get("lane", "CENTER")).to_upper()
			var action_str: String = str(data.get("action", "NONE")).to_upper()
			_is_calibrated = bool(data.get("calibrated", false))

			if _is_calibrated:
				if lane_str != _last_udp_lane:
					_last_udp_lane = lane_str
					_emit_lane_by_name(lane_str)

				if action_str == "JUMP":
					jump_requested.emit()
				elif action_str == "DUCK":
					duck_requested.emit()

			tracker_status_updated.emit(true, _is_calibrated, lane_str, action_str)
			return

	var cmd: String = text.to_upper()
	_is_calibrated = true
	match cmd:
		"LEFT", "CENTER", "RIGHT":
			if cmd != _last_udp_lane:
				_last_udp_lane = cmd
				_emit_lane_by_name(cmd)
		"JUMP":
			jump_requested.emit()
		"DUCK":
			duck_requested.emit()
	tracker_status_updated.emit(true, true, _last_udp_lane, cmd)


func _emit_lane_by_name(lane_str: String) -> void:
	match lane_str:
		"LEFT":
			lane_requested.emit(0)
		"CENTER":
			lane_requested.emit(1)
		"RIGHT":
			lane_requested.emit(2)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event
		match key_event.keycode:
			KEY_LEFT, KEY_A:
				lane_requested.emit(-1)
			KEY_RIGHT, KEY_D:
				lane_requested.emit(-2)
			KEY_UP, KEY_W, KEY_SPACE:
				jump_requested.emit()
			KEY_DOWN, KEY_S:
				duck_requested.emit()
			KEY_C:
				send_recalibrate()
