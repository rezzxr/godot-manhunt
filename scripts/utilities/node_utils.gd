class_name NodeUtils
extends RefCounted

## Node helpers used by procedural builders, save handling and level teardown.


static func free_children(parent: Node) -> void:
	if parent == null:
		return
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


static func safe_free(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.is_inside_tree():
		node.queue_free()
	else:
		node.free()


static func find_in_group(root: Node, group: String) -> Array[Node]:
	var found: Array[Node] = []
	if root == null:
		return found
	if root.is_in_group(group):
		found.append(root)
	for child: Node in root.get_children():
		found.append_array(find_in_group(child, group))
	return found


static func set_shadow_recursive(node: Node, enabled: bool) -> void:
	if node is GeometryInstance3D:
		var geometry: GeometryInstance3D = node as GeometryInstance3D
		geometry.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if enabled
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
	for child: Node in node.get_children():
		set_shadow_recursive(child, enabled)


static func has_same_parent(a: Node, b: Node) -> bool:
	return a != null and b != null and a.get_parent() == b.get_parent()


static func group_count(tree: SceneTree, group: String) -> int:
	if tree == null:
		return 0
	return tree.get_nodes_in_group(group).size()
