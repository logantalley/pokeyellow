"""Regression: each build's title screen and new game against saved
screenshots (tests/golden). After an intended change, refresh them with
UPDATE_GOLDEN=1 and check the new images by eye."""

import os
from pathlib import Path

import pytest
from PIL import Image, ImageChops

GOLDEN = Path(__file__).resolve().parent / 'golden'
OUT = Path(__file__).resolve().parent / 'out'
BUILDS = {'default': None, 'polished_yellow': False, 'polished_yellow_dx': False}


def check(e, shot):
    img = e.pb.screen.image.convert('RGB')
    path = GOLDEN / f'{e.name}_{shot}.png'
    if os.environ.get('UPDATE_GOLDEN') or not path.exists():
        GOLDEN.mkdir(exist_ok=True)
        img.save(path)
        return
    if ImageChops.difference(img, Image.open(path).convert('RGB')).getbbox():
        OUT.mkdir(exist_ok=True)
        img.save(OUT / path.name)
        pytest.fail(f'{path.name} differs; see tests/out/{path.name}')


@pytest.mark.parametrize('build', BUILDS)
def test_title_and_new_game(build, request):
    e = request.getfixturevalue(build)
    e.restore(e.power_on)
    e.boot_to_title()
    check(e, 'title')
    e.restore(e.power_on)
    e.new_game(BUILDS[build])
    check(e, 'bedroom')
    e.press('start', 60)
    check(e, 'start_menu')

