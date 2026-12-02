"""Walking into a connected map: the palettes end up as a full load of that
map gives, and (Polished builds) the walk doesn't stall for the stock
palette reload."""

import pytest

from maps import maps

MAPS = {m[1]: m for m in maps()}
# (from, start position, direction, to): DX roof colors change on all of these
CROSSINGS = [
    ('ROUTE_1', (1, 1), 'up', 'VIRIDIAN_CITY'),
    ('CERULEAN_CITY', (38, 13), 'right', 'ROUTE_9'),
    ('FUCHSIA_CITY', (1, 17), 'left', 'ROUTE_18'),
]


def bg_pals(e):
    out = []
    for i in range(64):
        e.m[0xff68] = i
        out.append(e.m[0xff69])
    return bytes(out)


def enter(e, const, pos=None):
    m = MAPS[const]
    e.enter_map(m[0], m[3], m[4], m[5], pos)
    e.wait(200)


@pytest.mark.parametrize('src,pos,direction,dst', CROSSINGS, ids=[f'{c[0]}-{c[3]}' for c in CROSSINGS])
@pytest.mark.parametrize('build', ['default', 'polished_yellow', 'polished_yellow_dx'])
def test_crossing(build, request, src, pos, direction, dst):
    e = request.getfixturevalue(build)
    if not hasattr(e, 'pallet'):
        e.restore(e.power_on)
        e.to_pallet(None if build == 'default' else False)
        e.pallet = e.snapshot()
    e.restore(e.pallet)
    enter(e, dst)
    full = bg_pals(e)

    e.restore(e.pallet)
    enter(e, src, pos)
    moving = []
    e.pb.button_press(direction)
    for _ in range(60):
        scroll = e.m[0xff42], e.m[0xff43]
        e.wait()
        moving.append((e.m[0xff42], e.m[0xff43]) != scroll)
    e.pb.button_release(direction)
    e.wait(60)
    assert e['wCurMap'] == MAPS[dst][0], 'did not cross'
    assert bg_pals(e) == full, 'palettes differ from a full load of the map'
    walk = ''.join('x' if m else '.' for m in moving).strip('.')  # until the walk ends
    stall = max(len(run) for run in walk.split('x'))
    if build != 'default':  # the stock game stalls 7-8 frames here; the map reload itself takes 3-5
        assert stall <= 5, f'the walk stalled {stall} frames'
