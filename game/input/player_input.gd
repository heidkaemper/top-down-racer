class_name PlayerInput
extends RefCounted
## Reads one InputFrame from a device (keyboard: one player, WASD = arrows).

const STEER_DEADZONE := 0.2
const TRIGGER_DEADZONE := 0.05


static func read(source: InputSource, device: DeviceRef) -> InputFrame:
	match device.kind:
		DeviceRef.Kind.KEYBOARD:
			return _keyboard(source)
		DeviceRef.Kind.JOYPAD:
			return _joypad(source, device.joy_id)
	var f := _keyboard(source)
	for id in source.connected_joypads():
		f.merge(_joypad(source, id))
	return f


static func _keyboard(src: InputSource) -> InputFrame:
	var f := InputFrame.new()
	var k := func(a: int, b: int) -> bool: return src.is_key_pressed(a) or src.is_key_pressed(b)
	f.throttle = 1.0 if k.call(KEY_W, KEY_UP) else 0.0
	f.brake = 1.0 if k.call(KEY_S, KEY_DOWN) else 0.0
	f.steer = (1.0 if k.call(KEY_D, KEY_RIGHT) else 0.0) - (1.0 if k.call(KEY_A, KEY_LEFT) else 0.0)
	f.fire = src.is_key_pressed(KEY_SPACE)
	f.drift = src.is_key_pressed(KEY_SHIFT)
	f.item = src.is_key_pressed(KEY_E) or src.is_key_pressed(KEY_META)
	f.pause = src.is_key_pressed(KEY_ESCAPE)
	return f


static func _joypad(src: InputSource, id: int) -> InputFrame:
	var f := InputFrame.new()
	if not src.connected_joypads().has(id):
		return f
	f.throttle = _trigger(src.joy_axis(id, JOY_AXIS_TRIGGER_RIGHT))
	f.brake = _trigger(src.joy_axis(id, JOY_AXIS_TRIGGER_LEFT))
	var x := src.joy_axis(id, JOY_AXIS_LEFT_X)
	f.steer = 0.0 if absf(x) < STEER_DEADZONE else signf(x) * (absf(x) - STEER_DEADZONE) / (1.0 - STEER_DEADZONE)
	if src.joy_button(id, JOY_BUTTON_DPAD_LEFT):
		f.steer = -1.0
	elif src.joy_button(id, JOY_BUTTON_DPAD_RIGHT):
		f.steer = 1.0
	f.drift = src.joy_button(id, JOY_BUTTON_RIGHT_SHOULDER)
	f.fire = src.joy_button(id, JOY_BUTTON_A)
	f.item = src.joy_button(id, JOY_BUTTON_B)
	f.pause = src.joy_button(id, JOY_BUTTON_START)
	return f


static func _trigger(v: float) -> float:
	return 0.0 if v < TRIGGER_DEADZONE else clampf(v, 0.0, 1.0)
