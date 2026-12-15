"""Generates Light Lone's sound effects and chiptune music as 16-bit mono WAVs.
Usage: python gen_audio.py <output_dir>
Deterministic (seeded), so re-running gives the same files."""
import sys, os, wave
import numpy as np

SR = 22050
OUT = sys.argv[1]
rng = np.random.default_rng(7)


def t_arr(dur):
    return np.arange(int(SR * dur)) / SR


def phase(freq, n):
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,))
    return np.cumsum(f) / SR


def osc(kind, freq, dur, duty=0.5):
    n = int(SR * dur)
    ph = phase(freq, n) % 1.0
    if kind == "sine":
        return np.sin(2 * np.pi * ph)
    if kind == "square":
        return np.where(ph < duty, 1.0, -1.0)
    if kind == "tri":
        return 4 * np.abs(ph - 0.5) - 1
    if kind == "saw":
        return 2 * ph - 1
    raise ValueError(kind)


def noise(dur):
    return rng.uniform(-1, 1, int(SR * dur))


def lowpass(x, width):
    if width <= 1:
        return x
    k = np.ones(width) / width
    return np.convolve(x, k, mode="same")


def highpass(x, width):
    return x - lowpass(x, width)


def env(n, a=0.005, d=0.1, s=0.0, r=0.0, total=None):
    """attack, decay-to-sustain, then release at the end."""
    e = np.ones(n)
    ai = max(1, int(a * SR))
    e[:ai] = np.linspace(0, 1, ai)
    di = int(d * SR)
    if di > 0:
        end = min(n, ai + di)
        e[ai:end] = np.linspace(1, s, end - ai) if s < 1 else 1
        e[end:] = s
    ri = int(r * SR)
    if ri > 0 and ri < n:
        e[-ri:] *= np.linspace(1, 0, ri)
    return e


def expdecay(n, rate):
    return np.exp(-np.arange(n) / SR * rate)


def sweep(f0, f1, dur, curve=1.0):
    t = np.linspace(0, 1, int(SR * dur)) ** curve
    return f0 + (f1 - f0) * t


def norm(x, peak=0.9):
    m = np.max(np.abs(x))
    return x if m == 0 else x / m * peak


def fade_edges(x, ms=4):
    n = int(SR * ms / 1000)
    if len(x) > 2 * n:
        x[:n] *= np.linspace(0, 1, n)
        x[-n:] *= np.linspace(1, 0, n)
    return x


def save(name, x, peak=0.9):
    x = fade_edges(norm(np.asarray(x, dtype=float), peak))
    data = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def pad(x, dur):
    n = int(SR * dur)
    return np.concatenate([x, np.zeros(max(0, n - len(x)))])


def delay(x, at):
    return np.concatenate([np.zeros(int(SR * at)), x])


