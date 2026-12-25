class_name Story
extends RefCounted
## Todo el texto narrativo del juego: temporada, episodios, personajes,
## encargos, recuerdos y finales. Editar aqui es la unica fuente de texto.

const SEASON := "TEMPORADA 1"
const SERIES := "LÚA Y LA ÚLTIMA CHISPA"
const MEMORY_COUNT := 16

const INTRO := [
	{"text": "Hubo un tiempo en que el mundo tenía un sol.", "style": "center"},
	{"text": "No el que imagináis. Uno pequeño,\nguardado en un farol de bronce que una niña\nllevaba de la mano.", "style": "center"},
	{"text": "Cuando el sol se apagó, el mundo\nno se oscureció.", "style": "center"},
	{"text": "Se quedó quieto.", "style": "center_big"},
	{"text": "Y las cosas que se quedan quietas\ndemasiado tiempo... se vuelven de piedra.", "style": "center"},
	{"text": "Nueve inviernos después,\nla niña abrió los ojos.", "style": "center"},
]

## Episodios: cada zona es un episodio. La tarjeta aparece la primera vez que
## entras en la zona. "recap" resume lo anterior, como una serie de televisión.
const EPISODES := {
	"cuna": {"num": 1, "title": "Cuna de ceniza", "recap": ""},
	"jardin": {"num": 2, "title": "Jardines que escuchan",
		"recap": "Previamente: Cenizo le dio a Lúa\nun farol y un nombre.\nAhora tiene que llegar al Corazón."},
	"sal": {"num": 3, "title": "Sal que no devuelve",
		"recap": "Previamente: Liria le prestó sus alas.\nBrasa le dio un paso y una advertencia.\nAhora la sal espera, y la sal recuerda."},
	"corazon": {"num": 4, "title": "El corazón que habla",
		"recap": "Previamente: Hilo oye cantar a alguien.\nLa sal no devuelve nada.\nEsta vez, la luz va hasta el final."},
}

