class_name ChunkData
extends RefCounted
## Pooled curved river/lake chunk descriptor with 3-layer GPU-instanced rainforest walls.

var chunk_index: int = -1
var biome: int = GameConstants.BiomeType.TRIBUTARY
var z_start: float = 0.0
var z_end: float = -GameConstants.CHUNK_LENGTH
var z_center: float = -GameConstants.CHUNK_LENGTH * 0.5
var half_width: float = 13.8
var root: Node3D
var water_mesh: MeshInstance3D
var left_bank: MeshInstance3D
var right_bank: MeshInstance3D
var trunk_mm: MultiMeshInstance3D
var canopy_mm: MultiMeshInstance3D
var fern_mm: MultiMeshInstance3D
var boulder_mm: MultiMeshInstance3D
var bg_wall_mm: MultiMeshInstance3D
var palm_mm: MultiMeshInstance3D
var extra_props: Array[Node3D] = []
var placed_foliage_world_pts: PackedVector3Array = PackedVector3Array()
var attached_obstacles: Array[Node3D] = []
var attached_pickups: Array[Node3D] = []
var initialized: bool = false
