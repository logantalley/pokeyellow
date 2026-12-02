// ROM access by symbol: build pokeyellow (or use pret's .sym for the
// original ROM) and pass the .sym so no offsets are hard-coded.

export const BANK_SIZE = 0x4000;

export function parseSym(text) {
  const syms = new Map();
  for (const line of text.split('\n')) {
    const m = /^([0-9a-f]{2}):([0-9a-f]{4}) (\S+)/i.exec(line.trim());
    if (m) syms.set(m[3], { bank: parseInt(m[1], 16), addr: parseInt(m[2], 16) });
  }
  return syms;
}

export class Rom {
  constructor(bytes, symText) {
    this.bytes = new Uint8Array(bytes).slice(); // a copy, even of an ArrayBuffer
    this.syms = parseSym(symText);
  }

  sym(name) {
    const s = this.syms.get(name);
    if (!s) throw new Error(`symbol not found: ${name}`);
    return s;
  }

  // file offset of a banked address
  offset(bank, addr) {
    return addr < BANK_SIZE ? addr : bank * BANK_SIZE + (addr - BANK_SIZE);
  }

  symOffset(name) {
    const { bank, addr } = this.sym(name);
    return this.offset(bank, addr);
  }

  // first symbol after `name` in the same bank (end of a data block)
  symEnd(name) {
    const { bank, addr } = this.sym(name);
    let end = Infinity;
    for (const s of this.syms.values())
      if (s.bank === bank && s.addr > addr && s.addr < end) end = s.addr;
    return this.offset(bank, end);
  }

  u8(off) { return this.bytes[off]; }
  u16(off) { return this.bytes[off] | (this.bytes[off + 1] << 8); }
  set8(off, v) { this.bytes[off] = v; }

  // pointer at `off`, in the same bank as `off`
  ptr(off) {
    return this.offset(Math.floor(off / BANK_SIZE), this.u16(off));
  }

  fixChecksums() {
    const b = this.bytes;
    let h = 0;
    for (let i = 0x134; i <= 0x14c; i++) h = (h - b[i] - 1) & 0xff;
    b[0x14d] = h;
    let g = 0;
    for (let i = 0; i < b.length; i++) if (i !== 0x14e && i !== 0x14f) g = (g + b[i]) & 0xffff;
    b[0x14e] = g >> 8;
    b[0x14f] = g & 0xff;
  }
}
