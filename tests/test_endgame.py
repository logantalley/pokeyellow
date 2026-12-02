"""The Elite Four, the Champion and the Hall of Fame, played through with the
real room scripts. The team is set by RAM: a level 100 Mewtwo with Psychic
(63 PP) and 999 HP, healed between battles; all badges."""

import pytest

MEWTWO, PSYCHIC = 0x83, 0x5e
LORELEIS_ROOM, BRUNOS_ROOM, AGATHAS_ROOM = 0xf5, 0xf6, 0xf7
LANCES_ROOM, CHAMPIONS_ROOM, HALL_OF_FAME = 0x71, 0x78, 0x76
INDIGO_PLATEAU_LOBBY = 0xae
S_HALL_OF_FAME = 0xa598  # SRAM bank 0: first team, first mon: species, level


def w16(e, label, v):
    e.m[e.addr(label)], e.m[e.addr(label) + 1] = v >> 8, v & 0xff


def heal(e):
    w16(e, 'wPartyMon1HP', 999)
    w16(e, 'wPartyMon1MaxHP', 999)
    for i in range(4):
        e.m[e.addr('wPartyMon1PP') + i] = 63


def settle(e, presses=800):
    """press A through text and battles (FIGHT, first move) until the player
    has control; returns (battled, won)"""
    battled = won = False
    for _ in range(presses):
        if e['wIsInBattle']:
            battled = True
            e.press('a', 20)
            if e.screen_has('FIGHT'):
                e.press('a', 20)
        elif e.idle():
            return battled, battled and e['wBattleResult'] == 0
        else:
            e.press('a', 20)
    pytest.fail('stuck: no control after the text or battle')


def talk(e, x, y):
    e.walk_to(x, y + 1)
    e.step('up')
    e.press('a', 30)
    return settle(e)


@pytest.mark.parametrize('build', ['default', 'polished_yellow', 'polished_yellow_dx', 'kep_dx'])
def test_elite_four_and_hall_of_fame(build, request):
    e = request.getfixturevalue(build)
    e.restore(e.power_on)
    e.new_game(None if build == 'default' else False)
    e.give_mon(MEWTWO, 100)
    for i in range(4):
        e.m[e.addr('wPartyMon1Moves') + i] = PSYCHIC
    heal(e)
    e['wObtainedBadges'] = 0xff
    e['wRivalStarter'] = 1  # set in Oak's lab: picks the Champion's team

    seen = {}
    for label in ['AnimateHallOfFame', 'HallOfFamePC', 'Credits', 'PrepareTitleScreen']:
        b, a = e.sym[label]
        e.pb.hook_register(b, a, lambda _, l=label: seen.setdefault(l, e['wCurMap']), None)
    try:
        e.enter_map(LORELEIS_ROOM, 1, 5, 6)
        e['wLastMap'] = INDIGO_PLATEAU_LOBBY
        e.wait(200)
        for room in [LORELEIS_ROOM, BRUNOS_ROOM, AGATHAS_ROOM]:
            assert e['wCurMap'] == room
            assert talk(e, 5, 2) == (True, True), f'room {room:#x}: battle not won'
            heal(e)
            e.walk_to(4, 1)
            e.step('up', 2)
            e.wait(150)
            settle(e)

        assert e['wCurMap'] == LANCES_ROOM
        for _ in range(12):  # up the hall until Lance speaks
            e.step('up')
            if e['wJoyIgnore'] or e.tilemap()[12 * 20] == 0x79:
                break
        assert settle(e) == (True, True), 'Lance: battle not won'
        heal(e)
        e.walk_to(5, 1)
        e.step('up', 2)
        e.wait(150)

        assert e['wCurMap'] == CHAMPIONS_ROOM
        for _ in range(8):
            e.step('up')
            if e['wJoyIgnore'] or e.tilemap()[12 * 20] == 0x79:
                break
        # the Champion, then Oak walks you into the Hall of Fame
        battled = False
        for _ in range(1500):
            if 'Credits' in seen:
                break
            battled |= bool(e['wIsInBattle'])
            e.press('a', 20)
            if e['wIsInBattle'] and e.screen_has('FIGHT'):
                e.press('a', 20)
        assert battled, 'no Champion battle'
        assert seen.get('AnimateHallOfFame') == HALL_OF_FAME
        assert seen.get('HallOfFamePC') == HALL_OF_FAME
        assert 'Credits' in seen
        assert (e.m[0, S_HALL_OF_FAME], e.m[0, S_HALL_OF_FAME + 1]) == (MEWTWO, 100), 'Hall of Fame not saved'
        for _ in range(400):  # THE END, then back to the title
            if 'PrepareTitleScreen' in seen:
                break
            e.press('a', 30)
        assert 'PrepareTitleScreen' in seen, 'no title screen after the credits'
    finally:
        for label in ['AnimateHallOfFame', 'HallOfFamePC', 'Credits', 'PrepareTitleScreen']:
            e.pb.hook_deregister(*e.sym[label])
