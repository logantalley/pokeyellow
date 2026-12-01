// Orchestrator: options in, randomized ROM bytes and a spoiler log out.
// Modes mirror Universal Pokemon Randomizer ZX's Gen 1 options.

import { Rom } from './rom.js';
import { makeRng } from './rng.js';
import { loadSpecies, TYPE_NAMES } from './species.js';
import { makePool, makePicker } from './pickers.js';
import { readWild, writeWild } from './wild.js';
import { readTrainers, writeTrainers, readSpecialMoves, writeSpecialMoves } from './trainers.js';
import { loadMoves, STRUGGLE, GAME_BREAKING } from './moves.js';
import { readMovesets, writeMovesets } from './movesets.js';

export const DEFAULT_OPTIONS = {
  seed: '',
  wild: { mode: 'unchanged', similarStrength: false, typeThemed: false, noLegendaries: true },
  trainers: { mode: 'unchanged', similarStrength: false, noLegendaries: true },
  moves: { mode: 'unchanged', noGameBreaking: true, guaranteeDamaging: true },
};

const SAME_TYPE_CHANCE = 0.5;

const TYPES = Object.keys(TYPE_NAMES).map(Number);

export function randomize(romBytes, symText, options) {
  const opts = { ...DEFAULT_OPTIONS, ...options };
  const rom = new Rom(romBytes, symText);
  const rng = makeRng(opts.seed || String(Date.now()));
  const species = loadSpecies(rom);
  const log = [];
  if (opts.wild.mode !== 'unchanged') randomizeWild(rom, rng, species, opts.wild, log);
  if (opts.trainers.mode !== 'unchanged') randomizeTrainers(rom, rng, species, opts.trainers, log);
  if (opts.moves.mode !== 'unchanged') randomizeMovesets(rom, rng, species, opts.moves, log);
  rom.fixChecksums();
  return { bytes: rom.bytes, log };
}

// a pool with at least `need` members: a random type when themed
function themedPool(rng, species, o, need) {
  if (!o.typeThemed) return makePool(species, o);
  for (let tries = 0; tries < 100; tries++) {
    const pool = makePool(species, { ...o, type: rng.pick(TYPES) });
    if (pool.length >= need) return pool;
  }
  return makePool(species, o);
}

function randomizeWild(rom, rng, species, o, log) {
  const areas = readWild(rom);
  const pick = makePicker(rng, o);
  const global = new Map();
  const usedGlobal = new Set();
  for (const area of areas) {
    const distinct = [...new Set(area.slots.map((s) => s.species))];
    const pool = themedPool(rng, species, o, distinct.length);
    const local = new Map();
    for (const slot of area.slots) {
      const current = species.byIndex.get(slot.species);
      if (!current) continue;
      let next;
      if (o.mode === 'random') next = pick(pool, current);
      else if (o.mode === 'area1to1') {
        if (!local.has(slot.species))
          local.set(slot.species, pick(pool, current, { avoid: new Set([...local.values()].map((p) => p.index)) }));
        next = local.get(slot.species);
      } else if (o.mode === 'global1to1') {
        if (!global.has(slot.species)) {
          const p = pick(makePool(species, o), current, { avoid: usedGlobal });
          global.set(slot.species, p);
          usedGlobal.add(p.index);
        }
        next = global.get(slot.species);
      }
      log.push(`wild map ${area.map} ${area.kind}: L${slot.level} ${current.name} -> ${next.name}`);
      slot.species = next.index;
    }
  }
  writeWild(rom, areas);
}

function randomizeTrainers(rom, rng, species, o, log) {
  const trainers = readTrainers(rom);
  const pick = makePicker(rng, o);
  const groupTypes = new Map();
  const usedGymTypes = new Set();
  const typeFor = (t) => {
    if (o.mode !== 'typeThemed') return null;
    if (!t.group) return rng.pick(TYPES);
    if (!groupTypes.has(t.group)) {
      let type = rng.pick(TYPES);
      if (t.group !== 'RIVAL')
        for (let i = 0; i < 50 && usedGymTypes.has(type); i++) type = rng.pick(TYPES);
      usedGymTypes.add(type);
      groupTypes.set(t.group, type);
    }
    return groupTypes.get(t.group);
  };
  for (const t of trainers) {
    const type = typeFor(t);
    const pool = makePool(species, { ...o, type });
    for (const mon of t.party) {
      const current = species.byIndex.get(mon.species);
      if (!current) continue;
      const next = pick(pool.length ? pool : makePool(species, o), current);
      log.push(`${t.label} #${t.number + 1}${type !== null ? ` (${TYPE_NAMES[type]})` : ''}: L${mon.level} ${current.name} -> ${next.name}`);
      mon.species = next.index;
    }
  }
  writeTrainers(rom, trainers);
  // custom moves are keyed by party slot: keep them only where the species stayed
  const special = readSpecialMoves(rom);
  for (const e of special) {
    const t = trainers.find((x) => x.cls === e.cls && x.number === e.number);
    const kept = e.moves.filter((m) => t?.party[m.slot]?.species === t?.party[m.slot]?.orig);
    if (kept.length < e.moves.length) log.push(`${t?.label ?? `class${e.cls}`} #${e.number + 1}: dropped ${e.moves.length - kept.length} custom moves`);
    e.moves = kept;
  }
  writeSpecialMoves(rom, special);
}

// every level-1 and level-up move, no repeats per species; "sameType" draws
// from the species' own types half the time
function randomizeMovesets(rom, rng, species, o, log) {
  const pool = loadMoves(rom).all.filter((m) => m.id !== STRUGGLE && !(o.noGameBreaking && GAME_BREAKING.has(m.id)));
  const sets = readMovesets(rom, species);
  for (const s of sets) {
    const used = new Set();
    const pickMove = (filter) => {
      let cands = pool.filter((m) => !used.has(m.id) && filter(m));
      if (o.mode === 'sameType' && rng.next() < SAME_TYPE_CHANCE) {
        const own = cands.filter((m) => s.mon.types.includes(m.type));
        if (own.length) cands = own;
      }
      const m = rng.pick(cands.length ? cands : pool.filter((x) => !used.has(x.id)));
      used.add(m.id);
      return m;
    };
    const slots = [...s.start, ...s.levelUp];
    const names = slots.map((slot, i) => {
      const m = pickMove(i === 0 && o.guaranteeDamaging ? (x) => x.damaging : () => true);
      slot.move = m.id;
      return `L${slot.level} ${m.name}`;
    });
    log.push(`moves ${s.mon.name}: ${names.join(', ')}`);
  }
  writeMovesets(rom, sets);
}
