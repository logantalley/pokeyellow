// IPS patch: "PATCH", records (3-byte offset, 2-byte size, data), "EOF".

const MAX_RECORD = 0xffff;
const EOF_OFFSET = 0x454f46; // an offset equal to "EOF" would end the patch

export function makeIps(before, after) {
  if (after.length !== before.length) throw new Error('ROM size changed');
  const out = [...'PATCH'].map((c) => c.charCodeAt(0));
  for (let i = 0; i < after.length;) {
    if (before[i] === after[i]) { i++; continue; }
    let start = i === EOF_OFFSET ? i - 1 : i;
    let end = i;
    // extend through short equal runs: a new record costs 5 bytes
    while (end < after.length && end - start < MAX_RECORD) {
      if (before[end] !== after[end]) { end++; continue; }
      let gap = end;
      while (gap < after.length && before[gap] === after[gap] && gap - end < 6) gap++;
      if (gap - end >= 6 || gap === after.length || gap - start > MAX_RECORD) break;
      end = gap;
    }
    out.push(start >> 16, (start >> 8) & 0xff, start & 0xff, (end - start) >> 8, (end - start) & 0xff);
    for (let j = start; j < end; j++) out.push(after[j]);
    i = end;
  }
  out.push(...[...'EOF'].map((c) => c.charCodeAt(0)));
  return new Uint8Array(out);
}

export function applyIps(bytes, patch) {
  const out = new Uint8Array(bytes);
  const tag = (o, s) => [...s].every((c, i) => patch[o + i] === c.charCodeAt(0));
  if (!tag(0, 'PATCH')) throw new Error('not an IPS patch');
  for (let o = 5; !tag(o, 'EOF');) {
    const off = (patch[o] << 16) | (patch[o + 1] << 8) | patch[o + 2];
    const size = (patch[o + 3] << 8) | patch[o + 4];
    o += 5;
    if (size) { out.set(patch.subarray(o, o + size), off); o += size; }
    else { out.fill(patch[o + 2], off, off + ((patch[o] << 8) | patch[o + 1])); o += 3; } // RLE
  }
  return out;
}
