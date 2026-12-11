extends InputSource

var keys := {}  # physical keycode -> true
var axes := {}  # Vector2i(device, axis) -> float
var buttons := {}  # Vector2i(device, button) -> true
var joypads: Array[int] = []


func is_key_pressed(physical_keycode: int) -> bool:
	return keys.has(physical_keycode)


func joy_axis(device: int, axis: int) -> float:
	return axes.get(Vector2i(device, axis), 0.0)


func joy_button(device: int, button: int) -> bool:
	return buttons.has(Vector2i(device, button))


func connected_joypads() -> Array[int]:
	return joypads
