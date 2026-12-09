class_name Economy
extends Node


signal money_changed(money: int)

var money: int = 0


func setup(starting_money: int) -> void :
	assert (starting_money >= 0)
	money = starting_money
	money_changed.emit(money)


func can_afford(cost: int) -> bool:
	return cost >= 0 and money >= cost



func try_spend(cost: int) -> bool:
	if not can_afford(cost):
		return false
	money -= cost
	money_changed.emit(money)
	return true



func set_money(value: int) -> void :
	if value == money:
		return
	money = maxi(value, 0)
	money_changed.emit(money)


func earn(amount: int) -> void :
	if amount <= 0:
		return
	money += amount
	money_changed.emit(money)
