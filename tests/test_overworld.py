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


@pytest.mark.parametrize('pace', [22, 30, 36])  # frames per key: the races depend on timing
@pytest.mark.parametrize('keys', [START_MENU, OPTIONS, SAVE_PROMPT, PARTY], ids=['start', 'options', 'save', 'party'])
def test_gbc_tile_colors_match(dx, keys, pace, request):
    """every frame, on-screen tiles use the palettes GBC colorization chose
    (before #30, leaving the party screen showed ~15 frames of wrong colors)"""
    if keys is SAVE_PROMPT:
        # known: while the main thread is busy drawing the YES/NO box, the auto
        # BG transfer is held at most 2 V-blanks, then goes a frame before its
        # colors. timing-dependent; to fix with the DX V-blank budget.
        request.applymarker(pytest.mark.xfail(reason='known DX save-prompt race', strict=False))
    dx.restore(dx.bedroom)
    assert play(dx, keys * 2, frames=pace) == (0, 0)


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


@pytest.mark.parametrize('build', ['polished_yellow', 'polished_yellow_dx'])
def test_no_oam_dma_mid_screen(build, request):
    """after a long `di` (Pikachu's cry when Oak stops you), V-blank starts while
    the screen is drawn; an OAM DMA then would split sprites in half (#38)"""
    e = request.getfixturevalue(build)
    e.restore(e.power_on)
    b, a = e.sym['VBlankOAM']
    call = next(a + i for i in range(16) if e.rom_byte('VBlankOAM', i) == 0xd4)  # call nc, hDMARoutine
    late, torn = [], []

    def check(_):
        ly = e.m[0xff44]
        if 8 <= ly < 144:
            late.append(ly)
            if not e.pb.register_file.F & 0x10:  # no carry: DMA
                torn.append(ly)
    e.pb.hook_register(b, call, check, None)
    try:
        e.to_oak(False)
        for _ in range(60):
            e.press('a', 30)
    finally:
        e.pb.hook_deregister(b, call)
    assert late, 'the scene should start a V-blank late'
    assert not torn
