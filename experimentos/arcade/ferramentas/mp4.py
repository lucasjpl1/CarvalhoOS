# Gera ../arcade.mp4 a partir dos quadros de "arcade --quadros PASTA --fps 30":
#   blender -b -P ferramentas/mp4.py -- PASTA
import bpy, glob, os, sys

pasta = os.path.abspath(sys.argv[sys.argv.index('--') + 1])
quadros = sorted(glob.glob(os.path.join(pasta, 'q*.bmp')))
assert quadros, 'nenhum quadro em ' + pasta
bpy.ops.wm.read_factory_settings(use_empty=True)
s = bpy.context.scene
r = s.render
r.resolution_x, r.resolution_y, r.resolution_percentage, r.fps = 1920, 1080, 100, 30
s.frame_start, s.frame_end = 1, len(quadros)
s.view_settings.view_transform = 'Standard'
ed = s.sequence_editor_create()
faixas = ed.strips if hasattr(ed, 'strips') else ed.sequences
i = faixas.new_image('q', quadros[0], 1, 1)
for q in quadros[1:]:
    i.elements.append(os.path.basename(q))
i.frame_final_duration = len(quadros)
i.transform.scale_x = i.transform.scale_y = 4
if hasattr(i.transform, 'filter'):
    i.transform.filter = 'NEAREST'
if hasattr(r.image_settings, 'media_type'):
    r.image_settings.media_type = 'VIDEO'
r.image_settings.file_format = 'FFMPEG'
f = r.ffmpeg
f.format, f.codec, f.constant_rate_factor, f.gopsize = 'MPEG4', 'H264', 'HIGH', 30
r.filepath = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'arcade.mp4')
bpy.ops.render.render(animation=True)
