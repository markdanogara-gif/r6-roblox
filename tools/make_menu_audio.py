"""Composes and renders the menu audio, all of it from scratch (numpy only, ffmpeg to encode): audio/menu/
  menu-theme.ogg   "Totality": the main menu's music for Operation Eclipse. D minor with the flat second (E flat) as the shadow over
                   it, 72 beats a minute, 32 bars, 1 min 47 s. The light goes (a lone piano, wind), the moon
                   closes in (low strings start to run), totality (drums, horns, the theme in the strings), and it slides off again.
  menu-hover, menu-click, menu-back.ogg   the menus' own sounds
Everything is written into a buffer that is a circle, reverb included: what rings past the last bar rings into the first, so the
loop has no seam to hide. Run: python3 tools/make_menu_audio.py [folder for .wav copies]"""
import os, subprocess, sys, tempfile, wave
import numpy as np
from concurrent.futures import ThreadPoolExecutor

SR = 44100
BAR = 147000                       # samples: 4 beats at 72 a minute, exactly
BEAT = BAR // 4
BARS = 32
N = BAR * BARS
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio", "menu")
rng = np.random.default_rng(1231)
TAU = 2 * np.pi

NOTE = {"C": 0, "Db": 1, "C#": 1, "D": 2, "Eb": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "Ab": 8, "A": 9, "Bb": 10, "B": 11}
def hz(n): return 440.0 * 2 ** ((NOTE[n[:-1]] + 12 * (int(n[-1]) + 1) - 69) / 12)

# ===== buses =====
class Bus:
    def __init__(self): self.x = np.zeros((2, N), np.float32)
    def add(self, sig, at, gain=1.0, pan=0.0):
        """pan -1..1, equal power; at in samples, wraps round the loop"""
        at = int(at) % N
        a = (pan + 1) * np.pi / 4
        for ch, g in ((0, np.cos(a)), (1, np.sin(a))):
            s = (sig if sig.ndim == 1 else sig[ch]) * (g * 1.414 * gain)
            i = 0
            p = at
            while i < s.size:
                k = min(s.size - i, N - p)
                self.x[ch, p:p + k] += s[i:i + k]
                i += k; p = 0

def circular_filter(x, curve):
    """curve(f) -> gain; on the circle, so no edges"""
    f = np.fft.rfftfreq(x.shape[-1], 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) * curve(f), x.shape[-1]).astype(np.float32)
def lowpass(fc, order=2): return lambda f: 1 / np.sqrt(1 + (f / fc) ** (2 * order))
def highpass(fc, order=2): return lambda f: 1 / np.sqrt(1 + (fc / np.maximum(f, 1e-3)) ** (2 * order))
def both(*c): return lambda f: np.prod([k(f) for k in c], axis=0)

def reverb(x, seconds, bright, seed, pre=0.03):
    """a big hall: noise that dies away, the top of it faster"""
    r = np.random.default_rng(seed)
    n = int(SR * seconds * 1.3)
    t = np.arange(n) / SR
    out = np.empty_like(x)
    for ch in range(2):
        ir = np.zeros(n)
        for lo, hi, share in ((60, 400, 1.0), (400, 1600, 0.85), (1600, 5000, 0.55 * bright), (5000, 11000, 0.28 * bright)):
            f = np.fft.rfftfreq(n, 1 / SR)
            b = np.fft.irfft(np.fft.rfft(r.standard_normal(n)) * both(highpass(lo, 3), lowpass(hi, 3))(f), n)
            ir += b / np.sqrt(np.mean(b ** 2)) * np.exp(-6.9 * t / (seconds * share)) * (0.7 if lo > 1000 else 1)
        ir *= np.minimum(1, t / 0.02)
        for k in range(9): # the first walls
            ir[int(SR * (0.011 + 0.0085 * k + 0.004 * r.random()))] += 9 * r.choice((-1, 1)) * 0.8 ** k
        ir /= np.sqrt(np.sum(ir ** 2))
        full = np.zeros(N); p = int(SR * pre); full[p:p + n] = ir
        out[ch] = np.fft.irfft(np.fft.rfft(x[ch]) * np.fft.rfft(full), N)
    return out

