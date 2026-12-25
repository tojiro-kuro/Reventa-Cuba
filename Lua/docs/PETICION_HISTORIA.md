# Petición: reescritura de la historia de "Lúa y la última chispa"

Pega este documento completo en un agente de escritura creativa más capaz. El resultado debe ser texto listo para integrar en `scripts/core/Story.gd` (sin tocar el código).

## 1. Objetivo

Escribir una historia que **enganche, retenga y divierta** a jugadores que le dedicarán decenas de horas. Es el primer capítulo de una serie (Temporada 1, con "CONTINUARÁ EN LA TEMPORADA 2" al final). Tiene que sentirse como un episodio de una serie buena: cada zona cierra algo y abre una pregunta.

Tono: melancolía con humor seco y calidez. Personajes con defectos y secretos, nunca solemnes por obligación. Hay que poder reír en un diálogo y sentir algo en el siguiente.

## 2. Premisa actual (lo que ya existe y puedes cambiar)

- Mundo: hubo un sol pequeño guardado en un farol de bronce. Cuando se apagó, el mundo no se oscureció: **se quedó quieto**, y lo quieto se vuelve piedra.
- Protagonista: **Lúa**, una niña que despierta "nueve inviernos después" con el farol (la Última Chispa). Debe llevarla al **Corazón**, en lo hondo del mundo.
- Final: el Corazón ("Es una boca", según un recuerdo) se puede encender con la chispa, pero la chispa se gasta y Lúa se apagaría con ella. Los NPC aparecen al final y deciden acompañarla.

## 3. Personajes actuales

| Id | Nombre | Rol actual | Lo que sabe / oculta |
|---|---|---|---|
| cenizo | CENIZO | farolero, el que dio el farol y el nombre | Sabe de quién era el farol. Dejó ir a Lúa. |
| liria | LIRIA | cantante de los jardines, presta alas | Su madre es un árbol. Canta para que el jardín no se quede quieto. |
| brasa | BRASA | guerrero caído, da un paso y una advertencia | Se quedó a mitad de camino; dice que fue por miedo. |
| polilla | POLILLA | vendedora de cosas olvidadas, da encargos | Bajó al Corazón y volvió sin farol. Oculta lo que vio. |
| ferro | FERRO | herrero que forjó el farol | Fundió su propia máscara para ver si volvía a brillar. Guarda un martillo rencoroso. |
| hilo | HILO | el primero que bajó con un farol, ahora sin cuerpo | Oye lo que ya no suena. Dice que su hermana se llamaba Lua. |
| heart | EL CORAZÓN | jefe final | "Me dejaron de mirar." Habla, y una chispa no debería hablar. |

## 4. Estructura actual (puedes reordenarla)

- **Cuna** (ep. 1, "Cuna de ceniza"): despertar, Cenizo, primeros faroles.
- **Jardín** (ep. 2, "Jardines que escuchan"): Liria, el agua quieta, los ecos.
- **Sal** (ep. 3, "Sal que no devuelve"): Brasa, Polilla, Hilo, el eco que repite.
- **Corazón** (ep. 4, "El corazón que habla"): jefe final, final verdadero o pista.

Hay 16 recuerdos coleccionables (m01–m16), 8 tablillas, 3 encargos de Polilla (vasijas, criaturas, faroles). **El número de recuerdos (16) es fijo en el código**; puedes cambiar su contenido, no su cantidad, salvo que propongas cambiarlo explícitamente.

## 5. Problemas de continuidad (RESUELTOS)

**Estado: resueltos.** La verdad oficial está en `docs/CANON.md`. Úsalo como fuente de verdad: no reabras estas decisiones, y respeta la regla de nombres (Lúa con tilde = protagonista; Lua sin tilde = hermana de Hilo). Las contradicciones que siguen son intencionales (versión del pueblo frente a verdad) y están listadas en el canon.

Resumen de lo que el canon decide (los detalles están en el archivo):

1. Lúa no es hija de Cenizo: lleva el nombre de Lua, su hija, que bajó hace nueve inviernos.
2. Hilo bajó primero de todos; Lua fue la segunda niña y no volvió.
3. Brasa conserva la espada y perdió el yelmo.
4. Polilla vende lo que el mundo olvidó.
5. Hay dos versiones intencionales: cómo llegó Lúa (m01 frente a m08) y por qué se escondía de la oscuridad (m03 frente a m15).

Lo que ya no aplica (el problema original, para contexto):

La historia actual se contradice. Antes de escribir nada nuevo, decide la verdad y reescribe lo que haga falta:

