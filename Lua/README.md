# LÚA · y la última chispa

> «Cuando el sol se apagó, el mundo no se oscureció. Se quedó quieto.
> Y las cosas que se quedan quietas demasiado tiempo... se vuelven de piedra.»

Metroidvania 2D de plataformas y exploración, hecho **desde cero con Godot 4.6** (GDScript),
con estética pixel-art de siluetas y luz cálida, banda sonora chiptune generada por síntesis,
logros, secretos, y una historia contada en recuerdos.

![género](https://img.shields.io/badge/género-metroidvania%202D-ffd479)
![motor](https://img.shields.io/badge/Godot-4.6-478cbf)
![idioma](https://img.shields.io/badge/textos-español-c8d2e8)
![licencia](https://img.shields.io/badge/código-MIT-8fd18a)

---

## 1. La historia (sin spoilers grandes)

Lúa es una niña que lleva de la mano un farol de bronce con la **Última Chispa** del sol.
Nueve inviernos después de que el mundo se detuviera, despierta en un pueblo convertido
en piedra. Cenizo, el viejo farolero, le pide una cosa: bajar hasta el **Corazón**, en lo
hondo del mundo, y devolverle la luz.

Por el camino encontrará a Liria (una polilla que canta para que el agua no se detenga),
a Brasa (un caballero que se quedó a medio camino) y dieciséis **recuerdos** que cuentan,
en desorden, de dónde viene realmente esa niña.

- **4 zonas**: Cuna de Ceniza → Los Jardines Ahogados → Las Galerías de Sal → El Corazón de Ceniza.
- **16 salas** diseñadas a mano, 1 jefe final con dos fases y 2 guardianes intermedios.
- **16 recuerdos** coleccionables + **8 tablillas** de lore + **2 muros falsos**.
- **21 logros**, algunos ocultos.
- **Siete personajes** con arco propio (Cenizo, Liria, Brasa, Polilla, Ferro, Hilo, El Corazón).
- **3 encargos** de la Polilla con progreso visible en el **DIARIO** (menú de pausa).
- **4 episodios** con tarjeta de título y "Previamente…", y un **final verdadero** que se gana con los 16 recuerdos.
- Duración: ~45-90 minutos para terminar; más si buscas los 16 recuerdos, los encargos y el final verdadero.

## 2. Cómo jugar

### Controles de teclado

| Acción | Tecla |
|---|---|
| Moverse | `A` `D` / flechas |
| Saltar (doble salto tras las Alas) | `Espacio` / `Z` |
| Golpear con el farol (arriba / abajo en el aire) | `X` / `J` |
| Paso de Bruma (dash) | `C` / `K` |
| Destello (hechizo, gasta alma) | `V` / `L` |
| Curar (mantener, gasta 33 de alma) | `A` / `I` |
| Hablar / leer / encender farol | `E` / `Enter` |
| Pausa / menú | `Esc` |

Mando de Xbox/PlayStation: stick izquierdo, `A` saltar/hablar, `X` atacar, `B` dash,
`Y` hechizo, `LB` curar, `Start` pausa.

### Consejos (mecánicas que el juego no te explica)

- **Golpear hacia abajo en el aire** rebota sobre los enemigos (pogo): sirve para cruzar y
  para no caer en los pinchos.
- Cada golpe conectado llena el **orbe de alma**; con 33 de alma puedes curarte una máscara
  o lanzar un Destello.
- Los **faroles** son puntos de guardado: al encenderlos recuperas vida, guardas la partida y
  puedes **gastar motas** en mejoras (daño, máscara extra, alma máxima).
- Si mueres, reapareces en el último farol. No se pierde nada más.
- Hay paredes que no son paredes.

## 3. Qué hay dentro (técnico)

```
game/
├── project.godot            # Godot 4.6, resolución base 384x216 (stretch viewport, pixel perfect)
├── export_presets.cfg       # Linux, Windows, Web, macOS, iOS, Android
├── scenes/Main.tscn         # única escena; todo lo demás se construye por código
├── data/rooms.json          # 16 salas en ASCII + salidas + metadatos
├── shaders/crt.gdshader     # efecto CRT (scanlines, aberración, curvatura, ruido)
├── assets/
│   ├── sprites/             # 50 PNG generados proceduralmente (Python + Pillow)
│   ├── audio/               # 7 temas + 17 efectos, sintetizados con numpy
│   └── fonts/               # Silkscreen, Press Start 2P, VT323 (OFL)
└── scripts/
    ├── core/    GameState (autoload), Art, Audio, UiKit, Story (todo el guion)
    ├── world/   World (director: salas, cámara, FX, diálogos) y Room (terreno+colisiones)
    ├── entities/Player, Enemy, Boss, Projectile, Pickup, Prop
    └── ui/      HUD, DialogueBox, PauseMenu, TitleScreen, SequenceScreen
```

Peculiaridades interesantes:

- **El terreno no usa TileMap**: cada sala se hornea en una sola `ImageTexture` (autotile de
  16 vecinos) y las colisiones se generan fusionando rectángulos por fila y por columna.
  Cargar una sala es instantáneo y hay muy pocos nodos en escena.
- **Todo el arte es procedural**: `tools/gen_art.py` dibuja sprites, tiles, fondos, retratos,
  iconos y el efecto de luz con una paleta de siluetas frías + acentos dorados.
- **Toda la música es procedural**: `tools/gen_audio.py` sintetiza 7 bucles chiptune
  (ondas cuadradas, triángulo, ruido, vibrato, ADSR) y 17 efectos en WAV mono 22 kHz.
  Godot los comprime a IMA-ADPCM al importar (el audio completo ocupa ~3 MB).
- **Los niveles se generan con un script** (`tools/gen_levels.py`) que además valida
  simetría de puertas, cuenta recuerdos/tablillas y renderiza una previsualización.
- **Guardado** en JSON en `user://lua_save.json` (progreso, logros, flags, estadísticas).
- **Modos de prueba** en `scripts/Main.gd`, pensados para CI:
  - `--smoke` carga las 16 salas y simula entrada (detecta cuelgues/errores).
  - `--links` recorre **todas** las puertas y comprueba que llevan a la sala correcta.
  - `--bot` un bot juega solo (prueba de recorrido).
  - `--shot <dir>` capturas de pantalla de cada sala (útil para revisar arte en CI).
  - `--ui <dir>` capturas del título, diálogos y menús.

## 4. Abrir y editar el proyecto

1. Instala **Godot 4.6** (versión estándar, no .NET): <https://godotengine.org/download>
2. `Godot → Importar →` selecciona `game/project.godot`.
3. `F5` para jugar. `Esc` para el menú.

Para regenerar arte, audio y niveles (opcional, requiere Python 3 con Pillow y numpy):

```bash
cd tools
python3 gen_art.py      # sprites y tiles -> game/assets/sprites
python3 gen_audio.py    # música y efectos -> game/assets/audio
python3 gen_levels.py   # salas -> game/data/rooms.json + previsualización
```

## 5. Exportar

| Plataforma | ¿Se puede desde Linux? | Cómo |
|---|---|---|
| Linux / Windows / Web / Android | Sí | `godot --headless --export-release "Linux" build/linux/lua.x86_64` |
| macOS | Sí (sin firma) | `--export-release "macOS" build/macos/Lua.zip` |
| **iOS** | **Sí, con GitHub Actions** (`.ipa` sin firmar para TrollStore; no requiere Mac ni cuenta de pago) | Ver **`docs/EXPORTAR_iOS.md`** y `.github/workflows/ios.yml` (workflow sin ejecutar todavía en GitHub) |

Las builds no van incluidas en el proyecto para que pese menos: se generan con los comandos de arriba (carpeta `build/`, ignorada por git).

## 6. Créditos y licencias

- Código, arte, música y textos: generados para este proyecto. Código bajo licencia MIT
  (ver `LICENSE`), contenido creativo bajo CC BY 4.0.
- Tipografías: **Silkscreen** (Jason Kottke), **Press Start 2P** (CodeMan38),
  **VT323** (Peter Hull) — SIL Open Font License 1.1, ver `assets/fonts/OFL.txt`.
- Hecho con **Godot Engine 4.6.1** (MIT).

> Gracias por jugar. Y si el mundo se queda quieto demasiado tiempo, ya sabes:
> enciende un farol y cuenta esta historia.
