// node tools/randomizer/test/run.mjs pokeyellow.gbc pokeyellow.sym
import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import { Rom } from '../src/rom.js';
import { loadSpecies } from '../src/species.js';
import { readWild } from '../src/wild.js';
import { readTrainers, readSpecialMoves } from '../src/trainers.js';
import { randomize } from '../src/randomize.js';
import { loadMoves } from '../src/moves.js';
import { readMovesets } from '../src/movesets.js';
import { readTMs, readCompat, NUM_TMS } from '../src/tms.js';

const [romPath, symPath] = process.argv.slice(2);
const romBytes = readFileSync(romPath);
const sym = readFileSync(symPath, 'utf8');
const rom = new Rom(romBytes, sym);
const species = loadSpecies(rom);

// tables read as in the disassembly
assert.equal(species.all.length, 151);
assert.equal(species.byIndex.get(0x54).name, 'PIKACHU');
const wild = readWild(rom);
const route1 = wild.find((a) => a.map === 12 && a.kind === 'grass');
assert.deepEqual(route1.slots.map((s) => [s.level, species.byIndex.get(s.species).name]).slice(0, 3),
  [[3, 'PIDGEY'], [4, 'PIDGEY'], [2, 'RATTATA']]);
const trainers = readTrainers(rom);
const brock = trainers.find((t) => t.label === 'BrockData');
assert.deepEqual(brock.party.map((p) => species.byIndex.get(p.species).name), ['GEODUDE', 'ONIX']);
const lance = trainers.find((t) => t.label === 'LanceData');
assert.equal(lance.party.at(-1).level, 62);
assert.equal(species.byIndex.get(lance.party.at(-1).species).name, 'DRAGONITE');

const special = readSpecialMoves(rom);
const brockMoves = special.find((e) => e.cls === brock.cls && e.number === 0);
assert.deepEqual(brockMoves.moves.map((m) => [m.slot, m.pos]), [[1, 2], [1, 3]]); // Onix: Bind, Bide
const moves = loadMoves(rom);
assert.equal(moves.byId.get(0x55).name, 'THUNDERBOLT');
const sets = readMovesets(rom, species);
const bulba = sets.find((s) => s.mon.name === 'BULBASAUR');
assert.deepEqual(bulba.start.map((m) => moves.byId.get(m.move).name), ['TACKLE', 'GROWL']);
assert.deepEqual(bulba.levelUp.map((m) => [m.level, moves.byId.get(m.move).name]).slice(0, 2), [[7, 'LEECH SEED'], [13, 'VINE WHIP']]);
const tmMoves = readTMs(rom);
assert.equal(moves.byId.get(tmMoves[0]).name, 'MEGA PUNCH');
assert.equal(moves.byId.get(tmMoves[50]).name, 'CUT');
const bulbaTMs = readCompat(rom, species.all.find((p) => p.name === 'BULBASAUR'));
assert.deepEqual([0, 2, 49, 50, 51].map((i) => bulbaTMs[i]), [false, true, true, true, false]); // MEGA PUNCH, SWORDS DANCE, SUBSTITUTE, CUT, FLY

const options = (wildMode, trainerMode, extra = {}) => ({
  seed: 'test',
  wild: { mode: wildMode, similarStrength: true, typeThemed: false, noLegendaries: true, ...extra },
  trainers: { mode: trainerMode, similarStrength: true, noLegendaries: true },
  moves: { mode: wildMode === 'random' ? 'random' : 'sameType', noGameBreaking: true, guaranteeDamaging: true },
  tms: { moves: 'random', compat: wildMode === 'random' ? 'random' : 'sameType', noGameBreaking: true, keepHMs: true },
});

for (const [w, t] of [['random', 'random'], ['area1to1', 'typeThemed'], ['global1to1', 'random']]) {
  const a = randomize(romBytes, sym, options(w, t));
  const b = randomize(romBytes, sym, options(w, t));
  assert.deepEqual(a.bytes, b.bytes, 'same seed, same ROM');
  const out = new Rom(a.bytes, sym);
  // only species bytes change, levels and structure stay
  const before = readWild(rom), after = readWild(out);
  assert.equal(after.length, before.length);
  after.forEach((area, i) => area.slots.forEach((s, j) => {
    assert.equal(s.level, before[i].slots[j].level);
    const p = species.byIndex.get(s.species);
    assert.ok(p, 'valid species');
    assert.ok(![144, 145, 146, 150, 151].includes(p.dex), 'no legendaries');
  }));
  // movesets: same levels, no repeats, a damaging first move, no banned moves
  readMovesets(out, species).forEach((s, i) => {
    const all = [...s.start, ...s.levelUp];
    const orig = [...sets[i].start, ...sets[i].levelUp];
    assert.deepEqual(all.map((m) => m.level), orig.map((m) => m.level));
    assert.equal(new Set(all.map((m) => m.move)).size, all.length, 'no repeated moves');
    assert.ok(moves.byId.get(all[0].move).damaging, 'damaging first move');
    assert.ok(all.every((m) => moves.byId.has(m.move) && ![0x31, 0x52, 0xa5].includes(m.move)));
  });
  // TMs: distinct, no HM repeats, HMs and HM compatibility unchanged
  const tmAfter = readTMs(out);
  assert.equal(new Set(tmAfter).size, tmAfter.length, 'distinct TM moves');
  assert.deepEqual(tmAfter.slice(NUM_TMS), tmMoves.slice(NUM_TMS));
  assert.ok(tmAfter.every((m) => moves.byId.has(m) && ![0x31, 0x52, 0xa5].includes(m)));
  for (const p of species.all) assert.deepEqual(readCompat(out, p).slice(NUM_TMS), readCompat(rom, p).slice(NUM_TMS), 'HM compatibility kept');
  const tAfter = readTrainers(out);
  assert.equal(tAfter.length, trainers.length);
  // custom moves survive only on unchanged party slots
  for (const e of readSpecialMoves(out)) {
    const t = tAfter.find((x) => x.cls === e.cls && x.number === e.number);
    const orig = trainers.find((x) => x.cls === e.cls && x.number === e.number);
    for (const m of e.moves) assert.equal(t.party[m.slot].species, orig.party[m.slot].species, 'custom moves on unchanged slots');
  }
  if (w === 'area1to1') for (const area of after) {
    const orig = before[after.indexOf(area)].slots.map((s) => s.species);
    const map = new Map();
    area.slots.forEach((s, j) => {
      if (map.has(orig[j])) assert.equal(map.get(orig[j]), s.species, 'area 1-to-1');
      map.set(orig[j], s.species);
    });
  }
  console.log(`${w}/${t}: ok, ${a.log.length} changes, e.g. ${a.log[0]} | ${a.log.find((l) => l.startsWith('BrockData'))} | ${a.log.find((l) => l.startsWith('moves PIKACHU'))}`);
}
console.log(`${trainers.length} trainers, ${wild.length} wild tables`);