# ======================================================================= SFX
def sfx():
    # player magic shot: bright zap sweeping down, 4 variants
    for i, (f0, f1, duty) in enumerate([(1500, 420, 0.5), (1300, 360, 0.25), (1700, 500, 0.35), (1200, 300, 0.5)]):
        d = 0.13
        n = int(SR * d)
        x = osc("square", sweep(f0, f1, d, 0.6), d, duty) * expdecay(n, 28) * 0.5
        x += osc("sine", sweep(f0 * 2, f1 * 2, d), d) * expdecay(n, 40) * 0.3
        x += highpass(noise(d), 3) * expdecay(n, 70) * 0.25
        save(f"shoot_{i+1}", lowpass(x, 2), 0.7)

    # enemy hit thud, 4 variants
    for i, f in enumerate([170, 200, 150, 230]):
        d = 0.1
        n = int(SR * d)
        x = osc("sine", sweep(f, f * 0.45, d), d) * expdecay(n, 35)
        x += lowpass(noise(d), 6) * expdecay(n, 60) * 0.8
        save(f"hit_{i+1}", x, 0.75)

    # sword connects: slice + metallic ring
    for i, ring in enumerate([2400, 2900, 2100]):
        d = 0.22
        n = int(SR * d)
        x = highpass(noise(d), 4) * expdecay(n, 30) * 0.7
        x += (osc("sine", ring, d) + 0.5 * osc("sine", ring * 1.51, d)) * expdecay(n, 18) * 0.25
        x += osc("sine", sweep(260, 90, d), d) * expdecay(n, 30) * 0.6
        save(f"sword_hit_{i+1}", x, 0.75)

    # generic enemy pop
    for i, f in enumerate([420, 360, 500]):
        d = 0.25
        n = int(SR * d)
        x = osc("square", sweep(f, f * 0.25, d, 0.5), d, 0.3) * expdecay(n, 14) * 0.5
        x += lowpass(noise(d), 4) * expdecay(n, 25) * 0.6
        save(f"die_{i+1}", lowpass(x, 3), 0.75)

    # bat squeak
    for i, f in enumerate([2600, 3000]):
        d = 0.22
        n = int(SR * d)
        fr = sweep(f, f * 0.4, d) * (1 + 0.06 * np.sin(2 * np.pi * 38 * t_arr(d)))
        x = osc("square", fr, d, 0.2) * env(n, 0.002, 0.2, 0.0)
        save(f"die_bat_{i+1}", lowpass(x, 3), 0.55)

    # slime squelch
    for i, f in enumerate([140, 110]):
        d = 0.35
        n = int(SR * d)
        fr = sweep(f * 1.8, f * 0.6, d) * (1 + 0.25 * np.sin(2 * np.pi * 18 * t_arr(d)))
        x = osc("sine", fr, d) * env(n, 0.005, 0.33, 0.0)
        x += lowpass(noise(d), 14) * expdecay(n, 12) * 0.9
        save(f"die_slime_{i+1}", x, 0.8)

    # bone rattle: a run of clicks
    for i in range(2):
        d = 0.45
        x = np.zeros(int(SR * d))
        for k in range(7 + i * 2):
            at = rng.uniform(0, 0.33)
            cd = 0.03
            click = (osc("square", rng.uniform(900, 1800), cd, 0.5) + highpass(noise(cd), 2)) * expdecay(int(SR * cd), 160)
            s = int(at * SR)
            x[s:s + len(click)] += click * rng.uniform(0.4, 1.0)
        save(f"die_bone_{i+1}", x, 0.7)

    # ghost wail
    for i, f in enumerate([700, 560]):
        d = 0.7
        n = int(SR * d)
        fr = sweep(f, f * 0.45, d) * (1 + 0.04 * np.sin(2 * np.pi * 7 * t_arr(d)))
        x = (osc("sine", fr, d) + 0.3 * osc("tri", fr * 1.5, d)) * env(n, 0.06, 0.6, 0.0)
        save(f"die_ghost_{i+1}", x, 0.6)

    # explosion
    for i, w in enumerate([10, 16]):
        d = 0.9
        n = int(SR * d)
        x = lowpass(noise(d), w) * expdecay(n, 5) * 1.4
        x += osc("sine", sweep(120, 35, d), d) * expdecay(n, 6)
        x = np.tanh(x * 2.0)
        save(f"explode_{i+1}", x, 0.9)

    # player hurt
    for i, f in enumerate([520, 460, 600]):
        d = 0.24
        n = int(SR * d)
        x = osc("square", sweep(f, f * 0.35, d), d, 0.4) * expdecay(n, 12) * 0.6
        x += lowpass(noise(d), 3) * expdecay(n, 30) * 0.5
        save(f"hurt_{i+1}", lowpass(x, 3), 0.8)

    # blink (reverse whoosh + zap)
    for i, f in enumerate([300, 380]):
        d = 0.32
        n = int(SR * d)
        wh = lowpass(noise(d), 5) * np.linspace(0, 1, n) ** 2
        zap = osc("square", sweep(f, f * 6, d, 2.0), d, 0.3) * np.linspace(0, 1, n) ** 3 * 0.4
        x = wh + zap
        x[-int(SR * 0.04):] *= np.linspace(1, 0, int(SR * 0.04))
        tail = osc("sine", sweep(1800, 600, 0.15), 0.15) * expdecay(int(SR * 0.15), 25) * 0.5
        save(f"blink_{i+1}", np.concatenate([x, tail]), 0.75)

    # muzzle "whump" layer for heavy shots? -> charge chirp for M2 cast start
    d = 0.08
    save("cast", osc("sine", sweep(500, 1400, d), d) * env(int(SR * d), 0.003, 0.07, 0.0), 0.4)

    # pickups
    for i, notes in enumerate([[988, 1319], [784, 1175, 1568]]):
        x = np.concatenate([osc("square", f, 0.06, 0.25) * expdecay(int(SR * 0.06), 20) for f in notes])
        save(f"pickup_{i+1}", x, 0.5)

    # wave start horn (minor chord swell)
    d = 1.1
    n = int(SR * d)
    x = sum(osc("saw", f, d) for f in [110, 130.8, 164.8, 220]) * env(n, 0.15, 0.6, 0.5, 0.35)
    save("wave_start", lowpass(x, 12), 0.6)

    # wave clear: rising arpeggio
    x = np.concatenate([osc("square", f, 0.09, 0.5) * expdecay(int(SR * 0.09), 10) for f in [523, 659, 784, 1047]])
    x = mix(x, delay(osc("tri", 1047, 0.5) * expdecay(int(SR * 0.5), 5), 0.36))
    save("wave_clear", x, 0.55)

    # upgrade sparkle
    x = np.zeros(1)
    for k, f in enumerate([1319, 1568, 1976, 2637, 3136]):
        x = mix(x, delay(osc("sine", f, 0.4) * expdecay(int(SR * 0.4), 9), k * 0.05))
    save("upgrade", x, 0.5)

    # boss roar
    d = 1.4
    n = int(SR * d)
    growl = lowpass(noise(d), 18) * (0.6 + 0.4 * np.sin(2 * np.pi * 26 * t_arr(d)))
    x = (growl * 1.5 + osc("saw", sweep(85, 55, d), d) * 0.5) * env(n, 0.08, 1.0, 0.2, 0.3)
    save("boss_roar", np.tanh(x * 1.5), 0.85)

    # gate opening: rumble + chain clanks
    d = 1.8
    n = int(SR * d)
    x = lowpass(noise(d), 40) * 1.8 * env(n, 0.2, 1.5, 0.0)
    for k in range(10):
        cd = 0.06
        clank = (osc("square", 900 + k * 40, cd, 0.5) * 0.3 + highpass(noise(cd), 2)) * expdecay(int(SR * cd), 70)
        s = int((0.1 + k * 0.13) * SR)
        x[s:s + len(clank)] += clank * 0.5
    save("gate_open", x, 0.8)

    # win / lose stingers
    win = np.zeros(1)
    for k, f in enumerate([523, 659, 784, 1047]):
        win = mix(win, delay(osc("square", f, 0.7, 0.25) * expdecay(int(SR * 0.7), 4) * 0.5, k * 0.12))
    win = mix(win, delay(sum(osc("tri", f, 1.4) for f in [523, 659, 784]) * expdecay(int(SR * 1.4), 2.5) * 0.4, 0.5))
    save("win_sting", win, 0.6)
    lose = np.zeros(1)
    for k, f in enumerate([392, 370, 349, 262]):
        lose = mix(lose, delay(osc("square", f, 0.5 if k < 3 else 1.3, 0.5) * expdecay(int(SR * (0.5 if k < 3 else 1.3)), 3) * 0.5, k * 0.32))
    save("lose_sting", lowpass(lose, 3), 0.6)


