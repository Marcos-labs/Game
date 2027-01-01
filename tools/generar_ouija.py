# Dibuja assets/textures/ouija.jpg (diseño propio del clásico tablero). Uso: python3 tools/generar_ouija.py
import math, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np

random.seed(7); rng = np.random.default_rng(7)
W, H = 1184, 840
HUESO = (226, 205, 166)
FUENTE = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"

# madera: vetas horizontales, manchas y bordes quemados
vetas = np.repeat(rng.normal(0, 1, (H // 2, 1)), W, 1).repeat(2, 0)
ondas = Image.fromarray(((rng.normal(0, 1, (H // 16, W // 220))).clip(-2, 2) * 60 + 128).astype("uint8")).resize((W, H), Image.BICUBIC)
grano = rng.normal(0, 1, (H, W))
y, x = np.mgrid[0:H, 0:W]
vin = 1.0 - 0.55 * (((x - W / 2) / (W / 2)) ** 4 + ((y - H / 2) / (H / 2)) ** 4).clip(0, 1)
luz = (1.0 + 0.10 * vetas + 0.30 * (np.array(ondas) / 128.0 - 1) + 0.07 * grano) * vin
img = Image.fromarray((np.array([78, 50, 30]) * luz[..., None]).clip(0, 255).astype("uint8"))

tinta = Image.new("L", (W, H), 0)
d = ImageDraw.Draw(tinta)
f = lambda n: ImageFont.truetype(FUENTE, n)
texto = lambda p, s, n: d.text(p, s, 255, f(n), anchor="mm")

d.rectangle([22, 22, W - 23, H - 23], outline=200, width=8)
d.rectangle([40, 40, W - 41, H - 41], outline=120, width=2)
texto((W / 2, 108), "ESPÍRITU", 58)
texto((300, 165), "SÍ", 50); texto((W - 300, 165), "NO", 50)
# puntero dibujado bajo el título
d.polygon([(592, 150), (628, 192), (622, 222), (592, 238), (562, 222), (556, 192)], fill=255)
d.ellipse([578, 182, 606, 210], fill=0); d.ellipse([586, 190, 598, 202], fill=255)

def arco(letras, cy, radio, abre):
    for i, c in enumerate(letras):
        a = math.radians(-abre + 2 * abre * i / (len(letras) - 1))
        g = Image.new("L", (110, 110), 0)
        ImageDraw.Draw(g).text((55, 55), c, 255, f(70), anchor="mm")
        g = g.rotate(-math.degrees(a), resample=Image.BICUBIC)
        p = (int(W / 2 + radio * math.sin(a)) - 55, int(cy - radio * math.cos(a)) - 55)
        tinta.paste(255, p, g)
arco("ABCDEFGHIJKLM", 1080, 780, 36)
arco("NÑOPQRSTUVWXYZ", 1080, 672, 40)

# cementerio
d.polygon([(390, 585), (470, 566), (592, 556), (716, 566), (796, 585)], fill=255)
for cx, alto, cruz in [(470, 40, True), (530, 52, False), (592, 78, True), (655, 48, False), (714, 38, True)]:
    base = 566
    if cruz:
        d.rectangle([cx - 5, base - alto, cx + 5, base], fill=255); d.rectangle([cx - 18, base - alto + 14, cx + 18, base - alto + 23], fill=255)
    else:
        d.rounded_rectangle([cx - 18, base - alto, cx + 18, base + 4], 16, fill=255)
for x0 in list(range(360, 440, 14)) + list(range(750, 830, 14)):
    d.line([(x0, 590), (x0 + 3, 542)], fill=220, width=4)
for x0, x1 in [(354, 442), (744, 830)]:
    d.line([(x0, 556), (x1, 556)], fill=220, width=4)

texto((W / 2, 655), "1234567890", 66)
texto((W / 2, 748), "ADIÓS", 62)

# telarañas en las esquinas
for ex, ey, sx, sy in [(44, 44, 1, 1), (W - 44, 44, -1, 1), (44, H - 44, 1, -1), (W - 44, H - 44, -1, -1)]:
    rayos = [math.radians(a + random.uniform(-4, 4)) for a in (2, 20, 40, 62, 88)]
    punta = lambda a, r: (ex + sx * r * math.cos(a), ey + sy * r * math.sin(a))
    for a in rayos:
        d.line([(ex, ey), punta(a, random.uniform(190, 250))], fill=150, width=2)
    for r in range(34, 200, 27):
        for a, b in zip(rayos, rayos[1:]):
            m = punta((a + b) / 2, r * 0.86)
            d.line([punta(a, r), m, punta(b, r)], fill=125, width=2)

# pintura gastada
desgaste = Image.fromarray((rng.random((H // 3, W // 3)) * 255).astype("uint8")).resize((W, H), Image.BICUBIC)
alfa = np.array(tinta, float) * np.where(np.array(desgaste) < 55, 0.45, 0.96)
alfa = Image.fromarray(alfa.astype("uint8")).filter(ImageFilter.GaussianBlur(0.6))
sombra = alfa.filter(ImageFilter.GaussianBlur(4))
img.paste((12, 7, 3), (3, 4), sombra)
img.paste(HUESO, (0, 0), alfa)
img.save("assets/textures/ouija.jpg", quality=92)
