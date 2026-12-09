class_name AiEnemySpec
extends RefCounted






const DEFAULT_BUDGET: float = 60.0

const ARMOR_WEIGHT: float = 0.75
const BASE_SPEED: float = 24.0
const SPEED_POWER: float = 0.7
const FLYING_FACTOR: float = 1.3

const ABILITY_FACTOR: Dictionary = {"none": 1.0, "regen": 1.35, "dash": 1.2, "split": 1.6}
const ABILITY_NAMES: Dictionary = {
	"none": "нет", 
	"regen": "регенерация (3% HP в секунду)", 
	"dash": "рывок (раз в 4 с ускоряется в 2.2 раза)", 
	"split": "деление (после смерти — двое малышей по 35% HP)", 
}

const HP_RANGE: = Vector2(4, 400)
const SPEED_RANGE: = Vector2(8, 60)
const ARMOR_RANGE: = Vector2i(0, 60)
const NAME_MAX: int = 24
const DESCRIPTION_MAX: int = 120

const SIZES: Array[String] = ["small", "medium", "large"]
const BODIES: Array[String] = ["blob", "crab", "serpent", "beetle"]
const HEADS: Array[String] = ["eyes", "horns", "beak", "tendrils"]
const ARMOR_LOOKS: Array[String] = ["none", "plates", "shell", "spikes"]
const PALETTES: Array[String] = ["fog", "abyss", "frost", "ash"]
const ABILITIES: Array[String] = ["none", "regen", "dash", "split"]



static func schema() -> Dictionary:
	var enum_string: = func(values: Array) -> Dictionary: return {"type": "string", "enum": values}
	return {
		"type": "object", 
		"additionalProperties": false, 
		"required": ["ok", "message", "name", "description", "hp", "speed", "armor_percent", "flying", 
			"size", "body", "head", "armor_look", "palette", "ability"], 
		"properties": {
			"ok": {"type": "boolean"}, 
			"message": {"type": "string"}, 
			"name": {"type": "string"}, 
			"description": {"type": "string"}, 
			"hp": {"type": "integer"}, 
			"speed": {"type": "integer"}, 
			"armor_percent": {"type": "integer"}, 
			"flying": {"type": "boolean"}, 
			"size": enum_string.call(SIZES), 
			"body": enum_string.call(BODIES), 
			"head": enum_string.call(HEADS), 
			"armor_look": enum_string.call(ARMOR_LOOKS), 
			"palette": enum_string.call(PALETTES), 
			"ability": enum_string.call(ABILITIES), 
		}, 
	}


var prompt: String = ""
var display_name: String = "Безымянный"
var description: String = ""
var hp: float = 10.0
var speed: float = 24.0
var armor: float = 0.0
var flying: bool = false
var size: String = "medium"
var body: String = "blob"
var head: String = "eyes"
var armor_look: String = "none"
var palette: String = "fog"
var ability: String = "none"

var source: String = "offline"

var adjustments: PackedStringArray = []



static func from_dict(data: Variant, source_name: String = "claude") -> Dictionary:
	if typeof(data) != TYPE_DICTIONARY:
		return {"error": "Ответ не похож на описание врага"}
	var d: Dictionary = data
	for key in schema().required:
		if not d.has(key):
			return {"error": "В ответе нет поля «%s»" % key}
	if not bool(d.ok):
		var reason: String = _clean_text(str(d.message), DESCRIPTION_MAX)
		return {"error": reason if not reason.is_empty() else "Такого врага сделать нельзя"}
	var spec: = AiEnemySpec.new()
	spec.source = source_name
	spec.display_name = _clean_text(str(d.name), NAME_MAX)
	if spec.display_name.is_empty():
		spec.display_name = "Безымянный"
	spec.description = _clean_text(str(d.description), DESCRIPTION_MAX)
	spec.hp = spec._clamped("HP", float(d.hp), HP_RANGE.x, HP_RANGE.y)
	spec.speed = spec._clamped("скорость", float(d.speed), SPEED_RANGE.x, SPEED_RANGE.y)
	spec.armor = spec._clamped("броня, %", float(d.armor_percent), ARMOR_RANGE.x, ARMOR_RANGE.y) / 100.0
	spec.flying = bool(d.flying)
	spec.size = spec._choice("size", d.size, SIZES)
	spec.body = spec._choice("body", d.body, BODIES)
	spec.head = spec._choice("head", d.head, HEADS)
	spec.armor_look = spec._choice("armor_look", d.armor_look, ARMOR_LOOKS)
	spec.palette = spec._choice("palette", d.palette, PALETTES)
	spec.ability = spec._choice("ability", d.ability, ABILITIES)
	return {"spec": spec}



