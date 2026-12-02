"""The in-game randomizer (RANDOMIZER=1), run in the ROM and checked against
rando_ref.py, a model built from the source data."""

import re
from collections import Counter

import pytest

from rando_ref import LEGENDARIES, OPT_ITEMS, OPT_LEGENDARIES, OPT_TRAINERS, ROOT, key_items

SEEDS = [0x0000, 0x0001, 0x420c, 0xbeef, 0xffff]
WILD_OPTS = [1, 2, 1 | OPT_LEGENDARIES, 2 | OPT_LEGENDARIES]
NUM_MAPS = 248


@pytest.fixture(scope='module')
def emu(polished_yellow):
    polished_yellow.boot_to_title()
    polished_yellow.title = polished_yellow.snapshot()
    return polished_yellow


def setup(e, opts, seed):
    e.restore(e.title)
    e['wRandomizerOptions'] = opts
    e.m[e.addr('wRandomizerSeed')] = seed >> 8
    e.m[e.addr('wRandomizerSeed') + 1] = seed & 0xff


def load_wild(e, mapid, opts, seed):
    setup(e, opts, seed)
    e['wCurMap'] = mapid
    return e.call('LoadWildData', lambda: (
        e['wGrassRate'] and e.read('wGrassMons', 20)[1::2],
        e['wWaterRate'] and e.read('wWaterMons', 20)[1::2]))


@pytest.fixture(scope='module')
def wild_off(emu):
    tables = {mp: load_wild(emu, mp, 0, 0x1234) for mp in range(NUM_MAPS)}
    return {mp: t for mp, t in tables.items() if t[0] or t[1]}


def test_wild_off_is_vanilla(wild_off, ref):
    # Route 1 grass in pokeyellow: Pidgey and Rattata
    names = {ref.to_dex[i - 1] for i in wild_off[0x0c][0]}
    assert names == {16, 19}
    assert len(wild_off) > 50


@pytest.mark.parametrize('opts', WILD_OPTS)
@pytest.mark.parametrize('seed', SEEDS)
def test_wild_matches_model(emu, ref, wild_off, opts, seed):
    for mp, (grass, water) in wild_off.items():
        got = load_wild(emu, mp, opts, seed)
        assert got is not None, f'map {mp}: LoadWildData did not return'
        for base, orig, new in [(0, grass, got[0]), (10, water, got[1])]:
            if orig:
                exp = [ref.wild(seed, opts, mp, base + k, s) for k, s in enumerate(orig)]
                assert new == exp, f'map {mp} slot base {base}'


@pytest.mark.parametrize('seed', SEEDS)
def test_same_is_a_bijection_within_tiers(ref, seed):
    for opts in [1, 1 | OPT_LEGENDARIES]:
        pool = [i for i in ref.to_index.values() if ref.allowed(ref.to_dex[i - 1], opts)]
        image = [ref.same(seed, i, opts) for i in pool]
        assert sorted(image) == sorted(pool)
        for i, j in zip(pool, image):
            assert ref.tier(i)[0] == ref.tier(j)[0]


def test_no_legendaries_unless_chosen(emu, ref, wild_off):
    for opts in [1, 2]:
        for mp in wild_off:
            for table in load_wild(emu, mp, opts, 0xbeef):
                assert not any(ref.to_dex[s - 1] in LEGENDARIES for s in table or [])


def trainer_roster():
    text = (ROOT / 'data/trainers/parties.asm').read_text()
    classes = re.findall(r'\tdw (\w+Data)', text)
    roster = []
    for cls, label in enumerate(classes, 1):
        body = text.split(f'\n{label}:', 1)[1].split('Data:', 1)[0]
        n = len(re.findall(r'^\tdb ', body, re.M))
        roster += [(cls, no) for no in range(1, n + 1)]
    return roster


def read_trainer(e, cls, no, opts, seed):
    setup(e, opts, seed)
    e['wTrainerClass'], e['wTrainerNo'], e['wLinkState'] = cls, no, 0
    return e.call('ReadTrainer', lambda: e.read('wEnemyPartySpecies', e['wEnemyPartyCount']))


@pytest.fixture(scope='module')
def trainers_off(emu):
    return {t: read_trainer(emu, *t, 0, 0) for t in trainer_roster()}


def test_trainers_off_is_vanilla(trainers_off, ref):
    assert len(trainers_off) > 300
    brock = [ref.to_dex[s - 1] for s in trainers_off[(34, 1)]]
    assert brock == [74, 95]  # Geodude, Onix


@pytest.mark.parametrize('seed', SEEDS[1:4])
def test_trainers_match_model(emu, ref, trainers_off, seed):
    for (cls, no), party in trainers_off.items():
        got = read_trainer(emu, cls, no, OPT_TRAINERS, seed)
        exp = [ref.trainer(seed, OPT_TRAINERS, cls, no, k, s) for k, s in enumerate(party)]
        assert got == exp, f'trainer class {cls} no {no}'


def pick_up(e, label, item, mapid, idx, seed):
    setup(e, OPT_ITEMS, seed)
    e['wCurMap'] = mapid
    if label == 'RandomizeBallItem':
        e['wCurItem'], e['hToggleableObjectIndex'], res = item, idx, 'wCurItem'
    else:
        e['wHiddenEventFunctionArgument'], e['wHiddenItemOrCoinsIndex'], res = item, idx, 'wHiddenEventFunctionArgument'
    return e.call(label, lambda: e[res])


@pytest.mark.parametrize('label', ['RandomizeBallItem', 'RandomizeHiddenItem'])
def test_items(emu, label):
    keys = key_items()
    tm01, unnamed, num_items = 0xc9, 0x2c, 0x53
    valid = (set(range(1, num_items + 1)) | set(range(tm01, tm01 + 50))) - keys - {unnamed}
    got = Counter()
    for mapid in range(0, 200, 7):
        for idx in range(0, 12, 3):
            for item in [0x01, 0x14, 0x31, tm01 + 3]:  # Master Ball, Potion, Nugget, TM04
                new = pick_up(emu, label, item, mapid, idx, 0xbeef)
                assert new in valid
                assert new == pick_up(emu, label, item, mapid, idx, 0xbeef)
                got[new] += 1
            for key in [5, 0x30, 0x48]:  # Town Map, Card Key, Silph Scope
                assert pick_up(emu, label, key, mapid, idx, 0xbeef) == key
    assert len(got) > 40  # spread over many items
