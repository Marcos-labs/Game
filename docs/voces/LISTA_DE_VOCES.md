# Voces de BLASFEMO

## Cómo poner los audios

- Ruta: `voces/<es|en>/<personaje>/<evento>_<número>.ogg` (también `.mp3` o `.wav`).
- Ejemplo: `voces/es/mateo/susto_cara_1.ogg`, `susto_cara_2.ogg` ... hasta 20 por evento.
- `hombre` y `mujer`: voces compartidas por los personajes de ese sexo.
- `nota_reaccion_1` a `nota_reaccion_5`: reacción a una nota concreta (si falta, suena `nota_reaccion`).
- Lo que pongas en `comun` lo usa cualquier personaje que no tenga audio propio de ese evento.
- No hace falta tenerlas todas: sin audio, el evento queda en silencio.
- En las notas el número es la versión de la lectura; con una basta (`nota_1_1.ogg`).
- El juego no repite un audio hasta haber usado los demás. Cada jugador oye su idioma (se elige en Ajustes).

## Eventos añadidos

| Evento | Cuándo suena |
|---|---|
| `ruido_repetido` | Vuelve a sonar un ruido |
| `me_mira` | El monstruo, quieto, te mira |
| `monstruo_visto_otra` | Lo vuelves a ver |
| `pasos_cesan` | Sigues agachado y el monstruo se ha alejado |

Los audios de David Martin conservan su nombre original; su conexión está en `GUIA` dentro de `script/voces.gd`.

| `grito` | Cualquier susto (cara, puerta o sombra); 3 segundos como máximo |
| `puerta_abrir` | Abres una puerta |
| `puerta_sola` | El monstruo abre una puerta cerca |
| `puerta_miedo` | Ante una puerta, tras un susto en otra |

El guion con frases cortas está en `GUION_PARA_GRABAR.md`.

## Cuántas son

41 eventos. Con 5 líneas por evento (1 en las 5 notas) son 185 audios por personaje y por idioma.
Para probar pronto, empieza por `comun` o por un solo personaje.

## Personajes (personalidad sugerida, cámbiala a tu gusto)

| Carpeta | Personaje | Personalidad |
|---|---|---|
| mateo | Mateo | Impulsivo y malhablado |
| lucia | Lucía | Lógica, intenta mantener la calma |
| bruno | Bruno | Bromea para tapar el miedo |
| alma | Alma | Sensible, cree en lo sobrenatural |
| dante | Dante | Escéptico y seco |
| nora | Nora | Miedosa pero leal |

## Eventos


### Partida

| Evento (nombre del archivo) | Cuándo suena | Ejemplo ES | Ejemplo EN |
|---|---|---|---|
| `inicio` | Al empezar la partida | Vale... entramos, miramos y nos largamos. | Okay... we go in, look around and leave. |
| `ouija` | Usas la ouija | ¿Lo habéis visto? Se ha movido solo. | Did you see that? It moved on its own. |
| `monstruo_despierta` | El monstruo aparece en la casa | Algo se ha despertado. | Something just woke up. |
| `subo_escaleras` | Subes a una planta de arriba | Como cruja un escalón más, me muero. | One more creaking step and I'm dead. |

### Notas (las leen en voz alta)

| Evento (nombre del archivo) | Cuándo suena | Ejemplo ES | Ejemplo EN |
|---|---|---|---|
| `nota_1` | Recoges la nota 1: lees su texto | (texto de la nota 1) | (note 1 text) |
| `nota_2` | Recoges la nota 2 | (texto de la nota 2) | (note 2 text) |
| `nota_3` | Recoges la nota 3 | (texto de la nota 3) | (note 3 text) |
| `nota_4` | Recoges la nota 4 | (texto de la nota 4) | (note 4 text) |
| `nota_5` | Recoges la nota 5 | (texto de la nota 5) | (note 5 text) |
| `nota_reaccion` | Justo después de leer una nota | Esto es muy enfermo. | This is really sick. |
| `todas_notas` | Lees la última: hay que volver a la ouija | Ya está todo. Volvemos a la ouija. | That's all of it. Back to the board. |
| `final` | La ouija hace la pregunta final | Yo no hice nada... ¿verdad? | I didn't do anything... right? |

### Sustos