## Personajes. "first" se dice la primera vez; "repeat" en las siguientes.
const NPCS := {
	"cenizo": {
		"name": "CENIZO",
		"portrait": "portrait_cenizo",
		"first": [
			"Ah. Te has despertado.\nPensé que no lo harías.",
			"Mira tus manos, niña. Todavía tienen color.\nHoy, eso ya es un milagro.",
			"El mundo no se oscureció\ncuando la luz se fue.\nSe quedó... quieto.",
			"Y lo que se queda quieto demasiado tiempo\nse vuelve de piedra. Yo ya casi lo soy.",
			"Tú llevas el farol.\nLleva la Última Chispa hasta el Corazón,\nen lo hondo del mundo.",
			"Enciende los faroles del camino.\nCada farol es un sitio donde el mundo\nse acuerda de ti.",
		],
		"repeat": [
			"Los faroles, niña. Enciéndelos.",
			"Y no te pares mucho rato: aquí, pararse\nes empezar a ser piedra.",
		],
		"later": [
			"Me miras como si supieras algo.\nNo lo sabes. Todavía.",
			"Cuando vuelvas, te contaré de quién era\nel farol. No hoy. Hoy tienes que caminar.",
		],
		"after_boss": ["El patio otra vez en silencio.\nPero un silencio distinto.\nComo cuando alguien respira hondo."],
	},
	"liria": {
		"name": "LIRIA",
		"portrait": "portrait_liria",
		"first": [
			"Shhh. Escucha. ¿Lo oyes? El agua.\nTodavía se mueve.",
			"Canto desde hace nueve inviernos.\nSi dejo de cantar, el jardín se queda quieto\ncomo todo lo demás.",
			"Mi madre es ese árbol.\nSi callo, ella también se calla.\nAsí que no callo.",
			"¿Vas al Corazón? Te harán falta alas.\nSube a la flor que aún canta\ny toma las mías: lo que queda.",
		],
		"after_item": [
			"Ya vuelas. No subas muy alto:\nlas cosas que duermen se despiertan con ruido.",
			"Y, si ves a una polilla con capa violeta,\ndile que le debo una canción.\nVende lo que el mundo olvidó. Es de fiar.",
		],
		"repeat": [
			"Canta conmigo, si quieres.\nNo hace falta saber la letra.",
			"Cuando el agua deje de moverse, avísame.\nNo quiero enterarme por el silencio.",
			"Tu voz ya estaba aquí antes que tú.\nEl jardín la conocía. Yo también.",
		],
	},
	"brasa": {
		"name": "BRASA",
		"portrait": "portrait_brasa",
		"first": [
			"Otro farol. Otra niña.\nSiempre es una niña.",
			"Yo también bajé, hace mucho.\nTenía una espada, un nombre\ny una misión.",
			"Ahora tengo una fogata que no alumbra\ny un yelmo que ya no me queda.",
			"El Corazón no despierta, niña. Devora.\nPregúntale a los que ya no están.",
			"Toma mi paso: lo último que me queda.\nAprende a no estar donde te pegan.",
		],
		"after_item": [
			"Si llegas... dile que Brasa sigue aquí.",
			"Que no me he movido. Que sepa\nque no fue por miedo.",
		],
		"repeat": [
			"No te acostumbres a la sal.\nSabe a lo que uno recuerda demasiado.",
			"Mi espada sigue clavada junto al fuego.\nNo la saco. Si la saco, tendré que irme.",
		],
	},
	"polilla": {
		"name": "POLILLA",
		"portrait": "portrait_polilla",
		"first": [
			"¡Ah! Una chispa con piernas. Hacía años.\nSoy Polilla.\nVendo lo que el mundo olvidó.",
			"Hoy no tengo nada que vender.\nTengo encargos. Una cosa por otra, como manda\nla tradición... que me acabo de inventar.",
			"¿Lo que vi al bajar?\nNo lo cuento. Lo vendo.\nPor eso...",
		],
		"all_done": [
			"Ya no me debes nada, niña.\nYo tampoco. Pero sigue cruzándote:\ntengo una historia nueva cada día.",
			"¿Lo que vi al bajar?\nQue el Corazón no devora: guarda.",
		],
	},
	"ferro": {
		"name": "FERRO",
		"portrait": "portrait_ferro",
		"first": [
			"Déjame ver ese farol... Lo forjé yo.\nBronce de la campana del pueblo.\nHace nueve inviernos.",
			"No te preguntes por qué la campana\nya no suena. Un farol se rompe\nsin nadie que lo espere de noche.",
		],
		"repeat": [
			"Un farol bien hecho no se apaga\ncon el viento. Se apaga sin miradas.",
			"Tu máscara aguanta. Yo la he visto peor.",
			"La mía la fundí yo mismo,\npara ver si volvía a brillar.",
			"Un cuerpo lleva peso, niña.\nTú... como una cesta.",
			"El bronce no miente. La gente, sí.\nPor eso trabajo con bronce.",
		],
		"all_done": [
			"Si llegas a la verdad,\ndile a Cenizo que ya no le guardo rencor.\nSolo el martillo.",
		],
	},
	"hilo": {
		"name": "HILO",
		"portrait": "portrait_hilo",
		"first": [
			"No deberías estar aquí. Nadie baja a la sal.",
			"Yo bajé. Fui el primero.\nCon un farol que no se apagaba.\nLa sal se lo comió, pero a mí me dejó.",
			"Oigo a alguien cantar dentro del Corazón.\nSuena a mi hermana.\nY a veces suena a ti.",
		],
		"repeat": [
			"Dile a Cenizo que todavía esperamos el molino.",
			"¿Oyes? No. Eso es lo que me pasa.\nOigo lo que ya no suena.",
			"Mi hermana se llamaba Lua.\nSi la oyes cantar, dile que sigo aquí.",
		],
	},
	"heart": {
		"name": "EL CORAZÓN",
		"portrait": "portrait_heart",
		"first": [
			"¿Quién... se acerca?\nHace tanto que nadie baja.",
			"Ah. Traes una chispa. Y habla.\nLas chispas no hablan.",
		],
		"repeat": [
			"Llevaba años sin que\nnadie me hablara.",
		],
	},
}

