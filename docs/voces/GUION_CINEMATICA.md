# Guion de la cinemática (modo online)

Hay una conversación para cada número de jugadores. La voz va por personaje: `voces/es/<personaje>/cine_c01.mp3`
… `cine_c17.mp3`, y cada frase del guion sabe qué audio le toca (`AUDIOS` en `script/guion_cinematica.gd`).
Los seis personajes tienen voz de Fish Audio (Mateo: Julián, Bruno: Pablo, Dante: Rodrigo, Lucía: Isabela,
Alma: Carmen, Nora: Fernanda). Los nombres de jugador no se dicen. Las frases sin audio (casi todo el guion de
1 jugador y las propias de 2 y 3) salen solo como subtítulo. Para cambiar una voz, reemplaza el mp3.

P1 es el anfitrión (el miedoso), P2 conduce, P3 y P4 van atrás.

## 1 jugador

| N.º | Quién | Ánimo | Frase |
|---|---|---|---|
| `1_01` | P1 | miedo | ¿Qué coño hago yendo solo a una casa abandonada...? |
| `1_02` | P1 | normal | "Va a ser divertido", dijeron. "Allá nos vemos", dijeron. |
| `1_03` | P1 | normal | Y ni uno contesta el teléfono. Qué amigos tan berracos. |
| `1_04` | todos | silencio | (El teléfono vibra: «No te vayas a arrugar, maricón/marica») |
| `1_05` | P1 | burla | Arrugarme yo. Claro que no. |
| `1_06` | P1 | miedo | ...Un poquito sí. |
| `1_07` | P1 | normal | Dicen que los últimos que entraron dejaron allá una ouija. |
| `1_08` | P1 | miedo | Y el carro parqueado afuera. Con las puertas abiertas. |
| `1_09` | P1 | normal | Miro, tomo un par de fotos y me devuelvo. Diez minutos. |
| `1_10` | P1 | normal | Allá está... al final del camino. |
| `1_11` | P1 | miedo | ...¿Algo se movió en la ventana de arriba? |
| `1_12` | P1 | miedo | No. No vi nada. No vi absolutamente nada. |

## 2 jugadores

| N.º | Quién | Ánimo | Frase |
|---|---|---|---|
| `2_01` | P1 | miedo | ¿Qué coño vamos a hacer en una casa abandonada? |
| `2_02` | P2 | burla | Vamos, va a ser divertido. Vamos, maricón/marica, no te vas a arrugar ahora. |
| `2_03` | todos | risa | (Se ríen) |
| `2_04` | P1 | normal | No me arrugo. Pregunto, que es distinto. |
| `2_05` | P2 | burla | Preguntaste tres veces desde que salimos. |
| `2_06` | P1 | normal | Porque ninguna me has contestado, marica. |
| `2_07` | P2 | normal | Dicen que allá hay una ouija. La dejaron los últimos que entraron. |
| `2_08` | P1 | miedo | ¿Cómo que los últimos? ¿Y ellos dónde están? |
| `2_09` | todos | silencio | (Silencio incómodo) |
| `2_10` | P2 | normal | ...En su casa, supongo. |
| `2_11` | P1 | miedo | ¿Supones? |
| `2_12` | P2 | normal | Nadie sabe. Encontraron el carro parqueado afuera. Con las puertas abiertas. |
| `2_13` | P1 | miedo | Bueno, ya. Para el carro, que me bajo aquí. |
| `2_14` | P2 | burla | ¿Aquí? ¿En mitad del monte? Dale, bájate, a ver quién te recoge. |
| `2_15` | todos | risa | (Se ríen) |
| `2_16` | P2 | normal | Relájate. Un par de fotos, jugamos un rato y nos vamos. |
| `2_17` | P1 | normal | Si algo se mueve, tú vas primero. |
| `2_18` | P2 | normal | Mira... allá está. Al final del camino. |
| `2_19` | P1 | miedo | ...¿Viste eso? En la ventana de arriba. |
| `2_20` | P2 | normal | Ahí no vive nadie desde hace años, {1}. |

## 3 jugadores

