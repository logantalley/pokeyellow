"""KEP=1 (with the DX build): the imported moves are wired into every move
table, and each one works in a battle."""

import re

import pytest

from rando_ref import ROOT

NEW = re.findall(r'const (\w+)', (ROOT / 'constants/kep_move_constants.asm').read_text())
NAMES = re.findall(r'li "(.*)"', (ROOT / 'data/kep/move_names.asm').read_text())
FIRST = 0xa5  # after SUBSTITUTE, as in KEP
STRUGGLE = FIRST + len(NEW)
PIKACHU, RATTATA = 0x54, 0xa5


def decode(b):
    return chr(b - 0x80 + ord('A')) if 0x80 <= b <= 0x99 else {0x7f: ' ', 0xe3: '-'}.get(b, '?')


@pytest.fixture(scope='module')
def kep(kep_dx):
    return kep_dx


def test_move_tables(kep):
    rows = [kep.rom_byte('Moves', i * 6) for i in range(STRUGGLE)]
    assert rows == list(range(1, STRUGGLE + 1))  # each row's animation is its own id
    names, cur, i = [], '', 0
    while len(names) < STRUGGLE:
        b = kep.rom_byte('MoveNames', i)
        i += 1
        if b == 0x50:
            names.append(cur)
            cur = ''
        else:
            cur += decode(b)
    assert names[FIRST - 1:STRUGGLE - 1] == NAMES
    assert names[-1] == 'STRUGGLE'
    assert len(NEW) == 22


@pytest.fixture(scope='module')
def battle_ready(kep):
    kep.restore(kep.power_on)
    kep.new_game(False)
    kep.give_mon(PIKACHU, 30)
    return kep.snapshot()


@pytest.mark.parametrize('move', NEW)
def test_move_in_battle(kep, battle_ready, move):
    """use the move against a wild Rattata: its name shows, its animation
    and effect finish, and the battle carries on"""
    e = kep
    e.restore(battle_ready)
    e.m[e.addr('wPartyMon1Moves')] = FIRST + NEW.index(move)
    e.m[e.addr('wPartyMon1PP')] = 10
    e.wild_battle(RATTATA, 3)
    name = NAMES[NEW.index(move)]
    used = shown = False
    for _ in range(150):
        if used and (e.screen_has('FIGHT') or not e['wIsInBattle']):
            break
        if e.screen_has('FIGHT'):
            e.press('a', 20)
            e.press('a', 4)
            used = True
            for _ in range(60):
                e.wait(4)
                shown = shown or e.screen_has(f'used {name}')
        else:
            e.press('a', 30)
    else:
        pytest.fail('battle did not come back to the menu or end')
    assert used and shown
