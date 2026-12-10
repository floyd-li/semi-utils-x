# S4 · 用真 exiftool 生成权威真值（与原版 semi-utils 完全一致的调用语义）
# 运行：spike/.venv/Scripts/python spike/python/s4_exiftool_gt.py
# 输出：spike/fixtures/exif_samples/exiftool_gt.json（品牌 → exiftool -j 输出的关键字段）

import io
import json
import subprocess
import sys
from pathlib import Path

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')

SPIKE = Path(__file__).resolve().parents[1]
EXIFTOOL = SPIKE / 'tools' / 'exiftool' / 'exiftool-13.67_64' / 'exiftool.exe'
SAMPLES = SPIKE / 'fixtures' / 'exif_samples'

# 原版 app.py get_exif 的调用：exiftool -d '%Y-%m-%d %H:%M:%S%3f%z' <file>
# 此处加 -j 得到机器可读输出（-j 的键名 == 原版文本输出键去空格后的结果）
DATE_FMT = '%Y-%m-%d %H:%M:%S%3f%z'

TARGET_KEYS = [
    'Make', 'Model', 'LensMake', 'LensModel', 'FocalLength',
    'FocalLengthIn35mmFormat', 'FNumber', 'ApertureValue', 'ExposureTime',
    'ShutterSpeed', 'ISO', 'ISOSpeedRatings', 'PhotographicSensitivity',
    'DateTimeOriginal', 'CreateDate', 'ModifyDate',
    'ImageWidth', 'ImageHeight', 'ExifImageWidth', 'ExifImageHeight',
    'Orientation',
]


def main():
    manifest = json.loads((SAMPLES / 'manifest.json').read_text(encoding='utf-8'))
    gt = {}
    for m in manifest:
        path = SAMPLES / m['file']
        r = subprocess.run(
            [str(EXIFTOOL), '-j', '-d', DATE_FMT, str(path)],
            capture_output=True, text=True, encoding='utf-8')
        if r.returncode != 0:
            print(f'[{m["brand"]}] exiftool 失败: {r.stderr[:200]}')
            continue
        data = json.loads(r.stdout)[0]
        gt[m['brand']] = {
            k: v for k, v in data.items() if k in TARGET_KEYS
        }
        print(f'[{m["brand"]:8}] exiftool 键数={len(data)} 关键命中={len(gt[m["brand"]])}')
        for k in ['Model', 'LensModel', 'FocalLengthIn35mmFormat', 'FNumber',
                  'ShutterSpeed', 'ExposureTime', 'ISO', 'DateTimeOriginal']:
            if k in gt[m['brand']]:
                print(f'    {k:26} = {gt[m["brand"]][k]!r}')

    (SAMPLES / 'exiftool_gt.json').write_text(
        json.dumps(gt, ensure_ascii=False, indent=2), encoding='utf-8')
    print('\nwritten:', SAMPLES / 'exiftool_gt.json')


if __name__ == '__main__':
    main()
