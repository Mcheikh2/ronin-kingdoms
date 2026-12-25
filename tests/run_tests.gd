extends SceneTree
## Headless test runner for Ronin: Kingdoms.
##   godot --headless --path . -s res://tests/run_tests.gd [-- --only=<suite name part>]
## Runs every test_* method of the suites below. Each test gets this runner and reports with check()/eq().
## A test that hits an engine or script error fails even if its checks passed. The exit code is the
## number of failed tests (0 = all passed). Import the project once first (godot --headless --path . --import).

const SUITES: PackedStringArray = [
	"res://tests/test_terrain.gd",
	"res://tests/test_roads.gd",
	"res://tests/test_economy.gd",
	"res://tests/test_market.gd",
	"res://tests/test_population.gd",
	"res://tests/test_seasons.gd",
	"res://tests/test_politics.gd",
	"res://tests/test_save.gd",
	"res://tests/test_audio.gd",
	"res://tests/test_autoplay.gd",
	"res://tests/test_ui.gd",
]

var passed := 0
var failed := 0
var _case_failed := false
var _case_notes: PackedStringArray = []
var _only := ""
var _errors := ErrorLog.new()


## Counts engine and script errors printed while a test runs.
class ErrorLog:
	extends Logger
	var count := 0
	var last := ""
	var expect := 0  ## errors a test announced it will cause on purpose

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		count += 1
		last = "%s (%s:%d)" % [rationale if rationale != "" else code, file, line]

	func _log_message(_message: String, _error: bool) -> void:
		pass


## _initialize, not _init: the autoloads (Settings, Sfx, RoninCapture) exist from here on, so scripts that
## name them compile.
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	OS.add_logger(_errors)
	await process_frame
	var t0 := Time.get_ticks_msec()
	print("Ronin: Kingdoms tests - Godot %s" % Engine.get_version_info()["string"])
	for path in SUITES:
		if _only != "" and not path.contains(_only):
			continue
		if not ResourceLoader.exists(path):
			print("FAIL missing suite %s" % path)
			failed += 1
			continue
		var e_load := _errors.count
		var script: GDScript = load(path)
		if script == null or _errors.count > e_load:
			print("FAIL could not load %s: %s" % [path, _errors.last])
			failed += 1
			continue
		var suite: Object = script.new()
		print("\n[%s]" % path.get_file())
		var names: Array[String] = []
		for m in suite.get_method_list():
			var n: String = m["name"]
			if n.begins_with("test_") and not names.has(n):
				names.append(n)
		for n in names:
			_case_failed = false
			_case_notes = []
			_errors.expect = 0
			var e0 := _errors.count
			var t1 := Time.get_ticks_msec()
			var r: Variant = suite.call(n, self)
			if r is Object and (r as Object).get_class() == "GDScriptFunctionState":
				await (r as Object).completed
			var dt := Time.get_ticks_msec() - t1
			var errs := _errors.count - e0 - _errors.expect
			if errs > 0:
				_case_failed = true
				_case_notes.append("%d engine or script error(s), last: %s" % [errs, _errors.last])
			if _case_failed:
				failed += 1
				print("  FAIL %s (%d ms)" % [n, dt])
				for note in _case_notes:
					print("      - %s" % note)
			else:
				passed += 1
				print("  ok   %s (%d ms)" % [n, dt])
		if suite is Node:
			(suite as Node).free()
	print("\n%d passed, %d failed, 0 skipped in %.1f s" % [passed, failed, float(Time.get_ticks_msec() - t0) / 1000.0])
	quit(failed)


func check(cond: bool, what: String) -> void:
	if not cond:
		_case_failed = true
		_case_notes.append(what)


func eq(a: Variant, b: Variant, what: String) -> void:
	if not (a == b):
		_case_failed = true
		_case_notes.append("%s: got %s, expected %s" % [what, str(a), str(b)])


func near(a: float, b: float, tol: float, what: String) -> void:
	if absf(a - b) > tol:
		_case_failed = true
		_case_notes.append("%s: got %s, expected %s +/- %s" % [what, str(a), str(b), str(tol)])


## A test that provokes engine errors on purpose (for example loading a damaged file) announces them.
func expect_errors(n: int) -> void:
	_errors.expect += n


func note(text: String) -> void:
	print("      . %s" % text)