## Encargos de la Polilla. Se dan de uno en uno; el siguiente se abre al terminar el anterior.
## stat: contador de GameState.stats (o "faroles" = bancos encendidos).
const QUESTS := [
	{
		"id": "vasijas", "title": "Hilo de polvo",
		"offer": ["Esos cacharros te miran mal, ¿verdad?\nRompe quince vasijas del camino.\nTe pago en motas... y en algo más."],
		"stat": "vases", "goal": 15, "progress": "Vasijas rotas: %d / %d",
		"done": ["Quince. Qué ruido más bonito.\nToma tus motas. Y esto, que no es mío\npero tampoco es de nadie."],
		"motas": 150, "memory": "m13",
	},
	{
		"id": "criaturas", "title": "Cazadora de voz",
		"offer": ["Las criaturas del jardín cantan mal\ny me ponen los nervios de punta.\nDerrota treinta. No se acordarán de nada."],
		"stat": "kills", "goal": 30, "progress": "Criaturas vencidas: %d / %d",
		"done": ["Treinta. Ahora sé que puedo cruzar\nun jardín sin oír gritar a nadie.\nToma. Y una historia que no quiero contar yo."],
		"motas": 200, "memory": "m14",
	},
	{
		"id": "faroles", "title": "Ruta de faroles",
		"offer": ["Enciende seis faroles distintos.\nCada uno que enciendes es una luz que\nCenizo no tuvo que cuidar solo."],
		"stat": "faroles", "goal": 6, "progress": "Faroles encendidos: %d / %d",
		"done": ["Seis. Cenizo lo va a presumir toda la semana.\nEsta carta lleva años esperando\na que alguien la lea."],
		"motas": 250, "memory": "m15",
	},
]

## Tablillas: clave = id asignado en Room.
const TABLETS := {
	"t01": "«Para saltar, empuja la tierra con los pies.»\n[ESPACIO] o [Z]",
	"t02": "«Golpea con el farol. La luz también sirve\npara defenderse.»  [X]",
	"t03": "«El guardián no duerme: espera.\nNo tiene prisa, tiene tiempo.»",
	"t04": "«El agua del jardín recuerda a todos los que\nbebieron de ella. Por eso está triste.»",
	"t05": "«Hay paredes que no son paredes.\nLas grietas rectas no existen\nen la piedra viva.»",
	"t06": "«Los ecos de la sal repiten lo que uno dice.\nPor eso aquí nadie habla.»",
	"t07": "«Los puentes rotos se cruzan con prisa.»\n[C] para dar el Paso de Bruma",
	"t08": "«Cuando el sol se apagó no hubo gritos.\nSolo un silencio largo,\ny el mundo miró al suelo.»",
}

## Recuerdos (fragmentos de historia coleccionables). m01-m12 en la historia principal;
## m13-m15 son recompensas de encargos; m16 lo cuenta Hilo en la sal.
const MEMORIES := {
	"m01": "La niña llegó al pueblo en una cesta\nde mimbre, envuelta en un paño tibio.\nNadie supo de dónde venía. Dijo:\n«pesa menos de lo que debería».",
	"m02": "El farolero la llamó Lúa\nporque era lo único que decía\nmientras dormía: lu, lu, lu.\nY el pueblo lo aceptó sin preguntar.",
	"m03": "Cada noche el farol del portal se apagaba\nantes que los demás. Cenizo decía\nque a la niña no le gustaba la oscuridad.\nLos demás decían que a ella tampoco.",
	"m04": "Cuando el sol se durmió, los pozos\nse quedaron con el agua a medio caer\ny el molino nunca terminó de girar.\nLiria aprendió a cantar para no oírlo.",
	"m05": "La primera niña que bajó al Corazón\nvolvió convertida en piedra, y sonreía.\nHilo bajó antes que ella. Lua, después:\nla segunda niña. La que no volvió.",
	"m06": "La tercera escribió esto en la pared:\n«No es un corazón. Es una boca.»",
	"m07": "Brasa se quedó a mitad de camino.\nDice que fue por miedo. En realidad\nse quedó porque ya no recordaba\na quién estaba salvando.",
	"m08": "El pueblo le construyó a Lúa\nun cuerpo pequeño y tibio.\nLo que guardaban en el farol era\ndemasiado importante para una cesta.",
	"m09": "—¿Y si no quiere volver? —preguntó\nel herrero. —Entonces no vuelve —dijo\nel farolero—. Pero que decida ella.",
	"m10": "El Corazón late tan despacio\nque hay que tener paciencia para oírlo.\nEs la única cosa que sigue viva\nde lo que fue el cielo.",
	"m11": "«Cuando entregues la Chispa\nno habrá nadie que te lleve a casa.»\nLo dijo Cenizo la noche antes,\ny luego fingió que no lo había dicho.",
	"m12": "Si alguien encuentra este recuerdo:\nno estés triste. Fue idea mía.\nYo quería ir.",
	"m13": "Polilla vendía cartas sin destinatario.\nUna decía: «Para quien enciende la luz\ncuando nadie la pide. Gracias.»\nNo sabía de quién era. Ahora sí.",
	"m14": "Polilla bajó entre las primeras.\nVolvió sin farol, con alas rotas.\nDesde entonces vende lo que el mundo\nolvidó. No lo cuenta.",
	"m15": "Cenizo dejó una carta en el último farol:\n«Si la niña vuelve, dile que Lua no tenía\nmiedo a la oscuridad. Tenía miedo a que\nnadie la echara de menos.»",
	"m16": "Hilo fue el primero que bajó\ncon un farol. La sal devolvió\nla voz, no el calor. Oyó cantar\na su hermana. Se llamaba Lua.",
}

