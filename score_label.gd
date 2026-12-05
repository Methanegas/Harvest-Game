extends Label

var _score := 0
var _health := 100.0
var _maximum_health := 100.0
var _blob: BlobBody
var _wizard: Node
var _wizard_health := 100.0
var _wizard_maximum_health := 100.0
var _show_wizard_health := false
var _wizard_was_defeated := false

func _ready() -> void:
	_score = ScoreCounter.score
	ScoreCounter.score_changed.connect(_on_score_changed)
	_refresh_text()

func _on_score_changed(new_score: int) -> void:
	_score = new_score
	_refresh_text()


func _on_health_changed(current_health: float, maximum_health: float) -> void:
	_health = current_health
	_maximum_health = maximum_health
	_refresh_text()


func _on_wizard_health_changed(current_health: float, maximum_health: float) -> void:
	_wizard_health = current_health
	_wizard_maximum_health = maximum_health
	_show_wizard_health = true
	_refresh_text()


func _on_wizard_defeated() -> void:
	_wizard_was_defeated = true
	_refresh_text()


func _refresh_text() -> void:
	text = "Score: %d\nHealth: %d / %d" % [roundi(_score), roundi(_health), roundi(_maximum_health)]
	if _wizard_was_defeated:
		text += "\nCheese Wizard defeated!"
	elif _show_wizard_health:
		text += "\nWizard: %d / %d" % [roundi(_wizard_health), roundi(_wizard_maximum_health)]


func _process(_delta: float) -> void:
	if _blob == null:
		_blob = get_tree().get_first_node_in_group("blob") as BlobBody
		if _blob != null:
			_blob.health_changed.connect(_on_health_changed)
			_on_health_changed(_blob.current_health, _blob.maximum_health)

	if _wizard == null:
		_wizard = get_tree().get_first_node_in_group("cheese_wizard")
		if _wizard != null:
			if _wizard.has_signal("health_changed"):
				_wizard.connect("health_changed", _on_wizard_health_changed)
				_on_wizard_health_changed(
					_wizard.get("current_health"),
					_wizard.get("maximum_health")
				)
			if _wizard.has_signal("wizard_defeated_signal"):
				_wizard.connect("wizard_defeated_signal", _on_wizard_defeated)
