class_name TestCase
extends RefCounted
## Test base. Run: godot --headless --path game -s res://tests/run_tests.gd

var tree: SceneTree
var failures: Array[String] = []
var _owned_nodes: Array[Node] = []


func assert_true(cond: bool, msg := "") -> void:
	if not cond:
		failures.append(msg if msg != "" else "expected true")


func assert_eq(a, b, msg := "") -> void:
	if a != b:
		failures.append("%s (got %s, expected %s)" % [msg, str(a), str(b)])


func assert_almost(a: float, b: float, eps := 0.001, msg := "") -> void:
	if absf(a - b) > eps:
		failures.append("%s (got %f, expected %f ± %f)" % [msg, a, b, eps])


func add_to_tree(node: Node) -> Node:
	tree.root.add_child(node)
	_owned_nodes.append(node)
	return node


func wait_physics_frames(n: int) -> void:
	for i in n:
		await tree.physics_frame


func cleanup() -> void:
	for n in _owned_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_owned_nodes.clear()
