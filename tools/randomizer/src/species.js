// Species table: internal index -> dex number, name, types, BST.

const NUM_DEX = 151;
const BASE_DATA_SIZE = 28;
const NAME_LENGTH = 10;
export const LEGENDARY_DEX = new Set([144, 145, 146, 150, 151]);

export const TYPE_NAMES = {
  0x00: 'Normal', 0x01: 'Fighting', 0x02: 'Flying', 0x03: 'Poison', 0x04: 'Ground',
  0x05: 'Rock', 0x07: 'Bug', 0x08: 'Ghost', 0x14: 'Fire', 0x15: 'Water',
  0x16: 'Grass', 0x17: 'Electric', 0x18: 'Psychic', 0x19: 'Ice', 0x1a: 'Dragon',
};

export function loadSpecies(rom) {
  const order = rom.symOffset('PokedexOrder');
  const stats = rom.symOffset('BaseStats');
  const names = rom.symOffset('MonsterNames');
  const all = [];
  for (let index = 1; index <= 190; index++) {
    const dex = rom.u8(order + index - 1);
    if (dex < 1 || dex > NUM_DEX) continue; // MissingNo slots
    const s = stats + (dex - 1) * BASE_DATA_SIZE;
    const bst = [1, 2, 3, 4, 5].reduce((sum, i) => sum + rom.u8(s + i), 0);
    const types = [...new Set([rom.u8(s + 6), rom.u8(s + 7)])];
    all.push({ index, dex, bst, types, name: decodeName(rom, names + (index - 1) * NAME_LENGTH) });
  }
  return {
    all,
    byIndex: new Map(all.map((p) => [p.index, p])),
    isLegendary: (p) => LEGENDARY_DEX.has(p.dex),
  };
}

function decodeName(rom, off) {
  let name = '';
  for (let i = 0; i < NAME_LENGTH; i++) {
    const c = rom.u8(off + i);
    if (c === 0x50) break;
    if (c >= 0x80 && c <= 0x99) name += String.fromCharCode(65 + c - 0x80);
    else if (c === 0xef) name += '♂';
    else if (c === 0xf5) name += '♀';
    else if (c === 0xe8) name += '.';
    else if (c === 0xe0) name += "'";
    else if (c === 0xe3) name += '-';
    else name += '?';
  }
  return name;
}
