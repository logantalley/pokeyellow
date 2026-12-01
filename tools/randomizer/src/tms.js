// TMs and HMs: the move each one teaches (TechnicalMachines) and who can
// learn it (bits 20-26 of each BaseStats entry, TM01 = bit 0 of byte 0).

export const NUM_TMS = 50;
export const NUM_TM_HM = 55;
const COMPAT = 20; // offset in a BaseStats entry

export function readTMs(rom) {
  const off = rom.symOffset('TechnicalMachines');
  return Array.from({ length: NUM_TM_HM }, (_, i) => rom.u8(off + i));
}

export function writeTMs(rom, moves) {
  const off = rom.symOffset('TechnicalMachines');
  moves.forEach((m, i) => rom.set8(off + i, m));
}

// compat[i]: can learn TM/HM i (0-based)
export function readCompat(rom, mon) {
  return Array.from({ length: NUM_TM_HM }, (_, i) => Boolean(rom.u8(mon.base + COMPAT + (i >> 3)) & (1 << (i & 7))));
}

export function writeCompat(rom, mon, compat) {
  for (let b = 0; b < 7; b++) {
    let v = 0;
    for (let i = 0; i < 8; i++) if (compat[b * 8 + i]) v |= 1 << i;
    rom.set8(mon.base + COMPAT + b, v);
  }
}
