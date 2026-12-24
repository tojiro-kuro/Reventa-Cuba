# Revisión agrupada antes de compilar

## Alcance aplicado

- Teclado: botón `Listo` en los seis formularios, incluidos campos de número y decimal.
- Flujo: Inicio tiene accesos rápidos para compra, producto, pedido, simulador y salto al inventario para registrar una venta.
- Descubrimiento: búsqueda en compras, productos (nombre/categoría) y pedidos (cliente/producto); mensajes distintos para listas vacías y búsquedas sin resultados.
- Movimiento/interfaz: sigue el modo claro/oscuro de iOS; una luz suave se expande desde el punto del toque y sigue el dedo en accesos rápidos; badges de estado se asientan desde el borde contextual; se mantienen transiciones cortas de filas, métricas y atajos de deslizamiento nativos en inventario/compras/pedidos. Se respetan `Reducir movimiento` y el control de efectos.
- Sonido: tono corto original en PCM, opcional y apagado por defecto, al confirmar operaciones guardadas. No usa sonidos privados del sistema ni descarga audio.
- Rendimiento/arranque: lectura, decodificación y validación del JSON local pasan a segundo plano; la primera pantalla no construye intencionalmente vistas de pestañas no seleccionadas. Accesos con superficies sólidas, sin blur extra. El destello conserva su gradiente desde el toque. Estos cambios requieren profiling/medición real en el iPhone; no se afirma que el lag esté resuelto sin esa prueba.
- Diseño: acento azul de sistema para acciones, verde reservado a estados positivos; el editor de producto separa nombre, precio/moneda, cantidad, precio local opcional y categoría de peso con rótulos visibles y mayor espaciado.
- Robustez de formularios: valida peso real, meta, precio local, cantidad de venta, existencia modificada y anticipo; operaciones fallidas no deben cerrar la pantalla.
- Datos: se mantiene la lógica de flete, los costos históricos y el formato JSON. Android y `ANDROID_BACKLOG.md` quedan fuera de esta modificación.

## Prueba manual después de compilar

1. Medir arranque en frío/caliente en iPhone con respaldo vacío, normal y grande; anotar desde toque en icono hasta primera pantalla que responde y distinguir la transición de iOS del tiempo de arranque interno. Confirmar datos correctos sin bloqueos. Abrir cada formulario; tocar **Listo** en campos numéricos y verificar que el teclado se oculta sin cerrar el formulario.
2. Verificar cálculo conocido, sin cargo mínimo: 1 paquete con 10 piezas, 300 CUP por paquete, precio local observado 650 CUP por paquete, categoría normal 0.010 lb/pieza, tasa 940 CUP/USD y tarifa real 4.5 USD/lb. El peso estimado es 0.1 lb, el flete 423 CUP, el costo/equilibrio 723 CUP y la pérdida 73 CUP por paquete. Confirmar fórmula lb × tarifa USD/lb × tasa CUP/USD y que 300 USD no se confunda con 300 CUP.
3. Confirmar que al instalar aparecen estimaciones editables por pieza: Ligero 0.003 lb, Normal 0.010 lb, Pesado 0.030 lb; el texto debe aclarar que son orientativas, no medidas. Con 2 paquetes de 10 piezas cada uno, a 0.010 lb/pieza, el peso estimado total debe ser 0.2 lb. Verificar precio/observación por paquete, cantidad = paquetes y la multiplicación lb/pieza × piezas/paquete × paquetes. Si el peso estimado supera 1.5 lb, debe avisar para revisar, sin bloquear ni recortar el cálculo.
4. Desde Inicio abrir cada acceso rápido, cancelar y volver; observar que el destello nace donde tocaste y sigue el dedo al mantener/arrastrar. “Registrar venta” debe llevar a Inventario. Alternar apariencia clara/oscura y comprobar la legibilidad.
5. Buscar coincidencias y no-coincidencias en las tres listas; confirmar estados vacíos y que los resultados coincidan. Probar los gestos de deslizamiento en las filas de inventario, compras y pedidos.
6. Añadir tres artículos en compra/simulador, escribir datos distintos, borrar el primero y confirmar que los datos restantes no se mezclan.
7. Probar peso vacío, válido, cero y texto inválido; intentar anticipo mayor al total y cantidad de venta superior al stock.
8. Cambiar configuración de peso, registrar compra nueva y verificar reparto de envío. Confirmar que las compras importadas/históricas no cambian.
9. Repetir con Ajustes de iOS → Accesibilidad → Movimiento → Reducir movimiento activado. En Ajustes de la app, alternar animaciones/vibración y sonido; confirmar que guardar solo suena si el sonido está activado y que el interruptor silencioso respeta el comportamiento nativo de audio.
10. Probar respaldo JSON: exportar, importar con confirmación y confirmar que los registros se conservan. Importar un respaldo anterior sin `piecesPerUnit`; debe asumirse 1 pieza por paquete y los costos históricos deben permanecer intactos. No incluir datos reales en el repositorio público.
11. Revisar resultado de GitHub Actions y el IPA instalado con TrollStore; compilar no equivale a prueba real en dispositivo.

## Estado de verificación

- Comprobaciones estructurales, escenarios aritméticos conocidos y `unzip -t`: aprobados. No sustituyen una compilación Swift ni prueba en dispositivo.
- La build de CI falló primero porque el proyecto Xcode buscaba seis archivos Swift en la raíz de `ReventaCuba/`, aunque están en `Models/`, `Storage/` y `Views/`. Se corrigieron los grupos/rutas del `project.pbxproj` en esta revisión; la comprobación de correspondencia de rutas estáticas pasa.
- `xcodebuild` no está disponible en este entorno. La compilación de esta revisión corregida sigue pendiente del agente compilador; no se afirma compilación ni prueba en iPhone.
- Prueba visual y funcional en iPhone: pendiente.