# ===== instruments =====
T = 4096
def table(amps):
    ph = np.arange(T) * TAU / T
    y = np.zeros(T)
    for k, a in enumerate(amps, 1):
        if a: y += a * np.sin(k * ph + 2.4 * k * k % TAU)
    return y / np.sqrt(np.mean(y ** 2))
_tables = {}
def tables(f, kind):
    """a dark and a bright cycle for this pitch, nothing above 9 kHz"""
    key = (round(f, 2), kind)
    if key not in _tables:
        k = np.arange(1, max(2, min(90, int(9000 / f))))
        fk = k * f
        if kind == "string": # a bowed body: a few broad humps, the top rolled off
            body = 1 + 0.9 * np.exp(-((fk - 290) / 120) ** 2) + 0.8 * np.exp(-((fk - 520) / 170) ** 2) + 0.6 * np.exp(-((fk - 1150) / 420) ** 2)
            dark, light = body / k / (1 + (fk / 800) ** 2), body / k / (1 + (fk / 3200) ** 2)
        elif kind == "horn":
            body = 1 + 1.1 * np.exp(-((fk - 340) / 190) ** 2)
            dark, light = body / k ** 1.1 / (1 + (fk / 420) ** 3), body / k ** 0.75 / (1 + (fk / 1500) ** 3)
        elif kind == "voice": # an "ooh" a long way off
            body = 0.06 + np.exp(-((fk - 370) / 110) ** 2) + 0.5 * np.exp(-((fk - 820) / 130) ** 2) + 0.1 * np.exp(-((fk - 2700) / 300) ** 2)
            dark, light = body / k ** 0.8 / (1 + (fk / 900) ** 2), body / k ** 0.8
        _tables[key] = (table(dark), table(light))
    return _tables[key]

def smooth(n, points, r):
    """a slow random wander, about -1..1"""
    p = max(4, points)
    return np.interp(np.linspace(0, p - 1, n), np.arange(p), r.standard_normal(p) * 0.6)

def section(f, beats, kind="string", players=7, attack=0.9, release=1.6, bright=0.3, swell=0.0, vib=0.12, spread=0.75, seed=0):
    """several players on one note: each with their own tuning, vibrato and place in the room"""
    r = np.random.default_rng(seed)
    hold = beats * BEAT
    n = int(hold + release * SR)
    t = np.arange(n) / SR
    env = np.minimum(1, t / attack) ** 1.5 * np.where(np.arange(n) < hold, 1, np.exp(-4.5 * (t - hold / SR) / release)) * np.minimum(1, (n - np.arange(n)) / (0.05 * SR))
    if swell: env *= 1 + swell * np.sin(np.pi * np.clip(t * SR / hold, 0, 1)) ** 2
    shine = np.clip(bright * (0.45 + 0.75 * env / env.max()), 0, 1)
    dark, light = tables(f, kind)
    out = np.zeros((2, n), np.float32)
    for v in range(players):
        rate = 4.6 + 1.1 * r.random()
        depth = vib * np.clip((t - 0.35) / 1.2, 0, 1) # semitones, comes in once the note stands
        semis = r.normal(0, 0.055) + depth * np.sin(TAU * rate * t + TAU * r.random()) + 0.035 * smooth(n, int(t[-1] * 3), r)
        ph = (np.cumsum(f * 2 ** (semis / 12)) / SR + r.random()) % 1 * T
        i = ph.astype(np.int32) % T; k = ph - np.floor(ph); j = (i + 1) % T
        y = (dark[i] * (1 - k) + dark[j] * k) * (1 - shine) + (light[i] * (1 - k) + light[j] * k) * shine
        y *= env * (1 + 0.12 * smooth(n, int(t[-1] * 4), r))
        a = (np.clip((v / max(1, players - 1) * 2 - 1) * spread, -1, 1) + 1) * np.pi / 4
        out[0] += y * np.cos(a); out[1] += y * np.sin(a)
    return out / np.sqrt(players) * 0.1

