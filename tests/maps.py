"""Map list from the source: (id, constant, Name, warp count, width, height)."""

import re

from rando_ref import ROOT


def maps():
    ids, dims = {}, {}
    consts = re.finditer(r'^\tmap_const (\w+),\s*(\d+),\s*(\d+)', (ROOT / 'constants/map_constants.asm').read_text(), re.M)
    for n, m in enumerate(consts):
        ids[m.group(1)] = n
        dims[m.group(1)] = int(m.group(2)), int(m.group(3))
    out = []
    for path in sorted((ROOT / 'data/maps/headers').glob('*.asm')):
        m = re.search(r'map_header (\w+), (\w+),', path.read_text())
        name, const = m.groups()
        objects = (ROOT / f'data/maps/objects/{name}.asm').read_text()
        out.append((ids[const], const, name, len(re.findall(r'^\twarp_event', objects, re.M)), *dims[const]))
    return sorted(out)
