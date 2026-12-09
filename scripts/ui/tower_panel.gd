class_name TowerPanel
extends PanelContainer




signal upgrade_requested
signal targeting_requested
signal sell_requested
## Лучемёт: кнопку «Зарядка» зажали (true) или отпустили (false).
signal charge_held(on: bool)

const ICON_DPS: Texture2D = preload("res://assets/ui/icon_dps.png")
const ICON_RANGE: Texture2D = preload("res://assets/ui/icon_range.png")
const ICON_RATE: Texture2D = preload("res://assets/ui/icon_rate.png")
const ICON_SPLASH: Texture2D = preload("res://assets/ui/icon_splash.png")
const ICON_SLOW: Texture2D = preload("res://assets/ui/icon_slow.png")
const ICON_AIR: Texture2D = preload("res://assets/ui/icon_air.png")
const ICON_GROUND: Texture2D = preload("res://assets/ui/icon_ground.png")
const ICON_COIN: Texture2D = preload("res://assets/ui/icon_coin.png")


const NEXT_COLUMN_WIDTH: float = 34.0
const PIP_SIZE: = Vector2(6, 3)

@onready var _portrait: TextureRect = %Portrait
@onready var _name_label: Label = %NameLabel
@onready var _type_label: Label = %TypeLabel
@onready var _pips: HBoxContainer = %LevelPips
@onready var _rows: VBoxContainer = %StatRows
@onready var _cost_icon: TextureRect = %CostIcon
@onready var _cost_name: Label = %CostName
@onready var _cost_value: Label = %CostValue
@onready var _upgrade_button: Button = %UpgradeButton
@onready var _targeting_button: Button = %TargetingButton
@onready var _sell_button: Button = %SellButton

var _charge_button: Button


func _ready() -> void :
	_upgrade_button.pressed.connect(upgrade_requested.emit)
	_targeting_button.pressed.connect(targeting_requested.emit)
	_sell_button.pressed.connect(sell_requested.emit)
	_charge_button = Button.new()
	_charge_button.text = "Зарядка [C]"
	_charge_button.focus_mode = Control.FOCUS_NONE
	_charge_button.tooltip_text = "Держите, чтобы заряжать Лучемёт вдвое быстрее (или зажмите C)"
	_charge_button.visible = false
	_charge_button.button_down.connect( func() -> void : charge_held.emit(true))
	_charge_button.button_up.connect( func() -> void : charge_held.emit(false))
	var holder: Node = _upgrade_button.get_parent()
	holder.add_child(_charge_button)
	holder.move_child(_charge_button, _upgrade_button.get_index() + 1)
	visibility_changed.connect( func() -> void :
		if not visible: charge_held.emit(false))


