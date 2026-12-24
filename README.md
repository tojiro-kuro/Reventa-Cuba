# Reventa Cuba para iPhone — fuente Swift + compilación IPA

Proyecto nativo para iOS 15 o posterior, pensado para compilarse en GitHub Actions con una Mac en la nube y luego instalarse en un dispositivo compatible mediante TrollStore. No es una conversión de la APK ni una PWA.

## Estado actual

- Interfaz nativa SwiftUI en español con Inicio, Compras, Inventario, Pedidos y Ajustes; sigue la apariencia clara/oscura del sistema y usa gestos de deslizamiento nativos para acciones frecuentes.
- Al iniciar, la lectura y validación del respaldo local se realizan en segundo plano; se presenta un indicador accesible mientras los datos terminan de cargar, en lugar de bloquear la interfaz. Los accesos rápidos evitan materiales translúcidos y desenfoques costosos para favorecer la respuesta en dispositivos antiguos.
- Persistencia JSON local protegida contra reemplazar silenciosamente un archivo que no se pueda leer.
- Importar/exportar respaldo JSON usando Archivos; mantiene los campos principales compatibles con los respaldos Android existentes. La importación reemplaza los datos del teléfono solo tras confirmación.
- Simulador y compras admiten varios productos, cantidades, categorías de peso y distribución del flete por peso estimado.
- **No se inventan valores para ligero/normal/pesado.** Configúralos en Ajustes antes de calcular compras o simulaciones. En una compra real, el peso medido del paquete es opcional; si se introduce, determina el total del flete y las categorías estimadas distribuyen ese costo entre artículos.
- Si falta precio local observado, muestra costos/punto de equilibrio, pero no afirma conocer el precio de mercado.
- Las compras importadas sin desglose nuevo se marcan como históricas; sus costos guardados en Inventario no se recalculan.
- `/.github/workflows/build-ipa.yml` compila el proyecto para iPhone y empaqueta un IPA sin firma de Apple para TrollStore.

## Compilar gratis desde Windows 10

1. Descomprime el proyecto y crea un repositorio **público** de GitHub; sube el contenido de esta carpeta a la raíz del repositorio. No subas respaldos reales, datos de clientes, tokens ni contraseñas. Al ser público, cualquiera podrá ver y copiar el código.
2. Abre la pestaña **Actions** del repositorio y permite ejecutar workflows si GitHub te lo pide.
3. El flujo se inicia al subir cambios a `main`, o desde **Actions → Build iOS IPA for TrollStore → Run workflow**.
4. Cuando termine, abre la ejecución y descarga el artefacto `ReventaCuba-TrollStore-IPA`. Dentro está `ReventaCuba-TrollStore.ipa`.
5. Transfiere el IPA al iPhone (por ejemplo, usando Archivos/Drive) y ábrelo desde TrollStore. No uses el visor de Drive como instalador.

GitHub documenta que sus runners macOS estándar son gratuitos para repositorios públicos. Usa el runner estándar `macos-latest`, no un runner “larger”. El artefacto se conserva siete días para no acumular almacenamiento.

## Mejoras agrupadas antes de compilar

Esta revisión se preparó como un solo lote, no como compilaciones por cada retoque:

- Todas las pantallas con formularios tienen un botón **Listo** para cerrar el teclado numérico/decimal.
- Inicio ofrece accesos directos a compra, producto, pedido, simulador e inventario/venta; las listas de compras, inventario y pedidos tienen búsqueda y estados vacíos claros.
- El resaltado de los accesos rápidos aparece en el punto exacto del toque y sigue el dedo durante la presión; cambios de estado nacen desde su borde contextual. Se añadieron transiciones y feedback moderados, respetando **Reducir movimiento**; los editores de artículos conservan identidad estable al insertar o borrar filas. Compras, pedidos e inventario incluyen atajos por deslizamiento. En Ajustes se pueden apagar animaciones/vibración ligera y habilitar por separado un tono breve de confirmación (apagado por defecto).
- El resumen de ventas y de reservas evita varios recorridos repetidos por las colecciones en la misma pantalla.
- Los formularios validan entradas antes de guardar (incluidos peso real, meta, precio local y anticipo), explican errores y no cierran la pantalla si una operación no se guardó.
- Se puede quitar la categoría de peso de un producto manual sin alterar el resto de sus datos. No se cambió el cálculo del flete, las compras históricas ni el formato del respaldo.

