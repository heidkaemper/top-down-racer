extends TestCase


func _mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var m := _mesh(c)
		if m:
			return m
	return null


func test_models_have_meshes() -> void:
	var models := {"sow": ObstacleModels.boar(false), "piglet": ObstacleModels.boar(true),
		"tumbleweed": ObstacleModels.tumbleweed(), "cone": ObstacleModels.cone(),
		"sign": ObstacleModels.deer_sign(), "bush": ObstacleModels.bush()}
	for k in models:
		var mi := _mesh(models[k])
		assert_true(mi != null and mi.mesh.get_surface_count() > 0, "mesh for %s" % k)
	var sow := _mesh(models["sow"]).mesh.get_aabb().size
	var piglet := _mesh(models["piglet"]).mesh.get_aabb().size
	assert_true(piglet.z < sow.z and piglet.y < sow.y, "piglet smaller: %s < %s" % [piglet, sow])
	for k in models:
		models[k].free()
