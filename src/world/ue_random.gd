class_name UERandom
extends RefCounted
## Nachbau von Unreals FRandomStream: gleiche Saat ergibt die gleiche Stadt wie in der UE-Fassung.

var _seed: int

func _init(seed_value: int) -> void:
	_seed = seed_value & 0xFFFFFFFF

## Zahl in [0, 1).
func frand() -> float:
	_seed = (_seed * 196314165 + 907633515) & 0xFFFFFFFF
	return float(_seed >> 9) / 8388608.0

## Zahl in [a, b).
func frand_range(a: float, b: float) -> float:
	return a + (b - a) * frand()

## Ganzzahl in [a, b].
func rand_range(a: int, b: int) -> int:
	var span := b - a + 1
	return a + (int(frand() * span) if span > 0 else 0)
