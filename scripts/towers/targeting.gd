class_name Targeting


enum Mode{FIRST, LAST, STRONGEST, WEAKEST, CLOSEST}

const MODE_NAMES: Dictionary = {
	Mode.FIRST: "Первый", 
	Mode.LAST: "Последний", 
	Mode.STRONGEST: "Сильный", 
	Mode.WEAKEST: "Слабый", 
	Mode.CLOSEST: "Ближний", 
}


static func next_mode(mode: Mode) -> Mode:
	return ((mode + 1) % Mode.size()) as Mode






static func pick(enemies: Array[Enemy], origin: Vector2, attack_range: float, mode: Mode, 
		hits_ground: bool = true, hits_air: bool = true) -> Enemy:
	var best: Enemy = null
	var best_score: float = - INF
	var best_lead: float = - INF
	var range_sq: float = attack_range * attack_range
	for enemy in enemies:
		if not enemy.is_targetable_by(hits_ground, hits_air):
			continue
		var dist_sq: float = origin.distance_squared_to(enemy.global_position)
		if dist_sq > range_sq:
			continue
		var score: float
		match mode:
			Mode.FIRST:
				score = - enemy.remaining_distance()
			Mode.LAST:
				score = enemy.remaining_distance()
			Mode.STRONGEST:
				score = enemy.hp
			Mode.WEAKEST:
				score = - enemy.hp
			Mode.CLOSEST:
				score = - dist_sq
		var lead: float = - enemy.remaining_distance()
		if score > best_score or (is_equal_approx(score, best_score) and lead > best_lead):
			best = enemy
			best_score = score
			best_lead = lead
	return best
