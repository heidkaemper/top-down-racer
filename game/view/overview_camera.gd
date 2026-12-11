class_name OverviewCamera
extends Camera3D
## Orthographic whole-track camera, north (-Z) up.


func _init() -> void:
	projection = Camera3D.PROJECTION_ORTHOGONAL
	near = 1.0
	far = 500.0


func fit(bounds: AABB, aspect: float) -> void:
	var c := bounds.get_center()
	size = maxf(bounds.size.z, bounds.size.x / maxf(aspect, 0.01)) * 1.12
	position = Vector3(c.x, 200.0, c.z)
	rotation = Vector3(-PI / 2.0, 0.0, 0.0)
