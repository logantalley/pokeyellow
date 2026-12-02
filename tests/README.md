# Tests

Run in CI on every push and pull request, after `make compare` (the default
build must stay byte-identical to Yellow).

```sh
tests/build_roms.sh                 # default, both Polished builds, KEP + DX into tests/roms/
pip install -r tests/requirements.txt
python3 -m pytest tests
node tools/randomizer/test/run.mjs tests/roms/default.gbc tests/roms/default.sym
```

| File | Checks |
|---|---|
| `test_randomizer.py` | The in-game randomizer, run in the ROM (`emu.py` calls `LoadWildData`, `ReadTrainer` and the item hooks directly) against `rando_ref.py`, a model built from the source data: every wild table and trainer for several seeds, SAME is a one-to-one swap within base-stat tiers, no legendaries unless chosen, key items never change. |
| `test_overworld.py` | DX: on every frame of the start menu, options, save prompt and party screen, each on-screen tile has the palette GBC colorization chose (catches the flicker fixed in #27 and #30). 60 fps builds scroll 1 px a frame. |
| `test_screens.py` | Title screen, new game and start menu for each build against `golden/`. After an intended change, run with `UPDATE_GOLDEN=1` and check the new images. Failures are saved to `tests/out/`. |
| `test_kep.py` | `KEP=1` (DX build): the imported moves are in every move table, and each one is used in a battle (its name shows and the battle carries on). |
| `test_tools.py` | `data/randomizer/bst_tiers.asm` matches `tools/rando_tiers.py`. |

`Emu.new_game()` plays from power-on to the bedroom with the preset names,
`Emu.give_mon()` adds a party Pokémon and `Emu.wild_battle()` starts a battle,
so tests need no save files.
