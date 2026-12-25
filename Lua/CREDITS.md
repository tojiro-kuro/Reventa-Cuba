# Créditos

**Lúa · y la última chispa** — un juego pequeño sobre cosas que se quedan quietas.

| Área | Autoría |
|---|---|
| Diseño, código y niveles | Escrito para este proyecto (GDScript + Python) |
| Arte pixel-art | Generado proceduralmente con `tools/gen_art.py` (Pillow) |
| Música y efectos | Sintetizados con `tools/gen_audio.py` (numpy) |
| Motor | [Godot Engine 4.6.1](https://godotengine.org) (MIT) |
| Tipografías | Silkscreen © Jason Kottke · Press Start 2P © CodeMan38 · VT323 © Peter Hull — SIL OFL 1.1 |

## Licencias

- **Código**: MIT (ver `LICENSE`).
- **Arte, música y textos**: CC BY 4.0 (puedes reutilizarlos citando el origen).
- **Tipografías**: SIL Open Font License 1.1 (`assets/fonts/OFL.txt`).

## Herramientas usadas para construirlo

- Godot 4.6.1 (editor + plantillas de exportación)
- Python 3.13 + Pillow 13 + numpy 2.3
- Xvfb + Mesa (llvmpipe) para capturas automáticas en CI/Linux
