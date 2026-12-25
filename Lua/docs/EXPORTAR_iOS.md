# Exportar *Lúa* a iOS (y sí, se puede con GitHub Actions)

## Respuesta corta

**Sí, es posible con GitHub Actions, pero no en un runner Linux.**

- **iOS no se puede compilar en Linux.** Firmar y empaquetar una app de iOS requiere
  **Xcode**, que solo existe en macOS. Godot exporta iOS generando un *proyecto Xcode*
  (`.xcodeproj`) y luego `xcodebuild` lo convierte en `.ipa`.
- **GitHub Actions ofrece runners macOS gratis** (`macos-14`, Apple Silicon, con Xcode 15/16).
  Ahí sí se puede hacer todo el proceso automático: Godot → Xcode → `.ipa` firmado.
- Lo único que GitHub **no** puede darte es la **cuenta de Apple Developer** (99 $/año) para
  instalar en dispositivos reales o publicar en la App Store. Para probar en un iPhone tuyo
  también vale un Apple ID gratuito con Xcode (la app caduca a los 7 días).

Este repositorio ya incluye el workflow listo: **`.github/workflows/ios.yml`**.

---

## Opción A — Sin cuenta de pago (lo más rápido para probar)

1. Sube el proyecto a un repositorio de GitHub.
2. Ve a **Actions → iOS build (Godot 4.6) → Run workflow**.
3. El workflow exporta el proyecto a un **proyecto Xcode** y lo deja como *artifact*
   (`Lua-iOS-XcodeProject`).
4. Descarga el artifact en tu Mac, ábrelo con Xcode:
   ```bash
   open build/ios/Lua.xcodeproj
   ```
5. En Xcode: selecciona tu equipo (*Signing & Capabilities → Team*), conecta el iPhone
   y pulsa ▶. Con un Apple ID gratuito funciona (caduca a los 7 días).

Esto **no** produce un `.ipa` firmado porque falta el certificado.

---

## Opción B — `.ipa` firmado (TestFlight / App Store), automático

### 1. Requisitos

- Cuenta **Apple Developer Program** (99 $/año) y un **Team ID** (10 caracteres).
- Un **certificado de distribución** `.p12` + su contraseña.
- Un **provisioning profile** `.mobileprovision` para el bundle id `com.arena.luaylaulitmachispa`
  (cámbialo en `export_presets.cfg` → `application/bundle_identifier`).
- Un App ID creado en <https://developer.apple.com> con el mismo bundle id.

### 2. Convierte los ficheros a base64 y guárdalos como secretos

```bash
base64 -i certificado.p12 | pbcopy        # -> IOS_CERTIFICATE_BASE64
base64 -i perfil.mobileprovision | pbcopy # -> IOS_PROVISIONING_PROFILE_BASE64
```

En GitHub: **Settings → Secrets and variables → Actions → New repository secret**

| Secreto | Valor |
|---|---|
| `APPLE_TEAM_ID` | tu Team ID (p. ej. `A1B2C3D4E5`) |
| `IOS_CERTIFICATE_BASE64` | el `.p12` en base64 |
| `IOS_CERTIFICATE_PASSWORD` | contraseña del `.p12` |
| `IOS_PROVISIONING_PROFILE_BASE64` | el `.mobileprovision` en base64 |
| `KEYCHAIN_PASSWORD` | cualquier cadena aleatoria |

### 3. Lanza el workflow

```bash
git tag v1.0.0 && git push origin v1.0.0     # o "Run workflow" a mano
```

Si `APPLE_TEAM_ID` existe, el workflow:
1. instala Godot 4.6.1 + plantillas de exportación,
2. importa el proyecto y **corre las pruebas** (`--smoke`, `--links`),
3. crea un *keychain* temporal, importa el certificado y el perfil,
4. escribe el Team ID en `export_presets.cfg`,
5. ejecuta `godot --headless --export-release "iOS" build/ios/Lua.ipa`,
6. sube el `.ipa` como artifact.

Después puedes subirlo a TestFlight con `xcrun altool`/`notarytool` o la app *Transporter*.
Si quieres que el workflow lo suba solo, añade un paso con `xcrun altool --upload-app`
usando un **App Store Connect API Key** (secretos `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`).

---

## Detalles que suelen romper la exportación

| Problema | Solución |
|---|---|
| `No export template found` | Instalar `Godot_v4.6.1-stable_export_templates.tpz` en `~/Library/Application Support/Godot/export_templates/4.6.1.stable` |
| `Code signing failed` | El bundle id del perfil debe coincidir **exactamente** con `application/bundle_identifier` |
| Pantalla en negro / letras borrosas | En iOS, el renderer debe ser `gl_compatibility` (ya está configurado) |
| Orientación incorrecta | `orientation/landscape_left|right=true`, `portrait=false` (ya está) |
| Los botones táctiles no existen | El juego está pensado para mando/teclado. En iOS conviene conectar un mando Bluetooth (compatible) o añadir controles en pantalla (ver abajo) |

### Añadir controles táctiles (recomendado si publicas en iOS)

El proyecto ya separa la entrada en acciones (`move_left`, `jump`, `attack`, `dash`, `cast`,
`focus`, `interact`, `pause`) creadas en `GameState._setup_input()`.
Para jugar sin mando, crea un `CanvasLayer` con botones que llamen a:

```gdscript
Input.action_press("move_right")   # al pulsar
Input.action_release("move_right") # al soltar
```

No hace falta tocar la lógica del jugador: usa las mismas acciones.

---

## Alternativas a GitHub Actions

| Opción | Pros | Contras |
|---|---|---|
| **Xcode local en un Mac** | Control total, depuración real | Necesitas un Mac |
| **GitHub Actions `macos-14`** | Gratis (2000 min/mes en repos privados, ilimitado en públicos) | Sin cuenta de pago no hay `.ipa` |
| **Codemagic / Bitrise / Xcode Cloud** | Específicos para móvil, muy cómodos | De pago a partir de cierto uso |
| **Mac en la nube (MacStadium, Scaleway)** | Mac completo por horas | Coste por hora |

> Resumen: el proyecto **está listo para iOS** (preset, orientación, renderer, icono,
> bundle id), y el workflow compila en macOS. Lo único que no se puede hacer es compilar
> iOS en Linux, y para firmar hace falta una cuenta de Apple.
