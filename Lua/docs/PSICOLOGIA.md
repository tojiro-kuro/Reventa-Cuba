# Psicología de la retención — Lúa y la Última Chispa

Este documento explica **por qué** cada sistema del juego existe y qué efecto busca.
Las fuentes son de divulgación y revisiones; las marcamos como tales para no sobrevender
ciencia que no tenemos.

## Qué dice la investigación

| Idea | Qué significa en juegos | Fuente |
|---|---|---|
| **Teoría de la autodeterminación (SDT)**: autonomía, competencia y relación son necesidades psicológicas básicas. | Un juego que las satisface genera ganas de volver. | Przybylski, Rigby & Ryan (2010), *A Motivational Model of Video Game Engagement*. [selfdeterminationtheory.org](https://selfdeterminationtheory.org/SDT/documents/2010_PrzybylskiRigbyRyan_ROGP.pdf) |
| La competencia y la autonomía predicen el disfrute y el deseo de volver **más** que los gráficos o la narrativa. | Prioriza el control del jugador y la sensación de mejora. | Mismo estudio (SDT aplicada a juegos). |
| **Efecto de desmotivación (overjustification)**: recompensas externas esperadas pueden restar motivación intrínseca en tareas que ya gustan. | Las motas no deben ser el único motivo para hacer cosas. Por eso los encargos dan **historia** además de motas. | Deci, Koestner & Ryan (1999), meta-análisis de 128 experimentos; resumen en [Yu-kai Chou](https://yukaichou.com/gamification-analysis/self-determination-theory-guide-to-ryan-and-decis-motivation-framework/). |
| **Flujo** (Csikszentmihalyi): absorción cuando el reto iguala la habilidad. Aburrimiento si es fácil, ansiedad si es difícil. | Zonas que suben de dificultad; jefes con patrones aprendibles; bancos de descanso para no castigar en exceso. | Csikszentmihalyi (1990), *Flow*; revisado en [Game Psychology (NeuroLaunch)](https://neurolaunch.com/game-psychology/). |
| **Efecto Zeigarnik**: se recuerda y se quiere cerrar lo **inacabado** más que lo terminado. | Un diario con encargos abiertos y recuerdos que faltan (13/16) crea tensión que empuja a volver. | Zeigarnik (1927). Uso en juegos descrito en [Guul Games](https://guul.games/blog/why-we-play-again-and-again-the-psychology-of-repeat-gaming) (divulgación). |
| **Refuerzo de razón variable**: recompensas impredecibles mantienen el comportamiento más que las fijas. | Secretos, muros falsos, logros ocultos. **Solo** como sorpresa de exploración, nunca como azar que cobra dinero. | Skinner (1938); resumen en [NeuroLaunch](https://neurolaunch.com/game-psychology/). |

**Advertencia honesta:** la mayoría de afirmaciones sobre "dopamina" y "adicción" en los artículos
de divulgación son más fuertes que la evidencia. Usamos estas ideas como hipótesis de diseño,
y las comprobamos con jugadores reales (ver "Cómo medirlo").

## Cómo lo aplica el juego

### 1. Autonomía — el jugador elige
- Zonas con **varios caminos** y secretos opcionales (2 muros falsos, un minijefe, sala secreta de Hilo).
- Los **encargos de la Polilla** son opcionales. Nadie te obliga a hacerlos.
- **Final verdadero** que depende de tu exploración, no de un botón.

### 2. Competencia — se nota que mejoras
- Progreso **medible**: "Vasijas rotas 9 / 15", "Criaturas vencidas 22 / 30".
- Mejoras permanentes (luz más firme, máscara, aliento) y logros con descripción.
- Jefes que enseñan un patrón antes de castigarte.

### 3. Relación — gente que recuerda tu nombre
- Siete personajes con historia propia: Cenizo (el padre que callaba), Liria, Brasa, Polilla,
  Ferro, Hilo y El Corazón. Cada uno cambia lo que dice según lo que has hecho (`rep_*`,
  `later`, `all_done`).
- Ferro y Cenizo guardan **frases de avance**: no repiten la misma línea.

### 4. Bucles abiertos (Zeigarnik)
- **DIARIO** en la pausa: encargos abiertos, recuerdos encontrados como puntos (`#` / `.`),
  personajes conocidos y "La verdad del farol: pendiente".
- Cada episodio termina con una pregunta sin responder (cliffhanger en Liria, Brasa, Hilo).
- Al final sin los 16 recuerdos, el juego dice cuántos faltan y que **hay una verdad pendiente**.

### 5. Recompensas: el orden importa
- Recompensas **de historia** (recuerdos, cartas) junto a las **de utilidad** (motas).
  Así la motivación no depende solo de las motas (evita el efecto de desmotivación).
- Recompensa de un encargo = recuerdo nuevo + motas + logro cuando se cierran los tres.

### 6. Series: "quiero ver el siguiente episodio"
- **Tarjetas de episodio** al entrar en cada zona, con "Previamente…" para retomar el hilo.
- **Gancho de temporada 2** al final: "La sombra del farol".

## Lo que NO hacemos (límites éticos)
- Sin compras dentro del juego, sin cajas de botín, sin temporizadores para volver.
- Sin racha diaria ni notificaciones que apelen a la culpa.
- Pausar siempre es posible, y el juego no castiga con pérdida de progreso al salir.

## Cómo medirlo (siguiente paso)
Un juego "que engancha" se demuestra con datos, no con intuición:
1. **Tests con 5-8 personas nuevas**, grabados, sin explicarles nada. Anotar dónde se atascan y dónde dejan de jugar.
2. Métricas del propio juego: porcentaje que completa cada episodio, cuántos abren el DIARIO, cuántos hacen al menos un encargo, cuántos consiguen el final verdadero.
3. Si el final verdadero lo consigue <10% de quienes llegan al final, el problema es de diseño (demasiado oculto) o de comunicación (no se nota que existe).
4. Encuesta corta al terminar (escala 1-7): autonomía, competencia, relación y ganas de volver. Son las tres necesidades de SDT, medidas directamente.
