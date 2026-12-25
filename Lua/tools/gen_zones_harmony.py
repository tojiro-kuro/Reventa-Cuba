#!/usr/bin/env python3
"""
Pistas de zona armonizadas con la musica del mapa.

Filosofia (inspirada en el enfoque de Sky: Children of the Light):
- Un mismo "hogar" tonal: todas las zonas viven en la familia de re menor del mapa
  (Dm, Bb, C, Am, F) y comparten el bordón de re grave, la campanilla y la reverberacion.
  El mapa es el sitio donde se ven todas las zonas juntas: debe sonar a una sola obra.
- Cada zona cambia el COLOR, no la historia: la cuna es nana con campanillas, el jardin
  canta con pizzicato, la sal son ecos escasos con mucho silencio, el corazon es latido.
- Melodias escasas y con aire. El silencio forma parte de la melodia.
- La chispa de Lua (E5 G5 A5 G5 E5 D5 C5) aparece como voz reconocible en cada zona,
  pero nunca mas de una vez por zona, para que sea un recuerdo y no un tic.
- Mismo tempo del mapa (60 bpm) y mismo nivel medio, para que el fundido al abrir
  el mapa sea suave.

Sobrescribe assets/audio/music_cuna, music_jardin, music_sal y music_corazon.
Uso: python3 tools/gen_zones_harmony.py   (requiere numpy y scipy)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_audio_v2 as g  # noqa: E402  (reutiliza render(), instrumentos y mezcla)


def cuna():
    # Nana en re menor: campanillas lentas, bajo cada dos tiempos, viento leve.
    ph = [
        ("A4:2 -:2 C5:1 D5:1 E5:2", ["Dm", "Bb"]),
        ("G5:1 E5:1 D5:2 -:4", ["C", "Am"]),
        ("F5:2 -:1 E5:1 D5:2 C5:2", ["Dm", "Bb"]),
        ("A4:2 C5:2 -:4", ["C", "Am"]),
        ("E5:1 G5:1 A5:2 G5:1 E5:1 D5:1 C5:1", ["Dm", "Bb"]),  # la chispa
        ("D5:2 F5:2 E5:2 -:2", ["C", "Am"]),
        ("C5:4 A4:2 -:2", ["Dm", "Bb"]),
        ("-:2 D5:1 C5:1 A4:4", ["C", "Am"]),
    ]
    # segunda voz una tercera por debajo: la nana canta a dos voces
    g.render("cuna", 60, ph, melody="bell", pad_lvl=0.07, bass_pat="half",
             mel_lvl=0.16, bass_lvl=0.13, reverb=0.62, wind=0.10, drone="D2", harm=3)


def jardin():
    # Dorio luminoso: pizzicato que canta, la voz del agua. Mas notas, aun con aire.
    ph = [
        ("D5:1 F5:1 A5:1 G5:1 F5:2 E5:2", ["Dm", "Bb"]),
        ("C5:2 D5:2 -:4", ["C", "Am"]),
        ("A5:1 G5:1 F5:1 E5:1 D5:4", ["Dm", "Bb"]),
        ("G5:2 A5:1 C6:1 A5:4", ["C", "Am"]),
        ("E5:1 G5:1 A5:2 G5:1 E5:1 D5:1 C5:1", ["Dm", "Bb"]),  # la chispa
        ("F5:2 -:2 G5:2 A5:2", ["C", "Am"]),
        ("D5:1 F5:1 E5:1 D5:1 C5:4", ["Dm", "Bb"]),
        ("A4:2 C5:2 D5:4", ["C", "Am"]),
    ]
    # bajo con groove en corcheas: lo que da el empuje de Undertale sin romper la calma
    g.render("jardin", 60, ph, melody="pluck", pad_lvl=0.06, bass_pat="eighth",
             arp=0.5, mel_lvl=0.12, bass_lvl=0.12, reverb=0.55, wind=0.05, drone="D2", harm=None)


def sal():
    # Sal: pocas notas, eco largo, mucho silencio. Frio, pero no vacio.
    ph = [
        ("D5:4 -:4", ["Dm", "Bb"]),
        ("-:2 A4:2 -:4", ["C", "Am"]),
        ("F5:2 -:2 E5:4", ["Dm", "Bb"]),
        ("C5:2 -:2 A4:4", ["C", "Am"]),
        ("E5:1 -:1 G5:2 -:4", ["Dm", "Bb"]),
        ("A4:2 C5:2 -:4", ["C", "Am"]),
        ("D5:2 C5:2 -:4", ["Dm", "Bb"]),
        ("-:6 A4:2", ["C", "Am"]),
    ]
    g.render("sal", 60, ph, melody="bell", pad_lvl=0.07, bass_pat=None,
             mel_lvl=0.13, reverb=0.72, wind=0.14, drone="D2", harm=None)


def corazon():
    # Corazon: el latido manda, la melodia aparece entre golpes, tension con Bb y F.
    ph = [
        ("D5:2 -:2 A4:4", ["Dm", "Bb"]),
        ("F5:2 E5:2 -:4", ["F", "C"]),
        ("D5:4 C5:2 -:2", ["Dm", "Bb"]),
        ("-:2 A4:2 C5:4", ["F", "C"]),
        ("E5:1 G5:1 A5:2 G5:1 E5:1 D5:1 C5:1", ["Dm", "Bb"]),  # la chispa, en la sombra
        ("F5:2 -:2 E5:2 -:2", ["F", "C"]),
        ("D5:2 F5:2 -:4", ["Dm", "Bb"]),
        ("A4:6 -:2", ["F", "C"]),
    ]
    g.render("corazon", 60, ph, melody="bell", pad_lvl=0.06, bass_pat="whole",
             mel_lvl=0.12, bass_lvl=0.12, reverb=0.6, heart=True, drone="D2", harm=None)


if __name__ == "__main__":
    print("Pistas de zona armonizadas con el mapa...")
    cuna()
    jardin()
    sal()
    corazon()
    # el mapa se regenera con el mismo mastering, para que el fundido sea coherente
    g.track_mapa()
    print("OK")
