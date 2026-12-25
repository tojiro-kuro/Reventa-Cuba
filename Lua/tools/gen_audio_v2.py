#!/usr/bin/env python3
"""
Banda sonora v2 de "Lua y la Ultima Chispa".

- Melodias escritas a mano (no aleatorias) y un MOTIVO CONDUCTOR, la "chispa" de Lua
  (E5 G5 A5 G5 E5 D5 C5), que reaparece en casi todas las zonas para que el jugador
  la reconozca en cada capitulo.
- Cada pista se renderiza en bucle circular: la reverberacion y las colas de nota
  dan la vuelta al principio, asi el bucle no tiene corte.
- Capas: pad detunado con filtro, bajo, arpegio, bateria suave y latido en el Corazon.
- Efectos: los sonidos de recompensa y de jefe reciben reverberacion corta.

Sobrescribe assets/audio/music_*.wav y sfx_*.wav. Requiere numpy y scipy.
Uso: python3 tools/gen_audio_v2.py
"""
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

import gen_audio as base  # reutiliza freq(), write_wav() y build_sfx()
from gen_audio import SR, freq, write_wav
import os

# Salida: assets/audio del proyecto (junto a tools/), no la ruta por defecto de gen_audio.
base.OUT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio"))
os.makedirs(base.OUT, exist_ok=True)

# ------------------------------------------------------------------ utilidades
def _t(d):
    return np.arange(int(SR * d)) / SR

def lp(sig, fc):
    sos = butter(2, fc, "low", fs=SR, output="sos")
    return sosfilt(sos, sig)

def hp(sig, fc):
    sos = butter(2, fc, "high", fs=SR, output="sos")
    return sosfilt(sos, sig)

def bp(sig, lo, hi):
    sos = butter(2, [lo, hi], "band", fs=SR, output="sos")
    return sosfilt(sos, sig)

def _rng(seed):
    return np.random.RandomState(seed)

# ------------------------------------------------------------------ instrumentos
def bell(f, d, v=0.2):
    """Campanilla de caja de musica: parciales inarmonicos que decaen."""
    t = _t(d)
    s = (np.sin(2 * np.pi * f * t)
         + 0.45 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t * 6)
         + 0.18 * np.sin(2 * np.pi * 3.01 * f * t) * np.exp(-t * 10))
    e = np.exp(-t * 3.0 / max(d, 0.25)) * np.minimum(1, t / 0.004)
    return s * e * v

def pluck(f, d, v=0.2):
    """Pulso triangular con ataque corto: arpegios y melodia de Jardin."""
    t = _t(d)
    tri = 2 * np.abs(2 * ((f * t) % 1) - 1) - 1
    s = 0.7 * tri + 0.3 * np.sin(2 * np.pi * f * t)
    e = np.exp(-t * 4.0 / max(d, 0.25)) * np.minimum(1, t / 0.003)
    return s * e * v

def lead(f, d, v=0.14):
    """Cuadrada de pulso estrecho, filtrada: la voz de combate del jefe."""
    t = _t(d)
    s = np.where(((f * t) % 1) < 0.25, 1.0, -1.0)
    e = np.minimum(1, t / 0.008) * np.exp(-t * 1.2 / max(d, 0.2))
    return lp(s, 2600) * e * v

def pad(f, d, v=0.08):
    """Tres sierras detunadas, filtradas, con ataque y release lentos."""
    t = _t(d)
    s = np.zeros(len(t))
    for k in (0.994, 1.0, 1.006):
        s += 2 * ((f * k * t) % 1) - 1
    s = lp(s / 3, 1300)
    a = min(int(0.45 * SR), len(t) // 3)
    r = min(int(0.6 * SR), len(t) // 2)
    e = np.ones(len(t))
    e[:a] = np.linspace(0, 1, a)
    e[-r:] *= np.linspace(1, 0, r)
    return s * e * v

def bass(f, d, v=0.2):
    t = _t(d)
    s = 0.7 * np.sin(2 * np.pi * f * t) + 0.3 * np.sign(np.sin(2 * np.pi * f * t))
    e = np.exp(-t * 2.0 / max(d, 0.2)) * np.minimum(1, t / 0.006)
    return lp(s, 600) * e * v

def kick(v=0.5):
    d = 0.22
    t = _t(d)
    f = 45 + 95 * np.exp(-t * 30)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 13) * v

def thump(v=0.5):
    """Latido del Corazon: grave, corto, con poco ataque."""
    d = 0.32
    t = _t(d)
    f = 40 + 25 * np.exp(-t * 18)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9) * np.minimum(1, t / 0.005) * v

