"""속성별 도트 시트 (확인용). python3 tools/art/sheet.py <속성> <출력png>"""
import sys, json
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, 'tools/data')
from roster import ROSTER
sp = json.load(open('data/spirits.json', encoding='utf-8'))
el, out = sys.argv[1], sys.argv[2]
ids = [s[0] for st, _, _, _ in ROSTER[el] for s in st]
cols, W, H = 6, 150, 172
img = Image.new('RGBA', (cols * W, ((len(ids) + cols - 1) // cols) * H), (34, 38, 52, 255))
d = ImageDraw.Draw(img)
f = ImageFont.truetype('/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc', 18)
for i, sid in enumerate(ids):
    x, y = (i % cols) * W, (i // cols) * H
    try:
        im = Image.open(f'assets/sprites/spirits/{sid}.png').convert('RGBA').resize((128, 128), Image.NEAREST)
        img.paste(im, (x + 11, y + 6), im)
    except Exception:
        d.text((x + 60, y + 60), '?', fill='white', font=f)
    d.text((x + 12, y + 140), sp[sid]['name'], fill=(255, 230, 170), font=f)
img.save(out)
