// Wild encounters: WildDataPointers -> per map, a grass and a water table.
// Each table: rate byte, then (if nonzero) 10 x (level, species).

const SLOTS = 10;

export function readWild(rom) {
  const table = rom.symOffset('WildDataPointers');
  const end = rom.symEnd('WildDataPointers');
  const seen = new Map(); // maps share tables (e.g. NothingWildMons)
  const areas = [];
  for (let p = table; p < end; p += 2) {
    const off = rom.ptr(p);
    if (seen.has(off)) continue;
    seen.set(off, true);
    let o = off;
    for (const kind of ['grass', 'water']) {
      const rate = rom.u8(o++);
      if (!rate) continue;
      const slots = [];
      for (let i = 0; i < SLOTS; i++, o += 2) slots.push({ off: o + 1, level: rom.u8(o), species: rom.u8(o + 1) });
      areas.push({ map: (p - table) / 2, kind, slots });
    }
  }
  return areas;
}

export function writeWild(rom, areas) {
  for (const area of areas) for (const s of area.slots) rom.set8(s.off, s.species);
}