def spiccato(f, seed, hard=1.0):
    """a short low-string stroke: bow noise, then the note, gone in a third of a second"""
    r = np.random.default_rng(seed)
    n = int(0.42 * SR); t = np.arange(n) / SR
    dark, light = tables(f, "string")
    y = np.zeros((2, n))
    for v in range(5):
        ph = ((t + 0.0) * f * 2 ** (r.normal(0, 0.06) / 12) + r.random()) % 1 * T
        i = ph.astype(int) % T
        b = np.exp(-t / 0.05) * 0.8 * hard
        late = int(r.uniform(0, 0.009) * SR)
        s = np.roll((dark[i] * (1 - b) + light[i] * b) * np.minimum(1, t / 0.006) * np.exp(-t / 0.115), late); s[:late] = 0
        a = (v / 4 * 0.8 + 0.6) * np.pi / 4
        y[0] += s * np.cos(a); y[1] += s * np.sin(a)
    f_ = np.fft.rfftfreq(n, 1 / SR)
    bow = np.fft.irfft(np.fft.rfft(r.standard_normal(n)) * both(highpass(700), lowpass(3800))(f_), n) * np.exp(-t / 0.018) * 0.5 * hard
    y = y / 2.2 + bow
    y[:, -400:] *= np.linspace(1, 0, 400)
    return y * 0.1

def piano(f, seconds=7.0, soft=0.7, seed=0):
    """felt between hammer and string"""
    r = np.random.default_rng(seed)
    n = int(seconds * SR); t = np.arange(n) / SR
    y = np.zeros((2, n))
    B = 0.00035
    for k in range(1, 15):
        fk = f * k * np.sqrt(1 + B * k * k)
        if fk > 7000: break
        amp = np.exp(-k * (0.42 + 0.28 * soft)) * (1 if k != 7 else 0.4)
        d1, d2 = 0.55 / (1 + 0.22 * k), 3.4 / (1 + 0.38 * k) * (262 / f) ** 0.4
        env = 0.55 * np.exp(-t / d1) + 0.45 * np.exp(-t / d2)
        for ch in range(2):
            for s in (-1, 1): # two strings a hair apart, so it moves as it dies
                y[ch] += amp * env * np.sin(TAU * fk * (1 + s * 0.00035) * t + r.uniform(0, TAU)) * (0.6 + 0.15 * s * (1 if ch else -1))
    f_ = np.fft.rfftfreq(n, 1 / SR)
    knock = np.fft.irfft(np.fft.rfft(r.standard_normal(n)) * both(highpass(90), lowpass(900))(f_), n) * np.exp(-t / 0.02) * 0.35
    y = (y + knock) * np.minimum(1, t / 0.004)
    y[:, -4000:] *= np.linspace(1, 0, 4000)
    return y * 0.2

def drum(size=1.0, seed=0, hard=1.0):
    """a big skin drum: the pitch drops as it's struck, a slap on top"""
    r = np.random.default_rng(seed)
    n = int(2.2 * SR); t = np.arange(n) / SR
    f0 = 52 / size
    ph = TAU * np.cumsum(f0 * (1 + 1.5 * np.exp(-t / 0.028) + 0.25 * np.exp(-t / 0.16))) / SR
    y = np.sin(ph) * np.exp(-t / (0.42 * size)) + 0.4 * np.sin(ph * 1.59 + 1) * np.exp(-t / 0.17) + 0.22 * np.sin(ph * 2.3 + 2) * np.exp(-t / 0.09)
    f_ = np.fft.rfftfreq(n, 1 / SR)
    skin = np.fft.irfft(np.fft.rfft(r.standard_normal(n)) * both(highpass(180), lowpass(1500 + 1800 * hard))(f_), n)
    y = np.tanh(1.5 * y) + skin * (0.75 * hard * np.exp(-t / 0.022) + 0.12 * np.exp(-t / 0.14))
    y *= np.minimum(1, t / 0.0015); y[-3000:] *= np.linspace(1, 0, 3000)
    return y * 0.35

def boom(seed=0):
    """the far-off impact under a new part: more felt than heard"""
    n = int(5 * SR); t = np.arange(n) / SR
    ph = TAU * np.cumsum(34 + 40 * np.exp(-t / 0.09)) / SR
    y = np.tanh(2.2 * np.sin(ph) * np.exp(-t / 1.25)) * np.minimum(1, t / 0.003)
    y[-4000:] *= np.linspace(1, 0, 4000)
    return y * 0.42 + 0.3 * np.pad(drum(1.25, seed, 0.6), (0, n - int(2.2 * SR)))

