# Mercora para iPhone — código fuente Swift + compilación IPA

Proyecto nativo para iOS 15 o posterior, pensado para compilarse en GitHub Actions con una Mac en la nube y luego instalarse en un dispositivo compatible mediante TrollStore. No es una conversión de la APK ni una PWA.

## Estado actual

- Nombre visible de la app: **Mercora**. Se actualizó la etiqueta del iPhone y el título de la app; se conservaron el esquema técnico `ReventaCuba` y el identificador de paquete para proteger continuidad de instalación/datos.
- Icono iOS actualizado: símbolo de caja/cubo con trazos más gruesos y centrado ópticamente en el lienzo de 1024 × 1024. El fondo y la silueta simples se conservaron.
- Interfaz nativa SwiftUI en español con Inicio, Compras, Inventario, Pedidos y Ajustes; sigue la apariencia clara/oscura del sistema y usa gestos de deslizamiento nativos para acciones frecuentes.
- Al iniciar, la lectura y validación del respaldo local se realizan en segundo plano; se presenta un indicador accesible mientras los datos terminan de cargar, en lugar de bloquear la interfaz. Los accesos rápidos evitan materiales translúcidos y desenfoques costosos para favorecer la respuesta en dispositivos antiguos.
- Persistencia JSON local protegida contra reemplazar silenciosamente un archivo que no se pueda leer.
- Importar/exportar respaldo JSON usando Archivos; mantiene los campos principales compatibles con los respaldos Android existentes. En respaldos anteriores sin piezas por paquete, el nuevo campo se interpreta como 1. La importación reemplaza los datos del teléfono solo tras confirmación.
- Simulador y compras admiten varios productos, cantidades, categorías de peso y distribución del flete por peso estimado.
- **Los pesos se expresan en libras (lb).** Categorías precargadas y editables por pieza: ligero 0.003 lb, normal 0.010 lb y pesado 0.030 lb. Son referencias orientativas, no mediciones. El costo de compra y la cantidad representan paquetes; se indica el número de piezas dentro de cada paquete. Peso estimado = lb por pieza × piezas por paquete × paquetes comprados. Si el total estimado pasa de 1.5 lb —por encima de tu rango habitual— el simulador avisa para revisar los datos, pero no altera ni bloquea el cálculo.
- El simulador expresa el precio local como precio de venta por pieza. Separa cuántos paquetes se compran de cuántas piezas se venderán; muestra costo real por pieza, equilibrio mínimo (redondeado hacia arriba a CUP entero), costo total del lote y ganancia/pérdida con signos y etiquetas claras por pieza y por lote. Si falta precio de venta, indica que aún no se puede determinar.
- El inventario, las ventas y los pedidos cuentan **piezas individuales**. La captura de compras conserva cantidad y costo por paquete; al registrar o importar, convierte stock y costo a pieza. La versión 4 del esquema migra automáticamente productos, reservas y ventas anteriores, conserva totales históricos y guarda una copia previa a la migración.
- La primera apertura presenta una bienvenida compacta una sola vez. Guarda modo Simple/Avanzado, apariencia Sistema/Claro/Oscuro y paleta Bosque/Océano/Mora/Ámbar; permite cambiar todo después en Ajustes. Preferencias de interfaz se guardan en `UserDefaults`, no en el respaldo contable JSON.
- En el simulador, Simple prioriza las cifras esenciales por pieza/lote; ahora muestra también el peso usado por pieza y el desglose de mercancía/flete por pieza para hacer verificable el cálculo. Avanzado conserva el desglose de peso, producto, flete y conversión.
- En la bienvenida, la tarjeta se centra en el espacio disponible y la selección de paleta transiciona con un degradado sutil; el movimiento se desactiva con Reducir movimiento.
- Las compras importadas sin desglose nuevo se marcan como históricas; sus costos guardados en Inventario no se recalculan.
- `/.github/workflows/build-ipa.yml` compila el proyecto para iPhone y empaqueta un IPA sin firma de Apple para TrollStore.

## Compilar gratis desde Windows 10

1. Descomprime el proyecto y crea un repositorio **público** de GitHub; sube el contenido de esta carpeta a la raíz del repositorio. No subas respaldos reales, datos de clientes, tokens ni contraseñas. Al ser público, cualquiera podrá ver y copiar el código.
2. Abre la pestaña **Actions** del repositorio y permite ejecutar workflows si GitHub te lo pide.
3. El flujo se inicia al subir cambios a `main`, o desde **Actions → Build iOS IPA for TrollStore → Run workflow**.
4. Cuando termine, abre la ejecución y descarga el artefacto `Mercora-TrollStore-IPA`. Dentro está `Mercora-TrollStore.ipa`.
5. Transfiere el IPA al iPhone (por ejemplo, usando Archivos/Drive) y ábrelo desde TrollStore. No uses el visor de Drive como instalador.

GitHub documenta que sus runners macOS estándar son gratuitos para repositorios públicos. El workflow del ZIP v6 usa `macos-latest`, no un runner “larger”. El artefacto se conserva siete días para no acumular almacenamiento.

## Mejoras agrupadas antes de compilar

Esta revisión se preparó como un solo lote, no como compilaciones por cada retoque:

