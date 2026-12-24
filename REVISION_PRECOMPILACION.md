# Revisión agrupada antes de compilar

## Alcance aplicado

- Teclado: botón `Listo` en los seis formularios, incluidos campos de número y decimal.
- Flujo: Inicio tiene accesos rápidos para compra, producto, pedido, simulador y salto al inventario para registrar una venta.
- Descubrimiento: búsqueda en compras, productos (nombre/categoría) y pedidos (cliente/producto); mensajes distintos para listas vacías y búsquedas sin resultados.
- Movimiento/interfaz: sigue el modo claro/oscuro de iOS; una luz suave se expande desde el punto del toque y sigue el dedo en accesos rápidos; badges de estado se asientan desde el borde contextual; se mantienen transiciones cortas de filas, métricas y atajos de deslizamiento nativos en inventario/compras/pedidos. Se respetan `Reducir movimiento` y el control de efectos.
- Sonido: tono corto original en PCM, opcional y apagado por defecto, al confirmar operaciones guardadas. No usa sonidos privados del sistema ni descarga audio.
- Rendimiento/arranque: lectura, decodificación y validación del JSON local pasan a segundo plano; se muestra un estado de carga accesible y las pestañas no aparecen hasta que los datos estén listos. Para reducir trabajo gráfico persistente al abrir/tocar, los accesos usan superficies sólidas y el destello conserva su gradiente pero ya no pide un desenfoque adicional. Resumen de ventas/reservas en un recorrido; filas de paquetes con IDs estables.
- Robustez de formularios: valida peso real, meta, precio local, cantidad de venta, existencia modificada y anticipo; operaciones fallidas no deben cerrar la pantalla.
- Datos: se mantiene la lógica de flete, los costos históricos y el formato JSON. Android y `ANDROID_BACKLOG.md` quedan fuera de esta modificación.

## Prueba manual después de compilar

1. Abrir la app en frío con un respaldo vacío y uno grande; confirmar que responde de inmediato, que el indicador de carga solo dura lo necesario y que luego aparecen datos correctos sin congelamiento. Abrir cada formulario; en campos numéricos tocar **Listo** y confirmar que el teclado se oculta sin cerrar el formulario.
2. Desde Inicio abrir cada acceso rápido, cancelar y volver; observar que el destello nace donde tocaste y sigue el dedo al mantener/arrastrar. “Registrar venta” debe llevar a Inventario. Alternar apariencia clara/oscura y comprobar la legibilidad.
3. Buscar coincidencias y no-coincidencias en las tres listas; confirmar estados vacíos y que los resultados coincidan. Probar los gestos de deslizamiento en las filas de inventario, compras y pedidos.
4. Añadir tres artículos en compra/simulador, escribir datos distintos, borrar el primero y confirmar que los datos restantes no se mezclan.
5. Probar peso vacío, válido, cero y texto inválido; intentar anticipo mayor al total y cantidad de venta superior al stock.
6. Cambiar configuración de peso, registrar compra nueva y verificar reparto de envío. Confirmar que las compras importadas/históricas no cambian.
7. Repetir con Ajustes de iOS → Accesibilidad → Movimiento → Reducir movimiento activado. En Ajustes de la app, alternar animaciones/vibración y sonido; confirmar que guardar solo suena si el sonido está activado y que el interruptor silencioso respeta el comportamiento nativo de audio.
8. Probar respaldo JSON: exportar, importar con confirmación y confirmar que los registros se conservan. No incluir datos reales en el repositorio público.
9. Revisar resultado de GitHub Actions y el IPA instalado con TrollStore; compilar no equivale a prueba real en dispositivo.

## Estado de verificación

- Comprobación estática de formularios y presencia del workflow: realizada sobre el ZIP recibido (`ReventaCuba-iOS-arranque-fluido.zip`).
- `xcodebuild` / GitHub Actions: la compilación de validación de esta actualización se ejecuta en el repositorio público con el workflow `Build iOS IPA for TrollStore` (runner estándar `macos-latest`); el resultado y el enlace a la ejecución se informan junto con esta actualización. Si esa ejecución falla, solo se corregirán los errores relacionados y se volverá a ejecutar.
- Prueba visual y funcional en iPhone: pendiente. Compilar en GitHub Actions no reemplaza la prueba en el dispositivo.
