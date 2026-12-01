// Moves table: id -> effect, power, type, accuracy, PP, name.

import { decodeList } from './text.js';

const MOVE_SIZE = 6;
const NUM_ATTACKS = 165;
export const STRUGGLE = 0xa5;
const SPECIAL_DAMAGE = 0x29; // Seismic Toss, Sonic Boom, Dragon Rage...
const OHKO = 0x26;
// fixed damage that wins the early game (UPR ZX's "game-breaking" moves)
export const GAME_BREAKING = new Set([0x31, 0x52]); // SONICBOOM, DRAGON_RAGE

export function loadMoves(rom) {
  const table = rom.symOffset('Moves');
  const names = decodeList(rom, 'MoveNames', NUM_ATTACKS);
  const all = [];
  for (let id = 1; id <= NUM_ATTACKS; id++) {
    const o = table + (id - 1) * MOVE_SIZE;
    const effect = rom.u8(o + 1), power = rom.u8(o + 2);
    all.push({
      id, effect, power, type: rom.u8(o + 3), name: names[id - 1],
      damaging: power > 1 && effect !== SPECIAL_DAMAGE && effect !== OHKO,
    });
  }
  return { all, byId: new Map(all.map((m) => [m.id, m])) };
}
