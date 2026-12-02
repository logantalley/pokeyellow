# Yellow Randomizer

A browser tool that randomizes wild Pokémon, trainer parties, movesets, TMs and items in a
pokeyellow ROM, following Universal Pokemon Randomizer ZX's rules. See
`docs/proposals.md` §2.

Yellow's custom trainer moves (`SpecialTrainerMoves`) are keyed by party slot,
so they are kept only on slots whose species didn't change.

```bash
make                                   # or any option build; keep the .sym
python3 -m http.server -d tools/randomizer
# open http://localhost:8000, choose pokeyellow.gbc and pokeyellow.sym
node tools/randomizer/test/run.mjs pokeyellow.gbc pokeyellow.sym
```

The settings string after a run holds the seed and options: paste it and
press Apply to make the same ROM from the same build. Tick the IPS option to
also get a patch against your input ROM.

ES modules need a server; opening `index.html` as a file won't load them.
