class_name DeviceRef
extends RefCounted
## Keyboard: one player only.

enum Kind { KEYBOARD, JOYPAD, ANY }

var kind := Kind.KEYBOARD
var joy_id := -1


static func keyboard() -> DeviceRef:
	return DeviceRef.new()


static func joypad(id: int) -> DeviceRef:
	var d := DeviceRef.new()
	d.kind = Kind.JOYPAD
	d.joy_id = id
	return d


static func any() -> DeviceRef:
	var d := DeviceRef.new()
	d.kind = Kind.ANY
	return d
