"""Reproduce battle screen tearing. usage: repro.py ROMDIR NAME OUTPREFIX"""
import sys, json
sys.path.insert(0, '/home/user/pokeyellow/tests')
import emu
from pathlib import Path
romdir, name, out = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
emu.ROMS = romdir
from emu import Emu
import numpy as np
from collections import Counter
from PIL import Image

PIKACHU = 0x54
TAIL_WHIP, TACKLE = 0x27, 0x21
e = Emu(name)
e.new_game(False if len(sys.argv) > 4 else None)
e.give_mon(PIKACHU, 30)
ready = e.snapshot()
pb = e.pb

frames = []   # dicts
state = dict(on=False)
events = []   # (frame, what, LY)
def reg(a): return pb.memory[a]
def rom_scan(label, size, pat):
    b, a = e.sym[label]
    off = (a if b == 0 else b * 0x4000 + a - 0x4000)
    res = []
    for i in range(size):
        if list(e.rom[off+i:off+i+len(pat)]) == pat:
            res.append((b, a+i))
    return res
# hook every direct rWX / rWY write in the shake routines
for label, size, pat, what in [
        ('AnimationShakeScreenHorizontallySlow', 0x30, [0xe0, 0x4b], 'rWX'),
        ('PredefShakeScreenHorizontally', 0x40, [0xe0, 0x4b], 'rWX'),
        ('PredefShakeScreenVertically', 0x30, [0xe0, 0x4a], 'rWY'),
        ('SetScrollXForSlidingPlayerBodyLeft', 0x10, [0xe0, 0x43], 'rSCX'),
        ('BattleCore_write', 0x10, [0xe2], 'rWX/WY(fix)')]:
    if label not in e.sym: continue
    for b, a in rom_scan(label, size, pat):
        pb.hook_register(b, a, lambda w: events.append((len(frames), w, reg(0xff44), reg(0xff41) & 3)), what)

pb.hook_register(*e.sym['SlidePlayerAndEnemySilhouettesOnScreen'], lambda _: state.update(on=True), None)
last = dict(name='')
for lab in ['SlideTrainerPicOffScreen','_AnimationSlideMonOff','_AnimationSlideMonUp','CopyTileIDs','SlideDownFaintedMonPic','AnimationSlideMonOff','AnimationMoveMonHorizontally','AnimationResetMonPosition','ClearScreenArea','PlayAnimation','MoveAnimation','LoadPlayerBackPic','AnimationShowMonPic','AnimationHideMonPic','CopyUncompressedPicToTilemap','StartBattle','PrintBeginningBattleText','SendOutMon','HideSprites','DrawPlayerHUDAndHPBar','PlayPikachuSoundClip', 'PlayCry']:
    if lab in e.sym:
        pb.hook_register(*e.sym[lab], lambda n: last.update(name=n), lab)
cp = dict(on=False, lys=[])
def _c1(_):
    cp['on'] = e['hVBlankCopyBGSource'] != 0 and state['on']
def _c2(_):
    if cp['on']:
        cp['lys'].append(reg(0xff44)); cp['on'] = False
pb.hook_register(*e.sym['VBlankCopyBgMap'], _c1, None)
pb.hook_register(*e.sym['RedrawRowOrColumn'], _c2, None)
def visible_map():
    lcdc, wy, wx, scx, scy = reg(0xff40), reg(0xff4a), reg(0xff4b), reg(0xff43), reg(0xff42)
    if lcdc & 0x20 and wy == 0 and wx == 7:
        base = 0x9c00 if lcdc & 0x40 else 0x9800
        sx = sy = 0
    else:
        base = 0x9c00 if lcdc & 0x08 else 0x9800
        sx, sy = scx // 8, scy // 8
    return [[pb.memory[base + ((sy + r) % 32) * 32 + (sx + c) % 32] for c in range(20)] for r in range(18)], (lcdc, wy, wx, scx)

def pic_offsets(m, base, r0):
    """per pic row: set of horizontal offsets (screen col - pic col) of pic tiles"""
    offs = {}
    for r in range(r0, r0 + 7):
        for c in range(20):
            t = m[r][c] - base
            if 0 <= t < 49:
                prow, pcol = t % 7, t // 7
                if prow == r - r0:
                    offs.setdefault(r, set()).add(c - pcol)
    return offs

