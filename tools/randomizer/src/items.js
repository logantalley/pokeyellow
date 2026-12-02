// Items: ball items in map objects (*_Object), hidden items
// (HiddenEventMaps -> HiddenItems events) and mart lists (*Clerk[n]Text).

import { decodeList } from './text.js';

const NUM_ITEMS = 0x53;
export const HM01 = 0xc4;
export const TM01 = 0xc9;
const NUM_TMS = 50;
const ITEM_FLAG = 0x80, TRAINER_FLAG = 0x40;
const TX_SCRIPT_MART = 0xfe;

export function loadItems(rom) {
  const names = decodeList(rom, 'ItemNames', NUM_ITEMS);
  const keyFlags = rom.symOffset('KeyItemFlags');
  const all = [];
  for (let id = 1; id <= NUM_ITEMS; id++) {
    const key = Boolean(rom.u8(keyFlags + ((id - 1) >> 3)) & (1 << ((id - 1) & 7)));
    const p = rom.symOffset('ItemPrices') + (id - 1) * 3;
    const free = !rom.u8(p) && !rom.u8(p + 1) && !rom.u8(p + 2);
    if (names[id - 1] !== '?????') all.push({ id, name: names[id - 1], key, free });
  }
  for (let i = 0; i < NUM_TMS; i++) all.push({ id: TM01 + i, name: `TM${String(i + 1).padStart(2, '0')}`, key: false, free: false });
  const byId = new Map(all.map((x) => [x.id, x]));
  return { all, byId, name: (id) => byId.get(id)?.name ?? (id >= HM01 && id < TM01 ? `HM0${id - HM01 + 1}` : `item${id}`) };
}

// item balls: border block, warps (4 bytes), signs (3), objects (6, +1 item, +2 trainer)
export function readFieldItems(rom) {
  const out = [];
  for (const name of rom.syms.keys()) {
    if (!name.endsWith('_Object')) continue;
    let o = rom.symOffset(name) + 1;
    o += 1 + rom.u8(o) * 4;
    o += 1 + rom.u8(o) * 3;
    const count = rom.u8(o++);
    for (let i = 0; i < count; i++) {
      const flags = rom.u8(o + 5);
      o += 6;
      if (flags & TRAINER_FLAG) o += 2;
      else if (flags & ITEM_FLAG) out.push({ map: name.slice(0, -7), off: o, item: rom.u8(o++) });
    }
  }
  return out;
}

// hidden events: y, x, argument, bank, address
export function readHiddenItems(rom) {
  const fn = rom.sym('HiddenItems');
  const out = [];
  for (let m = rom.symOffset('HiddenEventMaps'); rom.u8(m) !== 0xff; m += 3) {
    for (let o = rom.ptr(m + 1); rom.u8(o) !== 0xff; o += 6)
      if (rom.u8(o + 3) === fn.bank && rom.u16(o + 4) === fn.addr) out.push({ map: rom.u8(m), off: o + 2, item: rom.u8(o + 2) });
  }
  return out;
}

// "TX_SCRIPT_MART, count, items..., -1"
export function readMarts(rom) {
  const out = [];
  for (const name of rom.syms.keys()) {
    if (!/Clerk\d?Text$/.test(name)) continue;
    const o = rom.symOffset(name);
    const n = rom.u8(o + 1);
    if (rom.u8(o) !== TX_SCRIPT_MART || !n || rom.u8(o + 2 + n) !== 0xff) continue;
    out.push({ name: name.replace(/Text$/, ''), off: o + 2, items: Array.from({ length: n }, (_, i) => rom.u8(o + 2 + i)) });
  }
  return out;
}

export function writeItems(rom, slots) {
  for (const s of slots) rom.set8(s.off, s.item);
}

export function writeMarts(rom, marts) {
  for (const m of marts) m.items.forEach((id, i) => rom.set8(m.off + i, id));
}
