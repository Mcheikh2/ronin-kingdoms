# Examples

## headless_village.gd

Grows a village without a window and prints its chronicle year by year. It shows how to use the
simulation from a script: found a valley from a seed, let the built-in scripted player (`KAutoplay`) give
the commands (or give your own between days: `place`, `road_line`, `decide`, `claim_charter`...), step
days and read the state.

```sh
godot --headless --path . --import          # once, in a fresh clone
godot --headless --path . -s res://examples/headless_village.gd -- --seed=7 --years=6
```

Options: `--seed=N` (default 7), `--years=N` (1 to 40, default 6).

Output of that command for version 0.1.1 on 2026-12-25 (Godot 4.5.1, Windows 11); two runs printed
identical text, including the state hash:

```text
Buheiseth (seed 7): 26 founders camp on the green.
end of year | inhabitants | houses | employed | contentment | gold | food days | charter
          1 |          52 |     14 |       24 |          80 |   87 |        31 | Village
          2 |         105 |     26 |       48 |          76 |  568 |        31 | Village
          3 |         149 |     37 |       70 |          85 |  747 |        47 | Town
          4 |         193 |     49 |       89 |          94 |  809 |        55 | Town
          5 |         231 |     55 |      102 |          93 | 1193 |        62 | Town
          6 |         264 |     64 |      114 |          95 | 1635 |        72 | Town
Last events:
  Winter 19, Year 6  A family of 4 arrived by the old road.
  Winter 25, Year 6  Caravan from Pholiion: sold 160 grain (+42 gold).
  Winter 25, Year 6  Caravan from Thakror: sold 160 grain (+69 gold).
  Winter 28, Year 6  The granary is finished.
  Winter 29, Year 6  A cottage fell back to a hut.
  Spring 1, Year 7  Spring begins.
State hash on Spring 1, Year 7: becb1340b4241220e5d3c69a239a9ab5c2ecd411a6642f1bcc71f1e0ea36012f
```

The state hash is the SHA-256 of the bytes a save of that day would contain. A save records the game's
version, so the hash changes with each version while the village does not: version 0.1.0 printed the same
chronicle with the hash `eb27c0df54601737f6a0e43ac2a00f33d6be5d0acf4036a377795be101f2cba5`. Whether the
hash is the same on other operating systems or processors has not been tested.
