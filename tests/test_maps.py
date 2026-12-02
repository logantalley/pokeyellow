"""Every map: enter it (by RAM, as a script warp does), let it run, and check
that it loaded, nothing crashed, VRAM shows what the game drew, GBC colors
match, and the background matches the saved hash (tests/golden/maps_<build>.json;
refresh with UPDATE_GOLDEN=1): the visible tiles, their attributes and
graphics, and the BG palettes they use. Sprites are left out, as wandering NPCs move
with any timing change."""

import hashlib
import json
import os
from pathlib import Path

import pytest

from gbc_check import mismatches
from maps import maps
from screen_check import stale_tiles

BUILDS = ['default', 'polished_yellow', 'polished_yellow_dx']
GOLDEN = Path(__file__).resolve().parent / 'golden'
OUT = Path(__file__).resolve().parent / 'out'
MAPS = maps()
RST38 = 0x38  # every rst vector is unused: executing $0038 means a crash

# DX bugs these tests found, fixed separately; strict, so a fix shows up
KNOWN = {}


def bg_hash(e):
    m = e.m
    lcdc, scx, scy, wy = m[0xff40], m[0xff43], m[0xff42], m[0xff4a]
    data, tiles = bytearray(), set()
    for r in range(18):
        for c in range(20):
            if lcdc & 0x20 and r * 8 >= wy:
                a = (0x9c00 if lcdc & 0x40 else 0x9800) + (r - wy // 8) * 32 + c
            else:
                a = (0x9c00 if lcdc & 0x08 else 0x9800) + ((scy // 8 + r) % 32) * 32 + (scx // 8 + c) % 32
            data += bytes((m[0, a], m[1, a]))
            tiles.add((m[0, a], m[1, a] >> 3 & 1))
    pals = sorted({attr & 7 for attr in data[1::2]})  # the palettes in use
    for t, bank in sorted(tiles):
        base = 0x8000 + t * 16 if lcdc & 0x10 or t >= 0x80 else 0x9000 + t * 16
        data += bytes(m[bank, base + i] for i in range(16))
    for pal in pals:
        for i in range(pal * 8, pal * 8 + 8):
            m[0xff68] = i
            data.append(m[0xff69])
    return hashlib.md5(data).hexdigest()


@pytest.fixture(scope='module', params=BUILDS)
def pallet(request):
    e = request.getfixturevalue(request.param)
    e.restore(e.power_on)
    e.to_pallet(None if request.param == 'default' else False)
    e.pallet = e.snapshot()
    crashes = []
    e.pb.hook_register(0, RST38, lambda _: crashes.append(1), None)
    e.crashes = crashes
    path = GOLDEN / f'maps_{e.name}.json'
    e.hashes = json.loads(path.read_text()) if path.exists() else {}
    e.new_hashes = {}
    yield e
    e.pb.hook_deregister(0, RST38)
    if os.environ.get('UPDATE_GOLDEN') or not path.exists():
        path.write_text(json.dumps(dict(sorted({**e.hashes, **e.new_hashes}.items())), indent=0) + '\n')


@pytest.mark.parametrize('mapid,const,name,warps,width,height', MAPS, ids=[m[1] for m in MAPS])
def test_map(pallet, request, mapid, const, name, warps, width, height):
    e = pallet
    if (e.name, const) in KNOWN:
        request.applymarker(pytest.mark.xfail(reason=KNOWN[e.name, const], strict=True))
    e.restore(e.pallet)
    e.crashes.clear()
    e.enter_map(mapid, warps, width, height)
    e.wait(240)
    assert e['wCurMap'] == mapid, 'map did not load'
    assert not e.crashes, 'crashed (rst $38)'
    assert not stale_tiles(e), 'VRAM tiles differ from the screen buffer'
    if 'dx' in e.name:
        assert mismatches(e) == 0, 'tiles with the wrong GBC palette'
    img = e.pb.screen.image.convert('RGB')
    h = bg_hash(e)
    # then walk: rows and columns redrawn as the screen scrolls
    for direction in ['down', 'up', 'left', 'right']:
        e.step(direction, 2)
        e.wait(20)
        if e['wCurMap'] != mapid or e['wIsInBattle'] or e.crashes:
            break  # warped or a battle: the checks above don't apply
        if e.tilemap()[12 * 20] == 0x79:
            break  # text (a trainer saw us): letters print over several frames
        assert not stale_tiles(e), f'walking {direction}: VRAM tiles differ from the screen buffer'
        if 'dx' in e.name:
            assert mismatches(e) == 0, f'walking {direction}: tiles with the wrong GBC palette'
    assert not e.crashes, 'crashed (rst $38)'
    e.new_hashes[const] = h
    old = e.hashes.get(const)
    if old and old != h and not os.environ.get('UPDATE_GOLDEN'):
        OUT.mkdir(exist_ok=True)
        img.save(OUT / f'{e.name}_{const}.png')
        pytest.fail(f'background differs from the saved hash; see tests/out/{e.name}_{const}.png')
