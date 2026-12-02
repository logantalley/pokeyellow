// Game text -> string (enough of the charmap for names).

const SPECIAL = { 0x7f: ' ', 0xe0: "'", 0xe3: '-', 0xba: 'é', 0xe8: '.', 0xef: '♂', 0xf5: '♀' };

export function decodeText(rom, off, max) {
  let s = '';
  for (let i = 0; i < max; i++) {
    const c = rom.u8(off + i);
    if (c === 0x50) break;
    if (c >= 0x80 && c <= 0x99) s += String.fromCharCode(65 + c - 0x80);
    else if (c >= 0xa0 && c <= 0xb9) s += String.fromCharCode(97 + c - 0xa0);
    else if (c >= 0xf6) s += String(c - 0xf6);
    else s += SPECIAL[c] ?? '?';
  }
  return s;
}

// "name@name@..." lists such as MoveNames
export function decodeList(rom, symbol, count) {
  const out = [];
  for (let o = rom.symOffset(symbol); out.length < count; o++) {
    const start = o;
    while (rom.u8(o) !== 0x50) o++;
    out.push(decodeText(rom, start, o - start));
  }
  return out;
}
