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

    # Call a routine mid-game and carry on where the game was. a frame
    # boundary leaves PC in a wait loop, so returning there is safe.
    def call_here(self, label, regs=None, frames=60):
        r = self.pb.register_file
        saved = {k: getattr(r, k) for k in ('A', 'F', 'B', 'C', 'D', 'E', 'HL')}
        bank, addr = self.sym[label]
        old_bank, pc = self['hLoadedROMBank'], r.PC
        done = []
        self.pb.hook_register(self.sym_bank(pc, old_bank), pc, lambda _: done.append(1), None)
        for k, v in (regs or {}).items():
            setattr(r, k, v)
        sp = r.SP - 2
        self.m[sp], self.m[sp + 1] = pc & 0xff, pc >> 8
        r.SP = sp
        if bank:
            self.m[0x2000] = bank
            self['hLoadedROMBank'] = bank
        r.PC = addr
        for _ in range(frames):
            self.pb.tick()
            if done:
                break
        self.pb.hook_deregister(self.sym_bank(pc, old_bank), pc)
        assert done, f'{label} did not return'
        self.m[0x2000] = old_bank
        self['hLoadedROMBank'] = old_bank
        for k, v in saved.items():
            setattr(r, k, v)

    @staticmethod
    def sym_bank(pc, bank):
        return 0 if pc < 0x4000 else bank

    def give_mon(self, species, level):
        self['wCurPartySpecies'] = species
        self['wCurEnemyLevel'] = level
        self['wMonDataLocation'] = 0
        self.call_here('_AddPartyMon')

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

    # player has control: no text box and the overworld loop is waiting on input
    def idle(self):
        for _ in range(3):
            self.wait(60)
            if self['wJoyIgnore'] or self.tilemap()[12 * 20] == 0x79:  # text box corner
                return False
        return True
