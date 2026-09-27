class_name Log
extends RefCounted
## Central print gate (Fas 52b).
## Every game print()/push_warning() in scripts/ and autoload/ goes through
## Log.p() / Log.w(). Under the `--perf` user arg ALL of them are silenced in
## code, so console I/O can never stall a frame during a perf measurement.
## Exception: PerfLogger's own ON / run active / DONE lines (and its CSV).

static var _quiet: int = -1


## True when this run is a perf measurement (`-- --perf`). Cached after first call.
static func quiet() -> bool:
	if _quiet < 0:
		_quiet = 1 if OS.get_cmdline_user_args().has("--perf") else 0
	return _quiet == 1


## Drop-in for print(): same concatenation, but nothing under --perf.
static func p(...args: Array) -> void:
	if quiet():
		return
	var s := ""
	for a in args:
		s += str(a)
	print(s)


## Drop-in for push_warning(): same concatenation, but nothing under --perf.
static func w(...args: Array) -> void:
	if quiet():
		return
	var s := ""
	for a in args:
		s += str(a)
	push_warning(s)