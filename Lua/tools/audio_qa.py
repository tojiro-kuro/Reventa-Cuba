#!/usr/bin/env python3
"""
Control de calidad automatico del audio de "Lua y la Ultima Chispa".

Comprueba cada WAV de assets/audio/ y escribe un informe en docs/AUDIO_QA.md.
Reglas (si una falla, el script sale con codigo 1):
  - 22050 Hz, mono, 16 bits.
  - Musica: nivel medio (RMS) dentro de 0.13-0.15, pico <= 0.92, sin recortes (>0.98),
    y salto en la union del bucle < 6 veces la mediana de pasos internos.
  - Efectos: pico <= 0.92 y duracion < 3 s.
  - Ningun archivo vacio ni con silencio total.

Uso: python3 tools/audio_qa.py
"""
import glob
import os
import sys
import wave

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
AUDIO = os.path.join(ROOT, "assets", "audio")
REPORT = os.path.join(ROOT, "docs", "AUDIO_QA.md")

RMS_MIN, RMS_MAX = 0.13, 0.15
PEAK_MAX = 0.92
SEAM_RATIO_MAX = 6.0
SFX_MAX_SECONDS = 3.0


def read_wav(path):
    with wave.open(path) as w:
        info = dict(channels=w.getnchannels(), width=w.getsampwidth(), rate=w.getframerate())
        raw = w.readframes(w.getnframes())
    x = np.frombuffer(raw, dtype="<i2").astype(float) / 32767.0
    return x, info


def check(path):
    x, info = read_wav(path)
    name = os.path.basename(path)
    is_music = name.startswith("music_")
    dur = len(x) / info["rate"]
    peak = float(np.max(np.abs(x))) if len(x) else 0.0
    rms = float(np.sqrt(np.mean(x ** 2))) if len(x) else 0.0
    clips = float(np.mean(np.abs(x) > 0.98)) if len(x) else 0.0
    problems = []

    if info["rate"] != 22050 or info["channels"] != 1 or info["width"] != 2:
        problems.append("formato distinto de 22050 Hz mono 16 bits")
    if len(x) == 0 or rms < 1e-4:
        problems.append("silencio o vacio")
    if peak > PEAK_MAX:
        problems.append(f"pico {peak:.2f} > {PEAK_MAX}")
    if clips > 0:
        problems.append(f"recortes {clips * 100:.3f}%")

    seam = None
    if is_music:
        if not (RMS_MIN <= rms <= RMS_MAX):
            problems.append(f"RMS {rms:.3f} fuera de {RMS_MIN}-{RMS_MAX}")
        steps = np.abs(np.diff(x))
        seam = abs(x[0] - x[-1]) / (np.median(steps) + 1e-9)
        if seam > SEAM_RATIO_MAX:
            problems.append(f"salto de bucle {seam:.1f}x la mediana")
    elif name.startswith("ambience_"):
        # cama de ambiente: bucle suave, mas bajo que la musica
        if not (0.02 <= rms <= 0.08):
            problems.append(f"RMS {rms:.3f} fuera de 0.02-0.08 (ambiente)")
        steps = np.abs(np.diff(x))
        seam = abs(x[0] - x[-1]) / (np.median(steps) + 1e-9)
        if seam > SEAM_RATIO_MAX:
            problems.append(f"salto de bucle {seam:.1f}x la mediana")
    else:
        if dur > SFX_MAX_SECONDS:
            problems.append(f"efecto de {dur:.1f} s (> {SFX_MAX_SECONDS})")

    return dict(name=name, dur=dur, peak=peak, rms=rms, seam=seam, problems=problems, music=is_music)


def main():
    files = sorted(glob.glob(os.path.join(AUDIO, "*.wav")))
    if not files:
        print("No hay WAV en", AUDIO)
        return 1
    rows = [check(f) for f in files]
    bad = [r for r in rows if r["problems"]]

    lines = ["# Control de calidad de audio", "",
             f"Archivos revisados: {len(rows)} · con problemas: {len(bad)}", "",
             "| Archivo | Duracion | Pico | RMS | Bucle | Estado |",
             "|---|---|---|---|---|---|"]
    for r in rows:
        seam = f"{r['seam']:.1f}x" if r["seam"] is not None else "-"
        estado = "OK" if not r["problems"] else "; ".join(r["problems"])
        lines.append(f"| {r['name']} | {r['dur']:.1f} s | {r['peak']:.2f} | {r['rms']:.3f} | {seam} | {estado} |")
    lines.append("")
    os.makedirs(os.path.dirname(REPORT), exist_ok=True)
    with open(REPORT, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))

    for r in rows:
        print(("FALLA " if r["problems"] else "ok    ") + r["name"] + ("  " + "; ".join(r["problems"]) if r["problems"] else ""))
    print(f"\n{len(rows)} archivos, {len(bad)} con problemas. Informe: docs/AUDIO_QA.md")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
