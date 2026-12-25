# Documento de diseño · Lúa y la última chispa

## 1. Idea en una frase

Un metroidvania pequeño y melancólico donde la protagonista **es** la última luz del mundo,
y donde cada mejora y cada victoria se pagan con algo.

## 2. Pilares

1. **La historia se recoge, no se explica.** El jugador reconstruye el pasado con 16 recuerdos
   opcionales; el giro final se entiende mejor si los has encontrado todos.
2. **Movimiento que se siente bien.** Salto con *coyote time* y *jump buffer*, doble salto,
   dash con invulnerabilidad, y *pogo* (golpe hacia abajo) que rebota sobre enemigos.
3. **Estética de siluetas.** Todo lo que se ha quedado quieto es piedra azul desaturada;
   lo que sigue vivo es luz cálida. La paleta cambia por zona (ceniza → jardín → sal → brasa).
4. **Detalles retro con cariño.** Scanlines CRT, textos con máquina de escribir, avisos de
   "FAROL ENCENDIDO", logros ocultos, chiptune, faroles como puntos de guardado.

## 3. Bucle de juego

```
Explorar sala → combatir / saltar obstáculos → encontrar recuerdo o mejora
       ↑                                            ↓
   farol (guardar + mejorar)  ←  motas  ←  enemigos, vasijas, secretos
```

- **Motas**: moneda. 1 por enemigo/vasija. Se gastan en el farol.
- **Alma**: recurso de combate (33 por curación o hechizo, +11 por golpe).
- **Máscaras**: vida. 5 iniciales, hasta 8 con mejoras y una máscara escondida.

## 4. Estructura del mundo

| # | Sala | Zona | Contenido clave |
|---|---|---|---|
| 1 | Cuna de Ceniza | Cuna | Inicio, Cenizo, 2 tablillas tutorial, recuerdo 1 |
| 2 | El Patio Quieto | Cuna | Primeros pinchos, 4 enemigos, recuerdo 2 |
| 3 | El Pozo de Ceniza | Cuna | Sala vertical, polillas, motas |
| 4 | El Guardián del Patio | Cuna | **Minijefe 1** + farol antes del combate |
| 5 | Los Jardines Ahogados | Jardín | Liria, tablilla del agua, recuerdo 3 |
| 6 | Los Estanques Quietos | Jardín | Pinchos + **muro falso** → Jardín Secreto |
| 7 | El Jardín Secreto | Jardín | **+1 máscara**, recuerdo 5 |
| 8 | La Canción de Liria | Jardín | **Alas de Polvo** (doble salto), recuerdos 4/6 |
| 9 | La Cascada | Jardín | Sala vertical larga, salida superior a Sal |
| 10 | La Sal Silenciosa | Sal | Brasa, **Paso de Bruma** (dash), tablilla |
| 11 | El Puente Roto | Sal | Saltos con dash, recuerdo 8, **segundo muro falso** |
| 12 | La Grieta | Sal | Cámara secreta vertical, recuerdo 9 |
| 13 | El Eco | Sal | **Minijefe 2**, recuerdo 10 |
| 14 | El Descenso | Sal | Bajada atmosférica al Corazón |
| 15 | El Corazón de Ceniza | Corazón | Corredor final, recuerdos 11 y 12 |
| 16 | El Corazón | Corazón | **Jefe final** (2 fases) + desenlace |

Memorias repartidas: 16 (12 en la historia, 3 de encargos, 1 de Hilo) · Tablillas: 8 · Muros falsos: 2 · Faroles: 5

## 5. Combate

| Criatura | Vida | Comportamiento |
|---|---|---|
| Cascarón | 2 | Camina, gira en bordes, daña al tocar |
| Polilla | 2 | Flota en seno, persigue si te acercas |
| Espina | 3 | Torreta fija que dispara proyectiles |
| Guardián | 14 | Embiste, telegrafía con rugido; abre la puerta al morir |
| Corazón de Ceniza | 42 | Fase 1: abanicos de proyectiles + salto sísmico. Fase 2 (50%): más rápido, invoca polillas, proyectiles verticales |

Reglas de daño: 1 máscara por golpe, 1,05 s de invulnerabilidad, retroceso, *hitstop* de 90 ms,
sacudida de cámara y flash rojo. El jugador golpea con rectángulos AABB en 3 direcciones.

## 6. Logros (21)

| Logro | Cómo se consigue |
|---|---|
| Primer paso | Muévete por primera vez |
| Farolero | Enciende un farol |
| Polvo en las alas | Consigue las Alas de Polvo |
| Paso de bruma | Consigue el Paso de Bruma |
| Piedra sobre piedra | Derrota al Guardián del Patio |
| Corazón de ceniza | Llega al final del camino |
| Intacta | Derrota a un guardián sin recibir daño |
| Coleccionista de recuerdos | Encuentra los 16 recuerdos |
| Mensajera | Completa los 3 encargos de la Polilla |
| La verdad del farol (oculto) | Consigue el final verdadero |
| Bolsa llena de motas | Reúne 400 motas en total |
| Cazadora de cascarones | Derrota 40 criaturas |
| Rebote | Rebota 10 veces sobre un enemigo (pogo) |
| Rata de biblioteca | Lee las 8 tablillas |
| Paredes que susurran | Encuentra los 2 muros falsos |
| La que escucha | Habla con Cenizo, Liria y Brasa |
| Alfarera | Rompe 25 vasijas |
| Amanecer fugaz | Termina en menos de 35 minutos |
| *(oculto)* La luz se apaga | Muere por primera vez |
| *(oculto)* Sin una sola grieta | Termina sin morir |
| *(oculto)* Milagro pequeño | Cura a Lúa sin haber recibido daño nunca |

## 7. Guion (resumen por actos)

1. **Acto I — la cuna.** Cenizo explica el mundo detenido. Tutorial encubierto. El Guardián
   demuestra que las "estatuas" se defienden.
2. **Acto II — los que se quedaron.** Liria canta para que su madre-árbol no se duerma; Brasa
   confiesa que se rindió. Las dos dan a Lúa sus únicas herramientas (alas, paso).
   Los recuerdos empiezan a insinuar que Lúa no nació: la *construyeron*.
3. **Acto III — el corazón.** El jefe no es un malvado: es el sol olvidado. Pide la chispa,
   pero sabe que una chispa sola no hace un sol. Giro: Lúa no lleva la luz, es la luz.
   Clímax: en lugar de sacrificarse, sus tres amigos llegan caminando por primera vez en
   nueve inviernos y **soplan juntos**. El sol vuelve despacio.
4. **Epílogo.** Cuatro pantallas de texto: el agua cae, el molino gira, Lúa aprende a
   compartirse. «Gracias por jugar».

## 8. Pendiente / ideas para una v2

- Controles táctiles y vibración para iOS/Android.
- Mapa del mundo conmutando con `M`.
- Tercer jefe opcional y un segundo final si se consiguen los 12 recuerdos antes del combate.
- Traducción a inglés (todo el texto está en `scripts/core/Story.gd`, un solo archivo).
- Modo "panteón" con oleadas de enemigos y tabla de tiempos.


> Ver `PSICOLOGIA.md` (por qué cada sistema retiene) y `BIBLIA_HISTORIA.md` (personajes, episodios, final verdadero, temporada 2).
