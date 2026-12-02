class_name CowboyData
extends RefCounted

var display_name: String = "" ##Имя
var team: int = 0 ##Сторона
var hex: Vector2i = Vector2i.ZERO ##Гекс

var max_luck: int = 6 ##Максимальная Удача
var luck: int = 6 ##Текущая Удача
var wounds: int = 0 ##Раны

var ammo: int = 6 ##Максимальная удача

##Очки Движения и Действия
var movement_points: int = 0
var action_points: int = 0

## Ошеломление
# Означает: эффект должен сработать
# в начале следующего хода этого персонажа.
var stunned: bool = false

##Создание нового ковбоя
func _init(
	p_name: String = "",
	p_team: int = 0,
	p_hex: Vector2i = Vector2i.ZERO
) -> void:
	display_name = p_name
	team = p_team
	hex = p_hex

##Проверка на то, жив ли ковбой
func is_alive() -> bool:
	return wounds < 3