- Todas las pantallas con formularios tienen un botón **Listo** para cerrar el teclado numérico/decimal.
- Inicio ofrece accesos directos a compra, producto, pedido, simulador e inventario/venta; las listas de compras, inventario y pedidos tienen búsqueda y estados vacíos claros.
- El resaltado de los accesos rápidos aparece en el punto exacto del toque y sigue el dedo durante la presión; cambios de estado nacen desde su borde contextual. Se añadieron transiciones y feedback moderados, respetando **Reducir movimiento**; los editores conservan identidad estable al editar filas.
- El acento de acciones usa la paleta elegida; verde queda reservado para estados positivos. El editor de productos del simulador agrupa y etiqueta campos con espacio adicional, admite texto grande y mantiene diseño claro/oscuro.
- Los ajustes guardados muestran confirmación visible y breve con icono; los errores de validación se distinguen con icono de alerta y permanecen explicados. Los mensajes son accesibles y las animaciones respetan Reducir movimiento.
- Cancelar un pedido requiere confirmación y explica que liberará piezas reservadas. El botón de quitar un artículo de un borrador mantiene un área táctil mínima de 44 puntos y aclara que no borra productos guardados.
- Las vistas de pestañas se difieren hasta que SwiftUI las necesita para reducir trabajo inicial. El tiempo real de arranque aún debe medirse en el iPhone; no se declara resuelto el bloqueo hasta esa prueba.
- Compras, pedidos e inventario incluyen atajos por deslizamiento. En Ajustes se pueden apagar animaciones/vibración ligera y habilitar por separado un tono breve de confirmación (apagado por defecto).
- El resumen de ventas y de reservas evita varios recorridos repetidos por las colecciones en la misma pantalla.
- Los formularios validan entradas antes de guardar (incluidos peso real, meta, precio local y anticipo), explican errores y no cierran la pantalla si una operación no se guardó.
- Se puede quitar la categoría de peso de un producto manual sin alterar el resto de sus datos. No se cambió el cálculo del flete, las compras históricas ni el formato del respaldo.

`REVISION_PRECOMPILACION.md` contiene las pruebas para el dispositivo. El agente reportó que v6 compiló correctamente en Release; esta revisión posterior de microinteracciones todavía necesita compilarse y probarse en iPhone.

## Requisitos y limitaciones

- El IPA se compila para dispositivo iOS (arm64), no para simulador.
- Deployment target: iOS 15.0; el dispositivo indicado por el usuario es iOS 15.8.8 con TrollStore y Dopamine.
- El sandbox de esta sesión no tiene macOS/Xcode, por lo que aquí no puedo ejecutar `xcodebuild`. El agente reportó una compilación Release exitosa para v6; esta nueva revisión de microinteracciones aún requiere su propia compilación. Ninguna compilación sustituye instalar y probar el IPA en el iPhone.
- La APK Android no se modifica. Este proyecto iOS usa Swift para que pueda compilarse sin tocarla. El proyecto Android conserva su lógica Rust/JNI; unificar el núcleo Rust con la app iOS queda como una fase posterior para reducir divergencias.
- Las categorías de peso iniciales (0.003/0.010/0.030 lb por pieza) son referencias editables, no mediciones; la interfaz las identifica como estimaciones para que no se confundan con un dato real.

## Estructura

- `ReventaCuba.xcodeproj/` — proyecto Xcode y esquema compartido.
- `ReventaCuba/Models/` — modelos y reglas del negocio Swift.
- `ReventaCuba/Storage/` — guardado local y operaciones de compra/venta/pedidos.
- `ReventaCuba/Views/` — pantallas SwiftUI.
- `.github/workflows/build-ipa.yml` — compilación macOS y empaquetado IPA.
- `ANDROID_BACKLOG.md` — correcciones aprobadas para retomar después en la APK.

## Orden para el agente de compilación

Copia y pega estas instrucciones al agente que compila. La marca **Mercora**, el icono y las microinteracciones de esta revisión ya están en el código. El agente debe compilar; si surge un error de compilación, puede hacer la corrección mínima necesaria y volver a compilar, sin cambiar la lógica de negocio, las unidades, la marca, el icono ni los datos. No debe quedarse esperando al usuario por errores que pueda resolver.

> Compila el código de este ZIP en una Mac con Xcode. Primero lee `README.md` y `REVISION_PRECOMPILACION.md`. La app visible se llama **Mercora**; el proyecto/esquema técnico sigue llamándose `ReventaCuba` y el identificador se conserva. Si el build falla, localiza la causa, aplica solo una corrección de compilación mínima y vuelve a intentarlo hasta compilar o topar con un bloqueo que requiera acceso/decisión del usuario. No cambies lógica de negocio, unidades, marca, icono ni datos. Desde la carpeta que contiene `ReventaCuba.xcodeproj`, ejecuta:
>
> ```sh
> set -o pipefail
> xcodebuild -version
> DERIVED="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/ReventaCuba-DerivedData"
> xcodebuild -project ReventaCuba.xcodeproj -scheme ReventaCuba -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath "$DERIVED" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build 2>&1 | tee build-iphoneos.log
> ```
>
> Si falla, devuelve el log completo con archivo/línea y causa; no afirmes que compiló. Si termina bien, comprueba `$DERIVED/Build/Products/Release-iphoneos/ReventaCuba.app` y crea un IPA sin firma:
>
> ```sh
> APP="$DERIVED/Build/Products/Release-iphoneos/ReventaCuba.app"
> test -d "$APP"
> STAGE="$(mktemp -d)"
> mkdir -p "$STAGE/Payload"
> cp -R "$APP" "$STAGE/Payload/ReventaCuba.app"
> IPA="$PWD/ReventaCuba-unsigned.ipa"
> (cd "$STAGE" && /usr/bin/zip -qry "$IPA" Payload)
> test -s "$IPA"
> ```
>
> Entrega el IPA y `build-iphoneos.log`. No busques certificados ni intentes instalar automáticamente. La compilación no sustituye instalar y probar la app en un iPhone. No incluyas respaldos personales, certificados, claves ni credenciales.
