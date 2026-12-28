#!/usr/bin/env python3
"""Monta los cambios de la casa ampliada. Necesita git, ffmpeg y Pillow. Se ejecuta una vez desde la raiz."""
import os, random, shutil, subprocess, glob, re
from PIL import Image, ImageEnhance, ImageDraw, ImageOps

def run(*a):
    subprocess.run(a, check=True)

def read(f):
    return open(f, encoding='utf-8').read()

def write(f, s):
    os.makedirs(os.path.dirname(f) or '.', exist_ok=True)
    open(f, 'w', encoding='utf-8', newline='\n').write(s)

def sub(f, a, b):
    s = read(f)
    assert a in s, (f, a)
    write(f, s.replace(a, b, 1))

if os.path.exists('coop/ambience.gd'):
    raise SystemExit('Ya estaba montado')
run('git', 'clone', '-q', '--depth', '1', 'https://github.com/itz019/tls-textures.git', '_tx')
run('git', 'clone', '-q', '--depth', '1', 'https://github.com/jacobnoobmaster/redwood-hollow.git', '_rw')
os.makedirs('assets/tex', exist_ok=True)
os.makedirs('audio/lib', exist_ok=True)
for n in ['wall_plaster_dirty', 'wall_brick', 'hospital_small_tiles', 'sidewalk_concrete', 'metal_rusty_paint', 'street_asphalt_wet']:
    for k, s in [('Color', 1024), ('NormalGL', 768)]:
        src = glob.glob('_tx/%s_%s.*' % (n, k))[0]
        run('ffmpeg', '-loglevel', 'error', '-y', '-i', src, '-vf', 'scale=%d:%d' % (s, s), '-q:v', '3', 'assets/tex/%s_%s.jpg' % (n, k))

# tablones de madera derivados de la textura de yeso
random.seed(7)
g = ImageOps.grayscale(Image.open('assets/tex/wall_plaster_dirty_Color.jpg')).resize((1024, 1024))
g = ImageEnhance.Contrast(g).enhance(1.5)
grain = g.resize((64, 1024)).resize((1024, 1024))
out = Image.new('RGB', (1024, 1024))
nm = Image.new('RGB', (768, 768), (128, 128, 255))
for i in range(8):
    y = -random.randint(0, 400)
    while y < 1024:
        h = random.randint(300, 600)
        k = random.uniform(.75, 1.15)
        crop = Image.blend(grain, g, .35).crop((i*128, 0, i*128+128, 1024)).resize((128, h))
        c = ImageOps.colorize(crop, (30, 16, 8), (150, 98, 58))
        c = ImageEnhance.Brightness(c).enhance(k)
        out.paste(c, (i*128, y))
        ImageDraw.Draw(out).line((i*128, y, i*128+128, y), fill=(14, 8, 4), width=4)
        y += h
    ImageDraw.Draw(out).line((i*128, 0, i*128, 1024), fill=(14, 8, 4), width=4)
    d = ImageDraw.Draw(nm)
    d.line((i*96, 0, i*96, 768), fill=(60, 128, 230), width=2)
    d.line((i*96+3, 0, i*96+3, 768), fill=(196, 128, 230), width=2)
out.save('assets/tex/wood_Color.jpg', quality=88)
nm.save('assets/tex/wood_NormalGL.jpg', quality=90)

for f in glob.glob('assets/tex/*.jpg'):
    write(f + '.import', '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=1\ncompress/lossy_quality=0.85\nmipmaps/generate=true\ndetect_3d/compress_to=0\n')
for n in ['ambience/forest-wind.ogg', 'ambience/tree-creak.ogg', 'ambience/cave-drips.mp3', 'sfx/door-open.ogg', 'sfx/step-wood-1.ogg', 'sfx/step-wood-2.ogg', 'sfx/step-wood-3.ogg', 'sfx/voice-weird1.ogg', 'sfx/critter-1.ogg', 'sfx/critter-2.ogg']:
    shutil.copy('_rw/assets/audio/' + n, 'audio/lib/')
