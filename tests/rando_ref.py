"""Python model of engine/randomizer/randomizer.asm, built from the source data."""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'tools'))
import rando_tiers  # noqa: E402

LEGENDARIES = {144, 145, 146, 150, 151}
TIER = 16
OPT_TRAINERS, OPT_ITEMS, OPT_LEGENDARIES = 4, 8, 16


def xorshift(x):
    x ^= (x << 7) & 0xffff
    x ^= x >> 9
    x ^= (x << 8) & 0xffff
    return x


def rando_hash(seed, *context):
    h = seed
    for b in context:
        h = (h & 0xff00) | ((h ^ b) & 0xff)
        if not h:
            h = 1
        h = xorshift(xorshift(h))
    return h


def key_items():
    """item ids whose KeyItemFlags bit is TRUE"""
    bits = re.findall(r'dbit (TRUE|FALSE)', (ROOT / 'data/items/key_items.asm').read_text())
    return {i + 1 for i, b in enumerate(bits) if b == 'TRUE'}


class Ref:
    def __init__(self, dex_order):
        """dex_order[index - 1] = dex number (PokedexOrder; 0 for MissingNo.)"""
        self.to_dex = dex_order
        self.to_index = {d: i + 1 for i, d in enumerate(dex_order) if d}
        self.by_bst = [num for _, num, _ in sorted(rando_tiers.load())]
        self.rank = {d: r for r, d in enumerate(self.by_bst)}
        self.top = (len(self.by_bst) - 1) & -TIER

    def tier(self, index):
        r = self.rank[self.to_dex[index - 1]]
        base = r & -TIER
        return base, (TIER if base < self.top else len(self.by_bst) - self.top), r & (TIER - 1)

    @staticmethod
    def allowed(dex, opts):
        return opts & OPT_LEGENDARIES or dex not in LEGENDARIES

    def same(self, seed, index, opts):
        base, size, pos = self.tier(index)
        hi, lo = seed >> 8, seed & 0xff
        a = (hi & 15) | 1 if size == TIER else hi % 6 + 1
        b = (lo + base) % 256 % size
        while True:
            pos = (b + a * pos) % size
            dex = self.by_bst[base + pos]
            if self.allowed(dex, opts):
                return self.to_index[dex]

    def random(self, seed, index, opts, *context):
        base, size, _ = self.tier(index)
        h = rando_hash(seed, *context)
        while True:
            dex = self.by_bst[base + (h & 0xff) % size]
            if self.allowed(dex, opts):
                return self.to_index[dex]
            h = xorshift(h)

    def wild(self, seed, opts, mapid, slot, index):
        mode = opts & 3
        if mode == 1:
            return self.same(seed, index, opts)
        if mode == 2:
            return self.random(seed, index, opts, 1, mapid, slot)
        return index

    def trainer(self, seed, opts, cls, no, slot, index):
        return self.random(seed, index, opts, 2 | slot << 4, cls, no) if opts & OPT_TRAINERS else index
