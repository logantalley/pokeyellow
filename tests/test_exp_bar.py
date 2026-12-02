"""EXP_BAR=1 (both Polished builds): the battle EXP bar."""

import pytest

PIKACHU, RATTATA = 0x54, 0xa5
BAR = 0xc0  # tile IDs $c0 (empty) to $c8 (8 px)
L10, L11 = 1000, 1331  # Pikachu: medium fast, n^3


def battle(e, frac):
    e.restore(e.power_on)
    e.new_game(False)
    e.give_mon(PIKACHU, 10)
    exp = int(L10 + frac * (L11 - L10))
    a = e.addr('wPartyMon1Exp')
    e.m[a], e.m[a + 1], e.m[a + 2] = exp >> 16, exp >> 8 & 0xff, exp & 0xff
    e.wild_battle(RATTATA, 2)
    for _ in range(60):
        if e['wIsInBattle'] and e.screen_has('FIGHT'):
            return
        e.press('a', 20)
    pytest.fail('no battle menu')


def bar_pixels(e):
    tiles = e.tilemap()[11 * 20 + 10:11 * 20 + 18]
    assert all(BAR <= t <= BAR + 8 for t in tiles), 'not EXP bar tiles'
    return sum(t - BAR for t in tiles)


def bar_tiles_loaded(e):
    """VRAM $8c00 holds the bar's 9 tiles (font reloads must not clobber them)"""
    b, a = e.sym['EXPBarGraphics']
    src = [e.rom[b * 0x4000 + a - 0x4000 + i] for i in range(9 * 16)]
    return [e.m[0, 0x8c00 + i] for i in range(9 * 16)] == src


@pytest.mark.parametrize('build', ['polished_yellow', 'polished_yellow_dx'])
def test_bar_shows_exp(build, request):
    e = request.getfixturevalue(build)
    battle(e, 0.5)
    assert abs(bar_pixels(e) - 32) <= 1
    assert bar_tiles_loaded(e)
    # the party menu and back: the font reload mustn't clobber the bar tiles
    e.press('down', 10)
    e.press('a', 60)
    e.press('b', 60)
    e.press('b', 60)
    assert bar_tiles_loaded(e)
    assert abs(bar_pixels(e) - 32) <= 1


@pytest.mark.parametrize('build', ['polished_yellow', 'polished_yellow_dx'])
def test_bar_level_up(build, request):
    """win from 97%: the bar fills, the level up is shown right (the HUD,
    HP and the party mon's level), and the bar refills from empty"""
    e = request.getfixturevalue(build)
    battle(e, 0.97)
    full = grew = False
    for _ in range(80):
        if e['wIsInBattle'] and e.screen_has('FIGHT'):
            e.press('a', 20)
            e.press('a', 4)
            continue
        for _ in range(30):
            e.wait()
            if e.screen_has('grew'):
                grew = True
            if not grew and e['wBattleMonLevel'] == 11 and e.tilemap()[11 * 20 + 10] == BAR + 8:
                full = True
        if grew and e.screen_has('learn'):
            break
        e.pb.button('a', 3)
    assert full, 'the bar was not full before the level-up text'
    assert grew
    assert e['wBattleMonLevel'] == 11
    lvl = e.addr('wPartyMon1') + 0x21  # MON_LEVEL
    assert e.m[lvl] == 11, 'party mon level'
    hp = e.m[e.addr('wBattleMonHP')] << 8 | e.m[e.addr('wBattleMonHP') + 1]
    maxhp = e.m[e.addr('wBattleMonMaxHP')] << 8 | e.m[e.addr('wBattleMonMaxHP') + 1]
    assert 28 < maxhp < 40 and hp == maxhp
    # exp 1331 + 6 over level 11 (11^3 .. 12^3 = 1331 .. 1728): a sliver
    assert bar_pixels(e) <= 2
