
extends Area3D

func _on_body_entered(body: Node3D) -> void:
	if body is BlobBody:
		body.set_on_magma(true)
		body.begin_magma_contact(global_basis.y.normalized())


func _on_body_exited(body: Node3D) -> void:
	if body is BlobBody:
		body.set_on_magma(false)
		body.end_magma_contact()
