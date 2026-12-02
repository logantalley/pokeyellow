"""PyBoy helpers: load a ROM with its .sym, call routines, play to the overworld."""

import io
from pathlib import Path

from pyboy import PyBoy

ROMS = Path(__file__).resolve().parent / 'roms'

# charmap: "A" = $80, "a" = $a0, " " = $7f
def encode(s):
    return [0x7f if c == ' ' else 0x80 + ord(c) - ord('A') if c.isupper() else 0xa0 + ord(c) - ord('a') for c in s]


class Emu:
    def __init__(self, name):
        self.name = name
        self.sym = {}
        for line in open(ROMS / f'{name}.sym'):
            p = line.split()
            if len(p) == 2 and ':' in p[0]:
                b, a = p[0].split(':')
                self.sym[p[1]] = (int(b, 16), int(a, 16))
        self.rom = (ROMS / f'{name}.gbc').read_bytes()
        self.pb = PyBoy(str(ROMS / f'{name}.gbc'), window='null', cgb=True, sound_emulated=False)
        self.pb.set_emulation_speed(0)
        self.m = self.pb.memory
        self.power_on = self.snapshot()

    def close(self):
        self.pb.stop(save=False)

    # memory
    def addr(self, label):
        return self.sym[label][1]

    def __getitem__(self, label):
        return self.m[self.addr(label)]

    def __setitem__(self, label, v):
        self.m[self.addr(label)] = v

    def read(self, label, n, offset=0):
        a = self.addr(label) + offset
        return [self.m[a + i] for i in range(n)]

    def rom_byte(self, label, offset=0):
        b, a = self.sym[label]
        return self.rom[(a if b == 0 else b * 0x4000 + a - 0x4000) + offset]

    def tilemap(self):
        return self.read('wTileMap', 360)

    def screen_has(self, text):
        t, s = self.tilemap(), encode(text)
        return any(t[i:i + len(s)] == s for i in range(len(t) - len(s) + 1))

    # time
    def wait(self, n=1):
        for _ in range(n):
            self.pb.tick()

    def press(self, button, after=20):
        self.pb.button(button, 3)
        self.wait(after)

    def snapshot(self):
        f = io.BytesIO()
        self.pb.save_state(f)
        return f

    def restore(self, f):
        f.seek(0)
        self.pb.load_state(f)

    # Call a far routine with registers set; `grab` runs when it returns, while
    # its results are still in place. Returns grab's result, or None on timeout.
    def call(self, label, grab, regs=None, frames=120, ret_label='GivePokemon'):
        rb, ret = self.sym[ret_label]  # a ROM0 routine nothing runs at the title
        out = []
        self.pb.hook_register(rb, ret, lambda _: out.append(grab()), None)
        r = self.pb.register_file
        for k, v in (regs or {}).items():
            setattr(r, k, v)
        sp = r.SP - 2
        self.m[sp], self.m[sp + 1] = ret & 0xff, ret >> 8
        r.SP = sp
        bank, addr = self.sym[label]
        self.m[0x2000] = bank
        self['hLoadedROMBank'] = bank
        r.PC = addr
        for _ in range(frames):
            self.pb.tick()
            if out:
                break
        self.pb.hook_deregister(rb, ret)
        return out[0] if out else None

    # Add a party Pokémon: _AddPartyMon runs at the title screen (calling
    # routines mid-game is unsafe), and its party data is copied into the game.
    def give_mon(self, species, level):
        game = self.snapshot()
        self.restore(self.power_on)
        self.boot_to_title()
        n = self.addr('wPartyDataEnd') - self.addr('wPartyDataStart')
        self['wPartyCount'] = 0
        self['wCurPartySpecies'] = species
        self['wCurEnemyLevel'] = level
        self['wMonDataLocation'] = 0x80  # player's party, no nickname prompt
        party = self.call('_AddPartyMon', lambda: self.read('wPartyDataStart', n))
        assert party, '_AddPartyMon did not return'
        self.restore(game)
        count = self['wPartyCount']
        assert count == 0, 'give_mon only fills an empty party'
        for i, v in enumerate(party):
            self.m[self.addr('wPartyDataStart') + i] = v
        for i in range(2):  # the player's own, so it obeys
            self.m[self.addr('wPartyMon1OTID') + i] = self.m[self.addr('wPlayerID') + i]
        for i, v in enumerate(encode('MON') + [0x50]):
            self.m[self.addr('wPartyMonNicks') + i] = v
        for i in range(11):
            self.m[self.addr('wPartyMonOT') + i] = self.m[self.addr('wPlayerName') + i]

    # Start a wild battle from the overworld (as the overworld loop does for
    # scripted battles).
    def wild_battle(self, species, level):
        self['wCurOpponent'] = species
        self['wCurEnemyLevel'] = level

    def boot_to_title(self):
        self.wait(900)

    # New game with preset names, up to control in the bedroom.
    # randomize: None = no prompt in this build, False = answer NO, True = YES then START
    def new_game(self, randomize=None):
        self.wait(600)
        for _ in range(60):
            if self.screen_has('NEW GAME'):
                break
            self.press('start', 30)
        self.press('a', 60)
        if randomize is not None:
            for _ in range(40):
                if self.screen_has('YES'):
                    break
                self.wait(10)
            if not randomize:
                self.press('down', 10)
            self.press('a', 60)
            if randomize:
                self.press('start', 60)
        named = 0
        for _ in range(400):
            if self.screen_has('NEW NAME'):
                self.press('down', 10)
                self.press('a', 60)
                named += 1
            elif named >= 2 and self['wCurMap'] == 0x26 and self.idle():
                return
            else:
                self.press('a', 25)
        raise TimeoutError('new game did not reach the bedroom')

    def step(self, direction, n=1):
        for _ in range(n):
            self.pb.button_press(direction)
            self.wait(16)
            self.pb.button_release(direction)
            self.wait(2)

    # walk toward (x, y) on the current map, around simple obstacles
    def walk_to(self, x, y, limit=40):
        mapid = self['wCurMap']
        for _ in range(limit):
            cx, cy = self['wXCoord'], self['wYCoord']
            if self['wCurMap'] != mapid or (cx, cy) == (x, y):
                return
            dirs = [d for d, want in (('up', cy > y), ('down', cy < y), ('right', cx < x), ('left', cx > x)) if want]
            for d in dirs:
                self.step(d)
                if (self['wXCoord'], self['wYCoord']) != (cx, cy) or self['wCurMap'] != mapid:
                    break

    # new game, out of the house, north until Oak stops you (a wild Pikachu cries)
    def to_oak(self, randomize=False):
        self.to_pallet(randomize)
        self.step('down')
        self.step('right', 3)
        self.walk_to(10, 2)
        self.step('up', 6)

    # leave the house into Pallet Town, with control
    def to_pallet(self, randomize=False):
        self.new_game(randomize)
        self.walk_to(7, 1)
        self.wait(120)
        self.walk_to(3, 7)
        self.step('down')
        self.wait(150)

    # Enter a map the way scripts warp (hWarpDestinationMap and the script
    # warp flag), at its first warp; maps without warps (routes, link rooms),
    # or given a pos (x, y), get that position (default: the middle), with
    # the view pointer warp_to would give.
    def enter_map(self, mapid, warps, width, height, pos=None):
        if warps and not pos:
            self['wDestinationWarpID'] = 0
        else:
            x, y = pos or (width, height)  # in steps: 2 per block
            ptr = self.addr('wOverworldMap') + 7 + width + (width + 6) * (y >> 1) + (x >> 1)
            a = self.addr('wCurrentTileBlockMapViewPointer')
            self.m[a], self.m[a + 1] = ptr & 0xff, ptr >> 8
            self['wYCoord'], self['wXCoord'] = y, x
            self['wYBlockCoord'], self['wXBlockCoord'] = y & 1, x & 1
            self['wDestinationWarpID'] = 0xff  # keep that position
        self['hWarpDestinationMap'] = mapid
        self['wLastMap'] = 0  # PALLET_TOWN
        self['wStatusFlags3'] = self['wStatusFlags3'] | 1 << 3  # BIT_WARP_FROM_CUR_SCRIPT

    # player has control: no text box and the overworld loop is waiting on input
    def idle(self):
        for _ in range(3):
            self.wait(60)
            if (self['wJoyIgnore'] or self['wIsInBattle'] or self['wCurOpponent']
                    or self.tilemap()[12 * 20] == 0x79):  # text box corner
                return False
        return True
