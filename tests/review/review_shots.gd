extends SceneTree
## Review probe: boots the real main scene in a window, drives it through the same functions the buttons
## call, and saves the window as a PNG. Quits by itself, and after 150 s whatever happens.
##   godot --path . -s res://tests/review/review_shots.gd -- --out=<absolute folder> --what=settings|save
## The commands that prepared user://settings.cfg for each picture are in docs/screenshots/README.md.


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		print("[review] watchdog: quitting")
		quit(3))
	var drv: RefCounted = load("res://tests/review/review_driver.gd").new()
	drv.set("t", self)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			drv.set("out_dir", a.substr(6))
		elif a.begins_with("--what="):
			drv.set("what", a.substr(7))
	await drv.call("run")
	quit(0)
