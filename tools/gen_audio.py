"""Génère les sons du jeu (effets + musique) par synthèse, sans fichier externe.
Usage : python3 tools/gen_audio.py   -> assets/audio/*.ogg
"""
import numpy as np, subprocess, os, tempfile
from scipy.io import wavfile

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)


def t(d):
    return np.arange(int(SR * d)) / SR


def env(n, a=0.005, r=0.1, sustain=None):
    e = np.ones(n)
    na = max(1, int(a * SR)); nr = max(1, int(r * SR))
    e[:na] = np.linspace(0, 1, na)
    e[-nr:] *= np.linspace(1, 0, nr) ** 2
    return e


def note(f, d, kind="sine", vol=1.0, a=0.005, r=None, vib=0.0):
    x = t(d)
    ph = 2 * np.pi * f * x + (vib * np.sin(2 * np.pi * 5 * x))
    if kind == "sine":
        w = np.sin(ph)
    elif kind == "square":
        w = np.sign(np.sin(ph)) * 0.5 + 0.5 * np.sin(ph)
    elif kind == "tri":
        w = 2 / np.pi * np.arcsin(np.sin(ph))
    elif kind == "saw":
        w = 2 * ((f * x) % 1) - 1
    elif kind == "bell":
        w = np.sin(ph) + 0.5 * np.sin(2.76 * ph) * np.exp(-x * 6) + 0.25 * np.sin(5.4 * ph) * np.exp(-x * 10)
    return w * env(len(x), a, r if r else d * 0.6) * vol


def mix(*parts):
    n = max(len(p[1]) + int(p[0] * SR) for p in parts)
    out = np.zeros(n)
    for start, sig in parts:
        s = int(start * SR)
        out[s:s + len(sig)] += sig
    return out


def noise(d, vol=1.0, lp=None):
    x = rng.standard_normal(int(SR * d))
    if lp:
        a = lp
        y = np.zeros_like(x)
        for i in range(1, len(x)):
            y[i] = y[i - 1] + a * (x[i] - y[i - 1])
        x = y / (np.abs(y).max() + 1e-9)
    return x * vol * env(len(x), 0.002, d * 0.9)


def save(name, sig, peak=0.8):
    sig = sig / (np.abs(sig).max() + 1e-9) * peak
    tmp = tempfile.mktemp(suffix=".wav")
    wavfile.write(tmp, SR, (sig * 32767).astype(np.int16))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "4",
                    os.path.join(OUT, name + ".ogg")], check=True)
    os.remove(tmp)


def hz(n):  # n = demi-tons depuis La 440
    return 440.0 * 2 ** (n / 12)


# ---------- Effets -------------------------------------------------------------------
save("click", mix((0, note(1200, 0.05, "sine", 1, 0.001, 0.04)), (0, note(1800, 0.03, "sine", 0.4, 0.001, 0.02))), 0.5)
save("build", mix((0, noise(0.12, 1, 0.08)), (0, note(110, 0.18, "tri", 1.2, 0.002, 0.15)),
                  (0.08, note(hz(3), 0.15, "bell", 0.5)), (0.15, note(hz(7), 0.2, "bell", 0.5)), (0.22, note(hz(12), 0.3, "bell", 0.5))), 0.75)
