#!/usr/bin/env python3
"""Baja las tomas de Fish Audio de tools/voces_fish.json y las corta en un mp3 por frase.

Cada frase trae su inicio y fin aproximados; el corte fino se hace en el punto más
callado entre una frase y la siguiente, y después se quita el silencio y se iguala el
volumen. Los archivos que ya existen no se tocan. Necesita ffmpeg y curl.

Uso: tools/bajar_voces.py [carpeta]   Si se da una carpeta con las tomas ya descargadas
(con el id de la toma en el nombre), se usan esas y no se baja nada de ellas.
"""
import array, json, math, pathlib, subprocess, sys, tempfile

RAIZ = pathlib.Path(__file__).resolve().parent.parent
HZ = 44100
PASO = HZ // 100  # ventanas de 10 ms


def leer(ruta):
    crudo = subprocess.run(["ffmpeg", "-v", "error", "-i", str(ruta), "-f", "s16le", "-ac", "1",
                            "-ar", str(HZ), "-"], check=True, capture_output=True).stdout
    return array.array("h", crudo)


def corte(muestras, desde, hasta):
    """Muestra central del tramo más callado entre dos instantes (segundos)."""
    a = max(0, int(desde * HZ))
    b = min(len(muestras), int(hasta * HZ))
    energia = [sum(x * x for x in muestras[i:i + PASO]) for i in range(a, b, PASO)]
    if not energia:
        return a
    suave = [sum(energia[max(0, i - 2):i + 3]) / len(energia[max(0, i - 2):i + 3]) for i in range(len(energia))]
    minimo = min(suave)
    callados = [i for i, e in enumerate(suave) if e <= minimo * 1.5 + 1]
    return a + callados[len(callados) // 2] * PASO


def cortar(muestras, frases):
    limites = [0]
    for (_, _, fin), (_, ini, _) in zip(frases, frases[1:]):
        limites.append(corte(muestras, fin - 0.12, ini + 0.15))
    limites.append(len(muestras))
    for (salida, _, _), a, b in zip(frases, limites, limites[1:]):
        yield salida, muestras[a:b]


def guardar(trozo, destino):
    destino.parent.mkdir(parents=True, exist_ok=True)
    quitar = "silenceremove=start_periods=1:start_threshold=-42dB:start_silence=0.04"
    filtro = f"{quitar},areverse,{quitar},areverse,loudnorm=I=-16:TP=-1.5:LRA=11"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ac", "1", "-ar", str(HZ), "-i", "-",
                    "-af", filtro, "-ar", str(HZ), "-b:a", "96k", str(destino)],
                   input=trozo.tobytes(), check=True)


def main():
    tomas = json.loads((RAIZ / "tools/voces_fish.json").read_text(encoding="utf-8"))
    fallos = 0
    carpeta = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else None
    with tempfile.TemporaryDirectory() as tmp:
        for n, toma in enumerate(tomas):
            if all((RAIZ / f[0]).exists() for f in toma["frases"]):
                continue
            origen = pathlib.Path(tmp) / f"{n}.mp3"
            try:
                ident = toma["url"].rsplit("/", 1)[-1]
                locales = sorted(carpeta.glob(f"*{ident}")) if carpeta else []
                if locales:
                    origen = locales[0]
                else:
                    subprocess.run(["curl", "-sSfL", "--retry", "3", "-o", str(origen), toma["url"]], check=True)
                for salida, trozo in cortar(leer(origen), toma["frases"]):
                    if not (RAIZ / salida).exists():
                        guardar(trozo, RAIZ / salida)
            except subprocess.CalledProcessError as e:
                fallos += 1
                print(f"No se pudo con {toma['url']}: {e}", file=sys.stderr)
    # La reserva no la usa el juego: Godot no la importa ni la empaqueta.
    reserva = RAIZ / "voces/es/reserva"
    if reserva.is_dir():
        (reserva / ".gdignore").touch()
    return 1 if fallos else 0


if __name__ == "__main__":
    sys.exit(main())
