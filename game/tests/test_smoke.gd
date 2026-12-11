extends TestCase


func test_math_works() -> void:
	assert_eq(1 + 1, 2)


func test_tree_available() -> void:
	assert_true(tree != null, "tree must be set by the runner")