shutil.rmtree('_tx', ignore_errors=True)
shutil.rmtree('_rw', ignore_errors=True)

write('assets/tex/CREDITOS.md', 'Texturas: ambientCG (https://ambientcg.com), CC0 1.0. wood_* es un derivado propio.\n')
write('audio/lib/CREDITOS.md', '''Tomados de https://github.com/jacobnoobmaster/redwood-hollow (créditos originales, OpenGameArt):
- forest-wind: "wind-01", CC-BY 3.0
- step-wood-1..3: "Footsteps on Different Surfaces", congusbongus y colaboradores, CC-BY 3.0
- tree-creak, cave-drips: CC0
- door-open: "RPG Audio", Kenney, CC0
- voice-weird1, critter-1, critter-2: "80 CC0 Creature SFX", rubberduck, CC0
''')

write('coop/shaders/surface_tex.gdshader', '''shader_type spatial;
uniform sampler2D albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec3 tint : source_color = vec3(1.0);
uniform float tile = 2.5;
uniform float rough = 0.85;
uniform float wet = 0.0;
uniform sampler2D wain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wain_height = 0.0;
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
\twpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
\twnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
\tvec3 a = abs(wnrm);
\tvec2 uv = a.y > 0.5 ? wpos.xz : (a.x > 0.5 ? wpos.zy : wpos.xy);
\tvec3 t = a.y > 0.5 ? vec3(1, 0, 0) : (a.x > 0.5 ? vec3(0, 0, 1) : vec3(1, 0, 0));
\tvec3 b = a.y > 0.5 ? vec3(0, 0, 1) : vec3(0, 1, 0);
\tvec2 st = vec2(uv.x, a.y > 0.5 ? uv.y : -uv.y) / tile;
\tfloat big = texture(noise, uv * 0.09).r;
\tvec3 col = texture(albedo, st).rgb * tint * mix(1.05, 0.78, smoothstep(0.45, 0.75, big));
\tfloat damp = a.y > 0.5 ? 0.0 : smoothstep(0.9, 0.0, wpos.y + (big - 0.5) * 1.2);
\tcol *= 1.0 - damp * 0.55;
\tif (a.y <= 0.5 && wpos.y < wain_height) {
\t\tcol = texture(wain, st.yx).rgb * 0.55;
\t\tif (wain_height - wpos.y < 0.07) col *= 0.45;
\t}
\tfloat puddle = smoothstep(0.52, 0.62, texture(noise, uv * 0.07 + 0.37).r) * wet * step(0.5, a.y);
\tvec3 n = texture(normal_tex, st).rgb * 2.0 - 1.0;
\tfloat flip = a.y > 0.5 ? -1.0 : 1.0;
\tvec3 wn = normalize(wnrm * max(n.z, 0.2) + (t * n.x + b * n.y * flip) * (1.0 - puddle));
\tNORMAL = normalize(mat3(VIEW_MATRIX) * wn);
\tALBEDO = col * (1.0 - puddle * 0.5);
\tROUGHNESS = mix(rough, 0.07, puddle);
\tSPECULAR = 0.3 + puddle * 0.5;
}
''')