save("cash", mix((0, note(hz(15), 0.08, "square", 0.6, 0.001)), (0.07, note(hz(22), 0.35, "bell", 0.8))), 0.55)
save("error", mix((0, note(180, 0.12, "square", 1, 0.002, 0.05)), (0.13, note(140, 0.18, "square", 1, 0.002, 0.1))), 0.5)
save("demolish", mix((0, noise(0.4, 1, 0.05)), (0, note(70, 0.35, "tri", 1.4, 0.002, 0.3)), (0.05, noise(0.25, 0.5, 0.3))), 0.8)
save("unlock", mix(*[(i * 0.07, note(hz(n), 0.4, "bell", 0.7)) for i, n in enumerate([0, 4, 7, 12, 16])]), 0.7)
save("notify", mix((0, note(hz(12), 0.25, "bell", 0.6)), (0.09, note(hz(19), 0.35, "bell", 0.5))), 0.45)
save("animal", mix((0, note(520, 0.12, "tri", 0.8, 0.01, 0.08, vib=8)), (0.12, note(610, 0.15, "tri", 0.7, 0.01, 0.1, vib=10))), 0.4)
fan = [(0, 0, 0.18), (0.18, 4, 0.18), (0.36, 7, 0.18), (0.54, 12, 0.5), (0.9, 7, 0.18), (1.08, 12, 0.9)]
save("victory", mix(*[(s, note(hz(n), d, "square", 0.5, 0.005, d * 0.5) + note(hz(n - 12), d, "tri", 0.6)) for s, n, d in fan],
                    (1.08, note(hz(16), 0.9, "bell", 0.5))), 0.8)
save("defeat", mix(*[(i * 0.3, note(hz(n), 0.5, "tri", 0.8, 0.01, 0.3)) for i, n in enumerate([7, 6, 5, 0])]), 0.7)

# ---------- Musique : boucle légère et joyeuse (~38 s), style fanfare de parc ----------
BPM = 108
beat = 60 / BPM
bars = 16
total = bars * 4 * beat
L = int(total * SR) + SR
music = np.zeros(L)


def put(start_beat, sig, vol=1.0):
    s = int(start_beat * beat * SR)
    e = min(L, s + len(sig))
    music[s:e] += sig[:e - s] * vol


# Accords (I vi IV V) en Do majeur, 2 tours de 8 mesures
prog = [(0, [0, 4, 7]), (-3, [-3, 0, 4]), (5, [5, 9, 12]), (7, [7, 11, 14])] * 4
melody_a = [12, 14, 16, 19, 16, 14, 12, None, 9, 12, 14, 12, 9, 7, 9, None, 9, 12, 17, 16, 14, 12, 14, None, 14, 16, 14, 11, 12, None, None, None]
melody_b = [19, 21, 19, 16, 17, 16, 14, None, 12, 16, 19, 21, 19, 16, 14, None, 17, 16, 14, 12, 14, 16, 17, None, 16, 14, 11, 7, 12, None, None, None]
C = -9  # Do
for bar in range(bars):
    root, chord = prog[bar]
    b0 = bar * 4
    # Basse (oom-pah)
    for k in range(4):
        n = root if k % 2 == 0 else root + 7
        put(b0 + k, note(hz(C + n - 24), beat * 0.9, "tri", 1.0, 0.005, beat * 0.5), 0.55)
    # Accords sur les temps faibles
    for k in (1, 3):
        for n in chord:
            put(b0 + k + 0.0, note(hz(C + n), beat * 0.45, "square", 0.25, 0.005, beat * 0.3), 0.35)
    # Batterie : grosse caisse / caisse claire / charleston
    for k in range(4):
        if k % 2 == 0:
            kick = note(55, 0.15, "sine", 1.5, 0.001, 0.12) * np.exp(-t(0.15) * 18)
            put(b0 + k, kick, 0.6)
        else:
            put(b0 + k, noise(0.12, 0.6, 0.5), 0.25)
        put(b0 + k + 0.5, noise(0.04, 0.4, None), 0.08)
# Mélodie (croches = 0,5 temps) : A puis B
mel = melody_a + melody_b
for half in range(2):
    for i, n in enumerate(mel):
        if n is None:
            continue
        start = half * 32 + i * 1.0
        if start >= bars * 4:
            break
        put(start, note(hz(C + n), beat * 0.9, "square", 0.45, 0.01, beat * 0.6, vib=0.6), 0.5)
        put(start, note(hz(C + n + 12), beat * 0.6, "bell", 0.2), 0.3)
music = music[:int(total * SR)]
# fondu des bords pour une boucle propre
f = int(0.02 * SR)
music[:f] *= np.linspace(0, 1, f); music[-f:] *= np.linspace(1, 0, f)
save("music_park", music, 0.7)
print("ok")