| Evento (nombre del archivo) | Cuándo suena | Ejemplo ES | Ejemplo EN |
|---|---|---|---|
| `susto_cara` | Screamer: sale en tu cara | ¡Coño! ¿Pero qué cojones es eso? | What the hell is that?! |
| `susto_puerta` | Screamer al cruzar una puerta | ¡Joder! ¡En la puerta! | Shit! In the doorway! |
| `sombra` | Ves una sombra asomarse, cruzar o mirarte | Mierda, creo que vi algo. | Shit, I think I saw something. |
| `ruido` | Suena algo (puerta, cajón, timbre...) | Carajo, ¿qué suena así? | What the hell is that noise? |

### Monstruo

| Evento (nombre del archivo) | Cuándo suena | Ejemplo ES | Ejemplo EN |
|---|---|---|---|
| `pasos_cerca` | Anda cerca y no lo ves | Shhh... escucho algo. | Shhh... I hear something. |
| `escondido` | Está cerca y tú agachado | No respires. No respires. | Don't breathe. Don't breathe. |
| `monstruo_visto` | Lo ves de verdad | Está ahí. No te muevas. | It's right there. Don't move. |
| `disfraz_visto` | Lo ves con la forma de un amigo | Espera... ese no es él. | Wait... that's not him. |
| `persecucion` | Te persigue a ti | ¡Viene a por mí! ¡Corre! | It's coming for me! Run! |
| `persiguen_amigo` | Persigue a otro cerca de ti | ¡Corre, que lo tienes detrás! | Run, it's right behind you! |
| `escape` | Dejó de perseguirte y sigues vivo | Vale... vale... lo he perdido. | Okay... okay... I lost it. |

### Capturas (online; "atrapado" también en solitario)

| Evento (nombre del archivo) | Cuándo suena | Ejemplo ES | Ejemplo EN |
|---|---|---|---|
| `atrapado` | Te atrapa | ¡No, no, no! ¡Suéltame! | No, no, no! Let go of me! |
| `pedir_ayuda` | Sigues atrapado (se repite) | ¡Estoy aquí! ¡Sacadme! | I'm over here! Get me out! |
| `poco_tiempo` | Te quedan menos de 30 segundos | ¡Se acaba el tiempo, por favor! | I'm running out of time, please! |
| `atrapan_amigo` | Atrapan a un compañero | ¡Lo ha cogido! ¡Hay que volver! | It got them! We have to go back! |
| `rescato` | Rescatas a alguien | Te tengo. Arriba. | I got you. Get up. |
| `rescatado` | Te rescatan | Gracias... creí que no venías. | Thanks... I thought you weren't coming. |
| `doy_mi_vida` | Das tu vida por otro | Vete tú. Yo me quedo. | You go. I'm staying. |
| `dieron_su_vida` | Alguien dio la suya por ti | No tenías que hacerlo... | You didn't have to do that... |
| `amigo_muere` | Se le acaba el tiempo a un compañero | No llegamos... no llegamos. | We didn't make it... we didn't make it. |
| `ultimo_vivo` | Solo quedas tú | Estoy solo. Joder, estoy solo. | I'm alone. God, I'm alone. |

### Grupo (online)

| Evento (nombre del archivo) | Cuándo suena | Ejemplo ES | Ejemplo EN |
|---|---|---|---|
| `me_dejaron_solo` | Llevas un rato lejos de todos | Chicos, por favor, no me dejen aquí solo. | Guys, please don't leave me here alone. |
| `falta_alguien` | Alguien del grupo se quedó atrás | Esperad, falta uno. | Wait, someone's missing. |
| `reencuentro` | Vuelves a encontrar al grupo | ¡Por fin! ¿Dónde estabais? | Finally! Where were you? |
| `amigo_quieto` | Un compañero lleva 30 s quieto a tu lado | No te hagas el muerto, mierda. | Don't play dead on me, damn it. |

### Ambiente

| Evento (nombre del archivo) | Cuándo suena | Ejemplo ES | Ejemplo EN |
|---|---|---|---|
| `yo_quieto` | Llevas 40 s sin moverte | Muévete... vamos, muévete. | Move... come on, move. |
| `a_oscuras` | 45 s con la linterna apagada | No veo absolutamente nada. | I can't see a damn thing. |
| `linterna_on` | Enciendes la linterna (a veces) | Así mejor. | That's better. |
| `linterna_off` | La apagas (a veces) | A oscuras no nos ve... creo. | It can't see us in the dark... I think. |