write('coop/ambience.gd', '''class_name CoopAmbience
extends Node
## Terror ambiental (solo local): viento, crujidos, puertas, voces a tu espalda y apagones.

const EVENTS := ["tree-creak.ogg", "door-open.ogg", "cave-drips.mp3", "voice-weird1.ogg", "critter-1.ogg", "critter-2.ogg"]

var game: Node
var wind: AudioStreamPlayer
var voice := AudioStreamPlayer3D.new()
var streams: Array = []
var next := 14.0
var clock := 0.0

func _ready() -> void:
\tfor f in EVENTS:
\t\tstreams.append(load("res://audio/lib/" + f))
\twind = AudioStreamPlayer.new()
\tvar w: AudioStreamOggVorbis = load("res://audio/lib/forest-wind.ogg")
\tw.loop = true
\twind.stream = w
\twind.volume_db = -22.0
\tadd_child(wind)
\twind.play()
\tvoice.unit_size = 5.0
\tadd_child(voice)

func _process(delta: float) -> void:
\tif not is_instance_valid(game.me):
\t\treturn
\tclock += delta
\tvar here: Vector3 = game.me.position
\tvar outside := here.z > 28 * CoopLevel.CELL
\twind.volume_db = lerpf(wind.volume_db, -8.0 if outside else -24.0, delta)
\t# las lámparas parpadean, cada una a su ritmo
\tvar lamps: Array = game.level.lamps
\tfor i in lamps.size():
\t\tvar bad := sin(clock * 1.7 + i * 2.3) > 0.93 and sin(clock * 31.0 + i) > 0.0
\t\tlamps[i].visible = not bad
\tnext -= delta
\tif next > 0.0:
\t\treturn
\tnext = randf_range(9.0, 24.0)
\tvar i := randi() % streams.size()
\tvar behind: Vector3 = game.me.global_transform.basis.z * randf_range(3.0, 8.0)
\tvoice.global_position = here + behind + Vector3(randf_range(-2, 2), 1.4, 0)
\tvoice.stream = streams[i]
\tvoice.pitch_scale = randf_range(0.6, 0.9)
\tvoice.play()
\tif i >= 3 and lamps.size() > 0:
\t\t# apagón cercano cuando algo susurra
\t\tfor l in lamps:
\t\t\tif l.position.distance_to(here) < 14.0:
\t\t\t\tvar tw: Tween = l.create_tween()
\t\t\t\tvar e: float = l.light_energy
\t\t\t\ttw.tween_property(l, "light_energy", 0.0, 0.05)
\t\t\t\ttw.tween_interval(randf_range(0.8, 2.0))
\t\t\t\ttw.tween_property(l, "light_energy", e, 0.4)
''')

