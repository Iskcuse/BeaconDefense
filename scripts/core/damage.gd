class_name Damage



enum Type{PHYSICAL, EXPLOSIVE, COLD, LIGHT, FIRE, SHOCK}



const ARMOR_EFFECTIVENESS: Dictionary = {
	Type.PHYSICAL: 1.0, 
	Type.EXPLOSIVE: 0.5, 
	Type.COLD: 1.0, 
	Type.LIGHT: 0.0, 
	Type.FIRE: 0.25, 

	Type.SHOCK: 0.5, 
}


const MAX_ARMOR: float = 0.9

const TYPE_NAMES: Dictionary = {
	Type.PHYSICAL: "Физический", 
	Type.EXPLOSIVE: "Взрывной", 
	Type.COLD: "Холод", 
	Type.LIGHT: "Свет", 
	Type.FIRE: "Огонь", 
	Type.SHOCK: "Молния", 
}



static func apply(amount: float, type: Type, armor: float) -> float:
	var effective_armor: float = clampf(armor, 0.0, MAX_ARMOR) * ARMOR_EFFECTIVENESS[type]
	return amount * (1.0 - effective_armor)
