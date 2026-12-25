#!/usr/bin/env python3
"""
Sintetizador chiptune procedural para "Lua y la Ultima Chispa".
Genera musica (bucles) y efectos de sonido como WAV mono 22050 Hz 16 bit.
"""
import numpy as np, os, math, wave, random

SR = 22050
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "assets", "audio"))
os.makedirs(OUT, exist_ok=True)

NOTES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}

def freq(n):
    """n = 'A4' -> 440.0"""
    i = 1
    while i < len(n) and n[i] in "#b":
        i += 1
    name, octv = n[:i], int(n[i:])
    semis = NOTES[name]
    return 440.0 * 2 ** ((semis - 9) / 12 + (octv - 4))

SCALES = {
    "minor":     [0, 2, 3, 5, 7, 8, 10],
    "dorian":    [0, 2, 3, 5, 7, 9, 10],
    "major":     [0, 2, 4, 5, 7, 9, 11],
    "harmonic":  [0, 2, 3, 5, 7, 8, 11],
    "pentminor": [0, 3, 5, 7, 10],
}

def transpose(name, semis):
    i = 1
    while i < len(name) and name[i] in "#b":
        i += 1
    base, octv = name[:i], int(name[i:])
    total = NOTES[base] + semis
    octv += total // 12
    total %= 12
    inv = {v: k for k, v in NOTES.items()}
    return inv[total] + str(octv)

def osc(f, dur, kind="square", vol=0.2, duty=0.5, vib=0.0, vibf=5.0):
    n = max(1, int(SR * dur))
    t = np.arange(n) / SR
    if vib:
        ph = 2 * np.pi * (f * t + (vib * f / (2 * np.pi * vibf)) * (1 - np.cos(2 * np.pi * vibf * t)))
    else:
        ph = 2 * np.pi * f * t
    if kind == "square":
        s = np.sign(np.sin(ph) + 1e-9) * 0.7
        s = np.where((ph / (2 * np.pi)) % 1.0 < duty, 1.0, -1.0) * 0.7
    elif kind == "tri":
        s = 2 * np.abs(2 * ((ph / (2 * np.pi)) % 1.0) - 1) - 1
    elif kind == "saw":
        s = 2 * ((ph / (2 * np.pi)) % 1.0) - 1
    elif kind == "sine":
        s = np.sin(ph)
    elif kind == "bell":
        s = (np.sin(ph) * 0.6 + np.sin(2 * ph) * 0.25 + np.sin(3.01 * ph) * 0.12)
    return s * vol

def env(sig, a=0.005, d=0.05, s=0.7, r=0.08):
    n = len(sig)
    na, nd, nr = int(SR * a), int(SR * d), int(SR * r)
    e = np.ones(n)
    na = min(na, n)
    if na > 0:
        e[:na] = np.linspace(0, 1, na)
    nd = min(nd, max(0, n - na))
    if nd > 0:
        e[na:na + nd] = np.linspace(1, s, nd)
    ns = max(0, n - na - nd - nr)
    if ns > 0:
        e[na + nd:na + nd + ns] = s
    if nr > 0 and n - nr > 0:
        e[max(0, n - nr):] *= np.linspace(1, 0, min(nr, n))
    return sig * e

def mix(buf, sig, at):
    i = int(at * SR)
    n = min(len(sig), len(buf) - i)
    if n > 0:
        buf[i:i + n] += sig[:n]

def noise(dur, vol=0.15, decay=1.0, lp=0.3):
    n = int(SR * dur)
    s = np.random.RandomState(0).randn(n)
    # filtro paso bajo simple
    for _ in range(2):
        s = np.convolve(s, np.array([lp, 1 - lp]), mode="same")
    e = np.exp(-np.linspace(0, 6 * decay, n))
    return s * e * vol

# ------------------------------------------------------------------ musica
def chord_tones(root, scale, deg):
    sc = SCALES[scale]
    out = []
    for k in (0, 2, 4):
        d = deg + k
        octv_shift = d // len(sc)
        out.append(transpose(root, sc[d % len(sc)] + 12 * octv_shift))
    return out