L = 'coop/level.gd'
sub(L, 'const W := 34\nconst H := 42', 'const W := 48\nconst H := 58')
sub(L, '"patio": Rect2i(1, 29, 32, 12),', '''"patio": Rect2i(1, 29, 32, 12),
\t"dormitorio": Rect2i(36, 1, 9, 6),
\t"cocina": Rect2i(36, 10, 10, 8),
\t"ninos": Rect2i(37, 20, 8, 7),
\t"bosque": Rect2i(1, 43, 46, 14),''')
sub(L, 'Rect2i(29, 27, 2, 2),\n]', '''Rect2i(29, 27, 2, 2),
\t# ala este y salida al bosque
\tRect2i(33, 3, 3, 2), Rect2i(33, 14, 3, 2), Rect2i(40, 7, 2, 3), Rect2i(40, 18, 2, 2),
\tRect2i(33, 24, 4, 2), Rect2i(5, 41, 2, 2), Rect2i(22, 41, 2, 2), Rect2i(30, 41, 2, 2),
\t# recovecos: la casa deja de ser una cuadrícula
\tRect2i(9, 11, 2, 3), Rect2i(23, 17, 2, 3), Rect2i(12, 19, 3, 2), Rect2i(9, 2, 2, 1),
\tRect2i(33, 11, 2, 2), Rect2i(45, 12, 2, 4), Rect2i(35, 21, 2, 2), Rect2i(45, 3, 2, 2),
\tRect2i(33, 30, 4, 6), Rect2i(37, 32, 6, 3),
]
# Tabiques y setos: [rect] de celdas macizas dentro de las estancias.
const WALLS := [
\tRect2i(20, 16, 3, 1), Rect2i(12, 16, 2, 1), Rect2i(38, 13, 1, 3), Rect2i(42, 10, 1, 3),
\tRect2i(39, 4, 1, 3), Rect2i(41, 23, 4, 1), Rect2i(24, 29, 1, 3), Rect2i(9, 34, 4, 1),
\t# invernadero en ruinas
\tRect2i(34, 45, 9, 1), Rect2i(34, 46, 1, 6), Rect2i(42, 46, 1, 6), Rect2i(34, 52, 3, 1), Rect2i(39, 52, 4, 1),
\t# laberinto de setos
\tRect2i(5, 46, 1, 7), Rect2i(6, 46, 5, 1), Rect2i(9, 49, 1, 6), Rect2i(10, 49, 4, 1), Rect2i(13, 45, 1, 3),
\tRect2i(22, 47, 6, 1), Rect2i(27, 48, 1, 5), Rect2i(20, 52, 4, 1),
]''')
sub(L, '[Vector2i(17, 33), "keg_decorated", 0.7, 0.0],\n', '''[Vector2i(17, 33), "keg_decorated", 0.7, 0.0],
\t# muebles
\t[Vector2i(37, 2), "cabinet_medium_decorated", 1.0, 0.0], [Vector2i(43, 2), "couch", 0.8, 0.0],
\t[Vector2i(40, 13), "table_medium_long", 0.9, 0.0], [Vector2i(41, 13), "chair_A", 1.0, -1.6],
\t[Vector2i(44, 11), "shelf_B_large_decorated", 1.0, 0.0], [Vector2i(38, 22), "coffin", 0.7, 1.2],
\t[Vector2i(43, 25), "lamp_standing", 1.0, 0.0], [Vector2i(17, 15), "table_long", 0.6, 1.57],
\t# bosque y cementerio
\t[Vector2i(3, 55), "tree_dead_large", 1.4, 0.0], [Vector2i(8, 44), "tree_dead_medium", 1.3, 1.0],
\t[Vector2i(16, 46), "tree_pine_orange_large", 1.0, 2.0], [Vector2i(19, 49), "tree_dead_large", 1.2, 3.0],
\t[Vector2i(31, 46), "tree_pine_orange_large", 0.9, 0.5], [Vector2i(32, 54), "tree_dead_medium", 1.2, 4.0],
\t[Vector2i(45, 55), "tree_dead_large", 1.3, 5.0], [Vector2i(45, 46), "tree_pine_orange_large", 1.1, 1.0],
\t[Vector2i(14, 54), "gravestone", 0.9, 0.2], [Vector2i(16, 54), "gravestone", 0.9, -0.3],
\t[Vector2i(18, 53), "gravestone", 0.9, 0.5], [Vector2i(15, 51), "gravestone", 0.9, 0.1],
\t[Vector2i(29, 55), "car_sedan", 4.6, 2.4], [Vector2i(38, 48), "crates_stacked", 1.1, 0.3],
''')
sub(L, '\tfor p in PILLARS:\n', '\tfor r in WALLS:\n\t\tfor x in range(r.position.x, r.end.x):\n\t\t\tfor y in range(r.position.y, r.end.y):\n\t\t\t\tsolid[Vector2i(x, y)] = true\n\tfor p in PILLARS:\n')
s = read(L)
a = s.index('\tvar wall_mat := surface(')
b = s.index('\tvar wall_mesh := BoxMesh.new()', a)
s = s[:a] + '''\tvar wall_mat := textured("wall_plaster_dirty", 3.2, Color(0.78, 0.74, 0.66))
\twall_mat.set_shader_parameter("wain", load("res://assets/tex/wood_Color.jpg"))
\twall_mat.set_shader_parameter("wain_height", 1.05)
\tvar yard_wall := textured("wall_brick", 2.5, Color(0.7, 0.6, 0.55))
\tvar floor_mat := textured("wood", 2.5, Color(0.75, 0.68, 0.62), 0.0, 0.55)
\tvar yard_mat := textured("street_asphalt_wet", 3.0, Color(0.55, 0.62, 0.48), 0.9)
\tvar ceil_mat := textured("sidewalk_concrete", 4.0, Color(0.3, 0.28, 0.26))
\t# suelos propios por estancia
\tvar tiles := textured("hospital_small_tiles", 1.6, Color(0.62, 0.66, 0.6), 0.25, 0.3)
\tvar concrete := textured("sidewalk_concrete", 3.0, Color(0.55, 0.53, 0.5), 0.3)
\tvar own := {"banos": tiles, "cocina": tiles, "lab": tiles, "calderas": concrete, "taller": concrete, "nido": concrete}
\tfor k in own:
\t\tvar r: Rect2i = ROOMS[k]
\t\tbox(Vector3(r.size.x * CELL, 0.02, r.size.y * CELL), Vector3((r.position.x + r.size.x * 0.5) * CELL, 0.005, (r.position.y + r.size.y * 0.5) * CELL), own[k], false)
''' + s[b:]
write(L, s)
sub(L, 'var mat := noise_material(Color(0.45, 0.12, 0.08), 0.5, 1.2)', 'var mat := textured("metal_rusty_paint", 2.0, Color(0.9, 0.55, 0.45), 0.0, 0.5)')
sub(L, 'static var _noise: ImageTexture\n', '''static var _noise: ImageTexture

static func textured(name_: String, tile: float, tint: Color, wet := 0.0, rough := 0.85) -> ShaderMaterial:
\tsurface(tint, tile) # crea la textura de ruido compartida
\tvar m := ShaderMaterial.new()
\tm.shader = load("res://coop/shaders/surface_tex.gdshader")
\tm.set_shader_parameter("albedo", load("res://assets/tex/%s_Color.jpg" % name_))
\tm.set_shader_parameter("normal_tex", load("res://assets/tex/%s_NormalGL.jpg" % name_))
\tm.set_shader_parameter("noise", _noise)
\tfor p in [["tile", tile], ["tint", tint], ["wet", wet], ["rough", rough]]:
\t\tm.set_shader_parameter(p[0], p[1])
\treturn m
''')
sub(L, 'for x in [6, 17, 28]:\n\t\tvar street := prop("streetlight", cell_pos(Vector2i(x, 35)), 4.5, 0.0)', 'for cell in [Vector2i(6, 35), Vector2i(17, 35), Vector2i(28, 35), Vector2i(17, 46), Vector2i(29, 50), Vector2i(4, 50)]:\n\t\tvar street := prop("streetlight", cell_pos(cell), 4.5, 0.0)')
for a, b in [
        ('if name_ == "patio":', 'if name_ in ["patio", "bosque"]:'),
        ('36.0 * CELL)\n\tmoonlight.omni_range = 48.0', '44.0 * CELL)\n\tmoonlight.omni_range = 70.0'),
        ('6.0 * CELL)\n\train.direction', '14.0 * CELL)\n\train.direction'),
        ('8.0, 35.0 * CELL)', '8.0, 43.0 * CELL)'),
        ('"nido": "IMPRESORA MADRE"', '"nido": "SÓTANO DE LA MADRE"'),
        ('"hall": "HALL", "almacen": "ALMACÉN", "lab": "LABORATORIO"', '"hall": "SALÓN", "almacen": "BIBLIOTECA", "lab": "COMEDOR"'),
        ('"calderas": "CALDERAS", "oficina": "OFICINA"', '"calderas": "LAVADERO", "oficina": "DESPACHO DE JAKE"'),
        ('"taller": "TALLER", "patio": "PATIO",', '"taller": "GARAJE", "patio": "JARDÍN",\n\t\t"dormitorio": "DORMITORIO", "cocina": "COCINA", "ninos": "CUARTO DE NIÑOS", "bosque": "EL BOSQUE",')]:
    sub(L, a, b)