def tick(label):
    pb.tick()
    m, regs = visible_map()
    frames.append(dict(label=label, map=m, regs=regs, img=np.array(pb.screen.ndarray)[:, :, :3].copy(),
                       who=last['name'], on=state['on'] and e['wIsInBattle'] != 0, tm=e.tilemap(), portion=e['hAutoBGTransferPortion']))

def torn(f):
    res = []
    if not f['on']: return res
    for base, r0 in ((0x00, 0), (0x31, 5)):
        offs = pic_offsets(f['map'], base, r0)
        offs = {k: v for k, v in offs.items() if len(v) == 1}
        allo = set().union(*offs.values()) if offs else set()
        if len(allo) > 1:
            res.append((base, {k: sorted(v) for k, v in offs.items()}))
    return res

def run_until(label, cond, limit, press_a_every=0):
    for i in range(limit):
        tick(label)
        if press_a_every and i % press_a_every == 0:
            pb.button('a', 2)
        if cond():
            return True
    return False

# ---- 1. trainer battle (Youngster #1): intro + both slide-offs
e.restore(ready); state['on'] = False
e['wCurOpponent'] = 200 + 1
e['wTrainerNo'] = 1
run_until('trainer', lambda: e.screen_has('FIGHT'), 2500, press_a_every=40)
# ---- 2. Tail Whip & Tackle (MoveMonHorizontally + shake) in a wild battle
for mv, lab in ((TAIL_WHIP, 'tailwhip'), (TACKLE, 'tackle')):
    e.restore(ready); state['on'] = False
    e.m[e.addr('wPartyMon1Moves')] = mv
    e.m[e.addr('wPartyMon1PP')] = 30
    e.wild_battle(0xa5, 3)
    run_until(lab + '-pre', lambda: e.screen_has('FIGHT'), 2500, press_a_every=40)
    pb.button('a', 3); 
    for _ in range(20): tick(lab + '-pre')
    pb.button('a', 3)
    for _ in range(400): tick(lab)

# ---- report
summary = {}
torn_frames = []
for i, f in enumerate(frames):
    t = torn(f)
    lab = f['label']
    s = summary.setdefault(lab, dict(frames=0, torn=0))
    s['frames'] += 1
    if t:
        s['torn'] += 1
        torn_frames.append(i)
mid = [ev for ev in events if ev[2] < 144 and ev[1] != 'rSCX']
print(json.dumps(summary))
print('LY after in-battle VBlankCopyBgMap:', sorted(Counter(cp['lys']).items()))
print('register writes:', len(events), 'mid-frame (LY<144):', len(mid))
from collections import Counter
print(Counter((w, ly < 144) for _, w, ly, _ in events))
print('mid-frame write LYs:', sorted(Counter(ly for _, w, ly, _ in mid).items())[:20])
for i in torn_frames[:60]:
    print(i, frames[i]['label'], frames[i]['who'], 'portion', frames[i]['portion'], torn(frames[i]))
json.dump(dict(summary=summary, torn=torn_frames, events=events), open(out + '.json', 'w'))

# contact sheet of torn frames (with neighbours), 2x scaled pic area
def sheet(idx, path, cols=8):
    if not idx: return
    ims = [Image.fromarray(frames[i]['img']).crop((0, 0, 160, 104)) for i in idx]
    W, H = 160, 104
    rows = (len(ims) + cols - 1) // cols
    S = Image.new('RGB', (cols * (W + 4), rows * (H + 14)), 'white')
    from PIL import ImageDraw
    d = ImageDraw.Draw(S)
    for k, (i, im) in enumerate(zip(idx, ims)):
        x, y = (k % cols) * (W + 4), (k // cols) * (H + 14)
        S.paste(im, (x, y + 12))
        d.text((x, y), f"{i} {'TORN' if torn(frames[i]) else ''}", fill='red' if torn(frames[i]) else 'black')
    S = S.resize((S.width * 2, S.height * 2), Image.NEAREST)
    S.save(path)
# slide-off windows: frames from first torn-ish slide
tr = [i for i, f in enumerate(frames) if f['label'] == 'trainer']
first = torn_frames[0] if torn_frames else tr[len(tr)//2]
sheet(list(range(max(0, first - 8), first + 32)), out + '_slide.png')
tw = [i for i in torn_frames if frames[i]['label'] == 'tailwhip'] or [i for i, f in enumerate(frames) if f['label'] == 'tailwhip'][40:41]
if tw:
    sheet(list(range(tw[0] - 4, tw[0] + 28)), out + '_tailwhip.png')
