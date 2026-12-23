extends Node

# Registry of active plasma-hittable entities (enemies, barrels, bricks, bosses)
# for quick spatial lookups without expensive full-tree scans.

var _targets: Array[Node3D] = []

func register_target(node: Node3D) -> void:
	if node and not _targets.has(node):
		_targets.append(node)

func unregister_target(node: Node3D) -> void:
	_targets.erase(node)

func get_targets() -> Array[Node3D]:
	# Prune freed nodes lazily
	for i in range(_targets.size() - 1, -1, -1):
		if not is_instance_valid(_targets[i]):
			_targets.remove_at(i)
	return _targets

func clear_all() -> void:
	_targets.clear()
