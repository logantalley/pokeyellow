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


def species_indexes():
    import re
    consts = re.findall(r'const (\w+)\s*; \$([0-9A-F]+)', (ROOT / 'constants/pokemon_constants.asm').read_text())
    return sorted(int(h, 16) for name, h in consts if name not in ('NO_MON',))


def pic(e, title, idx, offset):
    """decompress a mon's front ($0b) or back ($0d) pic; the sprite buffers"""
    e.restore(title)
    e['wCurSpecies'] = idx
    e['wCurPartySpecies'] = idx
    e.call('GetMonHeader', lambda: 1)
    e['wCurPartySpecies'] = idx  # the call's return path runs GivePokemon
    return e.call('UncompressMonSprite', lambda: bytes(e.m[0, 0xa000 + i] for i in range(0x498)),
                  regs={'HL': offset}, frames=200)


def test_pics_from_base_stats_banks(kep, polished_yellow_dx):
    """KEP=1 takes each pic's bank from base stats (so new species' pics can
    go anywhere): every pic decompresses as with Yellow's index-range banks"""
    out = {}
    for e in (polished_yellow_dx, kep):
        e.restore(e.power_on)
        e.boot_to_title()
        title = e.snapshot()
        out[e.name] = {(i, off): pic(e, title, i, off) for i in species_indexes()
                       for off in ((0x0b,) if i in (0xb6, 0xb7, 0xb8) else (0x0b, 0x0d))}  # fossils, ghost: front only
    a, b = out.values()
    assert len(a) == 2 * 151 + 3
    assert [k for k in a if a[k] is None or a[k] != b[k]] == []


def names(e, list_type, indexes):
    e.restore(e.power_on)
    e.boot_to_title()
    title = e.snapshot()
    got = []
    for i in indexes:
        e.restore(title)
        e['wNameListIndex'] = i
        e['wNameListType'] = list_type
        e['wPredefBank'] = e.sym[{1: 'MonsterNames', 2: 'MoveNames', 4: 'ItemNames'}[list_type]][0]
        name = e.call('GetName', lambda: bytes(e.read('wNameBuffer', 13)))
        got.append(name.split(b'\x50')[0])  # up to the terminator
    return got


@pytest.mark.parametrize('list_type,indexes', [
    (1, list(range(1, 0xbf))),     # MONSTER_NAME
    (2, list(range(1, 0xa5))),     # MOVE_NAME, up to SUBSTITUTE (KEP's moves come next)
    (4, [1, 0x14, 0xc4, 0xc9, 0xfa]),  # ITEM_NAME: HM01, TM01, TM50 stay machine names
], ids=['species', 'moves', 'items'])
def test_get_name(kep, polished_yellow_dx, list_type, indexes):
    """KEP=1's GetName gives TM/HM names to items only (KEP's species go past
    HM01); every name is the same as without KEP"""
    assert names(kep, list_type, indexes) == names(polished_yellow_dx, list_type, indexes)
