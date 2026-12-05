extends Node

var score: int = 0
signal score_changed(new_score: int)

func add_score(amount: int) -> void:
	score += amount
	print("Total Score: ", score)
	score_changed.emit(score)

