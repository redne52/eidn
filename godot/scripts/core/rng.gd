# Edin — tohumlanabilir RNG (mulberry32). game/src/core/rng.js ile bit düzeyinde aynı dizi.
class_name EdinRng
extends RefCounted

const M := 0xFFFFFFFF
var s: int

func _init(seed: int = 0) -> void:
	if seed == 0: seed = int(Time.get_unix_time_from_system() * 1000.0)
	s = seed & M
	if s == 0: s = 1

static func _imul(a: int, b: int) -> int:
	return (a * b) & M  # int64 taşması düşük 32 biti bozmaz

func next() -> float:
	s = (s + 0x6d2b79f5) & M
	var t := s
	t = _imul(t ^ (t >> 15), t | 1)
	t = (t ^ ((t + _imul(t ^ (t >> 7), t | 61)) & M)) & M
	return float((t ^ (t >> 14)) & M) / 4294967296.0

func int_range(a: int, b: int) -> int: return a + int(floor(next() * (b - a + 1)))
func pick(arr: Array): return arr[int(floor(next() * arr.size()))]
func chance(p: float) -> bool: return next() < p
func range_f(a: float, b: float) -> float: return a + next() * (b - a)
