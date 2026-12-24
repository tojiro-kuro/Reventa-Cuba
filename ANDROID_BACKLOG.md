# Pendientes acordados para retomar la APK Android

La APK y su proyecto `/home/user/reventa-android/` se conservan sin modificaciones durante el port iOS. Este archivo mantiene las decisiones del usuario para no perderlas.

## Simulador, compras y peso del envío

- El problema se nota sobre todo en el simulador: un producto liviano como una pinza no debe tratarse igual que uno pesado; además, la cantidad debe contar (`peso estimado por unidad × unidades`).
- Categorías por producto: **ligero, normal, pesado**, con valores aproximados editables por el usuario. No autoadivinar el peso ni presentar un valor supuesto como medido.
- El usuario confirmó que el valor configurado por libra corresponde a lo que cobra el envío por libra.
- Repartir el costo del envío proporcionalmente al peso total estimado de cada línea (peso/unit × cantidad).
- Aplicar la lógica al simulador y al registro de compras.
- El simulador debe admitir tanto un producto como varios productos de un paquete, normalmente de 9–10 productos.
- En simulación, estimar el peso por categorías; no se requiere peso real del paquete.
- En compra real, permitir peso total real opcional: si se conoce, calcula el costo del envío real y distribúyelo según pesos estimados; si no, usar suma estimada.
- Peso del paquete habitual descrito por el usuario: aproximadamente menos de 1 lb a 1.5 lb; evitar asumir paquetes de 12 lb como el ejemplo actual.
- Resultado del simulador acordado: ganancia por unidad y lote, punto de equilibrio y costo máximo de artículos para alcanzar la meta ingresada. Mantener recomendación clara pero basada solo en datos introducidos.
- Si no hay precio local observado, ofrecer una referencia orientativa claramente separada, no inventar un precio de mercado.
- Mantener precios locales como observaciones manuales; por ahora usar solo el valor actual, sin historial de precios por fecha/lugar.
- No alterar costos históricos al cambiar la regla de reparto para compras nuevas.

## Navegación y experiencia

- La mayor fricción comunicada: cuesta encontrar funciones.
- Preferencia: inicio guiado que muestre primero el resumen del negocio; desde allí guiar a acciones frecuentes.

## Respaldos y datos

- No inventar evidencia ni sincronización automática. Los teléfonos se transfieren datos manualmente mediante respaldo JSON.
- Conservar el formato de respaldo compatible y proteger datos históricos.
