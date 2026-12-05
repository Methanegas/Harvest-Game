extends Area3D

func _on_body_entered(body: Node3D) -> void:
	if body is BlobBody:
		body.set_on_ice(true)

func _on_body_exited(body: Node3D) -> void:
	if body is BlobBody:
		body.set_on_ice(false)
