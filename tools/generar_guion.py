# Escribe docs/voces/GUION_PARA_GRABAR.md, numerando a partir de los audios que ya hay.
import os, re, glob
os.chdir(os.path.join(os.path.dirname(__file__), ".."))
# (evento, cuándo suena, indicación, líneas)
BLOQUES = [
("1. Lo más urgente: gritos (máximo 2 segundos)", [
 ("grito", "Cualquier susto: en la cara, en una puerta o una sombra", "[screaming]", ["¡Ahhh!", "¡No, no!", "¡Dios mío!", "¡Hostia puta!", "¡Qué coño!", "¡Aaah, joder!", "¡Fuera!", "¡Mierda!", "¡Virgen santa!", "¡La madre!", "¡Quita, quita!", "¡Uff, coño!"]),
]),
("2. Reacciones rápidas (1 a 3 segundos)", [
 ("persecucion", "Empieza a perseguirte", "[shouting]", ["¡Me ha visto!", "¡Corre, corre!", "¡Viene, viene!", "¡No, atrás!", "¡Ahí viene!"]),
 ("atrapado", "Te atrapa (menos de 4 s)", "[screaming]", ["¡Suéltame!", "¡No, por favor!", "¡Ayuda! ¡Ahhh!", "¡Déjame!", "¡No puedo!"]),
 ("escape", "Lo has despistado", "[breathless]", ["Uff... por poco.", "Lo perdí.", "Sigo vivo.", "Joder... joder.", "Ya está..."]),
 ("ruido", "Suena algo", "[alert]", ["¿Qué fue eso?", "¿Hola?", "¿Quién anda?", "¿Oíste eso?", "Algo sonó."]),
 ("ruido_repetido", "Vuelve a sonar", "[uneasy]", ["Otra vez...", "¿Otra vez eso?", "Ya basta.", "No es casualidad.", "Me está llamando."]),
 ("pasos_cerca", "Anda cerca y no lo ves", "[whispering]", ["Shh... pasos.", "Escucho algo.", "Está cerca.", "Calla, calla.", "Viene alguien."]),
 ("escondido", "Está cerca y tú agachado", "[barely audible]", ["No respires.", "Quieto...", "Por favor, vete.", "Shhh...", "Que no mire."]),
 ("pasos_cesan", "Se aleja", "[whispering]", ["¿Se fue?", "Creo que... sí.", "Ya no suena.", "Espera un poco.", "Todavía no."]),
 ("monstruo_visto", "Lo ves", "[whispering, frightened]", ["Ahí está.", "No te muevas.", "Es eso...", "Dios, míralo.", "Otra cosa no es."]),
 ("me_mira", "Quieto, mirándote", "[whispering]", ["Me está mirando.", "¿Me ve?", "No parpadea.", "¿Qué miras?", "Ay, no..."]),
 ("puerta_abrir", "Abres una puerta (a veces)", "[whispering]", ["A ver...", "Despacio...", "Voy a entrar.", "¿Hay alguien?", "Que no chirríe."]),
 ("puerta_sola", "El monstruo abre una puerta cerca", "[startled]", ["¡La puerta!", "Se abrió sola.", "Yo no fui.", "¡Está entrando!", "¿Quién abrió?"]),
 ("puerta_miedo", "Ante una puerta, tras un susto en otra", "[nervous]", ["Otra puerta no...", "No quiero abrir.", "¿Y si está ahí?", "Venga... valor.", "Por favor, vacío."]),
]),
("3. Momentos tranquilos (pueden ser más largas)", [
 ("todas_notas", "Lees la última nota", "[quietly]", ["Ya están todas.", "Volvamos a la ouija.", "Ahora lo entiendo.", "Falta preguntar.", "El tablero... vamos."]),
 ("final", "Pregunta final", "[shaken]", ["Yo no hice nada.", "¿Inocente...? No.", "Debí escribirle.", "Lo siento.", "No me di cuenta."]),
 ("yo_quieto", "Llevas rato sin moverte", "[quietly]", ["Muévete, va.", "No te quedes aquí.", "Venga, un paso.", "¿Qué hago?", "Piensa, piensa."]),
 ("a_oscuras", "Rato sin linterna", "[nervous]", ["No veo nada.", "Necesito luz.", "Está muy oscuro.", "¿Dónde estoy?", "La linterna..."]),
 ("linterna_on", "Enciendes la linterna", "[relieved]", ["Así mejor.", "Luz, por fin.", "Vale, ya veo.", "No me falles.", "Mucho mejor."]),
 ("linterna_off", "La apagas", "[whispering]", ["A oscuras.", "Que no me vea.", "Apago un momento.", "Shh... sin luz.", "Ahorro batería."]),
]),
("4. Solo online", [
 ("persiguen_amigo", "Persigue a otro", "[shouting]", ["¡Detrás de ti!", "¡Corre!", "¡Que te pilla!", "¡Por aquí!", "¡No pares!"]),
 ("disfraz_visto", "Lo ves con la forma de un amigo", "[confused]", ["Ese no es.", "¿Eres tú?", "Di algo...", "No te acerques.", "Algo va mal."]),
 ("atrapan_amigo", "Atrapan a un compañero", "[shouting]", ["¡Lo tiene!", "¡Aguanta!", "¡Voy a por ti!", "¡No, no!", "¡Se lo lleva!"]),
 ("pedir_ayuda", "Sigues atrapado", "[desperate]", ["¡Aquí, aquí!", "¡Sacadme!", "¡Ayuda!", "¿Alguien?", "¡No me dejéis!"]),
 ("poco_tiempo", "Menos de 30 segundos", "[desperate]", ["¡No aguanto!", "¡Rápido!", "Se acaba...", "¡Ya, por favor!", "No llego..."]),
 ("rescato", "Rescatas a alguien", "[breathless]", ["Te tengo.", "Arriba, vamos.", "Ya estás.", "Levanta.", "Corre conmigo."]),
 ("rescatado", "Te rescatan", "[relieved]", ["Gracias, tío.", "Creí que no.", "Me salvaste.", "Te debo una.", "Vámonos ya."]),
 ("doy_mi_vida", "Das tu vida", "[quietly]", ["Vete tú.", "Yo me quedo.", "Sal de aquí.", "No mires atrás.", "Cuídate."]),
 ("dieron_su_vida", "Dieron la suya por ti", "[sad]", ["No... ¿por qué?", "No debiste.", "Lo siento.", "Por mí no.", "Te lo debo."]),
 ("amigo_muere", "Muere un compañero", "[sad]", ["No llegamos.", "Lo perdimos.", "Joder... no.", "Era mi amigo.", "Seguid, seguid."]),
 ("ultimo_vivo", "Solo quedas tú", "[shaken]", ["Estoy solo.", "¿Nadie más?", "Solo yo...", "No puede ser.", "Aguanta, aguanta."]),
 ("me_dejaron_solo", "Lejos del grupo", "[nervous]", ["¿Chicos?", "No me dejen.", "¿Dónde están?", "Esperadme.", "Contestad, va."]),
 ("falta_alguien", "Alguien se quedó atrás", "[worried]", ["Falta uno.", "¿Y el otro?", "Esperad.", "Volvamos.", "¿Dónde se metió?"]),
 ("reencuentro", "Vuelves con el grupo", "[relieved]", ["¡Por fin!", "Qué susto, tío.", "Ahí estáis.", "No os separéis.", "Menos mal."]),
 ("amigo_quieto", "Compañero quieto a tu lado", "[joking, nervous]", ["¿Estás vivo?", "Muévete, coño.", "No hagas eso.", "¿Hola? ¿Estás?", "Me das grima."]),
]),
]
def siguiente(ev):
    n = [int(m.group(1)) for f in glob.glob(f"voces/es/hombre/{ev}_*.mp3") if (m := re.fullmatch(rf"{ev}_(\d+)\.mp3", os.path.basename(f)))]
    return max(n, default=0) + 1
md = ["# Guion para grabar (voz masculina, español)", "",
 "Guarda cada audio con el nombre de la primera columna en `voces/es/hombre/`. Lo que va entre corchetes es la indicación para ElevenLabs, no se dice.", "",
 "Los sustos solo usan audios de 3 segundos o menos. Son propuestas: cambia las palabras como quieras."]
total = 0
for titulo, eventos in BLOQUES:
    md += ["", f"## {titulo}"]
    for ev, cuando, tag, lineas in eventos:
        i = siguiente(ev)
        md += ["", f"### {cuando}", "", "| Archivo | Texto |", "|---|---|"]
        md += [f"| `{ev}_{i+k}.mp3` | {tag} {t} |" for k, t in enumerate(lineas)]
        total += len(lineas)
open("docs/voces/GUION_PARA_GRABAR.md", "w").write("\n".join(md) + "\n")
print(total, "líneas")