def snare(v=0.22):
    d = 0.18
    t = _t(d)
    n = bp(_rng(3).randn(len(t)), 1100, 5200)
    tone = np.sin(2 * np.pi * 190 * t) * np.exp(-t * 30) * 0.6
    return (n * np.exp(-t * 22) + tone) * v

def hat(v=0.06, open_=False):
    d = 0.09 if open_ else 0.035
    t = _t(d)
    n = hp(_rng(int(v * 1000) + (7 if open_ else 0)).randn(len(t)), 7000)
    return n * np.exp(-t * (14 if open_ else 60)) * v * 2.2

# ------------------------------------------------------------------ mezcla en bucle
class Bus:
    """Buffer de un bucle. Lo que sobrepasa el final se envuelve al principio."""
    def __init__(self, beats, bpm):
        self.B = 60.0 / bpm
        self.n = int(round(beats * self.B * SR))
        self.buf = np.zeros(self.n)

    def add(self, sig, t):
        sig = sig[: self.n]
        i0 = int(round(t * SR)) % self.n
        first = min(len(sig), self.n - i0)
        self.buf[i0:i0 + first] += sig[:first]
        rest = len(sig) - first
        if rest > 0:
            self.buf[:rest] += sig[first:first + rest]

    def circular_reverb(self, wet, seconds=2.4, seed=5):
        """Reverberacion circular calibrada: la cola da la vuelta al bucle.
        El IR tiene energia unitaria, asi que la cola tiene el mismo nivel que la senal
        seca y 'wet' decide la proporcion. Se quitan graves antes (no emborrona) y
        se suaviza el agudo (sonido calido)."""
        n = self.n
        L = min(n, int(seconds * SR))
        t = np.arange(L) / SR
        ir = _rng(seed).randn(L) * np.exp(-t * 6.9 / seconds)   # cae 60 dB en 'seconds'
        ir[:int(0.015 * SR)] = 0                                 # predelay
        ir = lp(ir, 4500)
        ir = ir / (np.sqrt(np.sum(ir ** 2)) + 1e-9)
        ir_full = np.zeros(n)
        ir_full[:L] = ir
        src = hp(self.buf, 220)
        wet_sig = np.fft.irfft(np.fft.rfft(src) * np.fft.rfft(ir_full), n)
        dry = self.buf
        self.buf = (1 - wet) * dry + wet * wet_sig

# ------------------------------------------------------------------ notacion
CH = {  # acordes en octavas 2-4 (sostenidos en lugar de bemoles)
    "Am": ["A3", "C4", "E4"], "A": ["A3", "C#4", "E4"],
    "C": ["C3", "E3", "G3"], "F": ["F3", "A3", "C4"],
    "G": ["G3", "B3", "D4"], "Dm": ["D3", "F3", "A3"],
    "Em": ["E3", "G3", "B3"], "B": ["B2", "D#3", "F#3"],
    "Cm": ["C3", "D#3", "G3"], "G#": ["G#2", "C3", "D#3"],
    "A#": ["A#2", "D3", "F3"], "E": ["E3", "G#3", "B3"],
    "Bb": ["A#2", "D3", "F3"],
}

def parse(seq):
    out = []
    for tok in seq.split():
        name, dur = tok.split(":")
        out.append((None if name == "-" else name, float(dur)))
    return out

def phrases_to_track(phrases):
    """phrases: lista de (melodia, [acorde por compas]). Devuelve melodia y acordes."""
    notes, chords = [], []
    for mel, chs in phrases:
        toks = parse(mel)
        total = sum(d for _, d in toks)
        assert abs(total - 4 * len(chs)) < 1e-6, f"frase de {total} tiempos para {len(chs)} compases: {mel}"
        notes += toks
        chords += chs
    return notes, chords

# ------------------------------------------------------------------ render de pistas
TARGET_RMS = 0.14
def _knee(x, knee=0.72, ceil=0.92):
    """Limitador de rodilla: lineal por debajo de 'knee', suave hasta 'ceil'."""
    a = np.abs(x)
    over = a - knee
    soft = knee + (ceil - knee) * np.tanh(over / (ceil - knee))
    return np.sign(x) * np.where(a > knee, soft, a)

