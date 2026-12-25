extends RefCounted
## Saving and loading: a loaded game is the same game and goes on exactly as the original would have;
## damaged, truncated, empty, wrong-typed, out-of-range, newer and foreign files are refused with a clear
## sentence; writes go through a temporary file and keep the previous save as a backup.

const DIR := "user://tests/saves"


func _game(days: int, seed_v: int = 7) -> KSim:
	var sim := KSim.new()
	sim.new_game(seed_v)
	var ap := KAutoplay.new()
	for d in days:
		ap.step(sim)
		sim.step_day()
	return sim


## Rebuild a save, replacing sections: change maps a section name to [type, count, bytes].
func _reencode(bytes: PackedByteArray, change: Dictionary, schema: int = -1) -> PackedByteArray:
	var snap := RoninSnapshot.from_bytes(bytes)
	var w := RoninSnapshotWriter.new()
	for n in snap.names():
		if change.has(n):
			var c: Array = change[n]
			w._section(StringName(n), int(c[0]), int(c[1]), c[2])
		else:
			w._section(StringName(n), snap.type_of(StringName(n)), snap.count_of(StringName(n)), snap.raw(StringName(n)))
	return w.finish(snap.schema if schema < 0 else schema, snap.tick)


func _refused(t, bytes: PackedByteArray, words: String, what: String) -> void:
	var res := KSaveIO.from_bytes(bytes)
	t.check(not res["ok"], "%s was accepted" % what)
	t.check(res["sim"] == null, "%s returned a game" % what)
	t.check(String(res["error"]).to_lower().contains(words), "%s: message '%s' does not say '%s'" % [what, res["error"], words])


func test_round_trip_is_the_same_game(t) -> void:
	var sim := _game(150)
	var bytes := KSaveIO.to_bytes(sim)
	var res := KSaveIO.from_bytes(bytes)
	t.check(res["ok"], "a fresh save was refused: %s" % res["error"])
	if not res["ok"]:
		return
	var back: KSim = res["sim"]
	t.eq(back.state_hash(), sim.state_hash(), "state hash after loading")
	t.eq(back.people.population, sim.people.population, "population after loading")
	t.eq(back.terrain.name, sim.terrain.name, "valley name after loading")
	t.note("save of day 150: %d bytes" % bytes.size())


func test_loaded_game_continues_identically(t) -> void:
	var sim := _game(200, 1)
	var res := KSaveIO.from_bytes(KSaveIO.to_bytes(sim))
	var back: KSim = res["sim"]
	# The same commands to both: the scripted player's state is copied by saving it with the game it plays.
	var ap_a := KAutoplay.new()
	var ap_b := KAutoplay.new()
	ap_a.streets_radius = 0
	ap_b.streets_radius = 0
	for d in 240:
		ap_a.step(sim)
		ap_b.step(back)
		sim.step_day()
		back.step_day()
		if sim.day % 40 == 0:
			t.eq(back.state_hash(), sim.state_hash(), "state after %d more days" % (d + 1))
	t.eq(back.people.population, sim.people.population, "population two years after loading")
	t.note("two years after loading at day 200, both games have %d inhabitants and %.0f gold" % [sim.people.population, sim.econ.gold])


func test_refuses_truncated_files(t) -> void:
	var bytes := KSaveIO.to_bytes(_game(20))
	_refused(t, bytes.slice(0, bytes.size() - 100), "truncated", "a save missing its last 100 bytes")
	_refused(t, bytes.slice(0, 20), "truncated", "a 20-byte stub")
	_refused(t, PackedByteArray(), "truncated", "an empty buffer")


func test_refuses_damaged_files(t) -> void:
	var bytes := KSaveIO.to_bytes(_game(20))
	for at in [40, bytes.size() / 2, bytes.size() - 1]:
		var bad := bytes.duplicate()
		bad[at] = bad[at] ^ 0x5A
		_refused(t, bad, "damaged", "a save with byte %d changed" % at)