# ======================================================================= MUSIC
NOTE = {n: i for i, n in enumerate(["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"])}


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def chord(name, octave=4):
    """'Am', 'F', 'G', 'E', 'Dm', 'C#dim' ... -> midi notes (root, third, fifth)."""
    root = name[:2] if len(name) > 1 and name[1] in "#b" else name[:1]
    q = name[len(root):]
    r = NOTE[root] + 12 * (octave + 1)
    if q == "m":
        return [r, r + 3, r + 7]
    if q == "dim":
        return [r, r + 3, r + 6]
    if q == "sus":
        return [r, r + 5, r + 7]
    return [r, r + 4, r + 7]


class Track:
    def __init__(self, bpm, bars):
        self.bpm = bpm
        self.beat = 60.0 / bpm
        self.bars = bars
        self.buf = np.zeros(int(SR * self.beat * 4 * bars) + SR)

    def add(self, at, sig, gain):
        s = int(at * SR)
        e = min(len(self.buf), s + len(sig))
        self.buf[s:e] += sig[: e - s] * gain

    def note(self, at, midi, dur, kind, gain, duty=0.5, vib=0.0, attack=0.005, rel=0.04):
        n = int(SR * dur)
        f = hz(midi)
        fr = f * (1 + vib * np.sin(2 * np.pi * 5.5 * t_arr(dur))) if vib else f
        sig = osc(kind, fr, dur, duty) * env(n, attack, dur * 0.6, 0.55, min(rel, dur * 0.4))
        self.add(at, sig, gain)

    def kick(self, at, gain=0.9):
        d = 0.18
        self.add(at, osc("sine", sweep(150, 40, d, 0.4), d) * expdecay(int(SR * d), 18), gain)

    def snare(self, at, gain=0.45):
        d = 0.16
        sig = highpass(noise(d), 3) * expdecay(int(SR * d), 22) + osc("tri", 190, d) * expdecay(int(SR * d), 30) * 0.5
        self.add(at, sig, gain)

    def hat(self, at, gain=0.15, open_=False):
        d = 0.12 if open_ else 0.04
        self.add(at, highpass(noise(d), 2) * expdecay(int(SR * d), 25 if open_ else 90), gain)

    def render(self):
        loop_len = int(SR * self.beat * 4 * self.bars)
        out = self.buf[:loop_len].copy()
        tail = self.buf[loop_len:]
        out[: len(tail)] += tail     # wrap the tail so the loop is seamless
        return out


