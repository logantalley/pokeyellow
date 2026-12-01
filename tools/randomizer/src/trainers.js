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
        for (o++; rom.u8(o); o += 2) party.push({ level: rom.u8(o), off: o + 1, species: rom.u8(o + 1) });
      } else {
        const level = rom.u8(o++);
        for (; rom.u8(o); o++) party.push({ level, off: o, species: rom.u8(o) });
      }
      o++;
      trainers.push({ label, number: n, group: groupOf(label), party });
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
