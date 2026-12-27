# Instalar Lua en el iPhone con TrollStore

Esta guía es para tu caso: iPhone con **Dopamine** y **TrollStore**, sin cuenta de pago de Apple.
TrollStore instala un `.ipa` **sin firmar**, así que no hace falta certificado ni Apple Developer.

## 1. Compilar el `.ipa` en GitHub Actions

El workflow es `.github/workflows/ios.yml` ("iOS build (Godot 4.6)"). Corre en un Mac virtual de GitHub (`macos-14`), así que no necesitas Mac.

1. Abre el repositorio en GitHub → pestaña **Actions**.
2. Elige **iOS build (Godot 4.6)** → **Run workflow**.
3. Cuando termine (unos minutos), abre la ejecución y descarga el artifact **`Lua-TrollStore-unsigned`**.
   Dentro está `Lua-TrollStore-unsigned.ipa`.

El job hace, en orden:
- instala Godot 4.6.1 y sus plantillas de exportación;
- importa recursos y ejecuta las pruebas automáticas (`--smoke` y `--links`); si fallan, no se genera el `.ipa`;
- exporta el proyecto a un proyecto Xcode (artifact `Lua-iOS-XcodeProject`, solo para depurar);
- compila con `xcodebuild` con `CODE_SIGNING_ALLOWED=NO` y empaqueta el `.ipa` sin firmar.

## 2. Pasarlo al iPhone

- Descarga el artifact en tu ordenador (o en el propio iPhone desde el navegador de GitHub).
- Envíalo al iPhone con AirDrop, iCloud Drive o Archivos, para que quede como `.ipa`.

## 3. Instalarlo con TrollStore

- Abre el `.ipa` desde Archivos o compártelo y elige **TrollStore**.
- Si no aparece, abre TrollStore → **+** → **Install IPA** y selecciónalo.
- La app queda instalada como **Lua y la Última Chispa** con el identificador `com.arena.luaylaulitmachispa`.

## Si algo falla

| Síntoma | Qué mirar |
|---|---|
| El workflow falla en **Smoke/Links** | Las pruebas del juego fallan. Copia el error del log de Actions y compártelo. |
| Falla **xcodebuild** | Copia el final del log del paso "Compilar y empaquetar IPA sin firmar". |
| TrollStore no instala el `.ipa` | Comprueba que el archivo termina en `.ipa` y que no se ha renombrado a `.zip`. |
| La app abre y se cierra | Dímelo con el modelo del iPhone y la versión de iOS; hay que revisar el arranque. |

## Notas

- **Este workflow todavía no se ha ejecutado en GitHub.** La primera ejecución puede necesitar ajustes; si falla, comparte el log.
- El artifact de firma (`Lua-iOS-ipa`) solo se genera si añades los secretos de Apple Developer. No lo necesitas para TrollStore.
- Dispositivo de referencia: iPhone 7 (A10) con iOS 15.8.x y Dopamine. Las cifras de rendimiento no están medidas en ese equipo.