def melody_line(tr, prog, octave, seed, rhythm, gain, kind="square", duty=0.5, vib=0.006, rest_chance=0.15):
    """Seeded walk over chord tones + scale steps: one motif per 2 bars, repeated with variation."""
    r = np.random.default_rng(seed)
    beat = tr.beat
    motif = None
    for bar, ch in enumerate(prog):
        tones = chord(ch, octave) + [chord(ch, octave)[0] + 12]
        if bar % 4 == 0 or motif is None:
            motif = [(int(r.integers(0, len(tones))), r.random() < rest_chance) for _ in rhythm]
        pos = 0.0
        for k, length in enumerate(rhythm):
            idx, rest = motif[k]
            if bar % 2 == 1 and k == len(rhythm) - 1:
                idx = 0   # resolve to the root on even bars
            if not rest:
                step = int(r.choice([0, 0, 0, 2, -1])) if bar % 4 >= 2 else 0
                tr.note(bar * 4 * beat + pos * beat, tones[idx] + step, length * beat * 0.92, kind, gain, duty, vib)
            pos += length


def song(name, bpm, prog, *, lead_rhythm, lead_oct=5, arp=True, arp_div=4, drums="basic", bass_kind="tri",
         lead_kind="square", lead_duty=0.5, lead_gain=0.16, pad=False, seed=1, swing_hat=False):
    tr = Track(bpm, len(prog))
    beat = tr.beat
    for bar, ch in enumerate(prog):
        start = bar * 4 * beat
        notes = chord(ch, 3)
        # bass: root on 1 and 3, fifth on the and-of-2 / octave pickup
        bass = notes[0] - 12
        pattern = [(0, bass, 1.0), (1.5, bass + 7, 0.5), (2, bass, 1.0), (3.5, bass + 12, 0.5)]
        for b, m, l in pattern:
            tr.note(start + b * beat, m, l * beat * 0.95, bass_kind, 0.32)
        if arp:
            ar = chord(ch, 4) + [chord(ch, 4)[0] + 12]
            steps = int(4 * arp_div)
            for k in range(steps):
                tr.note(start + k * beat / arp_div, ar[k % len(ar)], beat / arp_div * 0.9, "square", 0.06, 0.25)
        if pad:
            for m in chord(ch, 4):
                tr.note(start, m, 4 * beat, "tri", 0.07, attack=0.4, rel=0.6)
        if drums == "basic":
            tr.kick(start)
            tr.kick(start + 2 * beat)
            tr.snare(start + beat)
            tr.snare(start + 3 * beat)
            for k in range(8):
                tr.hat(start + k * beat / 2, 0.12 if k % 2 else 0.07)
        elif drums == "drive":
            for k in range(4):
                tr.kick(start + k * beat, 0.8)
            tr.snare(start + beat, 0.5)
            tr.snare(start + 3 * beat, 0.5)
            tr.snare(start + 3.75 * beat, 0.25)
            for k in range(16):
                tr.hat(start + k * beat / 4, 0.09 if k % 2 else 0.05)
        elif drums == "slow":
            tr.kick(start)
            tr.snare(start + 2 * beat, 0.3)
            tr.hat(start + 3 * beat, 0.08, open_=True)
        elif drums == "march":
            tr.kick(start)
            tr.kick(start + 1.5 * beat, 0.6)
            tr.kick(start + 2 * beat)
            tr.snare(start + beat, 0.35)
            tr.snare(start + 3 * beat, 0.35)
            for k in range(4):
                tr.hat(start + k * beat + (beat * 0.66 if swing_hat else beat / 2), 0.06)
    melody_line(tr, prog, lead_oct, seed, lead_rhythm, lead_gain, lead_kind, lead_duty)
    save("music_" + name, tr.render(), 0.8)


