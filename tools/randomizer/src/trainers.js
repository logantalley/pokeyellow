// Trainer parties: TrainerDataPointers -> per class, trainers back to back.
// Each trainer: "level, species..., 0" or "$FF, (level, species)..., 0".

export const GYM_LEADERS = ['BrockData', 'MistyData', 'LtSurgeData', 'ErikaData',
  'KogaData', 'SabrinaData', 'BlaineData', 'GiovanniData'];
export const ELITE_FOUR = ['LoreleiData', 'BrunoData', 'AgathaData', 'LanceData'];
const RIVALS = ['Rival1Data', 'Rival2Data', 'Rival3Data'];

export function readTrainers(rom) {
  const table = rom.symOffset('TrainerDataPointers');
  const classOffsets = [];
  for (let p = table; p < rom.symEnd('TrainerDataPointers'); p += 2) classOffsets.push(rom.ptr(p));
  const labelAt = new Map([...rom.syms].map(([name]) => [safeOffset(rom, name), name]));
  const trainers = [];
  classOffsets.forEach((start, c) => {
    const label = labelAt.get(start) ?? `class${c + 1}`;
    const end = classOffsets.filter((o) => o > start).reduce((a, b) => Math.min(a, b), rom.symEnd(label));
    for (let o = start, n = 0; o < end; n++) {
      const party = [];
      if (rom.u8(o) === 0xff) {
        for (o++; rom.u8(o); o += 2) party.push({ level: rom.u8(o), off: o + 1, species: rom.u8(o + 1), orig: rom.u8(o + 1) });
      } else {
        const level = rom.u8(o++);
        for (; rom.u8(o); o++) party.push({ level, off: o, species: rom.u8(o), orig: rom.u8(o) });
      }
      o++;
      trainers.push({ label, cls: c + 1, number: n, group: groupOf(label), party });
    }
  });
  return trainers;
}

// trainers that share a type theme (one gym, one Elite Four member)
function groupOf(label) {
  if (GYM_LEADERS.includes(label)) return `GYM:${label}`;
  if (ELITE_FOUR.includes(label)) return `ELITE:${label}`;
  if (RIVALS.includes(label)) return 'RIVAL';
  return null;
}

function safeOffset(rom, name) {
  try { return rom.symOffset(name); } catch { return -1; }
}

export function writeTrainers(rom, trainers) {
  for (const t of trainers) for (const p of t.party) rom.set8(p.off, p.species);
}

// SpecialTrainerMoves: "class, number, (slot, move slot, move)..., 0", ends with $FF
export function readSpecialMoves(rom) {
  const entries = [];
  for (let o = rom.symOffset('SpecialTrainerMoves'); rom.u8(o) !== 0xff; o++) {
    const e = { cls: rom.u8(o), number: rom.u8(o + 1) - 1, moves: [] };
    for (o += 2; rom.u8(o); o += 3) e.moves.push({ slot: rom.u8(o) - 1, pos: rom.u8(o + 1) - 1, move: rom.u8(o + 2) });
    entries.push(e);
  }
  return entries;
}

// rewrite in place; the table only shrinks
export function writeSpecialMoves(rom, entries) {
  let o = rom.symOffset('SpecialTrainerMoves');
  for (const e of entries.filter((x) => x.moves.length)) {
    rom.set8(o++, e.cls);
    rom.set8(o++, e.number + 1);
    for (const m of e.moves) for (const v of [m.slot + 1, m.pos + 1, m.move]) rom.set8(o++, v);
    rom.set8(o++, 0);
  }
  rom.set8(o, 0xff);
}
