# GBC colorization port (pokered-gbc → pokeyellow)

Goal: per-tile overworld colors, per-NPC sprite colors and colored battle UI on
GBC, like [pokered-gbc](https://github.com/drenn1/pokered-gbc) (`color/`, ~3.4k
lines, 2017, no license file). Built behind `make GBC=1`; default build stays
byte-identical.

## Differences from pokered-gbc
- pokered-gbc turns a DMG game into a GBC one: own VBlank palette buffers in
  WRAM bank 2, hooks in ~17 engine files. Yellow is already GBC-native
  (`CGBBasePalettes`, `wCGBPal`, `TranslatePalPacketToBGMapAttributes`), so
  reuse its palette path and only add what's missing.
- Tilesets: 18 of 19 shared tilesets are pixel-identical to pokered-gbc
  (lobby differs in tile $5a), so `map_palette_assignments.asm` and
  `map_palette_sets.asm` carry over. Exceptions: `overworld` (53 of 96 tiles
  redrawn) and `beach_house` (new) need fresh assignments.

## Milestones
1. Done: overworld BG, 8 palettes per tileset, town roofs. `engine/gfx/gbc.asm`
   keeps an attribute shadow per BG map in WRAM bank 2. `DelayFrame` mirrors
   the tile transfers queued for the coming V-blank into it (through a
   trampoline in the unused rst space), so dirty rows GDMA out with their
   tiles; if it runs too close to V-blank, the V-blank tail mirrors them a
   frame late instead.
2. Done: overworld sprites. Each sprite picture has one of 8 NPC palettes
   (`GBC_SpritePals`), rebuilt through `rOBP0` so fades still work.
3. Done: move animations. Each animation tile gets one of 8 attack palettes
   or its move's type color (pokered-gbc's per-tile maps). HP bars and mon
   pics keep Yellow's own GBC colors.
4. Done: menus and screens keep Yellow's own GBC colors. Any palette load
   (`InitCGBPalettes`) turns the overworld colors off; returning to the
   overworld turns them back on.
5. Done: the beach house has hand-made tile colors. Pikachu's Beach and
   Surfing Pikachu keep Yellow's own GBC colors.