| N.º | Quién | Ánimo | Frase |
|---|---|---|---|
| `3_01` | P1 | miedo | ¿Qué coño vamos a hacer en una casa abandonada? |
| `3_02` | P2 | burla | Vamos, va a ser divertido. Vamos, maricón/marica, no te vas a arrugar ahora. |
| `3_03` | todos | risa | (Todos se ríen) |
| `3_04` | P3 | burla | Sí, marica, no hagas el tonto de dejarnos solos. |
| `3_05` | P1 | normal | Yo puse la plata de la gasolina pensando que íbamos a comer, no a invocar muertos. |
| `3_06` | P2 | burla | Primero invocamos y después comemos. Es el orden correcto. |
| `3_07` | P3 | normal | ¿Y alguien trajo la ouija? |
| `3_08` | P2 | normal | No hace falta. Allá hay una. La dejaron los últimos que entraron. |
| `3_09` | P1 | miedo | ¿Cómo que los últimos? ¿Y ellos dónde están? |
| `3_10` | todos | silencio | (Silencio incómodo) |
| `3_11` | P2 | normal | ...En su casa, supongo. |
| `3_12` | P3 | miedo | No, {2}. Nadie sabe. Encontraron el carro afuera, con las puertas abiertas. |
| `3_13` | P1 | miedo | Bueno, ya. Paren el carro, que me bajo aquí. |
| `3_14` | P3 | burla | ¿Aquí? ¿En mitad del monte? Dale, bájate, a ver quién te recoge. |
| `3_15` | todos | risa | (Todos se ríen) |
| `3_16` | P2 | normal | Relájate. Un par de fotos, jugamos un rato y nos vamos. |
| `3_17` | P3 | burla | Y si algo se mueve, {1} va primero. |
| `3_18` | P1 | normal | Ni lo sueñen. |
| `3_19` | P3 | normal | Miren... allá está. Al final del camino. |
| `3_20` | P1 | miedo | ...¿Vieron eso? En la ventana de arriba. |
| `3_21` | P2 | normal | Ahí no vive nadie desde hace años, {1}. |

## 4 jugadores

| N.º | Quién | Ánimo | Frase |
|---|---|---|---|
| `4_01` | P1 | miedo | ¿Qué coño vamos a hacer en una casa abandonada? |
| `4_02` | P2 | burla | Vamos, va a ser divertido. Vamos, maricón/marica, no te vas a arrugar ahora. |
| `4_03` | todos | risa | (Todos se ríen) |
| `4_04` | P3 | burla | Sí, marica, no hagas el tonto de dejarnos solos. |
| `4_05` | P4 | burla | Además ya pusiste la plata de la gasolina. De aquí no se devuelve nadie. |
| `4_06` | P1 | normal | Yo puse la plata pensando que íbamos a comer, no a invocar muertos. |
| `4_07` | P2 | burla | Primero invocamos y después comemos. Es el orden correcto. |
| `4_08` | P3 | normal | ¿Y alguien trajo la ouija? |
| `4_09` | P4 | normal | No hace falta. Allá hay una. La dejaron los últimos que entraron. |
| `4_10` | P1 | miedo | ¿Cómo que los últimos? ¿Y ellos dónde están? |
| `4_11` | todos | silencio | (Silencio incómodo) |
| `4_12` | P2 | normal | ...En su casa, supongo. |
| `4_13` | P4 | miedo | No, {2}. Nadie sabe. Encontraron el carro afuera, con las puertas abiertas. |
| `4_14` | P1 | miedo | Bueno, ya. Paren el carro, que me bajo aquí. |
| `4_15` | P3 | burla | ¿Aquí? ¿En mitad del monte? Dale, bájate, a ver quién te recoge. |
| `4_16` | todos | risa | (Todos se ríen) |
| `4_17` | P2 | normal | Relájate. Un par de fotos, jugamos un rato y nos vamos. |
| `4_18` | P4 | burla | Y si algo se mueve, {1} va primero. |
| `4_19` | P1 | normal | Ni lo sueñen. |
| `4_20` | P3 | normal | Miren... allá está. Al final del camino. |
| `4_21` | P1 | miedo | ...¿Vieron eso? En la ventana de arriba. |
| `4_22` | P4 | normal | Ahí no vive nadie desde hace años, {1}. |