G = 'coop/game.gd'
sub(G, 'CoopLevel.cell_pos(Vector2i(17, 40)) +', 'CoopLevel.cell_pos(Vector2i(17, 56)) +')
sub(G, 'Borrad la carpeta AMIGOS.»"],\n', '''Borrad la carpeta AMIGOS.»"],
\t[Vector2i(44, 5), "Carta de su madre: «Hijo, anoche llamaste a la puerta dos veces. Tú ya estabas dentro.»"],
\t[Vector2i(44, 16), "Nota en la nevera: «Comprar filamento color piel. MUCHO.»"],
\t[Vector2i(38, 25), "Dibujo infantil: cuatro amigos sonriendo. Detrás hay un quinto, sin cara."],
\t[Vector2i(39, 50), "Cinta de Jake: «Enterré el primero aquí. Esta mañana la tumba estaba abierta por dentro.»"],
''')
sub(G, '["platano", Vector2i(5, 5)],', '["platano", Vector2i(5, 5)],\n\t\t["linterna", Vector2i(37, 16)], ["bate", Vector2i(44, 21)], ["platano", Vector2i(34, 33)],\n\t\t["pollo", Vector2i(40, 48)], ["clavadora", Vector2i(12, 52)],')
sub(G, 'cinematic.intro(self)\n', 'cinematic.intro(self)\n\tvar ambience := CoopAmbience.new()\n\tambience.game = self\n\tadd_child(ambience)\n')
sub(G, 'Venid al almacén.', 'Venid a casa.')
sub(G, '1.0 + 0.1 * notes_read.size()', '1.0 + 0.06 * notes_read.size()')
sub('coop/monster.gd', '"taller", "patio"]', '"taller", "patio", "cocina", "dormitorio", "ninos", "bosque"]')
C = 'coop/cinematic.gd'
sub(C, '"Jake lleva un mes sin salir del almacén. Esta noche os ha escrito."', '"La casa de los padres de Jake. Lleva un mes encerrado. Esta noche os ha escrito."')
sub(C, '"Decía que necesitaba un favor. No parecía él."', '"Su madre dejó de llamar el día once. Las luces siguen encendiéndose solas."')
P = 'coop/player.gd'
sub(P, 'delta / 5.0, 0.0)', 'delta / 12.0, 0.0)')
sub(P, 'delta / 7.0, 1.0)', 'delta / 4.5, 1.0)')
sub(P, 'stamina > 0.35:', 'stamina > 0.2:')
sub(P, 'load("res://audio/steps/Linoleum_Mono_0%d.wav" % i)', 'load("res://audio/lib/step-wood-%d.ogg" % i)')
sub(P, 'for i in range(1, 6):\n\t\tsteps.append', 'for i in range(1, 4):\n\t\tsteps.append')

# web: fuera los iconos de mandos que ningun script usa
base = 'assets/kenney_input-prompts_1.5'
used = subprocess.run(['git', 'grep', '-ohE', r'res://assets/kenney_input-prompts_1\.5/[^"]+', '--', '*.gd', '*.tscn'], capture_output=True, text=True, encoding='utf-8').stdout.split('\n')
keep = {u.replace('res://' + base + '/', '').rsplit('/', 1)[0] for u in used if u}
ex = []
for d, _, fs in os.walk(base):
    r = os.path.relpath(d, base).replace(os.sep, '/')
    if r != '.' and fs and r not in keep:
        ex.append(d.replace(os.sep, '/') + '/*')
s = read('export_presets.cfg')
i = s.index('name="Web"')
j = s.index('exclude_filter="', i) + len('exclude_filter="')
write('export_presets.cfg', s[:j] + ', '.join(sorted(ex)) + ', ' + s[j:])
if 'brotli' not in read('server/requirements.txt'):
    write('server/requirements.txt', read('server/requirements.txt') + 'brotli\n')
print('Listo')
