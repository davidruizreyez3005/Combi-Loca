class_name StyleMeter
extends RefCounted
## The combo. Every trick adds pesos to a pot, multiplied by the number of tricks in a row.
## The pot becomes a tip when the combo ends in peace. A crash loses it.

signal scored(kind: String, points: int)
signal banked(points: int, tricks: int)
signal lost(points: int)

var rules := {}
var chain := 0
var pot := 0
## Seconds left to do the next trick.
var left := 0.0


func _init(style: Dictionary) -> void:
	rules = style


func multiplier() -> int:
	return clampi(chain, 1, int(rules.most))


## "grows" is false for tricks that go on, like a long drift.
func add(kind: String, points: float, grows := true) -> void:
	if grows or chain == 0:
		chain += 1
	left = float(rules.combo_time)
	var earned := roundi(points * multiplier())
	pot += earned
	scored.emit(kind, earned)


## "holding" keeps the combo alive, for example during a drift.
func tick(delta: float, holding: bool) -> void:
	if chain == 0 or holding:
		return
	left -= delta
	if left <= 0.0:
		bank()


func bank() -> void:
	var points := pot
	var tricks := chain
	clear()
	if points > 0:
		banked.emit(points, tricks)


func crash() -> void:
	var points := pot
	var had := chain
	clear()
	if had > 0:
		lost.emit(points)


func clear() -> void:
	chain = 0
	pot = 0
	left = 0.0
