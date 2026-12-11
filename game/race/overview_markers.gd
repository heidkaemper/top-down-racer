class_name OverviewMarkers
extends Control
## car dots on the overview map

var camera: Camera3D
var cars: Array[Node3D] = []
var colors: Array[Color] = []
var human: Array[bool] = []


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if camera == null:
		return
	var vp := camera.get_viewport()
	if vp == null:
		return
	var scale := size / Vector2(vp.size)
	for i in cars.size():
		var p := camera.unproject_position(cars[i].global_position) * scale
		var r := 11.0 if human[i] else 7.0
		draw_circle(p, r + 3.0, Color("#2a1e3a"))
		draw_circle(p, r, colors[i])
