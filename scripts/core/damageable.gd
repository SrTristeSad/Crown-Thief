extends Node3D
class_name Damageable
## Mixin-ish HP component. Attach as a child of a Unit/Building, or extend.

signal damaged(amount: int, source: Node)
signal died

@export var max_hp: int = 100
var hp: int = 0
var dead: bool = false


func _ready() -> void:
	if hp <= 0:
		hp = max_hp


func apply_damage(amount: int, source: Node = null) -> void:
	if dead or amount <= 0:
		return
	hp -= amount
	damaged.emit(amount, source)
	if hp <= 0:
		hp = 0
		dead = true
		died.emit()


func heal(amount: int) -> void:
	if dead:
		return
	hp = min(max_hp, hp + amount)


func hp_ratio() -> float:
	if max_hp <= 0:
		return 0.0
	return float(hp) / float(max_hp)
