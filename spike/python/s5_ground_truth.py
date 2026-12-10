# S5 · 原版 Jinja2 渲染真值生成（ground truth）
# 用原版仓库的 core.jinja2renders（vh/vw/auto_logo）渲染 7 模板 × 3 夹具
# 输出：spike/fixtures/groundtruth/<模板>__<夹具>.json（求值后节点数组）
#       spike/fixtures/groundtruth_text/ 同名 .txt（渲染后原始文本，供调试）
#       spike/fixtures/contexts.json（夹具本体，供 Dart 侧使用同一输入）
# 运行：spike/.venv/Scripts/python spike/python/s5_ground_truth.py（自动 chdir 到 upstream）

import json
import os
import sys
from pathlib import Path

from jinja2 import Template

SPIKE_DIR = Path(__file__).resolve().parents[1]
UPSTREAM = SPIKE_DIR / 'upstream'
FIXTURES = SPIKE_DIR / 'fixtures'

# 夹具：exiftool 输出风格（键名已去空格，值为字符串）
CONTEXTS = {
    'nikon_full': {
        'exif': {
            'Make': 'NIKON CORPORATION',
            'CameraModelName': 'NIKON Z 6_2',
            'LensModel': 'NIKON NIKKOR Z 24-70mm f/4 S',
            'FocalLengthIn35mmFormat': '24.0 mm',
            'FNumber': '4.0',
            'ShutterSpeed': '1/250',
            'ISO': '100',
            'DateTimeOriginal': '2024-05-01 10:30:15',
            # 与真实测试图一致（供回灌时 image/resize 处理器使用）
            'ImageWidth': '1200',
            'ImageHeight': '800',
        },
        # 指向真实存在的测试图（回灌 7/7 模板用）
        'file_path': 'D:/personal/semi-utils-x/spike/fixtures/input/roundtrip_src.jpg',
        'file_dir': 'D:/personal/semi-utils-x/spike/fixtures/input',
    },
    'sony_sparse': {
        'exif': {
            'Make': 'SONY',
            'CameraModelName': 'ILCE-7M4',
            'ISO': '640',
            'ImageWidth': '4608',
            'ImageHeight': '3072',
        },
        # 注：原版 app.py 构建上下文时已把 file_path/file_dir 的反斜杠换成 /
        # （否则渲染出的 JSON 会产生非法 \\转义，json.loads 直接失败）
        'file_path': 'D:/照片/东京/DSC00001.jpg',
        'file_dir': 'D:/照片/东京',
    },
    'apple_phone': {
        'exif': {
            'Make': 'Apple',
            'CameraModelName': 'iPhone 15 Pro',
            'LensModel': 'iPhone 15 Pro back camera 6.86mm f/1.78',
            'AperatureValue': '1.776143',
            'FNumber': '1.78',
            'FocalLengthIn35mmFormat': '24.0 mm',
            'ISO': '125',
            'CreateDate': '2024-06-15 18:45:30',
            'ImageWidth': '4032',
            'ImageHeight': '3024',
        },
        'file_path': 'D:/photos/iphone/IMG_0001.HEIC',
        'file_dir': 'D:/photos/iphone',
    },
}


def main():
    os.chdir(UPSTREAM)  # logos_dir 等是相对 CWD 的
    sys.path.insert(0, str(UPSTREAM))
    from core.jinja2renders import vh, vw, auto_logo  # 原版实现

    out_json = FIXTURES / 'groundtruth'
    out_text = FIXTURES / 'groundtruth_text'
    out_json.mkdir(parents=True, exist_ok=True)
    out_text.mkdir(parents=True, exist_ok=True)

    templates = sorted((UPSTREAM / 'config' / 'templates').glob('*.json'))
    print(f'templates: {len(templates)}')

    count = 0
    for tpl in templates:
        tpl_str = tpl.read_text(encoding='utf-8')
        for fx_name, ctx in CONTEXTS.items():
            t = Template(tpl_str)
            t.globals['vh'] = vh
            t.globals['vw'] = vw
            t.globals['auto_logo'] = auto_logo
            rendered = t.render(**ctx)
            (out_text / f'{tpl.stem}__{fx_name}.txt').write_text(
                rendered, encoding='utf-8')
            data = json.loads(rendered)  # 必须能 json.loads（F6 语义）
            (out_json / f'{tpl.stem}__{fx_name}.json').write_text(
                json.dumps(data, ensure_ascii=False, indent=2),
                encoding='utf-8')
            count += 1

    (FIXTURES / 'contexts.json').write_text(
        json.dumps(CONTEXTS, ensure_ascii=False, indent=2), encoding='utf-8')
    print(f'ground truth files: {count} -> {out_json}')


if __name__ == '__main__':
    main()