def render(name, bpm, phrases, melody="bell", pad_lvl=0.08, bass_pat=None, arp=None,
           drums=None, heart=False, drone=None, reverb=0.3, mel_lvl=0.2, bass_lvl=0.18,
           pad_on=True, bell_seed=0, harm=None, wind=0.0):
    notes, chords = phrases_to_track(phrases)
    bars = len(chords)
    bus = Bus(bars * 4, bpm)
    B = bus.B
    total_beats = bars * 4

    # Drone pedal sobre la tonica (Sal, Corazon)
    if drone:
        bus.add(bass(freq(drone), total_beats * B, 0.09), 0)

    for bar, cname in enumerate(chords):
        ch = CH[cname]
        t0 = bar * 4 * B
        if pad_on and pad_lvl > 0:
            for n in ch:
                bus.add(pad(freq(n), 4 * B + 0.4, pad_lvl), t0)
        root = freq(ch[0]) / 2
        if bass_pat == "half":
            bus.add(bass(root, 1.8 * B, bass_lvl), t0)
            bus.add(bass(root, 1.8 * B, bass_lvl * 0.85), t0 + 2 * B)
        elif bass_pat == "quarter":
            for k in range(4):
                bus.add(bass(root, 0.9 * B, bass_lvl * (1 if k % 2 == 0 else 0.7)), t0 + k * B)
        elif bass_pat == "whole":
            bus.add(bass(root, 4 * B, bass_lvl * 0.8), t0)
        elif bass_pat == "eighth":
            for k in range(8):
                f = root * (2 if k % 2 else 1)
                bus.add(bass(f, 0.45 * B, bass_lvl * (0.9 if k % 2 == 0 else 0.6)), t0 + k * B / 2)
        if arp:
            rate = arp  # fraccion de tiempo por nota
            tones = [freq(n) for n in ch] + [freq(n) * 2 for n in ch]
            seq = tones + list(reversed(tones))[1:-1]
            steps = int(round(4 / rate))
            for k in range(steps):
                f = seq[k % len(seq)]
                bus.add(pluck(f, rate * B * 0.9, 0.06 if rate >= 0.5 else 0.045), t0 + k * rate * B)

    # Melodia
    t = 0.0
    for i, (n, dur) in enumerate(notes):
        if n is not None:
            d = dur * B * 1.05
            if melody == "bell":
                sig = bell(freq(n), d, mel_lvl)
            elif melody == "pluck":
                sig = pluck(freq(n), d, mel_lvl)
            elif melody == "lead":
                sig = lead(freq(n), d, mel_lvl)
            bus.add(sig, t * B)
            if harm:  # segunda voz: misma linea, un intervalo por debajo
                f2 = freq(n) * 2 ** (-harm / 12)
                if melody == "bell":
                    sig2 = bell(f2, d, mel_lvl * 0.5)
                elif melody == "pluck":
                    sig2 = pluck(f2, d, mel_lvl * 0.5)
                else:
                    sig2 = lead(f2, d, mel_lvl * 0.4)
                bus.add(sig2, t * B)
        t += dur

    # Bateria
    if drums:
        for k in range(total_beats):
            tb = k * B
            if k % 4 in (0, 2):
                bus.add(kick(0.42 if drums == "full" else 0.28), tb)
            if drums == "full" and k % 4 in (1, 3):
                bus.add(snare(0.2), tb)
            if drums == "full":
                bus.add(hat(0.07), tb + B / 2)
            elif drums == "soft":
                bus.add(hat(0.035), tb + B / 2)
            if drums == "full" and k % 4 == 3:
                bus.add(hat(0.08, open_=True), tb + B / 2)

    # Viento: ruido filtrado que respira cada cuatro tiempos
    if wind > 0:
        for bar in range(bars):
            n = int(4 * B * SR)
            env_w = np.sin(np.pi * np.linspace(0, 1, n)) ** 2
            gust = bp(_rng(100 + bar).randn(n), 280, 1100) * env_w * wind
            bus.add(gust, bar * 4 * B)

    # Latido: lub-dub en cada pulso
    if heart:
        for k in range(total_beats):
            bus.add(thump(0.55), k * B)
            bus.add(thump(0.35), k * B + 0.32 * B)

    bus.circular_reverb(reverb, seconds=2.4 if reverb > 0.3 else 1.8)
    buf = bus.buf
    # Volumen uniforme entre zonas: mismo nivel medio para todas las pistas
    # Nivel medio y limitador de rodilla: solo actua en los picos, asi la pista
    # conserva su dinamica (pasajes suaves y fuertes) y no suena plana.
    for _ in range(3):
        rms = np.sqrt(np.mean(buf ** 2)) or 1
        buf = buf * (TARGET_RMS / rms)
        buf = _knee(buf)
    buf = buf * min(1.0, 0.9 / (np.max(np.abs(buf)) or 1.0))
    write_wav("music_" + name, buf)
    return bars * 4 * B

