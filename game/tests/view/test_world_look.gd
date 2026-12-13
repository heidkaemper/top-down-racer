extends TestCase


func _sun(look: Node3D) -> DirectionalLight3D:
	return look.get_node("Sun")


func test_each_world_has_its_own_light() -> void:
	var track: Node3D = add_to_tree(WorldLook.create("track"))
	var forest: Node3D = add_to_tree(WorldLook.create("forest"))
	var desert: Node3D = add_to_tree(WorldLook.create("desert"))
	assert_true(_sun(forest).light_energy < _sun(track).light_energy, "forest is darker")
	assert_true(_sun(forest).light_color.b > _sun(track).light_color.b, "forest light is colder")
	assert_true(_sun(desert).light_energy > _sun(track).light_energy, "desert is brighter")


func test_volcano_is_a_dark_red_dusk() -> void:
	var track: Node3D = add_to_tree(WorldLook.create("track"))
	var volcano: Node3D = add_to_tree(WorldLook.create("volcano"))
	assert_true(_sun(volcano).light_energy < _sun(track).light_energy, "volcano is darker")
	assert_true(_sun(volcano).light_color.r > _sun(volcano).light_color.b + 0.2, "volcano light is red")
