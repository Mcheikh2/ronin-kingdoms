extends SceneTree
## Review probe (2026-12-25 review, see VERIFICATION.md): hand-made saves with a valid checksum. One value
## of one section of a day-400 save is changed at a time; a save the loader accepts must then play 30 days
## without an engine or script error (SECURITY.md: "a hand-made save that passes every check is a valid
## game state").
##   godot --headless --path . -s res://tests/review/save_fuzz.gd -- --n=400 --seed=1

class Errs:
	extends Logger
	var count := 0
	var last := ""
	func _log_error(_f: String, file: String, line: int, code: String, rationale: String, _n: bool, _t: int, _b: Array[ScriptBacktrace]) -> void:
		count += 1
		last = "%s (%s:%d)" % [rationale if rationale != "" else code, file.get_file(), line]
	func _log_message(_m: String, _e: bool) -> void:
		pass

var errs := Errs.new()

func _reencode(snap: RoninSnapshot, change: Dictionary) -> PackedByteArray:
	var w := RoninSnapshotWriter.new()
	for n in snap.names():
		if change.has(n):
			var c: Array = change[n]
			w._section(StringName(n), int(c[0]), int(c[1]), c[2])
		else:
			w._section(StringName(n), snap.type_of(StringName(n)), snap.count_of(StringName(n)), snap.raw(StringName(n)))
	return w.finish(snap.schema, snap.tick)

func _initialize() -> void:
	OS.add_logger(errs)
	var n_iter := 400
	var rseed := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n_iter = int(a.substr(4))
		elif a.begins_with("--seed="):
			rseed = int(a.substr(7))
	var sim := KSim.new()
	sim.new_game(7)
	var ap0 := KAutoplay.new()
	for d in 400:
		ap0.step(sim)
		sim.step_day()
	var bytes := KSaveIO.to_bytes(sim)
	var snap := RoninSnapshot.from_bytes(bytes)
	var names: PackedStringArray = []
	for nm in snap.names():
		var ty := snap.type_of(StringName(nm))
		if ty in [RoninSnapshot.T_I32, RoninSnapshot.T_F32, RoninSnapshot.T_BYTES, RoninSnapshot.T_INT, RoninSnapshot.T_FLOAT, RoninSnapshot.T_F64] \
				and not nm in ["pol_dicts", "tr_dicts", "events"]:
			names.append(nm)
	var rng := RandomNumberGenerator.new()
	rng.seed = rseed
	var accepted := 0
	var refused := 0
	var broken: Dictionary = {}
	var specials_i := [-1, 0, 1, 2, 5, 99, 255, 100000, -100000, 2147483647, -2147483648]
	var specials_f := [-1.0, 0.0, 1e9, -1e9, NAN, INF, -INF, 1e-30]
	for it in n_iter:
		var nm: String = names[rng.randi_range(0, names.size() - 1)]
		var ty := snap.type_of(StringName(nm))
		var cnt := snap.count_of(StringName(nm))
		var raw := snap.raw(StringName(nm))
		var what := ""
		match ty:
			RoninSnapshot.T_I32:
				var arr := raw.to_int32_array()
				if arr.is_empty():
					continue
				var i := rng.randi_range(0, arr.size() - 1)
				var v: int = specials_i[rng.randi_range(0, specials_i.size() - 1)]
				arr[i] = v
				raw = arr.to_byte_array()
				what = "%s[%d] = %d" % [nm, i, v]
			RoninSnapshot.T_F32:
				var arr := raw.to_float32_array()
				if arr.is_empty():
					continue
				var i := rng.randi_range(0, arr.size() - 1)
				var v: float = specials_f[rng.randi_range(0, specials_f.size() - 1)]
				arr[i] = v
				raw = arr.to_byte_array()
				what = "%s[%d] = %s" % [nm, i, str(v)]
			RoninSnapshot.T_F64:
				var arr := raw.to_float64_array()
				var i := rng.randi_range(0, arr.size() - 1)
				var v: float = specials_f[rng.randi_range(0, specials_f.size() - 1)]
				arr[i] = v
				raw = arr.to_byte_array()
				what = "%s[%d] = %s" % [nm, i, str(v)]
			RoninSnapshot.T_BYTES:
				if raw.is_empty():
					continue
				var i := rng.randi_range(0, raw.size() - 1)
				var v: int = [0, 1, 2, 3, 4, 5, 9, 200, 255][rng.randi_range(0, 8)]
				raw = raw.duplicate()
				raw[i] = v
				what = "%s[%d] = %d" % [nm, i, v]
			RoninSnapshot.T_INT:
				var v: int = specials_i[rng.randi_range(0, specials_i.size() - 1)]
				raw = PackedByteArray()
				raw.resize(8)
				raw.encode_s64(0, v)
				what = "%s = %d" % [nm, v]
			RoninSnapshot.T_FLOAT:
				var v: float = specials_f[rng.randi_range(0, specials_f.size() - 1)]
				raw = PackedByteArray()
				raw.resize(8)
				raw.encode_double(0, v)
				what = "%s = %s" % [nm, str(v)]
		var mutated := _reencode(snap, {nm: [ty, cnt, raw]})
		var e0 := errs.count
		var res := KSaveIO.from_bytes(mutated)
		if not res["ok"]:
			refused += 1
			if errs.count > e0:
				broken[what] = "refused, but loading printed an error: " + errs.last
			continue
		accepted += 1
		var back: KSim = res["sim"]
		var ap := KAutoplay.new()
		for d in 30:
			ap.step(back)
			back.step_day()
			if errs.count > e0:
				break
		if errs.count > e0:
			broken[what] = errs.last
	print("fuzz: %d changes, %d refused, %d accepted; %d led to engine or script errors" % [n_iter, refused, accepted, broken.size()])
	for k: String in broken:
		print("  %s -> %s" % [k, broken[k]])
	quit(0)