def make_track(name, bpm, bars, prog, scale="minor", seed=1, drums="none",
               arp_lvl=0.10, mel_lvl=0.13, pad_lvl=0.07, bass_lvl=0.16,
               arp_rate=2, mel_density=0.55, kind_mel="square", fade=0.0):
    rnd = random.Random(seed)
    beat = 60.0 / bpm
    total = beat * 4 * bars
    buf = np.zeros(int(total * SR) + SR // 2)
    root = prog[0][0]
    for b in range(bars):
        r, deg = prog[b % len(prog)]
        tones = chord_tones(r, scale, deg)
        t0 = b * beat * 4
        # pad sostenido
        if pad_lvl > 0:
            for i, tn in enumerate(tones):
                dur = beat * 4
                mix(buf, env(osc(freq(tn), dur, "tri", pad_lvl / max(1, i), 0.5, vib=0.004, vibf=3),
                             0.25, 0.1, 0.8, 0.5), t0)
        # bajo: negras en 1 y 3 (+ octava)
        for k, off in enumerate((0, 2)):
            note = transpose(r, -12 + (0 if k == 0 else 0))
            mix(buf, env(osc(freq(note), beat * 0.9, "tri", bass_lvl, 0.5), 0.005, 0.15, 0.6, 0.2), t0 + off * beat)
        # arpegio
        aps = list(tones) + [transpose(tones[0], 12)] + list(reversed(tones))
        steps = 4 * arp_rate
        for k in range(steps):
            tn = aps[k % len(aps)]
            if arp_lvl > 0:
                mix(buf, env(osc(freq(transpose(tn, 12)), beat / arp_rate * 0.8, "square",
                                 arp_lvl, 0.125), 0.003, 0.08, 0.25, 0.05),
                    t0 + k * beat / arp_rate)
        # melodia
        if mel_lvl > 0:
            pos = 0.0
            scale_notes = [transpose(r, SCALES[scale][d % len(SCALES[scale])] + 12 * (d // len(SCALES[scale])))
                           for d in range(len(SCALES[scale]) * 2)]
            cadence = [t for t in tones] + [transpose(t, 12) for t in tones]
            while pos < 4 * beat - 0.01:
                if rnd.random() < mel_density:
                    dur = rnd.choice([beat, beat, beat * 0.5, beat * 1.5]) * rnd.choice([1, 1, 2])
                    dur = min(dur, 4 * beat - pos)
                    note = rnd.choice(cadence) if rnd.random() < 0.7 else rnd.choice(scale_notes)
                    tgt = freq(note)
                    sig = osc(tgt, dur * 0.95, kind_mel, mel_lvl, 0.25, vib=0.006, vibf=4.5)
                    mix(buf, env(sig, 0.01, 0.12, 0.6, 0.15), t0 + pos)
                    pos += dur
                else:
                    pos += beat * 0.5
        # bateria
        if drums != "none":
            for k in range(8):
                tt = t0 + k * beat / 2
                if drums in ("soft", "full") and k % 4 == 0:
                    mix(buf, noise(0.12, 0.18, 2.0, 0.15), tt)                     # bombo
                    mix(buf, env(osc(70, 0.12, "sine", 0.22), 0.001, 0.05, 0.4, 0.05), tt)
                if drums == "full" and k % 4 == 2:
                    mix(buf, noise(0.10, 0.13, 3.0, 0.6), tt)                     # caja
                if drums != "none" and k % 2 == 1:
                    mix(buf, noise(0.04, 0.05, 5.0, 0.9), tt)                     # charles
    buf = buf[:int(total * SR)]
    # fundido circular para loop limpio
    nl = int(SR * 0.02)
    if nl < len(buf):
        buf[:nl] *= np.linspace(0, 1, nl)
        buf[-nl:] *= np.linspace(1, 0, nl)
    peak = np.max(np.abs(buf)) or 1
    buf = buf / peak * 0.82
    write_wav(name, buf)
    return total

def write_wav(name, data, sr=SR):
    d = np.clip(data, -1, 1)
    pcm = (d * 32767).astype("<i2")
    p = os.path.join(OUT, name + ".wav")
    with wave.open(p, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(pcm.tobytes())
    print("  ->", name + ".wav", round(len(pcm) / sr, 1), "s")

# ------------------------------------------------------------------ sfx
def sfx(name, sig):
    write_wav("sfx_" + name, sig)

def build_sfx():
    t = lambda d: np.arange(int(SR * d)) / SR
    # salto: barrido ascendente
    d = 0.16; x = t(d)
    f = 320 + 420 * (x / d)
    ph = 2 * np.pi * np.cumsum(f) / SR
    s = np.where((ph / (2 * np.pi)) % 1 < 0.3, 1, -1) * 0.22
    sfx("jump", env(s, 0.002, 0.05, 0.15, 0.03))
    # dash: ruido filtrado con caida
    sfx("dash", env(noise(0.22, 0.28, 1.6, 0.35), 0.002, 0.05, 0.4, 0.08))
    # golpe: click + ruido corto
    d = 0.10; x = t(d)
    s = np.sign(np.sin(2 * np.pi * (120 + 300 * x) * x)) * 0.24 + noise(d, 0.14, 6, 0.5)
    sfx("hit", env(s, 0.001, 0.03, 0.3, 0.02))
    # daño: descenso disonante
    d = 0.35; x = t(d)
    f = 420 * np.exp(-3 * x / d) + 90
    s = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * 0.22
    sfx("hurt", env(s, 0.002, 0.1, 0.5, 0.15))
    # muerte: descenso largo
    d = 0.9; x = t(d)
    f = 340 * np.exp(-2.4 * x / d) + 55
    s = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * 0.2 + noise(d, 0.06, 1.2, 0.2)
    sfx("death", env(s, 0.005, 0.2, 0.6, 0.4))
    # recoger mota
    for nm, base, up in (("pickup", 880, 1.5), ("memory", 660, 2.6)):
        d = 0.30; x = t(d)
        s = np.zeros(len(x))
        for i, mul in enumerate([1, up, up * 1.5]):
            f = base * mul
            s += np.where((2 * np.pi * f * x / (2 * np.pi)) % 1 < 0.25, 1, -1) * (0.14 / (i + 1))
        sfx(nm, env(s, 0.003, 0.08, 0.4, 0.12))
    # farol (bench)
    d = 0.7; x = t(d)
    s = np.zeros(len(x))
    for i, f in enumerate([523, 659, 784, 1046]):
        st = i * 0.09
        n = int(SR * 0.3)
        s[int(SR * st):int(SR * st) + n] += env(osc(f, 0.3, "bell", 0.16), 0.002, 0.1, 0.3, 0.15)[:len(s[int(SR * st):int(SR * st) + n])]
    sfx("bench", s)
    # seleccion / confirmacion
    sfx("select", env(osc(1200, 0.05, "square", 0.10, 0.5), 0.001, 0.02, 0.4, 0.01))
    sfx("confirm", env(osc(990, 0.12, "square", 0.12, 0.5), 0.002, 0.04, 0.5, 0.04))
    # hechizo
    d = 0.32; x = t(d)
    f = 700 + 900 * np.sin(np.pi * x / d)
    s = np.where((2 * np.pi * np.cumsum(f) / SR / (2 * np.pi)) % 1 < 0.35, 1, -1) * 0.18
    sfx("spell", env(s, 0.004, 0.1, 0.4, 0.12))
    # curacion
    d = 0.55; x = t(d)
    s = np.zeros(len(x))
    for i, f in enumerate([392, 523, 659]):
        n = int(SR * 0.4)
        seg = env(osc(f, 0.4, "sine", 0.14), 0.05, 0.15, 0.5, 0.2)
        s[int(SR * i * 0.1):int(SR * i * 0.1) + n] += seg[:len(s[int(SR * i * 0.1):int(SR * i * 0.1) + n])]
    sfx("heal", s)
    # rugido del jefe
    d = 1.2; x = t(d)
    f = 70 + 40 * np.sin(2 * np.pi * 3 * x) + 30 * np.exp(-2 * x)
    s = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * 0.26 + noise(d, 0.12, 1.0, 0.1)
    sfx("roar", env(s, 0.03, 0.3, 0.7, 0.5))
    # puerta / verja
    sfx("gate", env(noise(0.5, 0.16, 1.4, 0.2), 0.01, 0.1, 0.5, 0.3))
    # secreto revelado
    d = 0.6; x = t(d)
    s = np.zeros(len(x))
    for i, f in enumerate([784, 988, 1175, 1568]):
        n = int(SR * 0.25)
        seg = env(osc(f, 0.25, "bell", 0.13), 0.002, 0.08, 0.3, 0.12)
        s[int(SR * i * 0.06):int(SR * i * 0.06) + n] += seg[:len(s[int(SR * i * 0.06):int(SR * i * 0.06) + n])]
    sfx("secret", s)
    # logro
    d = 0.9; x = t(d)
    s = np.zeros(len(x))
    for i, f in enumerate([659, 784, 988, 1318]):
        st = int(SR * (0.02 + i * 0.1))
        seg = env(osc(f, 0.4, "square", 0.11, 0.25), 0.005, 0.1, 0.4, 0.2)
        n = min(len(seg), len(s) - st)
        s[st:st + n] += seg[:n]
    sfx("achievement", s)
    # aterrizaje / pasos
    sfx("land", env(noise(0.10, 0.12, 4.0, 0.25), 0.001, 0.03, 0.2, 0.04))


if __name__ == "__main__":
    print("Musica...")
    # Cuna de Ceniza: nana melancolica en La menor
    make_track("music_cuna", 68, 16, [("A2", 0), ("F2", 0), ("C3", 0), ("G2", 0)], "minor",
               seed=3, arp_lvl=0.05, mel_lvl=0.11, pad_lvl=0.08, bass_lvl=0.13, arp_rate=1,
               mel_density=0.45, kind_mel="bell")
    # Jardin: dorian luminoso con arpegios
    make_track("music_jardin", 84, 16, [("D2", 0), ("A2", 0), ("B2", 0), ("G2", 0)], "dorian",
               seed=7, arp_lvl=0.09, mel_lvl=0.12, pad_lvl=0.06, bass_lvl=0.14, arp_rate=2,
               mel_density=0.6, drums="soft")
    # Sal: drone lento y cavernoso
    make_track("music_sal", 58, 16, [("E2", 0), ("C3", 0), ("A2", 0), ("B2", 0)], "harmonic",
               seed=12, arp_lvl=0.04, mel_lvl=0.10, pad_lvl=0.10, bass_lvl=0.15, arp_rate=1,
               mel_density=0.35, kind_mel="tri")
    # Corazon: tension grave
    make_track("music_corazon", 56, 16, [("C2", 0), ("C2", 0), ("G#2", 0), ("A#2", 0)], "harmonic",
               seed=21, arp_lvl=0.03, mel_lvl=0.08, pad_lvl=0.11, bass_lvl=0.17, arp_rate=1,
               mel_density=0.3, kind_mel="tri")
    # Jefe: rapido y percusivo
    make_track("music_boss", 138, 16, [("A2", 0), ("A2", 0), ("F2", 0), ("G2", 0)], "harmonic",
               seed=33, arp_lvl=0.10, mel_lvl=0.13, pad_lvl=0.05, bass_lvl=0.18, arp_rate=4,
               mel_density=0.75, drums="full")
    # Titulo: caja de musica
    make_track("music_title", 72, 8, [("C3", 0), ("A2", 0), ("F2", 0), ("G2", 0)], "major",
               seed=41, arp_lvl=0.06, mel_lvl=0.13, pad_lvl=0.07, bass_lvl=0.10, arp_rate=2,
               mel_density=0.5, kind_mel="bell")
    # Final: esperanzador
    make_track("music_final", 76, 16, [("C3", 0), ("G2", 0), ("A2", 0), ("F2", 0)], "major",
               seed=55, arp_lvl=0.08, mel_lvl=0.13, pad_lvl=0.08, bass_lvl=0.12, arp_rate=2,
               mel_density=0.55, kind_mel="bell", drums="soft")
    print("Efectos...")
    build_sfx()
    print("OK")