1. **Parentesco de Lúa**: Cenizo dice "llevas el nombre de mi hija" (final verdadero), pero el recuerdo m16 dice que la hermana de Hilo se llamaba Lua, y Liria dice que su madre es un árbol. Elige una versión coherente.
2. **Quién bajó primero**: Hilo dice "fui el primero", Brasa dice "yo también bajé", m05 dice que "la primera niña que bajó volvió convertida en piedra". Son versiones incompatibles.
3. **El nombre**: en la interfaz aparece "Lúa" con tilde, pero en m15 y m16 aparece "Lua" sin tilde. Unifica.
4. **Brasa**: en un diálogo tenía "una espada", en otro "un yelmo". Decide qué lleva.
5. **Polilla y Liria**: Liria dice que Polilla "vende cosas que no se pueden tocar", pero Polilla vende recuerdos y encargos. Coherente, pero hay que explicarlo mejor.
6. **Cenizo**: en m15 dice que Lua tenía miedo a que nadie la echara de menos, pero en m03 los demás dicen que a ella no le gustaba la oscuridad. Ambas pueden ser ciertas si el contraste es intencional; si no, elige una.

## 6. Qué hace que enganche (criterios de calidad)

Basado en lo que sabemos de retención en juegos (las listas de abajo son principios de diseño, no datos verificados):

- **Pendientes visibles**: cada episodio deja al menos una pregunta sin responder que el jugador quiere cerrar (curiosidad y "tarea inacabada").
- **Recompensas con significado**: los recuerdos y las respuestas deben aportar algo que cambia cómo ves a un personaje, no solo datos.
- **Autonomía**: el jugador debe poder elegir el orden de visitas o ignorar encargos sin perder la historia principal. Las consecuencias de algunas elecciones deben notarse en diálogos posteriores (ya hay variantes condicionales; aprovéchalas).
- **Relaciones que reaccionan**: los NPC deben comentar lo que ha hecho Lúa (muertes, encargos, qué personajes ha visitado). Escribe varias versiones por personaje, con condiciones claras.
- **Giros que cambian la lectura**: al menos dos revelaciones que obliguen a releer escenas previas. Una puede ser sobre Cenizo o sobre quién es realmente el Corazón.
- **Humor de personaje**: Polilla y Ferro deben tener frases que se citen. Evita que todos hablen en tono de profecía.
- **Final con coste**: el final verdadero exige los 16 recuerdos. Que la respuesta sea dolorosa y bonita, no moralina.

## 7. Restricciones técnicas (obligatorias)

- Idioma: **español**, con acentos correctos. Las tildes deben coincidir en todo el texto.
- Líneas: usa saltos de línea manuales (`\n`) cada 36–40 caracteres aproximadamente. La caja de diálogo es estrecha.
- Longitud: cada texto de "first"/"repeat" de personaje ≤ 3 líneas por página; cada recuerdo ≤ 4 líneas.
- Estructura: entrega en el mismo formato de `Story.gd` (diccionarios GDScript con las mismas claves: `who`, `text`, `style`; `first`, `repeat`, `after_item`, `all_done`, `later`; `recap` en EPISODES; `FINAL`, `TRUE_END`, `EPILOGUE`).
- Variantes condicionales: el campo `VARIANTS` acepta estas condiciones separadas por `&`: `flag:X`, `noflag:X`, `mem>=N`, `deaths>=N`, `quest_done:ID`, `wings`, `dash`, `always`. Usa solo estas.
- Flags válidos que ya existen: `talked_<npc>`, `got_wings`, `got_dash`, `guardian_dead`, `moved_once`. Si necesitas flags nuevos, lístalos.
- Personajes: no añadas NPC nuevos sin listarlos con id, nombre, sala y lo que aportan. El código solo conoce los ids de la tabla de la sección 3.
- Tablillas (`TABLETS`): máximo 2 líneas cortas, con pista o tono.
- Ningún texto debe depender de música ni de imágenes para entenderse.

## 8. Entregable

1. **Tabla de decisiones de continuidad** (sección 5 resuelta, en 1 frase cada una).
2. **Biblia breve de la temporada**: premisa, verdad oculta, 4 episodios con gancho de cierre cada uno, y el gancho final de "CONTINUARÁ".
3. **Texto completo** para: `INTRO`, `EPISODES` (recap de cada uno), `NPCS` (first/repeat/after/all_done/later), `VARIANTS` (mínimo 2 variantes por personaje, con condición), `QUESTS` (`offer`, `done`), `TABLETS`, `MEMORIES` (m01–m16), `FINAL`, `TRUE_END`, `EPILOGUE`.
4. **Lista de cambios** respecto a la versión actual, para revisar rápido.

Empieza por la sección 5. No escribas texto nuevo antes de resolver las contradicciones.
