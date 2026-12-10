# S5 · 回灌：Dart 导出的模板 JSON → 原版 Python start_process 执行（7/7 模板）
# 证明「我们导出的 JSON 原版可读可执行」（含 x 扩展键前向兼容）
# 运行（注意 PYTHONUTF8=1，绕过原版 configparser 在中文 Windows 的 GBK 解码 bug）：
#   PYTHONUTF8=1 spike/.venv/Scripts/python spike/python/s5_roundtrip.py

import io
import json
import os
import sys
from pathlib import Path

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')
sys.stderr = io.TextIOWrapper(sys.stderr.buffer, encoding='utf-8')

SPIKE = Path(__file__).resolve().parents[1]
UPSTREAM = SPIKE / 'upstream'
FIX = SPIKE / 'fixtures'

# ---------- 1. 生成测试图（无 EXIF，参数已在导出时烘焙） ----------
from PIL import Image, ImageDraw

src = FIX / 'input' / 'roundtrip_src.jpg'
src.parent.mkdir(parents=True, exist_ok=True)
if not src.exists():
    img = Image.new('RGB', (1200, 800), (60, 90, 130))
    d = ImageDraw.Draw(img)
    for i in range(0, 1200, 6):
        d.line([(i, 0), (i, 800)],
               fill=(int(40 + 120 * i / 1200), 80, 120), width=3)
    d.rectangle([80, 80, 600, 500], outline=(240, 240, 240), width=4)
    img.save(src, quality=92)
print(f'input  : {src} (1200x800)')

# ---------- 2. 原版执行 7 个模板的 Dart 导出 JSON（nikon_full 夹具） ----------
os.chdir(UPSTREAM)
sys.path.insert(0, str(UPSTREAM))
from processor.core import start_process

out_dir = FIX / 'output'
out_dir.mkdir(parents=True, exist_ok=True)

dartout = FIX / 'dartout'
templates = sorted(p for p in dartout.glob('*__nikon_full.json'))
print(f'exports: {len(templates)} files from {dartout}')

ok = 0
for ours in templates:
    data = json.loads(ours.read_text(encoding='utf-8'))
    if data and isinstance(data[0], dict):
        data[0]['x'] = {'app': 'lensmark-spike', 'note': 'S5 round-trip'}
    out = out_dir / f'rt_{ours.stem.replace("__nikon_full", "")}.jpg'
    try:
        start_process(
            data, str(src).replace('\\', '/'), str(out).replace('\\', '/'))
        im = Image.open(out)
        im.verify()
        im2 = Image.open(out)
        print(f'OK   {ours.name} -> {im2.format} {im2.size[0]}x{im2.size[1]} '
              f'({out.stat().st_size} bytes)')
        ok += 1
    except Exception as e:
        print(f'FAIL {ours.name}: {type(e).__name__}: {e}')

print('----')
print(f'ROUNDTRIP {ok}/{len(templates)}')
sys.exit(1 if ok != len(templates) else 0)