static func _clean_text(text: String, max_length: int) -> String:
	var result: String = ""
	for i in range(text.length()):
		var ch: String = text[i]
		var code: int = ch.unicode_at(0)
		var letter: bool = (code >= 65 and code <= 90) or (code >= 97 and code <= 122)\
		or (code >= 1024 and code <= 1279)
		if letter or ch.is_valid_int() or " .,!?-—«»:;'()".contains(ch):
			result += ch
	return result.strip_edges().left(max_length).strip_edges()


func _clamped(title: String, value: float, low: float, high: float) -> float:
	var result: float = clampf(roundf(value), low, high)
	if not is_equal_approx(result, value):
		adjustments.append("%s: %s → %s (допустимо %d–%d)" % [title, str(value), str(result), int(low), int(high)])
	return result


func _choice(title: String, value: Variant, allowed: Array[String]) -> String:
	var text: String = str(value)
	if allowed.has(text):
		return text
	adjustments.append("%s: «%s» нет в списке → «%s»" % [title, text, allowed[0]])
	return allowed[0]





func cost() -> float:
	var effective_hp: float = hp / (1.0 - armor * ARMOR_WEIGHT)
	var value: float = effective_hp * pow(speed / BASE_SPEED, SPEED_POWER)
	if flying:
		value *= FLYING_FACTOR
	return value * float(ABILITY_FACTOR.get(ability, 1.0))




func fit_to_budget(budget: float = DEFAULT_BUDGET) -> void :
	var before: float = cost()
	if before <= budget:
		return
	var old_hp: float = hp
	hp = maxf(floorf(hp * budget / before), HP_RANGE.x)
	while cost() > budget and hp > HP_RANGE.x:
		hp -= 1.0
	var old_speed: float = speed
	while cost() > budget and speed > SPEED_RANGE.x:
		speed -= 1.0
	adjustments.append("Бюджет %d: стоимость %.0f → %.0f (HP %d → %d%s)" % [int(budget), before, cost(), int(old_hp), int(hp), 
		", скорость %d → %d" % [int(old_speed), int(speed)] if speed != old_speed else ""])


func reward() -> int:
	return maxi(1, roundi(cost() / 4.0))


func base_damage() -> int:
	return maxi(1, roundi(cost() / 9.0))




const RADIUS: Dictionary = {"small": 4.0, "medium": 6.0, "large": 8.0}
const ANIM_FPS: Dictionary = {"small": 9.0, "medium": 7.0, "large": 5.0}


func to_enemy_data() -> EnemyData:
	var data: = EnemyData.new()
	data.id = StringName("ai_" + str(abs(hash(display_name + prompt)) % 100000))
	data.display_name = display_name
	data.description = description
	data.max_hp = hp
	data.speed = speed
	data.armor = armor
	data.flying = flying
	data.reward = reward()
	data.base_damage = base_damage()
	data.radius = RADIUS[size]
	data.frame_count = AiEnemyArt.FRAMES
	data.anim_fps = ANIM_FPS[size]
	data.texture = AiEnemyArt.build(self)
	data.color = AiEnemyArt.palette_colors(palette)[2]
	data.ability = StringName(ability)
	data.death_sound = &"brute_death" if size == "large" else &"enemy_death"
	if ability == "split":
		var child: = data.duplicate() as EnemyData
		child.id = StringName(String(data.id) + "_child")
		child.display_name = display_name + " (малыш)"
		child.max_hp = maxf(roundf(hp * 0.35), 2.0)
		child.radius = maxf(data.radius - 2.0, 3.0)
		child.reward = maxi(1, data.reward / 4)
		child.base_damage = maxi(1, data.base_damage / 3)
		child.ability = &"none"
		data.split_child = child
	return data