## Asignacion de recuerdos y tablillas por sala (orden de lectura).
const MEM_BY_ROOM := {
	"cuna_a": ["m01"], "cuna_b": ["m02"], "jardin_a": ["m03"], "jardin_b": ["m04"],
	"jardin_c": ["m05", "m06"], "jardin_d": ["m07"], "sal_b": [], "sal_c": ["m09"],
	"sal_d": ["m10"], "corazon_a": ["m11", "m12", "m08"],
}
const TAB_BY_ROOM := {
	"cuna_a": ["t01", "t02"], "cuna_d": ["t03"], "jardin_a": ["t04"],
	"jardin_b": ["t05"], "sal_a": ["t06"], "sal_b": ["t07"], "corazon_a": ["t08"],
}

## Tarjetas de episodio (se muestran la primera vez que se entra en la zona).
static func episode_card(zone: String) -> Array:
	var e: Dictionary = EPISODES.get(zone, {})
	if e.is_empty():
		return []
	var pages: Array = [
		{"who": "", "text": "EPISODIO %d\n%s" % [int(e["num"]), str(e["title"]).to_upper()]},
	]
	if str(e["recap"]) != "":
		pages.append({"who": "", "text": str(e["recap"])})
	return pages

## Dialogo del jefe final (tras el combate).
const FINAL := [
	{"who": "heart", "text": "Así que era cierto. Una chispa que camina."},
	{"who": "heart", "text": "Yo no me apagué, niña.\nMe dejaron de mirar."},
	{"who": "heart", "text": "Y entonces me quedé frío,\ny el mundo se quedó como yo."},
	{"who": "lua", "text": "Traigo la luz para que vuelvas a encenderte."},
	{"who": "heart", "text": "Puedo encenderme con tu chispa.\nPero una chispa sola no hace un sol:\nse gasta. Y tú te apagas con ella."},
	{"who": "heart", "text": "¿Aun así quieres darla?"},
	{"who": "lua", "text": "Sí."},
	{"who": "heart", "text": "...Quédate un momento, entonces.\nQuiero ver cómo es la valentía\nantes de gastarla."},
	{"who": "", "text": "Y entonces pasó algo que no estaba\nen ninguna de las historias anteriores:\nse oyeron pasos."},
	{"who": "cenizo", "text": "Llevo nueve inviernos con las piernas dormidas, niña.\nPero se ve que aún saben caminar."},
	{"who": "liria", "text": "Y yo dejé de cantar por primera vez.\nEl jardín no se quedó quieto:\nempezó a escuchar."},
	{"who": "brasa", "text": "No vine a salvarte. Vine a mirarte.\nLlevo demasiado tiempo sin moverme."},
	{"who": "heart", "text": "Tres luces pequeñas. No es un sol."},
	{"who": "heart", "text": "Pero es más de lo que he tenido\nen cien años."},
	{"who": "heart", "text": "Soplemos juntos."},
	{"who": "heart", "text": "Pero una chispa no basta para un sol.\nFalta lo último. Y lo último eres tú."},
	{"who": "lua", "text": "Entonces que sea un sol de verdad.\nNo de los que se apagan solos."},
	{"who": "", "text": "Y la luz empezó a volver, despacio,\ncomo vuelven las cosas importantes."},
]