`REVISION_PRECOMPILACION.md` contiene una lista de pruebas para ejecutar después de la compilación. La validación de esta actualización se ejecuta con GitHub Actions (runner estándar `macos-latest`); compilar en Actions **no** equivale a haber probado la app en el iPhone.

## Descargar el IPA en Windows 10 y pasarlo al iPhone (TrollStore)

1. En el repositorio, abre la pestaña **Actions** y entra en la ejecución **Build iOS IPA for TrollStore** terminada en verde (✓).
2. En **Artifacts**, descarga `ReventaCuba-TrollStore-IPA`. GitHub entrega un `.zip`; descomprímelo en Windows 10 con el Explorador (clic derecho → Extraer todo) y quédate con `ReventaCuba-TrollStore.ipa`.
3. Transfiere ese `.ipa` al iPhone de forma que quede en la app **Archivos** (por ejemplo: súbelo a tu Google Drive desde Windows y descárgalo en el iPhone a Archivos → «En mi iPhone», o pásalo por cable con iTunes/Finder de Apple Devices). **No** intentes abrirlo desde el visor de Drive: primero descárgalo a Archivos.
4. En el iPhone, abre **TrollStore** → **Apps** → **+** (o comparte el `.ipa` desde Archivos → Compartir → TrollStore) y elige `ReventaCuba-TrollStore.ipa` para instalarlo. TrollStore lo firma localmente al instalar; no necesitas firma paga de Apple ni cuenta de desarrollador.
5. Abre **Reventa Cuba** desde el inicio. Antes de simular o guardar compras nuevas, ve a **Ajustes** y configura tus propios valores de ligero/normal/pesado (no vienen inventados) y la tarifa por libra.

## Requisitos y limitaciones

- El IPA se compila para dispositivo iOS (arm64), no para simulador.
- Deployment target: iOS 15.0; el dispositivo indicado por el usuario es iOS 15.8.8 con TrollStore y Dopamine.
- El sandbox de esta sesión no tiene macOS/Xcode, por lo que aquí no puedo ejecutar `xcodebuild`. El workflow en GitHub es quien hará la primera compilación real. Hasta que esa ejecución termine sin errores y el IPA se pruebe en el iPhone, este proyecto es **código fuente preparado, no una app compilada/verificada**.
- La APK Android no se modifica. Este proyecto iOS usa Swift para que pueda compilarse sin tocarla. El proyecto Android conserva su lógica Rust/JNI; unificar el núcleo Rust con la app iOS queda como una fase posterior para reducir divergencias.
- Los pesos de categoría quedan inicialmente sin configurar a propósito: introduce tus propias estimaciones en Ajustes antes de simular o guardar compras nuevas. Así no se confunde una suposición de la app con un dato real.

## Estructura

- `ReventaCuba.xcodeproj/` — proyecto Xcode y esquema compartido.
- `ReventaCuba/Models/` — modelos y reglas del negocio Swift.
- `ReventaCuba/Storage/` — guardado local y operaciones de compra/venta/pedidos.
- `ReventaCuba/Views/` — pantallas SwiftUI.
- `.github/workflows/build-ipa.yml` — compilación macOS y empaquetado IPA.
- `ANDROID_BACKLOG.md` — correcciones aprobadas para retomar después en la APK.
- `REVISION_PRECOMPILACION.md` — lista de pruebas manuales tras compilar.