def glass(f, seed=0):
    """a rubbed glass: the ring of light round the moon"""
    n = int(8 * SR); t = np.arange(n) / SR
    r = np.random.default_rng(seed)
    env = np.minimum(1, t / 1.4) ** 2 * np.exp(-np.maximum(0, t - 1.4) / 1.7)
    y = np.zeros((2, n))
    for m, a in ((1, 1), (2.756, 0.16), (5.404, 0.05)):
        for ch in range(2): y[ch] += a * np.sin(TAU * f * m * (1 + r.normal(0, 0.0006)) * t + r.uniform(0, TAU)) * (1 + 0.25 * np.sin(TAU * (0.7 + 0.2 * ch) * t))
    y[:, -4000:] *= np.linspace(1, 0, 4000)
    return y * env * 0.07

def riser(beats, seed):
    """air drawn in before a new part; it stops dead on the beat"""
    n = int(beats * BEAT); r = np.random.default_rng(seed)
    k = np.linspace(0, 1, n)
    f_ = np.fft.rfftfreq(n, 1 / SR)
    out = np.empty((2, n))
    for ch in range(2):
        w = np.fft.rfft(r.standard_normal(n))
        lo, mid, hi = (np.fft.irfft(w * both(highpass(a, 2), lowpass(b, 2))(f_), n) for a, b in ((200, 500), (500, 1500), (1500, 5000)))
        out[ch] = lo * k ** 1.5 + mid * k ** 3 * 1.2 + hi * k ** 5 * 1.3
    out[:, -900:] *= np.linspace(1, 0, 900)
    return out * 0.13

# ===== the score =====
A, B_, C, D = 0, 8, 16, 24 # where the four parts start, in bars
CHORDS = { # bar -> bass, inner voices (low to high)
     0: ("D2", "D3 A3 D4 F4"),   1: ("D2", "D3 A3 D4 F4"),   2: ("Bb1", "D3 F3 Bb3 F4"),  3: ("Bb1", "D3 F3 A3 F4"),
     4: ("G1", "D3 G3 Bb3 D4"),  5: ("G1", "D3 G3 A3 D4"),   6: ("Eb2", "Eb3 G3 Bb3 Eb4"), 7: ("A1", "E3 A3 D4 E4"),
     8: ("D2", "D3 A3 D4 F4"),   9: ("C2", "E3 G3 C4 E4"),  10: ("Bb1", "D3 F3 Bb3 F4"), 11: ("G1", "D3 G3 Bb3 D4"),
    12: ("D2", "D3 F3 A3 F4"),  13: ("F2", "C3 F3 A3 C4"),  14: ("Eb2", "Eb3 G3 Bb3 Eb4"), 15: ("A1", "E3 A3 C#4 E4"),
    16: ("D2", "D3 A3 D4 F4"),  17: ("Bb1", "D3 F3 Bb3 F4"), 18: ("F2", "C3 F3 A3 F4"), 19: ("C2", "E3 G3 C4 E4"),
    20: ("G1", "D3 G3 Bb3 D4"), 21: ("D2", "D3 F3 A3 D4"),  22: ("Eb2", "Eb3 G3 Bb3 Eb4"), 23: ("A1", "E3 A3 C#4 E4"),
    24: ("D2", "D3 A3 D4 F4"),  25: ("D2", "D3 A3 D4 E4"),  26: ("Bb1", "D3 F3 Bb3 D4"), 27: ("Bb1", "D3 F3 A3 D4"),
    28: ("G1", "D3 G3 Bb3 D4"), 29: ("Eb2", "Eb3 G3 Bb3 D4"), 30: ("D2", "D3 A3 D4"),   31: ("D2", "D3 A3 E4"),
}
def level(bar): # how far the strings are up
    return {0: 0.42, 1: 0.45, 2: 0.5, 3: 0.52, 4: 0.55, 5: 0.58, 6: 0.68, 7: 0.7}.get(bar, 0.7 + 0.03 * (bar - 8) if bar < C else 1.0 if bar < D else max(0.42, 0.8 - 0.06 * (bar - D)))