# ------------------------------------------------------------------ las pistas
# Motivo conductor (la chispa de Lua): E5 G5 A5 G5 E5 D5 C5

def track_title():
    # Caja de musica. Calida, lenta, la chispa suena como un recuerdo.
    ph = [
        ("E5:1 G5:1 A5:2 G5:1 E5:1 D5:1 C5:1", ["C", "Am"]),
        ("F5:2 E5:1 D5:1 C5:2 B4:2", ["F", "G"]),
        ("C5:1 E5:1 G5:2 A5:2 G5:1 F5:1", ["C", "Am"]),
        ("E5:2 D5:1 C5:1 D5:2 C5:2", ["F", "C"]),
        ("G5:1 A5:1 C6:2 A5:1 G5:1 E5:1 D5:1", ["C", "Am"]),
        ("F5:2 E5:1 D5:1 C5:2 B4:2", ["F", "G"]),
        ("C5:1 E5:1 G5:2 E5:2 A5:2", ["C", "Am"]),
        ("G5:2 E5:1 D5:1 C5:4", ["F", "C"]),
    ]
    render("title", 72, ph, melody="bell", pad_lvl=0.035, bass_pat=None,
           arp=0.5, drums=None, mel_lvl=0.2, reverb=0.35, pad_on=True, harm=4)

def track_cuna():
    # Nana en La menor. Cuna de Ceniza: intima, con el motivo como canto de cuna.
    ph = [
        ("E5:1 G5:1 A5:2 G5:1 E5:1 D5:1 C5:1", ["Am", "F"]),
        ("B4:2 A4:1 G4:1 A4:2 C5:2", ["C", "G"]),
        ("A4:1 C5:1 F5:2 E5:2 D5:2", ["Am", "F"]),
        ("D5:2 C5:1 B4:1 E5:4", ["Dm", "E"]),
        ("C5:1 D5:1 E5:2 A5:2 G5:2", ["Am", "F"]),
        ("E5:2 D5:1 C5:1 G4:4", ["C", "G"]),
        ("A4:1 C5:1 E5:1 F5:1 E5:2 D5:2", ["Am", "F"]),
        ("B4:1 C5:1 D5:2 E5:4", ["Dm", "E"]),
    ]
    render("cuna", 68, ph, melody="bell", pad_lvl=0.075, bass_pat="half",
           mel_lvl=0.2, bass_lvl=0.16, reverb=0.32, harm=3)

def track_jardin():
    # Dorio luminoso. Jardin: el agua que canta, con arpegios y polvo de luz.
    ph = [
        ("D5:1 F5:1 A5:2 G5:1 F5:1 E5:2", ["Dm", "A"]),
        ("D5:2 C5:1 D5:1 F5:2 A5:2", ["Bb", "G"]),
        ("A5:1 G5:1 F5:1 E5:1 D5:4", ["Dm", "A"]),
        ("C5:2 D5:2 F5:2 E5:2", ["Bb", "A"]),
        ("F5:1 E5:1 D5:1 F5:1 A5:2 G5:2", ["Dm", "A"]),
        ("F5:2 D5:2 C5:1 D5:1 F5:2", ["Bb", "G"]),
        ("A5:2 G5:1 F5:1 E5:2 D5:2", ["Dm", "A"]),
        ("A4:1 C5:1 D5:2 E5:2 A4:2", ["Bb", "A"]),
    ]
    render("jardin", 84, ph, melody="pluck", pad_lvl=0.055, bass_pat="quarter",
           arp=0.5, drums="soft", mel_lvl=0.17, bass_lvl=0.14, reverb=0.28, harm=3)

