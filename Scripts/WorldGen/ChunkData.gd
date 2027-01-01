class_name ChunkData
extends RefCounted
## Lightweight pooled river/lake chunk descriptor (zero runtime heap churn).

var chunk_index: int = -1
var biome: int = GameConstants.BiomeType.TRIBUTARY
var z_center: float = 0.0
var half_width: float = 13.5
var root: Node3D
var water_mesh: MeshInstance3D
var left_bank: MeshInstance3D
var right_bank: MeshInstance3D
var tree_nodes: Array[Node3D] = []
var extra_props: Array[Node3D] = []
var attached_obstacles: Array[Node3D] = []
var attached_pickups: Array[Node3D] = []
var pending_jobs: int = 0
var initialized: bool = false
