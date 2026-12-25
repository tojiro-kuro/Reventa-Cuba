#!/usr/bin/env python3
"""
Blips de voz de cada personaje: sonidos cortos que suenan mientras escribe el dialogo.

Filosofia: cada personaje "habla" con un timbre propio, sin palabras (como las voces de
Undertale). El tono sigue a la personalidad:
- Cenizo: grave y calido, con un armonico suave.
- Liria: agudo y aireado, casi un canto.
- Brasa: medio y algo aspero (ruido mezclado).
- Polilla: rapido y agudo, con un toque de vibrato.
- Ferro: metalico (armonicos no enteros, como una campana pequena).
- Hilo: suave y tenue.
- El Corazon: muy grave, con cuerpo.
- Lua: brillante y limpio.
- narr: neutro, para las lineas sin personaje.

Sobrescribe assets/audio/sfx_voice_<id>.wav. Requiere numpy.
Uso: python3 tools/gen_voices.py
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_audio_v2 as g  # noqa: E402
from gen_audio import SR  # noqa: E402

D = 0.07  # duracion del blip (s)


def blip(f, timbre="soft", vib=0.0, noise=0.0, inharm=0.0, sub=0.0):
    t = np.arange(int(D * SR)) / SR
    fr = f * (1.0 + vib * np.sin(2 * np.pi * 14 * t))
    ph = 2 * np.pi * np.cumsum(fr) / SR
    s = np.sin(ph) + 0.35 * np.sin(2 * ph) * (1.0 if timbre != "soft" else 0.5)
    if inharm:
        s += inharm * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t * 60)
    if sub:
        s += sub * np.sin(2 * np.pi * f * 0.5 * t)
    if noise:
        s += noise * g._rng(7).randn(len(t)) * 0.6
    env = np.minimum(1, t / 0.004) * np.exp(-t * 26)
    return s * env


VOICES = {
    "lua":    dict(f=430, timbre="bright"),
    "cenizo": dict(f=175, timbre="warm"),
    "liria":  dict(f=640, timbre="soft", vib=0.02),
    "brasa":  dict(f=255, timbre="bright", noise=0.25),
    "polilla": dict(f=790, timbre="soft", vib=0.04),
    "ferro":  dict(f=205, timbre="bright", inharm=0.45),
    "hilo":   dict(f=520, timbre="soft"),
    "heart":  dict(f=108, timbre="warm", sub=0.5),
    "narr":   dict(f=330, timbre="soft"),
}


def main():
    print("Blips de voz...")
    for vid, p in VOICES.items():
        sig = blip(p["f"], p.get("timbre", "soft"), p.get("vib", 0.0),
                   p.get("noise", 0.0), p.get("inharm", 0.0), p.get("sub", 0.0))
        pk = float(np.max(np.abs(sig))) or 1.0
        g.write_wav("sfx_voice_" + vid, sig * (0.5 / pk))
    print("OK")


if __name__ == "__main__":
    main()
