class_name ItemPickup
extends Interactable

## Physical item pickup with a matching primitive silhouette. Item silhouettes are
## deliberately simple; the inventory UI carries the descriptive weight.

const Materials = preload("res://scripts/world/material_library.gd")
const Props = preload("res://scripts/world/prop_factory.gd")

@export var item_id: String = ""
@export var amount: int = 1

var _visual: Node3D


func _ready() -> void:
	super._ready()
	add_to_group("item_pickup")
	if persist_key.is_empty():
		persist_key = "item_%s_%s" % [item_id, name]
	if bool(GameState.get_world_value(persist_key, false)):
		queue_free()
		return
	_build_visual()


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "ItemVisual"
	add_child(_visual)
	var item: Dictionary = ItemDatabase.get_item(item_id)
	var color: Color = Color.from_string(str(item.get("color", "6a6a6a")), Color(0.4, 0.4, 0.4))
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.65
	var shape: String = str(item.get("shape", "box"))
	match shape:
		"cylinder":
			var can_mesh: MeshInstance3D = MeshInstance3D.new()
			var cylinder: CylinderMesh = CylinderMesh.new()
			cylinder.top_radius = 0.055
			cylinder.bottom_radius = 0.06
			cylinder.height = 0.24
			can_mesh.mesh = cylinder
			can_mesh.material_override = material
			can_mesh.position = Vector3(0.0, 0.12, 0.0)
			can_mesh.rotation.z = PI * 0.5
			_visual.add_child(can_mesh)
		_:
			Props.box_piece(
				_visual,
				Vector3(0.22, 0.12, 0.16),
				Vector3(0.0, 0.06, 0.0),
				material,
				Vector3.ZERO,
				true,
				"ItemBox"
			)
	add_interaction_shape(Vector3(0.5, 0.45, 0.5), Vector3(0.0, 0.15, 0.0))


func get_prompt(_player: Node3D) -> String:
	var item: Dictionary = ItemDatabase.get_item(item_id)
	var display_name: String = str(item.get("display_name", item_id.capitalize()))
	if amount > 1:
		return "Take %s x%d" % [display_name, amount]
	return "Take %s" % display_name


func can_interact(_player: Node3D) -> bool:
	return not item_id.is_empty()


func _on_interact(_player: Node3D) -> void:
	InventorySystem.add_item(item_id, amount)
	GameState.set_world_value(persist_key, true)
	AudioDirector.play_3d("pickup", global_position, -4.0, 1.0, 12.0)
	EventBus.toast_requested.emit(
		"Picked up %s" % str(ItemDatabase.get_item(item_id).get("display_name", item_id))
	)
	_used_once = true
	enabled = false
	if _visual != null:
		_visual.visible = false
	queue_free()
