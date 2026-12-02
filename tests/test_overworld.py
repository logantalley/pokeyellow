"""Overworld regressions: GBC colors and 60 fps scrolling."""

import pytest

from gbc_check import play

PIKACHU = 0x54
START_MENU = ['start', 'down', 'b', 'start', 'b']
OPTIONS = ['start', 'down', 'down', 'down', 'down', 'a', 'b', 'b']
SAVE_PROMPT = ['start', 'down', 'down', 'down', 'a', 'b', 'b', 'b']
PARTY = ['start', 'a', 'a', 'b', 'b', 'b', 'b']


@pytest.fixture(scope='module')
def dx(polished_yellow_dx):
    e = polished_yellow_dx
    e.restore(e.power_on)
    e.new_game(False)
    e.give_mon(PIKACHU, 5)
    e.bedroom = e.snapshot()
    return e


@pytest.mark.parametrize('keys', [START_MENU, OPTIONS, SAVE_PROMPT, PARTY], ids=['start', 'options', 'save', 'party'])
def test_gbc_tile_colors_match(dx, keys):
    """every frame, on-screen tiles use the palettes GBC colorization chose
    (before #30, leaving the party screen showed ~15 frames of wrong colors)"""
    dx.restore(dx.bedroom)
    assert play(dx, keys * 2, frames=30) == (0, 0)


def scroll_steps(e):
    steps = []
    e.pb.button_press('left')
    for _ in range(40):
        x = e.m[0xff43]
        e.wait()
        steps.append((x - e.m[0xff43]) % 256)
    e.pb.button_release('left')
    return steps


@pytest.mark.parametrize('build,fps60', [('default', False), ('polished_yellow', True), ('polished_yellow_dx', True)])
def test_walking_scroll(build, fps60, request):
    e = request.getfixturevalue(build)
    e.restore(e.power_on)
    e.new_game(None if build == 'default' else False)
    steps = scroll_steps(e)
    assert sum(steps) == 32  # two tiles of 16 px
    assert max(steps) == (1 if fps60 else 2)