## Final verdadero: solo si tienes los 16 recuerdos. Revela de quién es el farol.
const TRUE_END := [
	{"who": "", "text": "Cuando la última luz volvió a casa,\nCenizo esperaba junto al farol."},
	{"who": "cenizo", "text": "Llevas el nombre de mi hija."},
	{"who": "cenizo", "text": "Lua bajó hace nueve inviernos\ncon la Última Chispa. Yo la dejé ir."},
	{"who": "lua", "text": "El pueblo me hizo un cuerpo\ncon su nombre."},
	{"who": "cenizo", "text": "Hizo lo que pudo. Yo fingí que eras\notra niña para no despedirme."},
	{"who": "lua", "text": "Yo no soy ella."},
	{"who": "cenizo", "text": "No. Tú eres la que volvió."},
	{"who": "hilo", "text": "Dile a Lua que es mi hermana.\nLa oí cantar. Aunque ya no cante."},
	{"who": "hilo", "text": "A veces sonaba a ti. Era la misma luz.\nLa misma canción."},
	{"who": "cenizo", "text": "Dentro del farol dejé una carta.\nPara Lua. Para la niña que volviera."},
	{"who": "lua", "text": "«...que nadie la echara de menos.»"},
	{"who": "lua", "text": "Entonces la llevo conmigo."},
	{"who": "polilla", "text": "Y yo ya no vendo recuerdos\npara callarlos."},
	{"who": "ferro", "text": "Ni yo forjo faroles\npor si acaso. Solo por gusto."},
	{"who": "liria", "text": "Y yo puedo callar cuando quiera.\nEs distinto cuando se elige."},
	{"who": "cenizo", "text": "Lua sigue ahí abajo. Lo sabía.\nY aun así te dejé bajar."},
	{"who": "lua", "text": "Entonces esta vez no la dejo sola."},
	{"who": "cenizo", "text": "Si bajas, puede que no vuelvas.\nYo ya dije esa despedida una vez."},
	{"who": "lua", "text": "No es una despedida. Es una visita.\nYa sé cómo se llama."},
]

## Final normal: recordatorio de lo que queda por descubrir (gancho de retorno).
static func hint_missing(n: int) -> String:
	return "Quedan %d recuerdos por encontrar.\nHay una verdad sobre el farol.\nAlgunas cosas solo se cuentan a quien vuelve." % n

const EPILOGUE := [
	{"text": "El sol no volvió de golpe.", "style": "center"},
	{"text": "Volvió como vuelven las cosas importantes:\ndes-pa-cio. Una grieta dorada en el cielo.\nEl agua cayendo de los pozos.\nEl molino girando, tozudo y hermoso.", "style": "center"},
	{"text": "Lúa no se apagó. Aprendió a compartirse.", "style": "center"},
	{"text": "Y cuando el mundo se queda quieto,\nalguien enciende un farol y cuenta esto.", "style": "center"},
	{"text": "CONTINUARÁ EN LA TEMPORADA 2\nLa sombra del farol.", "style": "center"},
	{"text": "GRACIAS POR JUGAR", "style": "center_big"},
]

const ACHIEVEMENT_TEXT_HELP := "Logros"

static func memory(id: String) -> String:
	return MEMORIES.get(id, "")

static func tablet(id: String) -> String:
	return TABLETS.get(id, "")

static func quest(id: String) -> Dictionary:
	for q in QUESTS:
		if q["id"] == id:
			return q
	return {}