def track_sal():
    # Menor armonica, lenta y vacia. Sal: los ecos repiten lo que nadie dijo.
    ph = [
        ("E4:4 -:2 G4:2", ["Em", "C"]),
        ("A4:3 -:1 B4:2 C5:2", ["Am", "B"]),
        ("B4:2 A4:2 G4:2 E4:2", ["Em", "C"]),
        ("A4:4 -:4", ["Am", "B"]),
        ("G4:2 -:2 E5:2 D5:2", ["Em", "C"]),
        ("C5:2 B4:2 A4:2 -:2", ["Am", "B"]),
        ("E4:2 G4:2 B4:2 C5:2", ["Em", "C"]),
        ("A4:2 -:1 G#4:1 E4:4", ["Am", "B"]),
    ]
    render("sal", 58, ph, melody="bell", pad_lvl=0.085, bass_pat=None, drone="E2",
           mel_lvl=0.19, reverb=0.42, harm=3)

def track_corazon():
    # Tension grave con latido. Corazon: lo que late muy despacio.
    ph = [
        ("G4:3 -:1 D#4:2 D4:2", ["Cm", "G#"]),
        ("F4:2 D4:2 C4:4", ["A#", "G#"]),
        ("C5:2 A#4:2 G#4:2 G4:2", ["Cm", "G#"]),
        ("D4:3 -:1 F4:2 G4:2", ["A#", "G#"]),
        ("D#4:4 -:2 C4:2", ["Cm", "G#"]),
        ("F4:2 G#4:2 A#4:2 D4:2", ["A#", "G#"]),
        ("G4:2 -:2 D#4:2 C4:2", ["Cm", "G#"]),
        ("D4:6 -:2", ["A#", "G#"]),
    ]
    render("corazon", 56, ph, melody="bell", pad_lvl=0.09, bass_pat="whole", drone="C2",
           heart=True, mel_lvl=0.17, bass_lvl=0.15, reverb=0.4, harm=3)

def track_boss():
    # Jefe: rapido, con el motivo en mayor de tension (sostenido, ataque).
    ph = [
        ("A4:0.5 C5:0.5 E5:0.5 A5:0.5 G5:1 E5:1 D5:1 C5:1 E5:2", ["Am", "F"]),
        ("E5:1 D5:1 C5:0.5 D5:0.5 E5:1 A4:2 -:1 G4:1", ["G", "Am"]),
        ("C5:0.5 D5:0.5 E5:0.5 F5:0.5 E5:1 C5:1 A4:2 -:1 E4:1", ["Am", "F"]),
        ("G4:0.5 B4:0.5 D5:0.5 G5:0.5 A5:1 G5:1 E5:1 D5:1 C5:1 A4:1", ["G", "Am"]),
        ("A4:0.5 C5:0.5 E5:0.5 A5:0.5 G5:1 E5:1 D5:1 C5:1 E5:2", ["Am", "F"]),
        ("E5:1 D5:1 C5:0.5 D5:0.5 E5:1 A4:2 -:1 G4:1", ["G", "Am"]),
        ("C5:0.5 D5:0.5 E5:0.5 F5:0.5 E5:1 C5:1 A4:2 -:1 E4:1", ["Am", "F"]),
        ("G4:0.5 B4:0.5 D5:0.5 G5:0.5 A5:1 G5:1 E5:1 D5:1 C5:1 A4:1", ["G", "Am"]),
    ]
    render("boss", 138, ph, melody="lead", pad_lvl=0.04, bass_pat="eighth",
           arp=0.25, drums="full", mel_lvl=0.16, bass_lvl=0.2, reverb=0.2, harm=3)

def track_final():
    # Mayor, esperanzador: el motivo por fin en claro.
    ph = [
        ("E5:1 G5:1 A5:2 G5:1 E5:1 D5:1 C5:1", ["C", "G"]),
        ("A5:2 G5:1 F5:1 E5:2 D5:2", ["Am", "F"]),
        ("G5:1 A5:1 C6:2 A5:1 G5:1 F5:1 E5:1", ["F", "G"]),
        ("E5:2 D5:2 C5:4", ["G", "C"]),
        ("C5:1 E5:1 G5:2 E5:2 G5:2", ["C", "G"]),
        ("F5:1 E5:1 D5:2 C5:2 A4:2", ["Am", "F"]),
        ("A4:1 C5:1 F5:2 G5:2 E5:2", ["F", "G"]),
        ("C5:2 E5:2 G5:2 C6:2", ["G", "C"]),
    ]
    render("final", 76, ph, melody="bell", pad_lvl=0.08, bass_pat="half",
           drums="soft", mel_lvl=0.2, bass_lvl=0.14, reverb=0.3, harm=4)

