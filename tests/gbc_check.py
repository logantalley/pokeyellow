"""GBC builds: tile attributes on screen must match wGBCTilePals, or the
player sees tiles in the wrong (often the stock) colors for a frame."""

WGBC_TILE_PALS, WGBC_ON = 0xd000, 0xd180  # WRAM bank 2, constants/gbc_constants.asm


def mismatches(e):
    m = e.m
    if not m[2, WGBC_ON] or not m[0xff47]:  # off, or rBGP = 0: all white
        return 0
    lcdc, scx, scy, wy = m[0xff40], m[0xff43], m[0xff42], m[0xff4a]
    bad = 0
    for r in range(18):
        for c in range(20):
            if lcdc & 0x20 and r * 8 >= wy:
                base, y, x = (0x9c00 if lcdc & 0x40 else 0x9800), r - wy // 8, c
            else:
                base, y, x = (0x9c00 if lcdc & 0x08 else 0x9800), (scy // 8 + r) % 32, (scx // 8 + c) % 32
            a = base + y * 32 + x
            if m[2, WGBC_TILE_PALS + m[0, a]] != m[1, a] & 7:
                bad += 1
    return bad


def play(e, keys, hold=3, frames=20):
    """press each key, checking every frame; returns (frames with mismatches, worst)"""
    badframes = worst = 0
    for k in keys:
        e.pb.button_press(k)
        for i in range(frames):
            e.wait()
            if i == hold:
                e.pb.button_release(k)
            n = mismatches(e)
            badframes += bool(n)
            worst = max(worst, n)
    return badframes, worst


MENU_KEYS = (['start', 'down', 'b', 'start', 'b'] +             # start menu
             ['start', 'down', 'down', 'down', 'down', 'a', 'b', 'b'] +  # option screen
             ['start', 'down', 'down', 'down', 'a', 'b', 'b', 'b']       # save prompt
             ) * 2
