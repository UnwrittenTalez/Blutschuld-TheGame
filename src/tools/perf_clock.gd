class_name PerfClock
extends Node
## Messhilfe fuer --bs-perf: misst die Skriptzeit jedes Physiktakts (alle _physics_process zusammen).
## Der Physikschritt des Servers selbst liegt nicht zwischen den beiden Messpunkten.

var worst_ms := 0.0
var ticks := 0
var _start := 0

func _ready() -> void:
	process_physics_priority = -1000
	var end := _End.new()
	end.clock = self
	end.process_physics_priority = 1000
	add_child(end)

func _physics_process(_delta: float) -> void:
	_start = Time.get_ticks_usec()

class _End:
	extends Node
	var clock: PerfClock

	func _physics_process(_delta: float) -> void:
		if clock._start > 0:
			clock.worst_ms = maxf(clock.worst_ms, (Time.get_ticks_usec() - clock._start) / 1000.0)
			clock.ticks += 1
