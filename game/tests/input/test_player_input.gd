extends TestCase

const Fake := preload("res://tests/fakes/fake_input_source.gd")


func test_keyboard_wasd_and_arrows() -> void:
	var src := Fake.new()
	src.keys[KEY_W] = true
	assert_almost(PlayerInput.read(src, DeviceRef.keyboard()).throttle, 1.0, 0.001, "W")
	src.keys.clear()
	src.keys[KEY_UP] = true
	src.keys[KEY_SPACE] = true
	var f := PlayerInput.read(src, DeviceRef.keyboard())
	assert_almost(f.throttle, 1.0, 0.001, "arrow up")
	assert_true(f.fire, "space fires")


func test_stick_deadzone() -> void:
	var src := Fake.new()
	src.joypads = [0]
	src.axes[Vector2i(0, JOY_AXIS_LEFT_X)] = 0.15
	assert_almost(PlayerInput.read(src, DeviceRef.joypad(0)).steer, 0.0, 0.001, "inside dead zone")
	src.axes[Vector2i(0, JOY_AXIS_LEFT_X)] = 0.6
	assert_almost(PlayerInput.read(src, DeviceRef.joypad(0)).steer, 0.5, 0.001, "rescaled")


func test_missing_joypad_neutral() -> void:
	var src := Fake.new()
	var f := PlayerInput.read(src, DeviceRef.joypad(3))
	assert_almost(f.throttle + f.brake + absf(f.steer), 0.0, 0.0001, "no analog input")
	assert_true(not (f.drift or f.fire or f.item or f.pause), "no buttons")


func test_cmd_uses_item() -> void:
	var src := Fake.new()
	src.keys[KEY_META] = true
	assert_true(PlayerInput.read(src, DeviceRef.keyboard()).item, "Cmd uses the power-up")