def music():
    # main menu: heroic but mysterious, A minor
    song("menu", 100, ["Am", "F", "C", "G", "Am", "F", "G", "E"] * 2,
         lead_rhythm=[1.5, 0.5, 1, 1], arp_div=2, drums="march", pad=True, seed=11, lead_duty=0.25)
    # story / intro: slow and gentle, D minor
    song("story", 72, ["Dm", "A#", "F", "C", "Dm", "A#", "Gm", "A"],
         lead_rhythm=[2, 1, 1], arp_div=2, drums="slow", pad=True, seed=5, lead_kind="tri", lead_gain=0.22)
    # crypt (level 2): eerie, E minor with diminished color
    song("crypt", 118, ["Em", "C", "D#dim", "B", "Em", "Am", "F#dim", "B"] * 2,
         lead_rhythm=[0.75, 0.75, 0.5, 1, 1], arp_div=4, drums="basic", seed=23, lead_duty=0.25, lead_oct=5)
    # boss: fast and driving, C minor
    song("boss", 150, ["Cm", "Cm", "G#", "A#", "Cm", "Cm", "F", "G"] * 2,
         lead_rhythm=[0.5, 0.5, 0.5, 0.5, 1, 1], arp_div=4, drums="drive", seed=31, lead_gain=0.15, bass_kind="square")
    # throne room (level 3): dark and grand, B minor with a harmonic-minor turn
    song("throne", 126, ["Bm", "G", "A#dim", "F#", "Bm", "Em", "G", "F#"] * 2,
         lead_rhythm=[1, 0.5, 0.5, 1, 1], arp_div=4, drums="drive", pad=True, seed=47, lead_duty=0.35, lead_gain=0.14)
    # good ending: warm, C major
    song("ending", 84, ["C", "G", "Am", "F", "C", "G", "F", "C"],
         lead_rhythm=[1, 1, 2], arp_div=2, drums="slow", pad=True, seed=8, lead_kind="tri", lead_gain=0.22)
    # bad endings: sad, A minor, slow
    song("sad", 64, ["Am", "Dm", "E", "Am", "F", "Dm", "E", "E"],
         lead_rhythm=[2, 2], arp=False, drums="none", pad=True, seed=3, lead_kind="tri", lead_gain=0.24)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    if "--music-only" not in sys.argv:
        sfx()
    music()
    print("files:", len([f for f in os.listdir(OUT) if f.endswith(".wav")]))
