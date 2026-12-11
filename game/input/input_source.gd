class_name InputSource
extends RefCounted
## Raw device state; tests substitute a fake.


func is_key_pressed(physical_keycode: int) -> bool:
	return Input.is_physical_key_pressed(physical_keycode)


func joy_axis(device: int, axis: int) -> float:
	return Input.get_joy_axis(device, axis)


func joy_button(device: int, button: int) -> bool:
	return Input.is_joy_button_pressed(device, button)


func connected_joypads() -> Array[int]:
	return Input.get_connected_joypads()
