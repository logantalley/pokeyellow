# Proposals: Kanto Expansion Pak, randomizer, configurable mascot

Each feature is a build flag or a separate tool, so a plain `make` stays
byte-identical to Yellow.

## 1. Kanto Expansion Pak (`make KEP=1`)

The [Kanto Expansion Pak](https://github.com/MementoMartha/kep-hack) (KEP) is
a Red hack built on pret's pokered. It adds "Kanto-related" Pokémon (beta,
SW97, cross-gen evolutions, regional forms), the Dark/Steel/Fairy types, new
locations and QoL changes.

### What it changes, from its source

| Area | KEP | pokeyellow |
|---|---|---|
| Species (`NUM_POKEMON_INDEXES`) | 254: the whole 8-bit index space | 190 internal, 151 dex |
| Types | + Steel `$09`, Dark `$1B`, Fairy `$1C` | 15 |
| Map files | 268 | 226 |
| Pokédex flags | `flag_array NUM_POKEMON` (larger saves) | 151 |
| Audio | adds a `crysaudio/` tree | Yellow engine and Pikachu PCM |
| License | no license file | no license file |

### Approach

Port KEP's content into pokeyellow; don't rebase Yellow onto KEP. Yellow's
Pikachu, map edits and trainers touch far more engine code than KEP's
additions, which are mostly data.

1. **Engine:** add the three types (type chart, `TYPE_NAMES`, move types), and
   size tables by `NUM_POKEMON`/`NUM_POKEMON_INDEXES`: base stats, dex order,
   names, cries, evolutions and learnsets, palettes, the Pokédex. Grow the
   Pokédex flags; the save format changes under `KEP=1` only.
2. **Data import:** write a script (`tools/kep_import.py`) that converts KEP's
   `data/pokemon`, `gfx/pokemon` and `data/moves` into pokeyellow's layout.
   Prefer a script over a hand copy, so KEP updates can be re-imported.
3. **Encounters and trainers:** take KEP's wild and trainer tables for maps
   that Yellow didn't change, and merge by hand where Yellow did (Viridian
   Forest, Jessie & James, gym rosters).
4. **Locations and QoL:** port new maps one at a time behind `KEP=1`, and pick
   QoL changes individually.
5. **Colors:** new species need GBC palettes for `CRYSTAL=1` (extend
   `data/pokemon/crystal_palettes.asm`) and `GBC_SpritePals` entries for any
   new overworld sprites.

### Progress

