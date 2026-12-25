# Probar Lua y la Última Chispa en el móvil

Hay dos formas. La web es la más rápida; el APK es la experiencia más cercana al juego instalado.

## Opción 1 · Web (sin instalar nada)

1. Sube el proyecto a GitHub (rama `main`).
2. En el repositorio: **Settings → Pages → Source: GitHub Actions**.
3. Espera a que termine el workflow **CI · pruebas, builds y demo web** (pestaña *Actions*).
4. Abre en el móvil la dirección `https://<tu-usuario>.github.io/<nombre-del-repo>/`.

Los controles táctiles aparecen solos en pantallas táctiles (opción "auto" en Opciones).
Si quieres forzarlos o quitarlos: menú de título → Opciones → *Controles táctiles*.

## Opción 2 · APK de Android

1. En la pestaña **Actions**, abre la última ejecución de **CI** y descarga el artefacto **lua-android-debug**.
2. Descomprime el `.zip` si hace falta y pasa el archivo `lua-debug.apk` al móvil (cable, Drive, correo…).
3. En el móvil, al abrirlo por primera vez, permite **instalar apps de fuentes desconocidas** para el navegador o el gestor de archivos.
4. Instálalo y ábrelo.

Es un APK de **prueba**: está firmado con una clave de depuración, no sirve para publicarlo en Google Play. Solo funciona en móviles de 64 bits (arm64), que son casi todos los actuales.

## Qué mirar al probar

- **Pulgar izquierdo:** el joystick aparece donde pones el dedo. Caminar suave debe ser lento y caminar fuerte, rápido.
- **Botones de la derecha:** saltar (grande), atacar, dash (aparece tras conseguirlo), lanzar, enfocar. Mira si los tocas sin fallar y sin tapar a Lua.
- **Pausa:** arriba a la derecha. Debe ser difícil pulsarla por error.
- **Sonido:** el ambiente de cada zona, las gotas, las voces de los personajes al hablar. Dime si algo molesta o si el volumen está mal.
- **Pantalla:** el texto de los diálogos y del mapa se lee bien, y no hay nada importante escondido bajo los botones.

Cuando lo pruebes, cuéntame qué te ha parecido: qué botón cuesta, qué sonido sobra y qué pantalla se ve mal.
