class_name PickupItem
extends Interactable

## World item pickup. The visual is generated from the item database (shape and
## colour), the amount is merged into the inventory, and the object remembers it
## was taken so saves and checkpoints stay consistent.

const Materials = preload("res://scripts/world/material_library.gd")
const Props = preload("res://scripts/world/prop_factory.gd")

@export var item_id: String = "flashlight_battery"
@export var amount: int = 1
@export var spin: bool = true

var _visual: Node3D
var _time: float = 0.0


func configure(id_value: String, amount_value: int = 1) -> void:
	item_id = id_value
	amount = amount_value
	interaction_id = "item_%s_%s" % [id_value, str(get_instance_id())]
	persist_key = interaction_id


func _ready() -> void:
	super._ready()
	add_to_group("pickup_item")
	if persist_key == "":
		persist_key = interaction_id
	_build_visual()
	add_interaction_shape(Vector3(0.5, 0.5, 0.5), Vector3(0.0, 0.12, 0.0))
	if not enabled:
		visible = false
		queue_free()


func _build_visual() -> void:
	var item: Dictionary = ItemDatabase.get_item(item_id)
	_visual = Node3D.new()
	_visual.name = "ItemVisual"
	add_child(_visual)
	var color: Color = Color(str(item.get("color", "8899aa")))
	var material: StandardMaterial3D = Materials.material_variation(
		Materials.brushed_steel(), "item_%s" % item_id, color, 0.1
	)
	match str(item.get("shape", "box")):
		"cylinder":
			var mesh: CylinderMesh = CylinderMesh.new()
			mesh.top_radius = 0.035
			mesh.bottom_radius = 0.035
			mesh.height = 0.16
			var instance: MeshInstance3D = MeshInstance3D.new()
			instance.mesh = mesh
			instance.material_override = material
			instance.rotation.x = PI * 0.5
			instance.position.y = 0.09
			_visual.add_child(instance)
		"paper":
			var folder: Node3D = Props.make_folder_stack(2)
			folder.position.y = 0.02
			_visual.add_child(folder)
		"key":
			Props.box_piece(
				_visual,
				Vector3(0.02, 0.012, 0.11),
				Vector3(0.0, 0.09, 0.0),
				material,
				Vector3.ZERO,
				false,
				"KeyShaft"
			)
			Props.box_piece(
				_visual,
				Vector3(0.05, 0.012, 0.03),
				Vector3(0.0, 0.09, 0.05),
				material,
				Vector3.ZERO,
				false,
				"KeyBow"
			)
		_:
			Props.box_piece(
				_visual,
				Vector3(0.14, 0.08, 0.09),
				Vector3(0.0, 0.06, 0.0),
				material,
				Vector3.ZERO,
				false,
				"ItemBox"
			)
	var glow: OmniLight3D = OmniLight3D.new()
	glow.light_color = Color(0.65, 0.8, 0.7, 1.0)
	glow.light_energy = 0.28
	glow.omni_range = 1.3
	glow.shadow_enabled = false
	_visual.add_child(glow)
	glow.position.y = 0.22


func get_prompt(_player: Node3D) -> String:
	var item: Dictionary = ItemDatabase.get_item(item_id)
	return "Pick up %s" % str(item.get("display_name", item_id.capitalize()))


func _on_interact(_player: Node3D) -> void:
	InventorySystem.add_item(item_id, amount)
	EventBus.toast_requested.emit("Acquired: %s" % ItemDatabase.display_name(item_id))
	AudioDirector.play_3d("pickup", global_position, -8.0, 1.0, 12.0)
	mark_persisted()
	queue_free()


func _process(delta: float) -> void:
	if not spin or _visual == null:
		return
	_time += delta
	_visual.rotation.y = _time * 0.7
	_visual.position.y = sin(_time * 1.6) * 0.015
