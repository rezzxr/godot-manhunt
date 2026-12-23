class_name NavBuilder
extends RefCounted

## Builds the navigation mesh from the level's walkable-cell grid instead of
## parsing all render geometry. That is faster, deterministic, and guarantees the
## AI only ever paths on floor the player can actually stand on.

const CELL_INSET: float = 0.12
const SURFACE_Y: float = 0.06


static func build_for_level(
	parent: Node3D, cell_centers: Array[Vector3], cell_size: float, agent_radius: float = 0.42
) -> NavigationRegion3D:
	if cell_centers.is_empty():
		GameLog.warn("Navigation build skipped: no walkable cells.")
		return null
	var half_extent: float = maxf(cell_size * 0.5 - CELL_INSET, 0.2)
	var vertices: PackedVector3Array = PackedVector3Array()
	for center: Vector3 in cell_centers:
		var y: float = center.y + SURFACE_Y
		var a: Vector3 = Vector3(center.x - half_extent, y, center.z - half_extent)
		var b: Vector3 = Vector3(center.x - half_extent, y, center.z + half_extent)
		var c: Vector3 = Vector3(center.x + half_extent, y, center.z + half_extent)
		var d: Vector3 = Vector3(center.x + half_extent, y, center.z - half_extent)
		vertices.append(a)
		vertices.append(b)
		vertices.append(c)
		vertices.append(a)
		vertices.append(c)
		vertices.append(d)

	var source: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	source.add_faces(vertices, Transform3D.IDENTITY)

	var nav_mesh: NavigationMesh = NavigationMesh.new()
	nav_mesh.cell_size = 0.2
	nav_mesh.cell_height = 0.2
	nav_mesh.agent_radius = agent_radius
	nav_mesh.agent_height = 1.8
	nav_mesh.agent_max_climb = 0.3
	nav_mesh.agent_max_slope = 46.0
	nav_mesh.region_min_size = 2.0
	nav_mesh.edge_max_error = 1.0
	nav_mesh.sample_partition_type = NavigationMesh.SAMPLE_PARTITION_MONOTONE

	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source)
	if nav_mesh.get_polygon_count() == 0:
		GameLog.warn("Navigation bake produced no polygons; AI will use fallback steering.")

	var region: NavigationRegion3D = NavigationRegion3D.new()
	region.name = "NavigationRegion"
	region.navigation_mesh = nav_mesh
	parent.add_child(region)
	var map: RID = region.get_world_3d().navigation_map
	NavigationServer3D.map_force_update(map)
	return region


static func get_polygon_count(region: NavigationRegion3D) -> int:
	if region == null or region.navigation_mesh == null:
		return 0
	return region.navigation_mesh.get_polygon_count()
