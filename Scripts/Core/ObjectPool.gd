class_name ObjectPool
extends Node
## Zero-runtime-GC generic object pool for Node3D instances (chunks, obstacles, pickups, VFX).

var _available: Array[Node3D] = []
var _active: Array[Node3D] = []
var _factory: Callable
var _parent: Node
var _max_size: int = 0
var _total_created: int = 0

func setup(parent: Node, factory: Callable, initial_count: int, max_size: int = 0) -> void:
	_parent = parent
	_factory = factory
	_max_size = max_size
	preallocate(initial_count)

func preallocate(count: int) -> void:
	for _i: int in range(count):
		if _max_size > 0 and _total_created >= _max_size:
			break
		var inst: Node3D = _create_instance()
		_available.append(inst)

func _create_instance() -> Node3D:
	var inst: Node3D = _factory.call() as Node3D
	inst.visible = false
	inst.process_mode = Node.PROCESS_MODE_DISABLED
	if _parent != null and inst.get_parent() == null:
		_parent.add_child(inst)
	_total_created += 1
	return inst

func acquire() -> Node3D:
	var inst: Node3D
	if _available.size() > 0:
		inst = _available.pop_back()
	elif _max_size == 0 or _total_created < _max_size:
		inst = _create_instance()
	else:
		# Recycle oldest active item when hard pool cap reached (prevents spikes/OOM)
		inst = _active.pop_front()
	inst.visible = true
	inst.process_mode = Node.PROCESS_MODE_INHERIT
	_active.append(inst)
	return inst

func release(inst: Node3D) -> void:
	var idx: int = _active.find(inst)
	if idx == -1:
		return
	_active.remove_at(idx)
	inst.visible = false
	inst.process_mode = Node.PROCESS_MODE_DISABLED
	inst.position = Vector3(0.0, -500.0, 0.0)
	_available.append(inst)

func release_all() -> void:
	while _active.size() > 0:
		var inst: Node3D = _active.pop_back()
		inst.visible = false
		inst.process_mode = Node.PROCESS_MODE_DISABLED
		inst.position = Vector3(0.0, -500.0, 0.0)
		_available.append(inst)

func get_active_count() -> int:
	return _active.size()

func get_available_count() -> int:
	return _available.size()

func get_total_count() -> int:
	return _total_created

func get_active_items() -> Array[Node3D]:
	return _active
