extends MeshInstance3D
## Rota el cubo de forma constante y suave.

@export var degrees_per_second := Vector3(20.0, 45.0, 0.0)

func _process(delta: float) -> void:
	rotate_object_local(Vector3.RIGHT, deg_to_rad(degrees_per_second.x) * delta)
	rotate_object_local(Vector3.UP, deg_to_rad(degrees_per_second.y) * delta)
	rotate_object_local(Vector3.FORWARD, deg_to_rad(degrees_per_second.z) * delta)