func show_tower(tower: Tower, can_afford_upgrade: bool, sell_ratio: float) -> void :
	var data: TowerData = tower.data
	var s: TowerLevel = tower.stats()
	var next: TowerLevel = data.levels[tower.level + 1] if tower.can_upgrade() else null

	_cost_value.get_parent().visible = true
	_portrait.texture = data.icon
	_name_label.text = data.display_name
	_type_label.text = "%s · ур. %d/%d" % [TowerData.CATEGORY_NAMES[data.category()], tower.level + 1, data.max_level() + 1]
	_rebuild_pips(tower.level, data.max_level())

	_clear_rows()

	var boost: float = (1.0 + tower.range_bonus) * tower.weather_factor()
	match data.attack_kind:
		TowerData.AttackKind.TRAP:
			_add_row(ICON_DPS, "Урон", _fmt(s.damage), _fmt(next.damage) if next else "")
			_add_row(ICON_RATE, "Перезарядка", "%.1fс" % s.cooldown, ("%.1fс" % next.cooldown) if next else "")
			_add_row(ICON_SPLASH, "Радиус", str(roundi(s.splash_radius)), str(roundi(next.splash_radius)) if next else "")
			_add_row(ICON_SLOW, "Обездвиж.", "%.1fс" % s.slow_duration, ("%.1fс" % next.slow_duration) if next else "")
		TowerData.AttackKind.INCOME:
			_add_row(ICON_COIN, "Доход/волна", "$%d" % s.income, ("$%d" % next.income) if next else "")
			var spent: int = data.total_cost(tower.level)
			_add_row(ICON_RATE, "Окупится", "%d волн" % ceili(float(spent) / maxi(s.income, 1)), "")
		TowerData.AttackKind.AURA:
			_add_row(ICON_RATE, "Ускорение", "+" + _pct(s.haste), ("+" + _pct(next.haste)) if next else "")
			_add_row(ICON_RANGE, "Радиус", str(roundi(tower.attack_range())), str(roundi(next.attack_range * boost)) if next else "")
		TowerData.AttackKind.PUDDLE:
			_add_row(ICON_RATE, "Перезарядка", "%.1fс" % s.cooldown, ("%.1fс" % next.cooldown) if next else "")
			_add_row(ICON_RANGE, "Дальность", str(roundi(tower.attack_range())), str(roundi(next.attack_range * boost)) if next else "")
			_add_row(ICON_SPLASH, "Лужа", str(roundi(s.splash_radius)), str(roundi(next.splash_radius)) if next else "")
			_add_row(ICON_SLOW, "Замедление", _pct(s.slow_factor), _pct(next.slow_factor) if next else "")
			_add_row(ICON_DPS, "Огонь", "%s/с" % _fmt(s.burn_dps), ("%s/с" % _fmt(next.burn_dps)) if next else "")
		TowerData.AttackKind.PULL:
			_add_row(ICON_RATE, "Перезарядка", "%.1fс" % s.cooldown, ("%.1fс" % next.cooldown) if next else "")
			_add_row(ICON_RANGE, "Радиус", str(roundi(tower.attack_range())), str(roundi(next.attack_range * boost)) if next else "")
			_add_row(ICON_SLOW, "Стягивание", str(roundi(s.pull)), str(roundi(next.pull)) if next else "")
		TowerData.AttackKind.BEAM:
			_add_row(ICON_DPS, "DPS", "%.1f" % s.dps(), ("%.1f" % next.dps()) if next else "")
			_add_row(ICON_RANGE, "Дальность", str(roundi(tower.attack_range())), str(roundi(next.attack_range * boost)) if next else "")
			_add_row(ICON_SPLASH, "Лампа", str(roundi(s.splash_radius)), str(roundi(next.splash_radius)) if next else "")
			var fire_next: float = next.beam_fire_time if next != null and next.beam_fire_time > 0.0 else -1.0
			var reload_next: float = next.beam_reload_time if next != null and next.beam_reload_time > 0.0 else -1.0
			_add_row(ICON_RATE, "Энергия", _secs(tower.beam_fire_time()), _secs(fire_next) if fire_next > 0.0 else "")
			_add_row(ICON_RATE, "Перезарядка", _secs(tower.beam_reload_time()), _secs(reload_next) if reload_next > 0.0 else "")
		TowerData.AttackKind.PULSE:
			_add_row(ICON_DPS, "DPS", "%.1f" % s.dps(), ("%.1f" % next.dps()) if next else "")
			_add_row(ICON_RANGE, "Радиус", str(roundi(tower.attack_range())), str(roundi(next.attack_range * boost)) if next else "")
			_add_row(ICON_SLOW, "Замедление", _pct(s.slow_factor), _pct(next.slow_factor) if next else "")
		_:
			_add_row(ICON_DPS, "DPS", "%.1f" % s.dps(), ("%.1f" % next.dps()) if next else "")
			_add_row(ICON_RANGE, "Дальность", str(roundi(tower.attack_range())), str(roundi(next.attack_range * boost)) if next else "")
			if s.splash_radius > 0.0:
				var splash_title: String = "Пламя" if s.burn_dps > 0.0 else "Взрыв"
				_add_row(ICON_SPLASH, splash_title, str(roundi(s.splash_radius)), str(roundi(next.splash_radius)) if next else "")
			if s.rear_splash_radius > 0.0:
				_add_row(ICON_SPLASH, "Салют", str(roundi(s.rear_splash_radius)), str(roundi(next.rear_splash_radius)) if next else "")
			if s.fire_puddle_dps > 0.0 or (next != null and next.fire_puddle_dps > 0.0):
				_add_row(ICON_DPS, "Огонь", "%s/с" % _fmt(s.fire_puddle_dps), ("%s/с" % _fmt(next.fire_puddle_dps)) if next else "")
			if s.slow_factor > 0.0:
				_add_row(ICON_SLOW, "Липкость", _pct(s.slow_factor), _pct(next.slow_factor) if next else "")
			if s.slow_radius > 0.0 or (next != null and next.slow_radius > 0.0):
				_add_row(ICON_SPLASH, "Радиус лип.", str(roundi(s.slow_radius)), str(roundi(next.slow_radius)) if next else "")
			if s.burn_dps > 0.0:
				_add_row(ICON_DPS, "Горение", "%s/с" % _fmt(s.burn_dps), ("%s/с" % _fmt(next.burn_dps)) if next else "")
			if s.units > 0:
				_add_row(ICON_AIR, "Чайки", str(s.units), str(next.units) if next else "")
			if s.chain_targets > 0:
				_add_row(ICON_SPLASH, "Цепь", "+%d" % s.chain_targets, ("+%d" % next.chain_targets) if next else "")
			if s.boss_mult > 1.0:
				_add_row(ICON_DPS, "По боссам", "×%s" % _fmt(s.boss_mult), ("×%s" % _fmt(next.boss_mult)) if next else "")
			if s.knockback > 0.0:
				_add_row(ICON_SLOW, "Отброс", str(roundi(s.knockback)), str(roundi(next.knockback)) if next else "")
			if s.ground_time > 0.0:
				_add_row(ICON_GROUND, "Сбивает", "%.1fс" % s.ground_time, ("%.1fс" % next.ground_time) if next else "")
			if s.stun > 0.0:
				_add_row(ICON_SLOW, "Остановка", "%.1fс" % s.stun, ("%.1fс" % next.stun) if next else "")
			if s.bolts > 0:
				_add_row(ICON_SPLASH, "Молний", str(s.bolts + 1), str(next.bolts + 1) if next else "")
	if tower.range_bonus > 0.0:
		_add_row(ICON_RANGE, "Уступ", "+%d%%" % roundi(tower.range_bonus * 100.0), "")
	if tower.haste > 0.0 and not data.is_passive():
		_add_row(ICON_RATE, "Боцман", "+" + _pct(tower.haste), "")
	if tower.weather_factor() < 1.0 and not data.is_income() and not data.is_trap():
		_add_row(ICON_RANGE, "Туман", "-%d%%" % roundi((1.0 - tower.weather_factor()) * 100.0), "")
	_add_targets_row(data, tower.level)

	if next != null:
		_cost_icon.texture = ICON_COIN
		_cost_name.text = "Цена улучшения"
		_cost_value.text = "$%d" % next.cost
		_cost_value.add_theme_color_override("font_color", Palette.GOLD if can_afford_upgrade else Palette.ORANGE)
		_upgrade_button.text = "Улучшить" if can_afford_upgrade else "Не хватает денег"
		_upgrade_button.disabled = not can_afford_upgrade
	else:
		_cost_icon.texture = null
		_cost_name.text = "Максимальный уровень"
		_cost_value.text = "✓"
		_cost_value.add_theme_color_override("font_color", Palette.GREEN_4)
		_upgrade_button.text = "Улучшено полностью"
		_upgrade_button.disabled = true

	_targeting_button.visible = tower.has_targeting()
	_charge_button.visible = data.is_beam()
	_charge_button.disabled = false
	_targeting_button.text = Targeting.MODE_NAMES[tower.targeting_mode]
	_sell_button.text = "+$%d" % tower.sell_value(sell_ratio)
	_sell_button.tooltip_text = "Продать за полную цену: башня поставлена до этой волны и не улучшалась"\
	if tower.refundable else "Продать за %d%% вложенного" % roundi(sell_ratio * 100.0)
	_targeting_button.disabled = false
	_sell_button.disabled = false




