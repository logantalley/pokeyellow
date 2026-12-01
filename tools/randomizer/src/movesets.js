// Movesets: the 4 level-1 moves in BaseStats and the level-up learnset after
// each species' evolutions in EvosMovesPointerTable.

const START_MOVES = 15; // offset in a BaseStats entry
const EVO_SIZE = { 1: 3, 2: 4, 3: 3 }; // EVOLVE_LEVEL, EVOLVE_ITEM, EVOLVE_TRADE

export function readMovesets(rom, species) {
  const table = rom.symOffset('EvosMovesPointerTable');
  return species.all.map((mon) => {
    const start = [];
    for (let i = 0; i < 4; i++) {
      const off = mon.base + START_MOVES + i;
      if (rom.u8(off)) start.push({ off, level: 1, move: rom.u8(off) });
    }
    let o = rom.ptr(table + (mon.index - 1) * 2);
    while (rom.u8(o)) o += EVO_SIZE[rom.u8(o)];
    const levelUp = [];
    for (o++; rom.u8(o); o += 2) levelUp.push({ off: o + 1, level: rom.u8(o), move: rom.u8(o + 1) });
    return { mon, start, levelUp };
  });
}

export function writeMovesets(rom, sets) {
  for (const s of sets) for (const m of [...s.start, ...s.levelUp]) rom.set8(m.off, m.move);
}