# the theme, bars 16 to 23: (beat in the part, beats, note)
THEME = [(0, 3, "A4"), (3, 1, "G4"), (4, 2.5, "F4"), (6.5, 1.5, "D4"), (8, 3, "C5"), (11, 1, "A4"), (12, 2.5, "G4"), (14.5, 1.5, "E4"),
         (16, 2, "Bb4"), (18, 1, "A4"), (19, 1, "G4"), (20, 3, "A4"), (23, 1, "D5"), (24, 3, "Eb5"), (27, 1, "D5"), (28, 2, "C#5"), (30, 2, "E5")]
# the piano: the theme's bones, alone at the start, coming back at the end
PIANO = [(0, "D4"), (1.5, "A4"), (6, "G4"), (8, "F4"), (9.5, "D4"), (14, "A3"), (16, "D4"), (17.5, "Bb4"), (22, "A4"), (24, "G4"), (25.5, "Eb4"), (28, "E4"), (30, "A3"),
         (96, "D4"), (97.5, "A4"), (102, "E4"), (104, "F4"), (105.5, "D4"), (110, "A3"), (112, "Bb3"), (113.5, "D4"), (116, "G4"), (118, "Eb4"), (120, "D4"), (124, "A3"), (126, "D3")]

def compose():
    strings, low, brass, keys, drums, small, air = (Bus() for _ in range(7))
    jobs = []
    def play(bus, make, at, gain=1.0, pan=0.0): jobs.append((bus, make, at, gain, pan))
    seed = 0
    for bar, (bass, inner) in CHORDS.items():
        at, up = bar * BAR, level(bar)
        full = C <= bar < D
        for k, n in enumerate(inner.split()):
            seed += 1
            play(strings, lambda n=n, up=up, s=seed, full=full: section(hz(n), 4, players=8, attack=0.8 if full else 1.3, release=2.2, bright=0.14 + 0.32 * up * up, swell=0.25, seed=s),
                 at - 0.25 * SR, 0.62 * up)
        seed += 1
        play(low, lambda n=bass, up=up, s=seed: section(hz(n), 4, players=6, attack=0.7, release=1.8, bright=0.12 + 0.2 * up, vib=0.05, spread=0.35, seed=s), at - 0.15 * SR, 1.05 * up)
        if bar >= 14 and bar < D: # an octave under it
            play(low, lambda n=bass, s=seed: section(hz(n) if hz(n) < 60 else hz(n) / 2, 4, players=3, attack=0.5, release=1.2, bright=0.3, vib=0.02, spread=0.15, seed=s + 900), at, 0.55)
        # the running figure: eighths that creep in at the ninth bar, sixteenths with an accent in totality
        if B_ <= bar < D or bar == D:
            root = hz(bass) * (2 if hz(bass) < 62 else 1)
            top = {"D": 2 ** (7 / 12), "Bb": 2 ** (7 / 12), "G": 2 ** (7 / 12), "C": 2 ** (7 / 12), "F": 2 ** (7 / 12), "Eb": 2 ** (7 / 12), "A": 2 ** (1 / 12)}[bass[:-1]]
            if full: steps = [(i, (1, 1, 2, 1, 1, top, 1, 2, 1, 1, 2, 1, top, 1, 2, top)[i], 1.0 if i in (0, 6, 12) else 0.55 if i % 2 == 0 else 0.42) for i in range(16)]
            else: steps = [(i, (1, 0, 1, 0, top, 0, 1, 0, 1, 0, 1, 0, top, 0, 2, 0)[i], 0.9 if i in (0, 8) else 0.6) for i in range(0, 16, 2)]
            grow = 0.35 + 0.65 * (bar - B_) / 8 if bar < C else 1.0 if full else 0.0
            if bar == D: steps, grow = [(0, 1, 1.0)], 0.7
            for i, m, v in steps:
                seed += 1
                play(small, lambda f=root * m, s=seed, v=v: spiccato(f, s, v), at + i * BEAT // 4 + int(rng.normal(0, 90)), 1.15 * grow * v, 0.1)

    # the theme: violins, an octave of them for the second half, a far voice over it; horns answer underneath
    for i, (b, d, n) in enumerate(THEME):
        at = C * BAR + int(b * BEAT)
        play(strings, lambda n=n, d=d, i=i: section(hz(n), d, players=9, attack=0.22, release=0.9, bright=0.62, swell=0.2, vib=0.17, seed=3000 + i), at - 0.05 * SR, 1.0)
        if b >= 16: play(strings, lambda n=n, d=d, i=i: section(hz(n) / 2, d, players=6, attack=0.2, release=0.8, bright=0.55, vib=0.14, seed=3100 + i), at - 0.05 * SR, 0.7)
        play(air, lambda n=n, d=d, i=i: section(hz(n), d, "voice", players=6, attack=0.5, release=1.6, bright=0.5, vib=0.2, spread=1, seed=3200 + i), at, 0.42)
    for b, d, n, g in ((0, 4, "D3", 1), (4, 4, "F3", 0.8), (8, 4, "F3", 0.9), (12, 4, "G3", 0.9), (16, 4, "G3", 1), (20, 4, "A3", 1), (24, 4, "Bb3", 1.15), (28, 4, "A3", 1.1)):
        play(brass, lambda n=n, d=d, b=b: section(hz(n), d * 0.92, "horn", players=5, attack=0.3, release=0.7, bright=0.75, swell=0.5, vib=0.04, spread=0.5, seed=4000 + b), C * BAR + b * BEAT, 0.8 * g)
        play(brass, lambda n=n, d=d, b=b: section(hz(n) / 2, d * 0.9, "horn", players=4, attack=0.18, release=0.7, bright=0.9, swell=0.3, vib=0.02, spread=0.3, seed=4100 + b), C * BAR + b * BEAT, 0.62 * g)
    # horns a long way off as it gets dark, and once more as the light comes back
    for bar, n, g in ((6, "Eb3", 0.45), (7, "E3", 0.5), (14, "Eb3", 0.7), (15, "E3", 0.85), (29, "Eb3", 0.4), (30, "D3", 0.4)):
        play(brass, lambda n=n, b=bar: section(hz(n), 3.4, "horn", players=4, attack=1.0, release=1.4, bright=0.3, swell=0.8, vib=0.03, spread=0.6, seed=4200 + b), bar * BAR, g)
    # voices held behind the second part
    for bar, n in ((10, "F4"), (11, "G4"), (12, "A4"), (13, "A4"), (14, "Bb4"), (15, "A4"), (26, "F4"), (27, "F4"), (28, "D4")):
        play(air, lambda n=n, b=bar: section(hz(n), 4, "voice", players=6, attack=1.4, release=2.2, bright=0.4, vib=0.16, spread=1, seed=5000 + b), bar * BAR, 0.4)
    for i, (b, n) in enumerate(PIANO):
        play(keys, lambda n=n, i=i: piano(hz(n), seed=6000 + i), b * BEAT + int(rng.normal(0, 250)), 0.85 if b % 4 == 0 else 0.62, -0.18)
        if b in (0, 16, 96, 112): play(keys, lambda n=n, i=i: piano(hz(n) / 2, seed=6100 + i), b * BEAT + 300, 0.55, -0.25)
    # drums
    for bar in range(C, D):
        for s, v, big in ((0, 1.0, 1), (6, 0.6, 0), (8, 0.35, 0), (10, 0.55, 0), (12, 0.8, 1)) if bar % 2 == 0 else ((0, 0.95, 1), (3, 0.4, 0), (6, 0.65, 0), (12, 0.7, 1), (14, 0.5, 0), (15, 0.6, 0)):
            seed += 1
            play(drums, lambda s=seed, v=v, big=big: drum(1.0 if big else 0.68, s, v), bar * BAR + s * BEAT // 4 + int(rng.normal(0, 120)), 0.95 * v, 0 if big else (-0.35 if s % 4 else 0.35))
    for bar in range(12, C): # heard coming
        for s, v in ((0, 0.45), (12, 0.25 + 0.08 * (bar - 12))):
            seed += 1
            play(drums, lambda s=seed: drum(1.1, s, 0.25), bar * BAR + s * BEAT // 4, v)
    for i in range(12): play(drums, lambda i=i: drum(0.68, 7000 + i, 0.6), (C - 1) * BAR + 2 * BEAT + i * BEAT // 6, 0.14 + 0.04 * i, 0.3 * (-1) ** i)
    for bar, g in ((0, 0.4), (B_, 0.5), (C, 1.0), (20, 0.6), (D, 0.95)): play(drums, lambda b=bar: boom(b), bar * BAR, g)
    for bar, beats, g in ((B_, 4, 0.5), (C, 8, 1.0), (D, 4, 0.55)): play(air, lambda b=bar, n=beats: riser(n, b), bar * BAR - beats * BEAT, g)
    # the corona
    for i, (bar, n, g) in enumerate(((1, "A5", 0.6), (3, "E6", 0.4), (5, "D6", 0.5), (7, "A5", 0.5), (24, "D6", 0.9), (24, "A5", 0.7), (26, "F6", 0.45), (28, "Eb6", 0.5), (31, "A5", 0.6))):
        play(air, lambda n=n, i=i: glass(hz(n), 8000 + i), bar * BAR + BEAT, g, (-0.5, 0.5, 0.2)[i % 3])

    with ThreadPoolExecutor() as pool:
        for (bus, _, at, gain, pan), sig in zip(jobs, pool.map(lambda j: j[1](), jobs)): bus.add(sig, at, gain, pan)

    # wind over the dome, and the drone under everything: both turn a whole number of times in the loop
    k = np.arange(N) / N
    for ch in range(2):
        w = circular_filter(rng.standard_normal(N).astype(np.float32), lambda f: np.exp(-(np.log(np.maximum(f, 1) / 420) / 0.55) ** 2))
        h = circular_filter(rng.standard_normal(N).astype(np.float32), lambda f: np.exp(-(np.log(np.maximum(f, 1) / 1500) / 0.35) ** 2))
        w /= w.std(); h /= h.std()
        gust = 0.55 + 0.45 * np.sin(TAU * (5 * k + 0.13 * ch)) * np.sin(TAU * (3 * k + 0.3))
        air.x[ch] += 0.010 * w * gust + 0.003 * h * np.clip(gust, 0, 1) ** 2
        for f, g in ((hz("D1"), 0.035), (hz("D2"), 0.02), (hz("A2"), 0.007)):
            turns = round(f * N / SR)
            for d in (-3, 0, 4): low.x[ch] += g * np.sin(TAU * ((turns + d) * k + 0.07 * ch * (f > 60))) * (0.75 + 0.25 * np.sin(TAU * (4 * k + 0.2)))

    # the mix
    strings.x = circular_filter(strings.x, both(highpass(110), lowpass(9000)))
    low.x = circular_filter(low.x, both(highpass(28), lowpass(1500)))
    brass.x = circular_filter(brass.x, both(highpass(60), lowpass(5000)))
    small.x = circular_filter(small.x, both(highpass(55), lowpass(5200)))
    keys.x = circular_filter(keys.x, both(highpass(70), lowpass(5200)))
    drums.x = circular_filter(drums.x, both(highpass(26), lowpass(6500)))
    air.x = circular_filter(air.x, highpass(180))
    near = small.x * 2.6 + drums.x * 0.5 + strings.x * 0.45 + brass.x * 0.5 + low.x * 0.12
    far = air.x * 1.3 + keys.x * 1.9 + strings.x * 0.4 + drums.x * 0.22 + brass.x * 0.45
    wet = 0.27 * reverb(near, 2.3, 1.0, 11, 0.018) + 0.36 * reverb(far, 5.2, 0.95, 12, 0.045)
    wet = circular_filter(wet, highpass(120))
    mix = strings.x * 0.95 + low.x * 1.0 + brass.x * 0.95 + small.x * 3.4 + keys.x * 2.3 + drums.x * 1.0 + air.x * 1.15 + wet
    stems = {"strings": strings, "low": low, "brass": brass, "small": small, "keys": keys, "drums": drums, "air": air}
    return mix, {n: b.x for n, b in stems.items()}, wet

def master(mix):
    """evens the loud and the quiet parts out a little, rounds off the peaks"""
    power = circular_filter(np.mean(mix ** 2, axis=0), lambda f: np.exp(-(f / 0.35) ** 2)) # about a second and a half, on the circle
    lev = np.sqrt(np.maximum(power, 1e-9)); ref = np.sqrt(np.mean(mix ** 2))
    mix = mix * np.clip((lev / ref) ** -0.35, 0.6, 1.7)
    mix = circular_filter(mix, lambda f: (1 + 1.1 / (1 + (1700 / np.maximum(f, 1)) ** 2)) * (1 - 0.22 * np.exp(-(np.log(np.maximum(f, 1) / 270) / 0.6) ** 2))) # air on top, less wool in the middle
    mix = mix / np.sqrt(np.mean(mix ** 2)) * 10 ** (-17.5 / 20)
    return np.tanh(mix * 1.15) / 1.15 * 0.98

# ===== the menus' own sounds =====
def ui(kind):
    """Small dry switches: a knock of noise through the body of the thing it's in, no notes and nothing ringing on. (The first ones were
    little tuned beeps, and Mark called them dumb.) hover: a fingertip on a ridge; click: a key going down; back: the same key, softer and lower"""
    r = np.random.default_rng({"hover": 5, "click": 6, "back": 7}[kind])
    n = int({"hover": 0.05, "click": 0.12, "back": 0.12}[kind] * SR); t = np.arange(n) / SR
    f = np.fft.rfftfreq(n, 1 / SR)
    def knock(at, d, body, gain): # body: (centre, width in octaves, how much of it)
        x = np.fft.rfft(r.standard_normal(n)) * sum(g * np.exp(-(np.log2(np.maximum(f, 1) / c) / w) ** 2) for c, w, g in body)
        x = np.fft.irfft(x, n); x /= x.std()
        u = t - at
        return gain * x * np.where(u >= 0, np.minimum(1, np.maximum(u, 0) / 0.0006) * np.exp(-np.maximum(u, 0) / d), 0)
    def push(at, f0, d, gain): # the soft weight under it: too short and low to be a note
        u = np.maximum(t - at, 0)
        return gain * np.sin(TAU * f0 * (u - 0.3 * u * u / (2 * d))) * np.minimum(1, u / 0.002) * np.exp(-u / d) * (t >= at)
    if kind == "hover": y = knock(0, 0.0035, ((1500, 0.7, 1.0), (3200, 0.5, 0.25)), 1.0)
    elif kind == "click": y = knock(0, 0.003, ((2300, 0.6, 1.0), (900, 0.6, 0.6)), 0.5) + knock(0.011, 0.008, ((620, 0.7, 1.0), (1700, 0.6, 0.35)), 1.0) + push(0.011, 95, 0.016, 1.3)
    else: y = knock(0, 0.009, ((430, 0.7, 1.0), (1200, 0.6, 0.3)), 1.0) + push(0, 80, 0.018, 1.3)
    y *= np.minimum(1, (n - np.arange(n)) / 600)
    return np.stack([y, y]) / np.abs(y).max() * {"hover": 0.22, "click": 0.55, "back": 0.45}[kind]

def write(name, x, wavs):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(wavs, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        d = np.random.default_rng(0).uniform(-0.5, 0.5, x.shape) # dither
        w.writeframes(np.clip(np.round(x * 32767 + d), -32768, 32767).astype("<i2").T.tobytes())
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", path, "-c:a", "libvorbis", "-q:a", "6", "-map_metadata", "-1", os.path.join(OUT, name + ".ogg")], check=True)

if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if a != "--sounds"]
    wavs = args[0] if args else tempfile.mkdtemp()
    os.makedirs(wavs, exist_ok=True)
    for kind in ("hover", "click", "back"): write("menu-" + kind, ui(kind), wavs)
    if "--sounds" in sys.argv: sys.exit() # (the music takes minutes and hasn't changed)
    mix, stems, wet = compose()
    if args: np.savez(os.path.join(wavs, "stems.npz"), wet=wet[:, ::4], **{k: v[:, ::4] for k, v in stems.items()})
    write("menu-theme", master(mix), wavs)
