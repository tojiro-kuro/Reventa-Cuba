# Audio de "Lúa · y la última chispa"

Guía de producción. Todo el audio se genera con código (sin samples externos), así que es reproducible.

## Regenerar y comprobar

```bash
python3 tools/gen_audio_v2.py   # música + efectos -> assets/audio/
python3 tools/audio_qa.py       # control de calidad -> docs/AUDIO_QA.md
```

Requisitos: `numpy`, `scipy`. `tools/gen_audio.py` queda como base (instrumentos antiguos y `build_sfx`); `gen_audio_v2.py` es la versión actual.

## El motivo: la chispa de Lúa

Un motivo de siete notas que reaparece en casi todas las zonas:

`E5 · G5 · A5 · G5 · E5 · D5 · C5`

Es el hilo conductor: el jugador lo reconoce en cada capítulo, aunque cambie el tono, el instrumento o el ritmo.

| Zona | Pista | Carácter | Instrumentos | Motivo |
|---|---|---|---|---|
| Título | `music_title` | caja de música, cálida, 72 bpm | campanillas, pad suave | completo, en do mayor |
| Cuna de Ceniza | `music_cuna` | nana en La menor, 68 bpm | campanillas, bajo, pad | completo, en menor |
| Jardín | `music_jardin` | dórico luminoso, 84 bpm | pluck, arpegio, batería suave | variado |
| Sal | `music_sal` | menor armónica, lenta, 58 bpm | campanillas, drone en Mi | disperso, con silencios |
| Corazón | `music_corazon` | grave, 56 bpm | campanillas, latido, drone en Do | fragmentado |
| Jefe | `music_boss` | rápido, 138 bpm | onda cuadrada, bajo en corcheas, batería | agresivo, en corcheas |
| Final | `music_final` | mayor, 76 bpm | campanillas, pad, batería suave | completo, esperanzador |

## Efectos

| Archivo | Uso |
|---|---|
| `sfx_hit`, `sfx_land`, `sfx_dash`, `sfx_jump` | golpe, aterrizaje, impulso y salto, con capas de transitorio y cuerpo |
| `sfx_pickup`, `sfx_memory` | recogida y recuerdo; el recuerdo toca el motivo |
| `sfx_chapter` | **sello de entrada a un capítulo**: el motivo completo. Todavía no está conectado al juego (ver abajo) |
| resto | sin cambios desde la versión base |

## Reglas de mezcla

- **Nivel de música:** RMS 0.13–0.15 en todas las pistas. Así no salta el volumen al cambiar de zona.
- **Picos:** nunca por encima de 0.92; el control de calidad lo comprueba.
- **Bucles:** la música se renderiza en bucle circular (la cola de la reverberación da la vuelta al principio) y el salto de unión debe quedar por debajo de 6 veces la mediana de pasos.
- **Efectos:** pico máximo 0.8 al generar; duración menor de 3 s.

## Pendiente

- **Conectar `sfx_chapter`:** hay que reproducirlo al entrar en una zona nueva con capítulo. El gancho es `Au.sfx("chapter")` en `World.gd`, donde ya se llama a `play_music` al cargar cada sala.
- **Pruebas por oído:** las métricas no sustituyen a escuchar. Hay que revisar en el juego la mezcla de cada zona y el equilibrio entre música y efectos.
- **Capas de intensidad:** el jefe podría ganar una capa de percusión en la segunda fase. Requiere cambios en `Boss.gd`.