func test_refuses_other_files(t) -> void:
	_refused(t, "A plain text file that somebody renamed to end in .rksave by mistake.".to_utf8_buffer(), "not a ronin: kingdoms save", "a text file")
	_refused(t, "tiny".to_utf8_buffer(), "truncated", "a file shorter than a save's header")
	var png := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8).save_png_to_buffer()
	_refused(t, png, "not a ronin: kingdoms save", "a PNG image")
	var w := RoninSnapshotWriter.new()
	w.put_string(&"game", "another-game")
	w.put_int(&"day", 3)
	_refused(t, w.finish(1, 3), "another program", "a snapshot of another game")


func test_refuses_newer_versions(t) -> void:
	var bytes := KSaveIO.to_bytes(_game(20))
	_refused(t, _reencode(bytes, {}, KSaveIO.SCHEMA + 1), "newer version", "a save from a newer version")
	var future := bytes.duplicate()
	future.encode_u16(4, RoninSnapshot.FORMAT_VERSION + 1)
	_refused(t, future, "newer version", "a snapshot in a newer container format")


func test_refuses_wrong_types(t) -> void:
	var bytes := KSaveIO.to_bytes(_game(20))
	var snap := RoninSnapshot.from_bytes(bytes)
	# Building x positions stored as floats instead of integers (same byte length).
	var bx := snap.raw(&"b_x")
	_refused(t, _reencode(bytes, {"b_x": [RoninSnapshot.T_F32, snap.count_of(&"b_x"), bx]}), "b_x", "building positions as floats")
	# The day as a string.
	_refused(t, _reencode(bytes, {"day": [RoninSnapshot.T_STRING, 3, "abc".to_utf8_buffer()]}), "day", "the day as text")
	# A people table one entry short.
	var alive := snap.raw(&"p_alive")
	_refused(t, _reencode(bytes, {"p_alive": [RoninSnapshot.T_BYTES, alive.size() - 1, alive.slice(0, alive.size() - 1)]}), "entries", "a short people table")


func test_refuses_values_out_of_range(t) -> void:
	var bytes := KSaveIO.to_bytes(_game(20))
	var snap := RoninSnapshot.from_bytes(bytes)
	var types := snap.get_i32(&"b_types")
	types[0] = 99
	_refused(t, _reencode(bytes, {"b_types": [RoninSnapshot.T_I32, types.size(), types.to_byte_array()]}), "building", "a building of unknown type")
	var house := snap.get_i32(&"p_house")
	for i in house.size():
		house[i] = 1000000
	_refused(t, _reencode(bytes, {"p_house": [RoninSnapshot.T_I32, house.size(), house.to_byte_array()]}), "household", "people in households that do not exist")


func test_files_are_written_atomically_with_a_backup(t) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var path := DIR.path_join("atomic.rksave")
	for f in [path, path + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	var first := _game(10)
	t.eq(KSaveIO.save_file(first, path), OK, "first save")
	var first_bytes := FileAccess.get_file_as_bytes(path)
	t.eq(first_bytes, KSaveIO.to_bytes(first), "file holds exactly the save")
	t.check(not FileAccess.file_exists(path + ".bak"), "a backup before there was anything to back up")
	var second := _game(30)
	t.eq(KSaveIO.save_file(second, path), OK, "second save")
	t.eq(FileAccess.get_file_as_bytes(path + ".bak"), first_bytes, "the backup holds the previous save")
	var res := KSaveIO.load_file(path)
	t.check(res["ok"] and (res["sim"] as KSim).day == second.day, "the newest save loads")
	var leftovers := 0
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".tmp") or f.contains(".tmp"):
			leftovers += 1
	t.eq(leftovers, 0, "temporary files left behind")
	t.check(KSaveIO.load_file(DIR.path_join("missing.rksave"))["error"] != "", "a missing slot gives a reason")
	var empty := DIR.path_join("empty.rksave")
	var fa := FileAccess.open(empty, FileAccess.WRITE)
	fa.close()
	t.check(String(KSaveIO.load_file(empty)["error"]).contains("empty"), "an empty file says it is empty")
	for f in [path, path + ".bak", empty]:
		DirAccess.remove_absolute(f)