func show_foreign(owner_name: String, owner_color: Color, income: bool) -> void :
	_cost_value.get_parent().visible = false
	if income:
		_clear_rows()
	_type_label.text = "Башня: %s" % owner_name
	_type_label.add_theme_color_override("font_color", owner_color)
	_upgrade_button.disabled = true
	_upgrade_button.text = "Чужая башня"
	_targeting_button.disabled = true
	_charge_button.disabled = true
	_sell_button.text = "Продать"
	_sell_button.disabled = true


func clear_owner_style() -> void :
	_type_label.remove_theme_color_override("font_color")


func _rebuild_pips(level: int, max_level: int) -> void :
	for child in _pips.get_children():
		_pips.remove_child(child)
		child.queue_free()
	for i in range(max_level + 1):
		var pip: = ColorRect.new()
		pip.custom_minimum_size = PIP_SIZE
		pip.color = Palette.GOLD if i <= level else Palette.SLATE_1
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pips.add_child(pip)


func _clear_rows() -> void :
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()



func _add_row(icon: Texture2D, title: String, value: String, next_value: String) -> void :
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.add_child(_icon(icon))
	var title_label: = _label(title, Palette.SLATE_5)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_label)
	row.add_child(_label(value, Palette.WHITE))
	var changes: bool = not next_value.is_empty() and next_value != value
	var next_label: = _label("→%s" % next_value if changes else "", Palette.GREEN_4)
	next_label.custom_minimum_size.x = NEXT_COLUMN_WIDTH
	next_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(next_label)
	_rows.add_child(row)



func _add_targets_row(data: TowerData, level: int = 0) -> void :
	if data.is_passive():
		return
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var air: bool = data.hits_air_at(level)
	var ground: bool = data.hits_ground_at(level)
	if ground:
		row.add_child(_icon(ICON_GROUND))
	if air:
		row.add_child(_icon(ICON_AIR))
	var text: String = "Земля и воздух" if ground and air else ("Только воздух" if air else "Только земля")
	if not air and data.air_from_level > level:
		text += " (воздух с ур. %d)" % (data.air_from_level + 1)
	if not ground and data.ground_from_level > level:
		text += " (земля с ур. %d)" % (data.ground_from_level + 1)
	var label: = _label(text, Palette.SLATE_5)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	_rows.add_child(row)


static func _icon(texture: Texture2D) -> TextureRect:
	var rect: = TextureRect.new()
	rect.texture = texture
	rect.custom_minimum_size = Vector2(12, 12)
	rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func _label(text: String, color: Color) -> Label:
	var label: = Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func _secs(value: float) -> String:
	return ("%sс" % _fmt(value)).replace(".", ",")


static func _fmt(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value


static func _pct(value: float) -> String:
	return "%d%%" % roundi(value * 100.0)
