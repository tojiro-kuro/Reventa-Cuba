#!/usr/bin/env python3
"""
Audio ambiental de cada zona y sonidos de detalle.

Filosofia (igual que la musica: un mismo mundo, distinto color por zona):
- Cada zona tiene una CAMA en bucle (ambience_<zona>.wav): viento, agua, hogar o
  latido de fondo. Son bucles periodicos, sin corte en la union.
- Cada detalle visual tiene su sonido corto (sfx_drip_*, sfx_chime, sfx_rustle,
  sfx_ember): la gota que cae, la campanilla de cristal, la hoja, la brasa.
  Room.gd los dispara en el momento en que el detalle se ve.
- Todo queda por debajo de la musica: la cama va a ~-12 dB respecto a la pista.

Requiere numpy. Sobrescribe assets/audio/ambience_*.wav y sfx_drip_*, sfx_chime,
sfx_rustle, sfx_ember.
Uso: python3 tools/gen_ambience.py
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_audio_v2 as g  # noqa: E402
from gen_audio import SR, freq  # noqa: E402

L = 12.0                      # duracion del bucle de ambiente (s)
N = int(round(L * SR))


def _write(name, sig, peak=0.6):
    pk = float(np.max(np.abs(sig))) or 1.0
    g.write_wav(name, sig * (peak / pk))


def _rms_norm(sig, target):
    r = float(np.sqrt(np.mean(sig ** 2))) or 1.0
    return sig * (target / r)


# ---------------------------------------------------------- piezas periodicas
def pnoise(seed, lo, hi):
    """Ruido de banda limitada que da la vuelta al bucle (periodico por construccion)."""
    x = np.random.RandomState(seed).randn(N)
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(N, 1.0 / SR)
    # bordes suaves para no dejar tonos
    mask = np.clip((f - lo) / 40.0, 0, 1) * np.clip((hi - f) / 40.0, 0, 1)
    return np.fft.irfft(X * mask, N)


def cycle(k):
    """Envolvente periodica con k ciclos por bucle (k entero: no hay salto)."""
    return np.sin(2 * np.pi * k * np.arange(N) / N)


def place(buf, t0, sig):
    """Suma 'sig' empezando en t0 (s), envolviendo al principio del bucle."""
    i0 = int(round(t0 * SR)) % N
    idx = (np.arange(len(sig)) + i0) % N
    np.add.at(buf, idx, sig)


def blip(f, d, v, decay=None):
    t = np.arange(int(d * SR)) / SR
    e = np.exp(-t * (decay or 9.0 / d)) * np.minimum(1, t / 0.002)
    return (np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * 2.01 * f * t)) * e * v


def sweep(f0, f1, d, v):
    t = np.arange(int(d * SR)) / SR
    f = f0 + (f1 - f0) * (t / d)
    ph = 2 * np.pi * np.cumsum(f) / SR
    e = np.sin(np.pi * np.minimum(1, t / d)) ** 2
    return np.sin(ph) * e * v


# ---------------------------------------------------------- camas en bucle
def amb_cuna():
    buf = np.zeros(N)
    buf += pnoise(1, 120, 700) * (0.55 + 0.45 * cycle(1)) * 0.5        # viento suave
    buf += 0.02 * np.sin(2 * np.pi * 60 * np.arange(N) / SR)          # zumbido del farol
    rng = np.random.RandomState(11)
    for _ in range(9):                                                  # polvo que tintinea
        place(buf, rng.uniform(0, L), blip(float(rng.choice([1320, 1760, 2093])), 0.09, 0.012))
    return _rms_norm(buf, 0.035)


def amb_jardin():
    buf = np.zeros(N)
    buf += pnoise(2, 200, 1500) * (0.5 + 0.5 * cycle(1)) * 0.45        # brisa
    buf += pnoise(3, 400, 900) * (0.6 + 0.4 * cycle(2)) * 0.22         # agua que murmura
    rng = np.random.RandomState(21)
    for _ in range(5):                                                  # pajaros lejanos
        place(buf, rng.uniform(0, L), sweep(2800, 3400, 0.11, 0.012))
        place(buf, rng.uniform(0, L) + 0.15, sweep(3100, 2600, 0.08, 0.008))
    return _rms_norm(buf, 0.04)


def amb_sal():
    buf = np.zeros(N)
    buf += pnoise(4, 600, 3000) * (0.5 + 0.5 * cycle(1)) * 0.35        # viento frio
    rng = np.random.RandomState(31)
    notes = ["D5", "F5", "A5", "C6"]
    for _ in range(5):                                                  # cristales lejanos
        f = freq(str(rng.choice(notes)))
        place(buf, rng.uniform(0, L), g.bell(f, 2.6, 0.025))
    return _rms_norm(buf, 0.03)


def amb_corazon():
    buf = np.zeros(N)
    buf += pnoise(5, 30, 110) * (0.6 + 0.4 * cycle(7)) * 0.9            # retumbo grave
    rng = np.random.RandomState(41)
    for _ in range(14):                                                 # brasas que chisporrotean
        place(buf, rng.uniform(0, L), blip(float(rng.uniform(1800, 3200)), 0.02, 0.01, decay=180))
    return _rms_norm(buf, 0.04)


# ---------------------------------------------------------- sonidos de detalle
def sfx_drips():
    # gota que cae y salpica: tono que baja, con eco corto
    for i, f0 in enumerate([1400.0, 1180.0, 1640.0], start=1):
        d = 0.24
        drop = sweep(f0 * 1.25, f0 * 0.6, d, 1.0) * np.exp(-np.arange(int(d * SR)) / SR * 14)
        ring = blip(f0, 0.5, 0.35, decay=8)
        out = np.zeros(int(0.5 * SR))
        out[:len(drop)] += drop * 0.6
        out[:len(ring)] += ring * 0.5
        _write("sfx_drip_%d" % i, out, 0.55)


def sfx_chime():
    # campanilla de cristal de la sal: nota suave, larga
    d = 1.8
    out = g.bell(freq("A5"), d, 0.4)
    _write("sfx_chime", out, 0.5)


def sfx_rustle():
    # hoja que roza: ruido de banda media con ataque corto
    d = 0.42
    t = np.arange(int(d * SR)) / SR
    e = np.minimum(1, t / 0.06) * np.exp(-t * 7)
    out = g.bp(np.random.RandomState(51).randn(len(t)), 1800, 6500) * e
    _write("sfx_rustle", out, 0.4)


def sfx_ember():
    # brasa que salta: chasquido seco y tenue
    d = 0.09
    t = np.arange(int(d * SR)) / SR
    e = np.exp(-t * 60)
    out = g.hp(np.random.RandomState(61).randn(len(t)), 2200) * e
    _write("sfx_ember", out, 0.35)


if __name__ == "__main__":
    print("Camas de ambiente...")
    for name, fn in [("cuna", amb_cuna), ("jardin", amb_jardin),
                     ("sal", amb_sal), ("corazon", amb_corazon)]:
        g.write_wav("ambience_" + name, fn())
        print("  -> ambience_%s.wav %.1f s" % (name, L))
    print("Sonidos de detalle...")
    sfx_drips()
    sfx_chime()
    sfx_rustle()
    sfx_ember()
    print("OK")