func stats_text() -> String:
	return "HP %d · скорость %d · броня %d%%%s\nСпособность: %s\nСтоимость %.0f очков · награда $%d · урон маяку %d" % [
		int(hp), int(speed), roundi(armor * 100.0), " · летает" if flying else "", 
		ABILITY_NAMES.get(ability, ability), cost(), reward(), base_damage()]





static func _short_name(text: String) -> String:
	var result: String = ""
	for word in text.strip_edges().replace(",", " ").split(" ", false):
		if (result + " " + word).strip_edges().length() > NAME_MAX:
			break
		result = (result + " " + word).strip_edges()
	return result.left(1).to_upper() + result.substr(1)



static func offline_from_prompt(text: String) -> AiEnemySpec:
	var p: String = text.to_lower()
	var has: = func(words: Array) -> bool: return words.any( func(w: String) -> bool: return p.contains(w))
	var data: = {
		"ok": true, "message": "", "name": _short_name(text), "description": "Создан без ИИ по ключевым словам.", 
		"hp": 30, "speed": 24, "armor_percent": 0, "flying": false, "size": "medium", "body": "blob", "head": "eyes", 
		"armor_look": "none", "palette": "fog", "ability": "none", 
	}
	if has.call(["быстр", "шустр", "fast", "quick"]):
		data.speed = 44
		data.hp = 18
	if has.call(["медлен", "неповорот", "slow"]):
		data.speed = 12
		data.hp = 60
	if has.call(["брон", "панцир", "armor", "armour"]):
		data.armor_percent = 35
		data.armor_look = "plates"
	if has.call(["огромн", "гигант", "большой", "huge", "giant"]):
		data.size = "large"
		data.hp = int(data.hp) * 2
	if has.call(["мелк", "крошеч", "маленьк", "tiny", "small"]):
		data.size = "small"
		data.hp = int(data.hp) / 2
	if has.call(["лет", "крыл", "fly", "wing"]):
		data.flying = true
	for pair: Array in [[["краб", "crab"], "crab"], [["змей", "змея", "угор", "serpent", "snake", "eel"], "serpent"], 
			[["жук", "beetle", "bug"], "beetle"]]:
		if has.call(pair[0]):
			data.body = pair[1]
	for pair: Array in [[["рог", "horn"], "horns"], [["клюв", "beak"], "beak"], [["щупал", "tentacle"], "tendrils"]]:
		if has.call(pair[0]):
			data.head = pair[1]
	if has.call(["панцир", "shell", "раковин"]):
		data.armor_look = "shell"
	if has.call(["шип", "игл", "spike"]):
		data.armor_look = "spikes"
	for pair: Array in [[["глубин", "морск", "abyss", "sea"], "abyss"], [["лед", "лёд", "ледян", "снеж", "frost", "ice"], "frost"], 
			[["пепел", "камен", "ash", "stone"], "ash"]]:
		if has.call(pair[0]):
			data.palette = pair[1]
	for pair: Array in [[["регенер", "лечит", "восстанав", "regen", "heal"], "regen"], [["рывк", "рывок", "dash"], "dash"], 
			[["делит", "делени", "размнож", "split"], "split"]]:
		if has.call(pair[0]):
			data.ability = pair[1]
	var result: Dictionary = from_dict(data, "offline")
	var spec: AiEnemySpec = result.spec
	spec.prompt = text
	spec.fit_to_budget()
	return spec
