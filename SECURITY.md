# Security policy

## Supported versions

Only the newest release (currently 0.1.1) receives fixes.

## What the game trusts and what it does not

Ronin: Kingdoms is an offline, single-player game. It opens no network connection, runs no external
programs and loads no code at run time beyond its own scripts. The files it reads that a player (or
someone sending a player a file) could change are:

* **Save files** (`user://saves/*.rksave`). Treated as untrusted. A save is a Ronin Sim snapshot with a
  checksum; loading checks the container, the checksum, the game id, the schema version, every section's
  type and length and the range of every index before anything replaces the running game. Engine objects
  are never decoded from a save. The tests refuse truncated, damaged, foreign, newer, wrong-typed and
  out-of-range files (`tests/test_save.gd`). Note that the checksum detects damage, not tampering: a
  hand-made save that passes every check is loaded and played even if some of its cross-references
  disagree (for example a household's member count, which the next day's count corrects). This is
  acceptable for a single-player game; in the review, 283 changed saves that passed the checks each
  played 30 days without an error (VERIFICATION.md).
* **Settings** (`user://settings.cfg`). Read as text and checked line by line before Godot's parser sees
  it: every line must be blank, a `;` comment, a `[section]` or `key = value` with a number, `true` or
  `false`, a plain string or a `Vector2i`; any other file is ignored and the defaults are used. Every value
  is then checked for type and range (`tests/test_ui.gd`, settings test). The line check replaced a word
  check that looked for `Object(` and `Resource(`: Godot's parser also accepts `Object (`, a tab or a
  comment between the name and its bracket, and `Resource("path")` loads a script and runs its static
  initialiser, so a planted settings file could run code at start-up (found and fixed in the review of
  2026-12-25; see VERIFICATION.md).

Writes go through a temporary file and a rename, and the previous save is kept as a `.bak` file.

## Reporting a vulnerability

Please report a problem privately through the issue tracker's private security advisory feature if the
repository host offers one; otherwise open an issue that says a security report is pending, without
details, and the maintainers will arrange a private channel. Include the game version, your operating
system, the file or steps that trigger the problem and what happens.

We aim to acknowledge a report within a week. There is no bug bounty.
