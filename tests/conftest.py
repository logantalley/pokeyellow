import pytest

from emu import ROMS, Emu
from rando_ref import Ref


def emu_fixture(name):
    @pytest.fixture(scope='module')
    def fixture():
        if not (ROMS / f'{name}.gbc').exists():
            pytest.skip(f'tests/roms/{name}.gbc not built (tests/build_roms.sh)')
        e = Emu(name)
        yield e
        e.close()
    return fixture


default = emu_fixture('default')
polished_yellow = emu_fixture('polished_yellow')
polished_yellow_dx = emu_fixture('polished_yellow_dx')
kep_dx = emu_fixture('kep_dx')


@pytest.fixture(scope='module')
def ref(polished_yellow):
    e = polished_yellow
    return Ref([e.rom_byte('PokedexOrder', i) for i in range(190)])
