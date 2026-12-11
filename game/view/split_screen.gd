class_name SplitScreen
extends Control
## One SubViewport per player; with 3 players the 4th shows an overview.

const DIVIDER := Color("#2a1e3a")

var cameras: Array[Camera3D] = []  # FollowCamera or ChaseCamera
var viewports: Array[SubViewport] = []
var overview_camera: OverviewCamera
var _containers: Array[SubViewportContainer] = []
var _overlays: Array[Control] = []
var _overview_container: SubViewportContainer
var _overview_overlay: Control
var _overview_bounds := AABB()
var _tilt: ColorRect
var _targets: Array[Node3D] = []
var _height_query: Callable
var _chase_env: Environment


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## chase[i]: camera behind car i with own environment. Tilt-shift only for one top-down player.
func setup(targets: Array[Node3D], tilt_shift := true, overview_bounds := AABB(), chase: Array[bool] = [],
		height_query := Callable(), chase_env: Environment = null) -> void:
	for c in get_children():
		c.queue_free()
	cameras.clear()
	viewports.clear()
	_containers.clear()
	_overlays.clear()
	_overview_container = null
	_overview_overlay = null
	overview_camera = null
	_tilt = null
	_overview_bounds = overview_bounds
	_targets = targets
	_height_query = height_query
	_chase_env = chase_env
	var bg := ColorRect.new()
	bg.color = DIVIDER
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var n := targets.size()
	for i in n:
		var cam := _make_camera(i, i < chase.size() and chase[i])
		_containers.append(_add_view(cam))
		cameras.append(cam)
	if n == 3 and overview_bounds.size != Vector3.ZERO:
		overview_camera = OverviewCamera.new()
		_overview_container = _add_view(overview_camera)
	if n == 1 and tilt_shift:
		_tilt = ColorRect.new()
		_tilt.set_anchors_preset(Control.PRESET_FULL_RECT)
		_tilt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = load("res://view/tilt_shift.gdshader")
		_tilt.material = m
		add_child(_tilt)
	for i in n:
		_overlays.append(_add_overlay())
	if _overview_container:
		_overview_overlay = _add_overlay()
	_layout()
	_update_tilt()
	for cam in cameras:
		cam.snap()


func is_chase(i: int) -> bool:
	return cameras[i] is ChaseCamera


## pause menu
func set_chase(i: int, on: bool) -> void:
	if is_chase(i) == on:
		return
	var old := cameras[i]
	var cam := _make_camera(i, on)
	viewports[i].remove_child(old)
	old.queue_free()
	viewports[i].add_child(cam)
	cam.make_current()
	cameras[i] = cam
	cam.snap()
	_update_tilt()


func _make_camera(i: int, chase: bool) -> Camera3D:
	if chase:
		var cc := ChaseCamera.new()
		cc.target = _targets[i]
		cc.height_query = _height_query
		cc.environment = _chase_env
		return cc
	var fc := FollowCamera.new()
	fc.target = _targets[i]
	fc.distance = SplitLayout.distance_for(_targets.size())
	return fc


func _update_tilt() -> void:
	if _tilt:
		_tilt.visible = not is_chase(0)


## for the player's HUD
func overlay(i: int) -> Control:
	return _overlays[i]


## null unless 3 players
func overview_overlay() -> Control:
	return _overview_overlay


func _add_view(cam: Camera3D) -> SubViewportContainer:
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sv := SubViewport.new()
	sv.world_3d = get_viewport().world_3d
	sv.msaa_3d = Viewport.MSAA_4X
	sv.audio_listener_enable_3d = false
	sv.add_child(cam)
	svc.add_child(sv)
	add_child(svc)
	viewports.append(sv)
	return svc


func _add_overlay() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.clip_contents = true  # HUD must not spill into other views
	add_child(c)
	return c


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func _layout() -> void:
	var rects := SplitLayout.view_rects(_containers.size(), size)
	for i in _containers.size():
		_place(_containers[i], rects[i])
		if i < _overlays.size():
			_place(_overlays[i], rects[i])
	if _overview_container:
		var r := SplitLayout.overview_rect(3, size)
		_place(_overview_container, r)
		if _overview_overlay:
			_place(_overview_overlay, r)
		overview_camera.fit(_overview_bounds, r.size.x / maxf(r.size.y, 1.0))


func _place(c: Control, r: Rect2) -> void:
	c.position = r.position
	c.size = r.size