- **Types** (#15): Dark, Steel and Fairy, with KEP's type chart.
- **Moves:** `tools/kep_import.py path/to/kep-hack` writes KEP's 22 new
  moves into `data/kep/` and `constants/kep_move_constants.asm`, which Yellow's
  move tables include under `KEP=1`. Nasty Plot and Disarming Voice use
  stand-ins for KEP's new Amnesia sub-animations and sound effect.
  `tests/test_kep.py` uses each move in a battle.
- **Next:** species (the importer's next step), then encounters and trainers.

### Risks

- **ROM space.** Yellow fills 1 MB with about 177 KB free; KEP adds roughly 100
  species of pics, cries and data. Plan on 2 MB: Yellow's MBC5 supports it, and
  `layout.link` needs banks `$40`+.
- **The 8-bit species index.** KEP already uses all 254 slots. Any species
  beyond those needs a 16-bit index refactor, which KEP's README says is not
  feasible yet. The same limit applies here.
- **Licensing.** KEP has no license file, but its README allows reuse with credit to the hack and the people behind what's reused. See Credits in `README.md`, and add to it as more is imported (sprites need direct credit to their artists).

## 2. Randomizer (`tools/randomizer/`)

A first cut is in this PR: a static page and plain ES modules, no build step,
run in the browser. It reads the ROM through the `.sym` from the same build,
so it follows any table changes (including `KEP=1` species and types) with no
hard-coded offsets.

| Module | Job |
|---|---|
| `rom.js` | `.sym` parsing, banked offsets, checksums |
| `rng.js` | seeded PRNG: the same seed and options give the same ROM |
| `species.js` | species from `PokedexOrder`, `BaseStats`, `MonsterNames` |
| `pickers.js` | random, similar strength, type pools |
| `wild.js`, `trainers.js` | read and write `WildDataPointers` and `TrainerDataPointers` |
| `randomize.js` | options → ROM bytes and a spoiler log |
| `ui.js` | form wiring only |

The rules follow Universal Pokemon Randomizer ZX
([source](https://github.com/Ajarmar/universal-pokemon-randomizer-zx), GPLv3;
reimplemented here, not copied):

- **Wild modes:** random per slot, area 1-to-1 (one replacement per species
  per area, no repeats), global 1-to-1 (one replacement per species for the
  whole game).
- **Similar strength:** candidates within ±10% BST, widening by 5% for up to
  3 rounds until there are at least 3.
- **Type-themed areas:** one random type per area, re-rolled until the type
  has enough species.
- **Movesets:** every level-1 and level-up move, keeping levels; optionally
  biased to the species' own types, with a damaging first move and no Sonic
  Boom or Dragon Rage.
- **TMs:** TM01-TM50 get distinct moves (HMs stay); compatibility random
  (50%), same-type biased (90% own type, 50% Normal, 25% other) or full, with
  HM compatibility kept by default so no one gets stuck.
- **Items:** item balls and hidden items shuffled or random, key items left in
  place; marts keep their size and Poké Balls and never sell free items.
- **Sharing:** a settings string (`YR1-…`, seed and non-default options) and
  an optional IPS patch against the input ROM.
- **Trainers:** type-themed by group. Each gym leader and Elite Four member
  gets a distinct type, the rival keeps one type, and every other trainer gets
  a random type.

Tested by `node tools/randomizer/test/run.mjs pokeyellow.gbc pokeyellow.sym`,
then in Chromium and PyBoy.

Next steps:
- Starters and gifts.

## 3. Configurable mascot (`make MASCOT=CLEFAIRY`)

Yellow's mascot is Pikachu in about 26 files and 18 "is this the starter
Pikachu" checks:

- the follower, its emotions and happiness (`engine/pikachu/`)
- the Oak's lab gift
- PCM cries (`audio/pikachu_cries*`)
- the title screen and intro graphics
- Surfing Pikachu and Pikachu's Beach
- refusing Thunder Stones and refusing to stay in its ball
- the overworld sprite (`SPRITE_PIKACHU`, sprite slot 15)

Mascot hacks (Clefairy, Hatenna and others) each patch those sites by hand.
This proposal puts all of that behind one profile per mascot.

```
constants/mascot.asm          ; IF DEF(_MASCOT_CLEFAIRY) INCLUDE ... ELSE pikachu
data/mascots/pikachu.asm      ; the default profile
data/mascots/clefairy.asm
gfx/mascots/<name>/           ; follower sprite, emotion portraits, title art
audio/mascots/<name>/         ; optional PCM cries
```

A profile defines `MASCOT_SPECIES`, `MASCOT_DEX`, `MASCOT_SPRITE`, the gift
level and moves, which items it refuses, its colors (`OBJ_*` and the
GBC/Crystal palettes), and capability flags: `MASCOT_HAS_PCM_CRIES`,
`MASCOT_SURF_MINIGAME`, `MASCOT_REFUSES_BALL`.

Steps:
1. Replace `PIKACHU`/`SPRITE_PIKACHU`/`DEX_PIKACHU` with `MASCOT_*` wherever
   they mean "the mascot" rather than the species (the 18 starter checks,
   gift scripts, the follower). The Pikachu profile reproduces the current
   bytes, so `make compare` keeps passing.
2. Move assets behind the profile, falling back to generic ones: a
   species-cry fallback when there are no PCM cries, the minigame disabled
   when there's no Surf flag.
3. Add the profiles. A mascot outside the 151 is a KEP-style species import
   first, which is why this comes after §1.

The randomizer can then offer "random mascot" by writing the profile's fields,
using the same module pattern.

## 4. In-game randomizer (`make RANDOMIZER=1`)

Like polishedcrystal's new-game options, a menu before Oak's speech picks
randomizer options and a 4-digit hex seed, saved with the game. The ROM isn't
rewritten: species and items are swapped as the game reads them, from the seed.

| Row | Values |
|---|---|
| WILD | OFF, SAME (one replacement per species, whole game), RANDOM (per area and slot) |
| TRAINERS | OFF, ON |
| ITEMS | OFF, ON (item balls and hidden items; key items never change) |
| LEGENDARY | NO, YES |
| SEED | left/right change the marked digit, A moves the mark, SELECT rolls |

Wild Pokémon are swapped in `LoadWildData` after the tables are copied to WRAM,
so every map load gives the same result for a save. Not covered: fishing, the
Pokédex's area map (shows the original locations) and scripted encounters.
Trainer Pokémon are swapped in `ReadTrainer` by (class, number, party slot),
levels kept; Yellow's custom gym-leader moves are skipped, since they were
picked for the original species. Link battles are untouched.
Item balls (`PickUpItem`, by map and object) and hidden items (`HiddenItems`,
by map and index) become any non-key item or TM; key items and HMs stay.

Plan, one PR each: the menu and saved state; wild Pokémon; trainer parties;
item balls and hidden items.

Pokémon only become others of similar strength: `tools/rando_tiers.py` ranks
them by base stat total into tiers of 16 (`data/randomizer/bst_tiers.asm`).
SAME is a seeded bijection within each tier, `(a·p + b) mod size`, skipping
legendaries; RANDOM and trainers pick a random member of the original's tier. Marts stay out: their list loader is in
ROM0, which is full.

## 5. Yellow on Polished Crystal

Two proposals for remaking Yellow in Polished Crystal's engine are written up
in polishedcrystal's
[`docs/yellow_port_proposals.md`](https://github.com/logantalley/polishedcrystal/blob/claude/yellow-crystal-port-proposals-x7es7q/docs/yellow_port_proposals.md):
a `make yellow` build of Polished Crystal, or a data-driven Polished Crystal
engine with Yellow as a content pack.

Either way, this repo is the data source. An importer on the Polished Crystal
side reads:

| Data | From |
|---|---|
| Maps, sizes, connections | `constants/map_constants.asm`, `data/maps/headers`, `maps/*.blk` |
| Warps, signs, NPCs, item balls, trainers | `data/maps/objects` |
| Tilesets and their GBC palettes | `gfx/blocksets`, `gfx/tilesets`, `data/tilesets`, `data/gbc/map_palette_*.asm` |
| Parties and movesets | `data/trainers/parties.asm`, `special_moves.asm` |
| Wild data, hidden items, trades | `data/wild`, `data/events` |
| Text | `text/`, `data/text` |

`tests/maps.py` and the randomizer's decoders are its starting points, and
`tests/emu.py` and `tests/test_maps.py` are the model for its map-walk tests.
Map scripts are hand-written state machines, so they're rewritten by hand
rather than imported.