# ------------------------------------------------------------------ efectos: reverberacion corta
_SFX_REVERB = {"pickup": 0.35, "memory": 0.45, "secret": 0.5, "achievement": 0.5,
               "bench": 0.5, "heal": 0.45, "roar": 0.35, "spell": 0.25}

def _ir(seconds, seed):
    t = np.arange(int(SR * seconds)) / SR
    ir = _rng(seed).randn(len(t)) * np.exp(-t * 6.0 / seconds)
    return ir / (np.sqrt(np.sum(ir ** 2)) + 1e-9)

def _sfx_wrapper(name, sig):
    wet = _SFX_REVERB.get(name)
    if wet:
        ir = _ir(0.9, 11)
        tail = fftconvolve(sig, ir)
        out = np.zeros(len(tail))
        out[:len(sig)] += sig
        out += tail * wet * 1.6
        sig = out[: len(sig) + int(SR * 0.4)]
    write_wav("sfx_" + name, sig)

def build_sfx():
    base.sfx = _sfx_wrapper  # build_sfx() llama a sfx() del modulo base
    base.build_sfx()

def track_mapa():
    # Musica del mapa: ambiente, lenta, con el motivo apenas insinuado. Mientras
    # el mapa esta abierto, la musica de la zona se apaga y suena esta.
    ph = [
        ("A4:4 -:4", ["Dm", "Bb"]),
        ("C5:2 -:2 E5:2 G5:2", ["C", "Am"]),
        ("-:4 E5:1 G5:1 A5:2", ["Dm", "Bb"]),
        ("G5:2 E5:2 -:4", ["C", "Am"]),
        ("-:2 A4:2 C5:2 -:2", ["Dm", "Bb"]),
        ("E5:1 G5:1 A5:2 G5:2 -:2", ["C", "Am"]),
        ("D5:4 -:2 C5:2", ["Dm", "Bb"]),
        ("A4:6 -:2", ["C", "Am"]),
    ]
    render("mapa", 60, ph, melody="bell", pad_lvl=0.05, bass_pat=None,
           drone="D2", mel_lvl=0.13, reverb=0.5, wind=0.10, harm=None)

# ------------------------------------------------------------------ efectos del mapa
def build_sfx_map():
    # Abrir: tres campanillas que suben y un soplo de papel
    d = 0.7; t = _t(d)
    out = np.zeros(len(t))
    for st, nn in ((0.0, "C5"), (0.09, "G5"), (0.18, "C6")):
        seg = bell(freq(nn), 0.45, 0.12)
        i0 = int(st * SR); out[i0:i0 + len(seg)] += seg[:len(out) - i0]
    out += bp(_rng(31).randn(len(t)), 2000, 6000) * np.sin(np.pi * np.minimum(1, t / d)) * 0.05
    _write_sfx("map_open", out, wet=0.4)
    # Mover el cursor: tic corto y seco
    d = 0.06; t = _t(d)
    _write_sfx("map_move", bell(freq("A6"), 0.06, 0.10) * 0.9 + hp(_rng(32).randn(len(t)), 4000) * np.exp(-t * 120) * 0.04)
    # Cerrar: dos notas que bajan
    d = 0.5; t = _t(d)
    out = np.zeros(len(t))
    for st, nn in ((0.0, "G5"), (0.1, "C5")):
        seg = bell(freq(nn), 0.35, 0.11)
        i0 = int(st * SR); out[i0:i0 + len(seg)] += seg[:len(out) - i0]
    _write_sfx("map_close", out, wet=0.35)

