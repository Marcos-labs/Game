# DAEMON móvil + cooperativo «La última impresión»

## 1. Servidor (en tu VPS, obligatorio para el multijugador)

Instalación automática (Debian/Ubuntu): `./server/instalar.sh`. A mano:

```sh
git clone -b movil-multijugador https://github.com/Marcos-labs/Game.git
cd Game/server
python3 -m venv .venv && . .venv/bin/activate
pip install -r requirements.txt
python relay.py                      # puerto 8765
```

En otra terminal (o como servicio):

```sh
ngrok http --url=pointy-earthen-museum.ngrok-free.dev 8765
```

Comprobación: https://pointy-earthen-museum.ngrok-free.dev/health debe responder `{"ok": true, ...}`
(en el navegador, ngrok muestra antes una página de aviso: pulsa "Visit Site").

El juego ya trae esa dirección puesta. Se puede cambiar en la sala.

### Límite de ngrok gratuito: 1 GB de salida al mes
- Jugar gasta poco (estimado a partir de las pruebas: unos 50 MB/hora con 4 jugadores).
- La versión de navegador pesa unos 72 MB por descarga (comprimida por el relay): **no la repartas por ngrok gratuito**.
  Si la quieres, usa un dominio propio en el VPS (p. ej. con Caddy) o súbela a itch.io
  y escribe allí la dirección del servidor en la sala.
- Para servirla desde el relay: `python relay.py --web ../build/web`

## 2. Cómo se juega (2 a 4)

Multiplayer (co-op) → uno crea la sala, los demás entran con el código de 4 letras.

1. Encontrad 3 fusibles (esquinas del mapa) y llevadlos al panel del HALL.
2. Bajad las dos palancas (ALMACÉN y LABORATORIO) con menos de 6 s de diferencia: hay que separarse.
3. Apagad la IMPRESORA MADRE (mantener pulsado; hace ruido y atrae al Centinela).
4. Huid por la SALIDA.

El Centinela te lleva a una jaula. Forcejea mientras te arrastra; si te encierran, grita.
Un compañero puede liberarte antes de 55 s; si no, mueres y quedas de fantasma.
Cada cierto tiempo bajan persianas que separan al grupo.

| Objeto | Para qué |
|---|---|
| Linterna | Mantén el haz sobre él para cegarlo (gasta batería) |
| Bate | Lo aturde de cerca |
| Clavadora | Lo aturde de lejos, 5 clavos |
| Pollo de goma | Se lanza; lo distrae |
| Plátano | Se deja en el suelo; si lo pisa, resbala |

Las taquillas sirven para esconderse, salvo que te haya visto entrar.

## 3. Controles

| Acción | Móvil | PC |
|---|---|---|
| Moverse / mirar | palanca izquierda / arrastrar derecha | WASD / ratón |
| Coger, activar, forcejear | MANO | E |
| Usar objeto | USAR | clic izquierdo |
| Linterna | LUZ | F o clic derecho |
| Correr | CORRER (o palanca a fondo) | Shift |
| Soltar | SOLTAR | Q |
| Gritar | GRITAR | G |

## Rendimiento

Menú → `Graphics: Auto / Low / High`. Auto usa Low en móvil y navegador: sin sombras,
desenfoque CRT con menos muestras, máximo 60 fps y 3D al 80 %.

## 4. Compilar

Godot 4.7. `export_presets.cfg` trae Android, Web y Windows (salida en `build/`).

## 5. Pruebas

`tests/run_match.sh 4` juega una partida completa con 4 bots contra un servidor local.
Para probar los controles táctiles en PC: `godot -- --touch`.

## 6. Descargar el APK

GitHub lo compila solo: repo → Actions → "APK Android" → última ejecución → Artifacts → `DAEMON-apk`
(hay que haber iniciado sesión en GitHub; baja un zip con el APK dentro).

Va firmado con una clave de pruebas nueva en cada compilación: para instalar una versión
nueva hay que desinstalar antes la anterior. Para publicar en Google Play hace falta
una clave propia y guardarla como secreto del repositorio.

## Novedades
- **La IA** solo sabe lo que ve u oye, reparte su atención entre jugadores y usa una jaula distinta cada vez.
- **Te imprimen de nuevo:** si nadie te rescata eres fantasma 12 s y después una **copia**: puedes entregar a tus amigos (USAR / clic) o gritar «buuu» para atraer a los monstruos.
- **Más copias con IA** salen de la impresora al avanzar y con cada amigo perdido (máximo 3 monstruos).
- **Patio** exterior con la salida, y **5 hojas del diario de Jake** repartidas: cada una acelera el apagado de la impresora.

## Créditos de recursos
- Personas y animaciones: Microsoft Rocketbox, licencia MIT (`assets/humans/LICENSE.md`).
- Muebles y farolas: Khronos glTF Sample Assets (CC0 / CC-BY 4.0, ver `assets/furniture/*.LICENSE.md`).
- Texturas: ambientCG, CC0. Sonidos: ver `audio/lib/CREDITOS.md`.

Controles nuevos: **C** agacharse (menos ruido, te ven a la mitad de distancia), **R** cambiar de bolsillo.

## Publicar una versión (APK y Windows)
GitHub → Actions → **Release PC y Android** → *Run workflow* → rama `main`. La versión se numera sola.
La release solo incluye lo que ya está en la rama elegida en ese momento.

## Actualizar el VPS
    cd <carpeta del repo> && git checkout main && git pull && bash server/instalar.sh
