"""Makes the original weapon and gadget samples in audio/weapons/*.ogg (nothing recorded, nothing borrowed).

    python3 tools/make_weapon_audio.py [name ...]      needs numpy and ffmpeg

A gun's own file is the dry shot: a pressure pulse, a low thump, a body and a snap of noise that each die away at their
own speed, early echoes, and the action moving afterwards. How it rings on is separate (tail-*), picked in the game by
where the shot was fired. Every file starts on its first sample, so nothing has to be skipped. Loudness and peaks are set
at the end and printed. The game finds a file by its name: see S.FILE_IDS in src/shared/Sfx.lua.
"""
import json, os, subprocess, sys, zlib
import numpy as np

SR = 48000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio", "weapons")
FILES = {}


def file(name, peak=-1.0, loop=False):
    def add(fn):
        FILES[name] = (fn, peak, loop)
        return fn
    return add


# ===== building blocks =====
def t_(sec): return np.arange(int(sec * SR)) / SR
def db(x): return 10 ** (x / 20)


def band(x, lo, hi, order=4):
    """Butterworth-shaped band, done in the frequency domain (circular, so it is also safe for loops)."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    f[0] = 1e-6
    g = 1 / np.sqrt(1 + (f / hi) ** (2 * order))
    if lo:
        g = g / np.sqrt(1 + (lo / f) ** (2 * order))
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))


def noise(rng, n, lo, hi, order=3):
    x = band(rng.standard_normal(n), lo, hi, order)
    return x / (np.sqrt(np.mean(x ** 2)) + 1e-12)


def decay(n, t60, attack=0.0003, start=0.0):
    t = np.arange(n) / SR - start
    e = np.where(t >= 0, 10 ** (-3 * np.maximum(t, 0) / t60), 0)
    if attack > 0:
        e *= np.clip(t / attack, 0, 1)
    return e


def put(y, x, at, gain=1.0):
    i = int(at * SR)
    n = min(len(x), len(y) - i)
    if n > 0:
        y[i:i + n] += x[:n] * gain


def thump(n, f0, f1, t60, bend=0.03):
    """A falling low tone: the push of the blast."""
    t = np.arange(n) / SR
    f = f1 + (f0 - f1) * np.exp(-t / bend)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * decay(n, t60, 0.0008)


def friedlander(n, ms, b=1.2):
    """The textbook blast wave: straight up, falling through zero after `ms`, then a shallow suction."""
    t = np.arange(n) / SR / (ms / 1000)
    return np.where(t < 6, (1 - t) * np.exp(-b * t), 0)


def metal(rng, n, base, modes, t60, bright=1.0):
    """A struck metal part: a cluster of tones with no common pitch, plus the tick of contact."""
    t = np.arange(n) / SR
    y = np.zeros(n)
    for k in range(modes):
        f = base * (1 + 0.83 * k + rng.uniform(-0.25, 0.25))
        if f > 15000: break
        y += np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * 10 ** (-3 * t / (t60 * rng.uniform(0.5, 1.2) / (1 + 0.35 * k))) * bright ** k / (1 + 0.4 * k)
    tick = noise(rng, n, base * 0.8, min(16000, base * 6)) * decay(n, 0.012)
    return y / modes ** 0.5 + 0.8 * tick


def clack(rng, base=1900, t60=0.05, weight=0.5, bright=0.9, sec=0.14):
    """Two parts of a gun meeting: ringing metal and the knock of the heavier part behind it."""
    n = int(sec * SR)
    return metal(rng, n, base, 7, t60, bright) + weight * thump(n, base / 7, base / 9, 0.05) + weight * 0.7 * noise(rng, n, 250, 1300) * decay(n, 0.03)


def scrape(rng, sec, lo, hi, rough=70, up=True):
    n = int(sec * SR)
    g = 0.45 + 0.55 * np.clip(noise(rng, n, 5, rough), 0, 2)
    ramp = np.linspace(0.35, 1, n) if up else np.linspace(1, 0.35, n)
    return noise(rng, n, lo, hi, 2) * g * ramp * np.minimum(1, np.minimum(np.arange(n), np.arange(n)[::-1]) / (0.008 * SR))


def echoes(rng, x, first, last, count, gain, hi):
    """Early reflections: the shot off the nearest floor and walls, each one duller."""
    y = np.zeros_like(x)
    for k, at in enumerate(np.sort(rng.uniform(first, last, count))):
        put(y, band(x, 0, hi * (1 - 0.45 * k / count), 2), at, gain * rng.choice([-1, 1]) * (1 - 0.7 * k / count))
    return y


def drive(x, k):
    x = x / (np.abs(x).max() + 1e-12)
    return np.tanh(x * k) / np.tanh(k)


# ===== the guns =====
# ms = length of the blast's push; thump = (start Hz, end Hz, seconds to die away, level);
# body / snap = (low Hz, high Hz, seconds, level); crack = a bullet faster than sound; action = (bolt back s, home s, metal Hz, level)
GUNS = {
    # 5.56 rifles: a hard snap over a tight body. They differ in barrel length and action.
    "fire-ridgeback": dict(ms=0.55, thump=(150, 62, 0.18, 0.62), body=(180, 1500, 0.15, 0.95), snap=(1800, 9000, 0.055, 0.85), crack=0.5, action=(0.030, 0.068, 2100, 0.10), sec=0.62, drive=2.6),
    "fire-m4":        dict(ms=0.60, thump=(140, 60, 0.20, 0.66), body=(150, 1250, 0.17, 1.00), snap=(1600, 7600, 0.050, 0.72), crack=0.45, action=(0.032, 0.072, 1750, 0.12), sec=0.66, drive=2.8),
    "fire-r4c":       dict(ms=0.45, thump=(170, 70, 0.17, 0.75), body=(230, 1900, 0.13, 0.95), snap=(2200, 11500, 0.065, 1.05), crack=0.6, action=(0.027, 0.060, 2500, 0.11), sec=0.58, drive=3.0),
    # 5.45: duller and rounder, with a loose heavy action
    "fire-ak12":      dict(ms=0.70, thump=(122, 52, 0.24, 0.85), body=(120, 950, 0.20, 1.05), snap=(1300, 6200, 0.048, 0.60), crack=0.4, action=(0.034, 0.080, 1350, 0.20), sec=0.70, drive=2.7),
    # bullpup, very fast: short and barky
    # 31 December's guns
    "fire-l85":       dict(ms=0.62, thump=(132, 56, 0.21, 0.72), body=(140, 1150, 0.18, 1.00), snap=(1500, 7000, 0.050, 0.68), crack=0.45, action=(0.036, 0.082, 1500, 0.17), sec=0.68, drive=2.7),
    "fire-aug":       dict(ms=0.55, thump=(155, 66, 0.17, 0.66), body=(210, 1650, 0.14, 1.00), snap=(1900, 8600, 0.048, 0.78), crack=0.5, action=(0.031, 0.070, 2300, 0.09), sec=0.60, drive=2.7),
    "fire-g36c":      dict(ms=0.48, thump=(165, 68, 0.17, 0.70), body=(200, 1750, 0.14, 0.98), snap=(2000, 10200, 0.058, 0.95), crack=0.55, action=(0.029, 0.066, 1900, 0.15), sec=0.60, drive=2.8),
    "fire-c416":      dict(ms=0.44, thump=(178, 74, 0.16, 0.78), body=(250, 2050, 0.12, 1.00), snap=(2300, 11000, 0.060, 1.00), crack=0.55, action=(0.028, 0.063, 2250, 0.13), sec=0.56, drive=3.0),
    "fire-sr25":      dict(ms=0.95, thump=(112, 46, 0.30, 0.95), body=(110, 950, 0.25, 1.15), snap=(1300, 7800, 0.070, 0.90), crack=0.75, action=(0.040, 0.092, 1450, 0.13), sec=0.95, drive=2.9),
    "fire-m249":      dict(ms=0.66, thump=(128, 54, 0.20, 0.78), body=(150, 1300, 0.17, 1.02), snap=(1500, 7200, 0.046, 0.70), crack=0.45, action=(0.030, 0.074, 1150, 0.30), sec=0.64, drive=2.9),
    "fire-ump":       dict(ms=0.58, thump=(160, 68, 0.15, 0.90), body=(190, 1300, 0.13, 1.05), snap=(1500, 6200, 0.036, 0.52), crack=0.0, action=(0.028, 0.070, 1700, 0.24), sec=0.50, drive=2.3),
    "fire-evo":       dict(ms=0.38, thump=(205, 92, 0.10, 0.72), body=(340, 2500, 0.085, 1.0), snap=(2300, 9400, 0.036, 0.72), crack=0.15, action=(0.017, 0.040, 2600, 0.22), sec=0.40, drive=2.5),
    "fire-vector":    dict(ms=0.50, thump=(175, 74, 0.12, 0.88), body=(240, 1700, 0.10, 1.05), snap=(1800, 7400, 0.034, 0.58), crack=0.0, action=(0.016, 0.037, 2050, 0.26), sec=0.42, drive=2.5),
    "fire-ita12":     dict(ms=1.45, thump=(112, 47, 0.36, 1.0), body=(100, 1150, 0.28, 1.45), snap=(1200, 6200, 0.080, 0.92), crack=0.0, action=None, sec=1.00, drive=2.7),
    "fire-f2":        dict(ms=0.42, thump=(185, 82, 0.13, 0.8), body=(300, 2300, 0.105, 1.05), snap=(2000, 9800, 0.042, 0.85), crack=0.5, action=(0.022, 0.050, 2900, 0.15), sec=0.50, drive=3.0),
    # 12 gauge: the longest push of them all, mostly low
    "fire-m590a1":    dict(ms=1.60, thump=(105, 44, 0.42, 1.0), body=(90, 1000, 0.32, 1.45), snap=(1100, 5600, 0.085, 0.85), crack=0.0, action=None, sec=1.10, drive=2.6),
    "fire-tcsg12":    dict(ms=1.30, thump=(118, 50, 0.33, 0.95), body=(110, 1100, 0.25, 1.30), snap=(1300, 6800, 0.070, 0.90), crack=0.35, action=(0.038, 0.090, 1250, 0.17), sec=0.92, drive=2.8),
    # pistol rounds
    "fire-smg11":     dict(ms=0.36, thump=(210, 95, 0.10, 0.7), body=(380, 2600, 0.085, 1.0), snap=(2400, 9000, 0.032, 0.62), crack=0.0, action=(0.018, 0.043, 3300, 0.24), sec=0.42, drive=2.4),
    "fire-p9":        dict(ms=0.40, thump=(190, 80, 0.13, 0.85), body=(300, 2000, 0.12, 1.0), snap=(2100, 9500, 0.045, 0.75), crack=0.2, action=(0.024, 0.062, 2700, 0.18), sec=0.50, drive=2.6),
}
# with a suppressor: the push and the body are held back, the action and any crack of the bullet are left
SUPPRESSED = {
    "supp-rifle":   dict(ms=0.9, thump=(130, 60, 0.13, 0.80), body=(140, 900, 0.10, 0.80), snap=(1700, 6500, 0.050, 0.40), crack=0.32, action=(0.030, 0.068, 2100, 0.22), sec=0.45, drive=1.5, gas=0.30),
    "supp-pistol":  dict(ms=0.8, thump=(170, 85, 0.10, 0.85), body=(200, 1000, 0.075, 0.80), snap=(1500, 5000, 0.035, 0.28), crack=0.0, action=(0.022, 0.055, 2900, 0.32), sec=0.38, drive=1.4, gas=0.24),
    "supp-shotgun": dict(ms=1.8, thump=(100, 48, 0.24, 0.80), body=(100, 800, 0.17, 1.10), snap=(1000, 4000, 0.055, 0.28), crack=0.0, action=(0.038, 0.090, 1300, 0.20), sec=0.65, drive=1.6, gas=0.32),
}


def shot(rng, p):
    n = int(p["sec"] * SR)
    y = 1.5 * band(friedlander(n, p["ms"]), 25, 16000, 2)
    a, b, s, g = p["thump"]; y += g * thump(n, a, b, s)
    lo, hi, s, g = p["body"]; y += 0.75 * g * noise(rng, n, lo, hi, 2) * decay(n, s, 0.0006)
    lo, hi, s, g = p["snap"]; y += 0.6 * g * noise(rng, n, lo, hi, 2) * decay(n, s, 0.00008)
    if p["crack"]:  # the N-wave: up, down through zero and back up in a third of a millisecond, first to arrive
        k = int(0.00035 * SR); c = np.zeros(n); c[:k] = np.linspace(1, -1, k)
        y += 1.6 * p["crack"] * band(c, 900, 18000, 2) + 0.35 * p["crack"] * noise(rng, n, 3500, 14000, 2) * decay(n, 0.018, 0)
    if "gas" in p:  # what is left leaks out slowly
        y += p["gas"] * noise(rng, n, 1200, 7000, 2) * decay(n, 0.16, 0.004)
    y = y + echoes(rng, y, 0.0035, 0.032, 9, 0.30, 5200)
    y = drive(y, p["drive"])
    if p["action"]:
        back, home, f, g = p["action"]
        put(y, clack(rng, f, 0.045, 0.35, 0.95), back, g * 0.55)
        put(y, clack(rng, f * 0.82, 0.055, 0.5, 0.92), home, g * 0.7)
    fade = int(0.35 * n)
    y[-fade:] *= np.cos(np.linspace(0, np.pi / 2, fade)) ** 2
    return y


for _n, _p in GUNS.items(): file(_n)(lambda rng, p=_p: shot(rng, p))
for _n, _p in SUPPRESSED.items(): file(_n, -4.0)(lambda rng, p=_p: shot(rng, p))


# ===== how a shot rings on =====
@file("tail-indoor", -5.0)
def _(rng):  # a room: dense at once, gone in under half a second, treble first
    n = int(0.75 * SR); y = np.zeros(n)
    for lo, hi, t60, g in ((60, 250, 0.52, 1.0), (250, 900, 0.46, 0.95), (900, 3000, 0.34, 0.55), (3000, 8000, 0.2, 0.26)):
        y += g * noise(rng, n, lo, hi, 2) * decay(n, t60, 0.004)
    for at in np.sort(rng.uniform(0.006, 0.05, 14)): put(y, noise(rng, 900, 300, 4500) * decay(900, 0.012), at, 1.1)
    return y


@file("tail-outdoor", -5.0)
def _(rng):  # open air: a thin roll with the shot coming back off far walls
    n = int(2.1 * SR); y = np.zeros(n)
    for lo, hi, t60, g in ((50, 200, 1.9, 0.9), (200, 700, 1.6, 0.8), (700, 2200, 0.95, 0.38), (2200, 6000, 0.45, 0.14)):
        y += g * noise(rng, n, lo, hi, 2) * decay(n, t60, 0.012)
    for at, g, hi in ((0.085, 1.0, 3000), (0.16, 0.9, 2200), (0.27, 0.7, 1500), (0.42, 0.55, 1100), (0.63, 0.35, 800)):
        m = int(0.2 * SR); put(y, noise(rng, m, 90, hi, 2) * decay(m, 0.16, 0.007), at, 1.3 * g)
    return y


@file("tail-far", -4.0)
def _(rng):  # heard from the other side of the map: no edge left, only the rumble
    n = int(1.7 * SR)
    y = 1.0 * noise(rng, n, 45, 170, 2) * decay(n, 1.1, 0.014) + 0.75 * noise(rng, n, 170, 600, 2) * decay(n, 0.7, 0.010)
    for at, g in ((0.07, 0.8), (0.19, 0.6), (0.36, 0.4)):
        m = int(0.25 * SR); put(y, noise(rng, m, 60, 700, 2) * decay(m, 0.2, 0.012), at, g)
    return y


# ===== handling =====
@file("mag-out", -5.0)
def _(rng):  # catch pressed, magazine slides free
    y = np.zeros(int(0.42 * SR))
    put(y, clack(rng, 2600, 0.03, 0.2), 0.0, 0.6)
    put(y, scrape(rng, 0.17, 900, 5200, 90), 0.035, 0.30)
    put(y, clack(rng, 1250, 0.05, 0.7, 0.85), 0.20, 0.75)
    return y


@file("mag-in", -3.0)
def _(rng):  # finds the well, runs up, locks
    y = np.zeros(int(0.42 * SR))
    put(y, clack(rng, 1500, 0.03, 0.4, 0.85), 0.0, 0.40)
    put(y, scrape(rng, 0.10, 800, 4800, 100), 0.02, 0.30)
    put(y, clack(rng, 1050, 0.06, 1.1, 0.88), 0.125, 1.0)
    put(y, clack(rng, 2900, 0.03, 0.2), 0.137, 0.45)
    return y


@file("bolt-back", -4.0)
def _(rng):
    y = np.zeros(int(0.36 * SR))
    put(y, clack(rng, 2300, 0.03, 0.2), 0.0, 0.35)
    put(y, scrape(rng, 0.12, 1400, 7500, 140), 0.005, 0.38)
    put(y, clack(rng, 1700, 0.06, 0.7, 0.92), 0.125, 1.0)
    return y


@file("bolt-home", -2.0)
def _(rng):  # let go: it runs forward on its spring and slams shut
    y = np.zeros(int(0.32 * SR))
    put(y, scrape(rng, 0.045, 1600, 8000, 160), 0.0, 0.40)
    put(y, clack(rng, 1300, 0.07, 1.2, 0.93), 0.045, 1.2)
    put(y, clack(rng, 3400, 0.04, 0.1), 0.052, 0.4)
    return y


@file("pump-back", -3.0)
def _(rng):
    y = np.zeros(int(0.34 * SR))
    put(y, clack(rng, 1500, 0.035, 0.5, 0.88), 0.0, 0.45)
    put(y, scrape(rng, 0.13, 500, 4200, 80), 0.005, 0.48)
    put(y, clack(rng, 980, 0.07, 1.2, 0.86), 0.135, 1.1)
    return y


@file("pump-home", -2.0)
def _(rng):
    y = np.zeros(int(0.34 * SR))
    put(y, scrape(rng, 0.11, 550, 4600, 80), 0.0, 0.46)
    put(y, clack(rng, 860, 0.08, 1.5, 0.86), 0.11, 1.25)
    put(y, clack(rng, 2300, 0.04, 0.2), 0.122, 0.45)
    return y


@file("shell-in", -5.0)
def _(rng):  # a hollow plastic shell pushed past the catch into the tube
    y = np.zeros(int(0.36 * SR))
    put(y, noise(rng, 2400, 350, 2200) * decay(2400, 0.035), 0.0, 0.40)
    put(y, scrape(rng, 0.13, 450, 3000, 60), 0.02, 0.34)
    put(y, clack(rng, 1750, 0.04, 0.6, 0.85), 0.16, 0.95)
    return y


@file("slide", -3.0)
def _(rng):  # a pistol's slide let go
    y = np.zeros(int(0.26 * SR))
    put(y, scrape(rng, 0.03, 2000, 9000, 160), 0.0, 0.35)
    put(y, clack(rng, 2100, 0.045, 0.7, 0.95), 0.03, 1.0)
    return y


@file("dry-fire", -8.0)
def _(rng):
    y = np.zeros(int(0.12 * SR)); put(y, clack(rng, 3100, 0.018, 0.25, 0.8), 0, 1); return y


@file("selector", -10.0)
def _(rng):
    y = np.zeros(int(0.10 * SR)); put(y, clack(rng, 4200, 0.012, 0.1, 0.7), 0, 0.6); put(y, clack(rng, 3300, 0.014, 0.15, 0.7), 0.022, 1); return y


@file("casing-brass", -8.0)
def _(rng):  # a small tube ringing as it hops
    y = np.zeros(int(0.55 * SR))
    for at, g in ((0, 1.0), (0.13, 0.55), (0.215, 0.33), (0.27, 0.2), (0.305, 0.12)):
        n = int(0.16 * SR); put(y, metal(rng, n, 4300 * rng.uniform(0.96, 1.05), 4, 0.10, 0.8), at, g)
    return y


@file("casing-shell", -9.0)
def _(rng):  # plastic with a brass foot
    y = np.zeros(int(0.5 * SR))
    for at, g in ((0, 1.0), (0.15, 0.5), (0.24, 0.28), (0.29, 0.15)):
        n = int(0.1 * SR); put(y, noise(rng, n, 500, 2600) * decay(n, 0.03) * 0.8 + 0.35 * metal(rng, n, 2500, 3, 0.05, 0.7), at, g)
    return y


@file("melee-swing", -7.0)
def _(rng):  # air moving: noise whose pitch rises and falls with the arm
    n = int(0.30 * SR); t = np.linspace(0, 1, n); y = np.zeros(n)
    for c in (350, 700, 1300, 2300):
        y += noise(rng, n, c * 0.7, c * 1.5) * np.exp(-((t - 0.42 - 0.05 * np.log2(1300 / c)) / 0.15) ** 2) * (1300 / c) ** 0.4
    return y


@file("knife-hit", -3.0)
def _(rng):
    n = int(0.30 * SR)
    return 1.2 * thump(n, 160, 65, 0.10) + 0.8 * noise(rng, n, 150, 1100) * decay(n, 0.09, 0.001) + 0.25 * noise(rng, n, 1500, 5500) * decay(n, 0.14, 0.02)


# ===== gadgets =====
@file("drone-motor", -12.0, loop=True)
def _(rng):  # wheels and small gears. Mostly noise beating at the gear's rate, so it whirrs without holding a note
    n = 2 * SR; t = np.arange(n) / SR
    wobble = 1.0 * np.sin(2 * np.pi * 1.5 * t) + 0.6 * np.sin(2 * np.pi * 3.5 * t + 1)  # whole cycles in 2 s: the ends meet
    gear = 0.6 + 0.4 * np.sin(2 * np.pi * 96 * t + wobble)
    y = 1.0 * noise(rng, n, 500, 2600, 2) * gear + 0.55 * noise(rng, n, 2600, 7000, 2) * gear ** 2 + 0.45 * noise(rng, n, 90, 380, 2)
    return y + 0.16 * np.sin(2 * np.pi * 192 * t + 2 * wobble)


@file("drone-hop", -6.0)
def _(rng):
    y = np.zeros(int(0.28 * SR)); put(y, clack(rng, 1900, 0.03, 0.5, 0.8), 0, 0.9); put(y, scrape(rng, 0.10, 900, 5000, 120, False), 0.012, 0.35); return y


@file("drone-land", -4.0)
def _(rng):  # hard plastic and rubber on a floor
    y = np.zeros(int(0.30 * SR))
    for at, g in ((0, 1.0), (0.075, 0.45), (0.13, 0.2)):
        n = int(0.12 * SR); put(y, noise(rng, n, 250, 2400) * decay(n, 0.04) + 0.9 * thump(n, 230, 120, 0.05) + 0.2 * metal(rng, n, 1600, 4, 0.03, 0.7), at, g)
    return y


@file("thermite-burn", -3.0)
def _(rng):  # 1.6 s: the length of the burn in the game (Gadgets INFO.HardBreach.Burn) plus a short fade
    n = int(1.85 * SR); t = np.arange(n) / SR
    flick = 0.75 + 0.25 * np.clip(noise(rng, n, 3, 28), -2, 2)
    y = (0.9 * noise(rng, n, 1800, 9000, 2) + 0.7 * noise(rng, n, 250, 1500, 2) + 0.6 * noise(rng, n, 45, 220, 2)) * flick
    for at in rng.uniform(0.02, 1.6, 95): put(y, noise(rng, 700, 1500, 12000) * decay(700, 0.007), at, rng.uniform(1, 4.5))
    return drive(y * np.clip(t / 0.03, 0, 1) * np.clip((1.85 - t) / 0.25, 0, 1), 1.6)


# The planting and the alarm follow the rhythm of a clip Mark sent on Dec 30: quick key ticks with a high pip every second, then a
# hard buzzing alarm about four times a second. The rhythm only: the sounds here are made from scratch.
def pip(freq, long):
    t = t_(long + 0.02)
    e = np.clip(t / 0.003, 0, 1) * np.clip((long - t) / 0.012, 0, 1)
    return (np.sin(2 * np.pi * freq * t) + 0.12 * np.sin(2 * np.pi * freq * 2 * t)) * e


@file("defuser-work", -7.0)
def _(rng):  # from the moment the lid is up (1.95 s in) to the end of the 7 s hold
    y = np.zeros(int(5.05 * SR)); t = t_(5.05)
    y += 0.012 * (np.sin(2 * np.pi * 118 * t) + 0.5 * np.sin(2 * np.pi * 236 * t)) * np.clip(t / 0.4, 0, 1)  # the case's own hum
    at = 0.10
    while at < 4.75:  # keys: runs of quick ones with short stops
        for _ in range(rng.integers(3, 8)):
            if at < 4.75: put(y, clack(rng, rng.uniform(2300, 3300), 0.014, 0.3, 0.7), at, rng.uniform(0.28, 0.6))
            at += rng.uniform(0.09, 0.15)
        at += rng.uniform(0.05, 0.22)
    for k in range(5): put(y, pip(3150, 0.075), 0.45 + k, 0.34)
    put(y, clack(rng, 1500, 0.05, 0.9), 4.90, 1.0)  # the last key
    return y


@file("defuser-set", -3.0)
def _(rng):  # it arms: a heavy clamp with a low thump under it
    y = np.zeros(int(0.9 * SR)); t = t_(0.7)
    put(y, clack(rng, 900, 0.08, 1.4, 0.88), 0, 1.0); put(y, clack(rng, 1900, 0.05, 0.5), 0.09, 0.6)
    put(y, np.sin(2 * np.pi * (52 * t + 9 * (1 - np.exp(-t * 14)) / 14 * 4)) * np.exp(-t * 7) * np.clip(t / 0.004, 0, 1), 0.02, 1.1)
    return y


PULSE = 0.23  # seconds from one alarm pulse to the next
def alarm():  # one pulse: a buzzer in a small case, strongest between 2.5 and 6 kHz
    n = int(PULSE * SR); t = np.arange(n) / SR
    y = sum(np.sin(2 * np.pi * 520 * h * t + h * h * 0.7) * np.exp(-((h - 6.5) / 3.2) ** 2) for h in range(1, 16))
    return y * np.clip(t / 0.004, 0, 1) * np.clip((0.185 - t) / 0.010, 0, 1)


@file("defuser-beep", -8.0)
def _(rng): return alarm()  # a single pulse


@file("defuser-alarm", -8.0, loop=True)
def _(rng): return np.tile(alarm(), 8)


# ===== out =====
def main(only):
    os.makedirs(OUT, exist_ok=True)
    meta = {}
    for name, (fn, peak, loop) in FILES.items():
        rng = np.random.default_rng(zlib.crc32(name.encode()))
        y = fn(rng)
        if not loop:
            y = band(np.concatenate([y, np.zeros(2400)]), 28, 19000, 2)[:len(y)]  # no rumble below hearing, no DC
            f = int(0.012 * SR); y[-f:] *= np.linspace(1, 0, f)
            thr = np.abs(y).max() * 0.02; y = y[int(np.argmax(np.abs(y) > thr)):]  # first sample = the sound
        y = y / np.abs(y).max() * db(peak)
        meta[name] = {"len": round(len(y) / SR, 3), "peak_db": peak, "loop": loop}
        if only and name not in only: continue
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "7",
                        os.path.join(OUT, name + ".ogg")], input=y.astype(np.float32).tobytes(), check=True)
    json.dump(meta, open(os.path.join(OUT, "weapons.json"), "w"), indent=1)
    print(len(meta), "files,", round(sum(m["len"] for m in meta.values()), 1), "s")


main(sys.argv[1:])