# ------------------------------------------------------------------ efectos v3: capas de impacto
def _write_sfx(name, sig, wet=0.0):
    if wet:
        tail = fftconvolve(sig, _ir(0.9, 17))
        out = np.zeros(len(tail)); out[:len(sig)] += sig
        out += tail * wet * 1.2
        sig = out[: len(sig) + int(SR * 0.4)]
    pk = np.max(np.abs(sig)) or 1.0
    if pk > 0.8:                      # evita recortes con el ruido
        sig = sig * (0.8 / pk)
    write_wav("sfx_" + name, sig)

def build_sfx_v3():
    """Capas de impacto y sonidos de avance. Sustituyen a los de gen_audio."""
    # Golpe: transitorio de ruido + cuerpo grave + clic
    d = 0.14; t = _t(d)
    click = bp(_rng(21).randn(len(t)), 900, 4200) * np.exp(-t * 90) * 0.5
    body = np.sin(2 * np.pi * np.cumsum(140 * np.exp(-t * 18) + 60) / SR) * np.exp(-t * 26) * 0.55
    sq = np.where(((260 * t) % 1) < 0.5, 1.0, -1.0) * np.exp(-t * 120) * 0.12
    _write_sfx("hit", click + body + sq)
    # Salto: barrido suave con aire
    d = 0.18; t = _t(d)
    f = 260 + 380 * (t / d) ** 0.7
    tri = 2 * np.abs(2 * ((np.cumsum(f) / SR) % 1) - 1) - 1
    air = bp(_rng(22).randn(len(t)), 1500, 5000) * np.exp(-t * 14) * 0.25
    s = tri * 0.22 * np.minimum(1, t / 0.004) * np.exp(-t * 7) + air
    _write_sfx("jump", s)
    # Dash: soplo de ruido que sube y se apaga
    d = 0.24; t = _t(d)
    env = np.sin(np.pi * np.minimum(1, t / d)) ** 1.6
    _write_sfx("dash", hp(_rng(23).randn(len(t)), 900) * env * 0.35)
    # Aterrizaje: peso grave con polvo
    d = 0.16; t = _t(d)
    thud = np.sin(2 * np.pi * np.cumsum(90 * np.exp(-t * 16) + 48) / SR) * np.exp(-t * 20) * 0.5
    dust = lp(_rng(24).randn(len(t)), 2200) * np.exp(-t * 26) * 0.25
    _write_sfx("land", thud + dust)
    # Recoger mota: campanilla de dos notas
    d = 0.5; t = _t(d)
    out = np.zeros(len(t))
    for st, f in ((0.0, freq("E6")), (0.08, freq("A6"))):
        seg = bell(f, 0.4, 0.16)
        i0 = int(st * SR); out[i0:i0 + len(seg)] += seg[:len(out) - i0]
    _write_sfx("pickup", out, wet=0.35)
    # Recuerdo: arpegio de campanillas (el motivo de Lua)
    d = 0.9; t = _t(d)
    out = np.zeros(len(t))
    for st, nn in ((0.0, "E5"), (0.1, "G5"), (0.2, "A5"), (0.36, "E6")):
        seg = bell(freq(nn), 0.7, 0.14)
        i0 = int(st * SR); out[i0:i0 + len(seg)] += seg[:len(out) - i0]
    _write_sfx("memory", out, wet=0.45)
    # Capitulo: el motivo entero como sello de entrada a una zona
    d = 2.2; t = _t(d)
    out = np.zeros(len(t))
    motif = [("E5", 0.0, 0.42), ("G5", 0.42, 0.42), ("A5", 0.84, 0.84),
             ("G5", 1.68, 0.42), ("E5", 2.1, 0.5)]
    for nn, st, dur in motif:
        seg = bell(freq(nn), dur * 1.6, 0.17)
        i0 = int(st * SR); out[i0:i0 + len(seg)] += seg[:len(out) - i0]
    pad_chord = pad(freq("E3"), 2.4, 0.05) + pad(freq("A3"), 2.4, 0.05)
    out[:len(pad_chord)] += pad_chord[:len(out)] * 0.8
    _write_sfx("chapter", out, wet=0.5)

# ------------------------------------------------------------------ main
if __name__ == "__main__":
    print("Musica v2 (motivo conductor)...")
    track_title()
    track_cuna()
    track_jardin()
    track_sal()
    track_corazon()
    track_boss()
    track_final()
    print("Efectos con reverberacion...")
    build_sfx()
    build_sfx_v3()
    print("Musica y efectos del mapa...")
    track_mapa()
    build_sfx_map()
    print("OK")