## Dialogos que cambian segun lo que ha pasado en la partida.
## Se revisan en orden y gana la primera condicion que se cumple.
## Condiciones (separadas por &): flag:X, noflag:X, mem>=N, deaths>=N,
## quest_done:ID, wings, dash, always.
const VARIANTS := {
	"cenizo": [
		{"if": "mem>=6&flag:talked_hilo", "lines": [
			"Hilo te ha hablado, ¿verdad?\nLo oí en el eco de la sal.\nNo lo oía desde hace nueve inviernos."]},
		{"if": "deaths>=3", "lines": [
			"Te has caído varias veces, niña.\nYo también caí cuando el farol se apagó.\nLevantarse es elegir otra vez."]},
		{"if": "quest_done:faroles", "lines": [
			"Seis faroles encendidos. Los conté.\nCada luz me devolvió una tarde\nque creía perdida."]},
		{"if": "flag:talked_polilla", "lines": [
			"La Polilla te ha dado encargos, ¿eh?\nSiempre fue así: vende lo que no le sirve\ny luego lo compra de vuelta."]},
		{"if": "mem>=16", "lines": [
			"Ya tienes todos los recuerdos.\nYa sabes de quién es el farol."]},
	],
	"liria": [
		{"if": "flag:talked_brasa", "lines": [
			"Brasa vino a verme. Se sentó al agua\ny no dijo nada en una canción entera.\nCreo que era su manera de pedir perdón."]},
		{"if": "flag:talked_hilo", "lines": [
			"Hilo canta mal, pero canta.\nIgual que tú cuando aún no sabías\nque lo hacías."]},
		{"if": "wings", "lines": [
			"Vuelas mejor cada vez. Se nota\nen cómo miras las flores:\nya no te agachas para verlas."]},
		{"if": "mem>=3", "lines": [
			"El jardín repite tu voz, ¿lo has oído?\nNo la aprendió de ti. La tenía\nguardada. Como el agua."]},
	],
	"brasa": [
		{"if": "mem>=8", "lines": [
			"Ya has leído demasiados recuerdos.\nYo ya no leo ninguno: me los sé\nde memoria. Pesan más que la armadura."]},
		{"if": "flag:talked_cenizo&flag:talked_liria", "lines": [
			"Cenizo y Liria: dos viejos\nque se quieren y no se lo dicen.\nAsí empezamos todos."]},
		{"if": "dash", "lines": [
			"Te mueves como si el suelo te debiera\nalgo. Me gusta. Yo fui cuidadoso."]},
		{"if": "mem>=7", "lines": [
			"Ya sabes por qué me quedé.\nNo fue miedo. Fue que ya no recordaba\na quién estaba salvando."]},
	],
	"polilla": [
		{"if": "quest_done:vasijas", "lines": [
			"Quince vasijas. El ruido fue casi\nuna canción. Casi.\nNo le digas a Liria."]},
		{"if": "quest_done:criaturas", "lines": [
			"Treinta criaturas. Ahora el jardín calla\ncuando paso. Es un alivio y una injusticia."]},
		{"if": "mem>=14", "lines": [
			"Ya sabes lo que vi al bajar.\n¿Ves? No cuesta nada contarlo.\nSolo cuesta que alguien lo crea."]},
		{"if": "deaths>=5", "lines": [
			"Has muerto cinco veces y sigues aquí.\nYo bajé una vez y no he podido irme.\nSomos iguales, pero yo lo fingo mejor."]},
	],
	"ferro": [
		{"if": "flag:talked_hilo", "lines": [
			"Hilo, el niño de la sal.\nTambién le forjé una luz pequeña\npara que no se perdiera de noche."]},
		{"if": "quest_done:vasijas", "lines": [
			"Los trozos de vasija que trajiste\nlos fundí. Salió un clavo.\nLo llevo por si hace falta sujetar algo."]},
		{"if": "mem>=12", "lines": [
			"Te has llevado casi todas las cartas.\nNo me preguntes qué dicen.\nYo tampoco las leí hasta el final."]},
		{"if": "mem>=16", "lines": [
			"Las tienes todas. Entonces ya sabes\nque el farol no era para ti.\nEra para la que no volvió."]},
	],
	"hilo": [
		{"if": "flag:talked_ferro", "lines": [
			"Ferro se preocupó por mí,\naunque no lo diga. Cada vez que pasa\ndeja una luz en la entrada de la sal."]},
		{"if": "mem>=10", "lines": [
			"Ya casi tienes todo lo que dejó\nmi hermana. Cuando lo tengas,\ncántalo, aunque salga mal. Yo lo oiré."]},
		{"if": "deaths>=2", "lines": [
			"Te caes mucho. Yo también me caía,\nhasta que dejé de tener cuerpo que cayera."]},
		{"if": "mem>=16", "lines": [
			"Ya sabes su nombre. Lua.\nCuando llegues al Corazón, dile que la oigo.\nLlevo nueve inviernos oyéndola."]},
	],
	"heart": [
		{"if": "always", "lines": [
			"Las chispas no hablan.\nY sin embargo, aquí estás, hablándome."]},
		{"if": "mem>=16", "lines": [
			"Traes todos sus recuerdos.\nNo soy un monstruo. Soy la boca\nque se quedó sin mirada."]},
	],
}
