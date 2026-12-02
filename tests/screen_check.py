"""On the overworld, the visible BG tiles in VRAM should match wTileMap (the
game's screen buffer). The auto BG transfer sends a third of the screen a
frame, so only tiles still wrong after several frames are stale: a V-blank
transfer was cut short."""


def _differ(e):
    m = e.m
    lcdc, scx, scy, wy = m[0xff40], m[0xff43], m[0xff42], m[0xff4a]
    if scx % 8 or scy % 8 or not lcdc & 0x80:
        return None  # mid-scroll or off
    t = e.tilemap()
    out = set()
    for r in range(18):
        for c in range(20):
            if lcdc & 0x20 and r * 8 >= wy:  # window
                a = (0x9c00 if lcdc & 0x40 else 0x9800) + (r - wy // 8) * 32 + c
            else:
                a = (0x9c00 if lcdc & 0x08 else 0x9800) + ((scy // 8 + r) % 32) * 32 + (scx // 8 + c) % 32
            if m[0, a] != t[r * 20 + c]:
                out.add((r, c))
    return out


def stale_tiles(e, frames=4):
    """cells that differ on each of `frames` frames (runs the game)"""
    stale = None
    for i in range(frames):
        if i:
            e.wait()
        d = _differ(e)
        if d is None:
            return []
        stale = d if stale is None else stale & d
    return sorted(stale)
