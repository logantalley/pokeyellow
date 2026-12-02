"""Generated data is current."""

import rando_tiers


def test_bst_tiers_current():
    assert rando_tiers.OUT.read_text() == rando_tiers.render(rando_tiers.load()), \
        'data/randomizer/bst_tiers.asm is stale: run python3 tools/rando_tiers.py'
