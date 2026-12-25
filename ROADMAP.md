# Roadmap

What could come next, roughly in order. Nothing here is promised or scheduled; each item says why it
matters.

## Next

1. **Spread a day over several frames.** One day is computed in one frame; from about 2,000 inhabitants
   that is a 20-35 ms hitch at each day change on the test machine (docs/BENCHMARKS.md). Running the
   systems of a day in slices across the frames of that day would keep frames smooth.
2. **Balance from human games.** The numbers were tuned against the scripted player over a handful of
   seeds. Notes from real games (what felt slow, what was never needed) are the next input. In the
   review's soak (VERIFICATION.md, `tests/review/soak.gd`) the scripted player won the city charter on 2
   of 13 valleys within 13 years and starved on 3, two of them (seeds 77 and 20261225) in the second
   summer: the first year deserves a look before anything else.
3. **A readable production-chain view in large towns.** Tags no longer cover one another, but threads
   cross; grouping by store or showing one chain at a time would help.
4. **Tests on Linux and macOS.** The project should run unchanged; it has only been run on Windows 11.

## Later

* Exported builds for Windows, Linux and macOS once export templates are available on the build machine.
* More of the medieval year: livestock, orchards, a weekly market day, festivals.
* Fire and disease spreading through the streets (the watch house and chapel cover only needs today).
* Rivers that can be crossed by ferries; terrain that limits building on slopes.
* Localisation (all text is in scripts; it would first move to translation tables).
* Accessibility: rebindable keys, a larger-text option beyond the interface size, colour-blind safe
  thread colours for the chain view.
* Gamepad controls.

## Not planned

* Multiplayer.
* Paid or online services of any kind.
