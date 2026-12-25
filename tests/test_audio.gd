extends RefCounted
## Audio made in code, checked by numbers: no clipping, no DC offset, no click where the music loops or
## where a sound effect starts and ends, and the loudness of each sound recorded.


func test_music_loop_is_clean(t) -> void:
	var buf := KSynth.music()
	var m := KSynth.measure(buf)
	t.eq(buf.size(), int(KSynth.LOOP_SECONDS * KSynth.RATE), "loop length in samples")
	t.check(float(m["peak"]) <= KSynth.PEAK + 0.001, "music peak %.3f above %.2f" % [m["peak"], KSynth.PEAK])
	t.check(absf(float(m["dc"])) < 0.001, "music DC offset %.5f" % m["dc"])
	var seam := absf(buf[0] - buf[buf.size() - 1])
	t.check(seam <= float(m["max_step"]), "the loop seam jumps %.4f, more than any step inside the loop (%.4f)" % [seam, m["max_step"]])
	t.check(seam < 0.05, "the loop seam jumps %.4f" % seam)
	t.check(float(m["max_step"]) < 0.35, "a click inside the music: a step of %.3f between two samples" % m["max_step"])
	t.check(float(m["rms_dbfs"]) > -30.0 and float(m["rms_dbfs"]) < -9.0, "music loudness %.1f dBFS out of the expected range" % m["rms_dbfs"])
	t.note("music: %.1f s loop, peak %.3f, RMS %.1f dBFS, DC %.6f, seam step %.4f, largest step %.4f" % [
		KSynth.LOOP_SECONDS, m["peak"], m["rms_dbfs"], m["dc"], seam, m["max_step"]])


func test_effects_start_and_end_in_silence(t) -> void:
	for name in KSynth.EFFECTS:
		var buf := KSynth.effect(name)
		var m := KSynth.measure(buf)
		t.check(buf.size() > 100, "%s is empty" % name)
		if buf.size() <= 100:
			continue
		t.check(float(m["peak"]) <= 0.601, "%s peaks at %.3f" % [name, m["peak"]])
		t.check(absf(float(m["dc"])) < 0.002, "%s has a DC offset of %.4f" % [name, m["dc"]])
		t.check(absf(buf[0]) < 0.001 and absf(buf[buf.size() - 1]) < 0.001, "%s does not start and end at zero (%.4f, %.4f)" % [name, buf[0], buf[buf.size() - 1]])
		# The last 5 ms fade out: no step there may be larger than the sound's typical steps.
		var tail := buf.slice(buf.size() - int(0.005 * KSynth.RATE))
		var tail_peak := 0.0
		for v in tail:
			tail_peak = maxf(tail_peak, absf(v))
		t.check(tail_peak < 0.1, "%s ends abruptly (%.3f in its last 5 ms)" % [name, tail_peak])
		t.note("%-9s %.2f s, peak %.3f, RMS %.1f dBFS, largest step %.3f" % [name, float(buf.size()) / KSynth.RATE, m["peak"], m["rms_dbfs"], m["max_step"]])


func test_streams_are_16_bit_and_loop_where_asked(t) -> void:
	var buf := KSynth.effect("coin")
	var s := KSynth.to_stream(buf, false)
	t.eq(s.format, AudioStreamWAV.FORMAT_16_BITS, "sample format")
	t.eq(s.mix_rate, KSynth.RATE, "mix rate")
	t.eq(s.data.size(), buf.size() * 2, "bytes of 16-bit mono")
	t.eq(s.loop_mode, AudioStreamWAV.LOOP_DISABLED, "an effect does not loop")
	var short := PackedFloat32Array([0.0, 0.5, -0.5, 1.5, -1.5])
	var l := KSynth.to_stream(short, true)
	t.eq(l.loop_mode, AudioStreamWAV.LOOP_FORWARD, "music loops")
	t.eq(l.loop_end, short.size(), "loop end")
	t.eq(l.data.decode_s16(6), 32767, "values above full scale are clamped, not wrapped")
	t.eq(l.data.decode_s16(8), -32767, "values below full scale are clamped, not wrapped")
