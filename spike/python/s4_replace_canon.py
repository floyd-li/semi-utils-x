# S4 · 换掉 canon 样片（DoD 图 EXIF 0x9003 被剥离，DateTimeOriginal 为 IPTC Composite 派生）
# 从 Commons 类目挑一张 DateTimeOriginal 在真实 EXIF (ExifIFD) 里的照片
# 运行：spike/.venv/Scripts/python spike/python/s4_replace_canon.py

import io
import json
import subprocess
import sys
import time
import urllib.parse
from pathlib import Path

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')

import exifread

UA = 'semi-utils-x-spike/0.1'
API = 'https://commons.wikimedia.org/w/api.php'
SPIKE = Path(__file__).resolve().parents[1]
SAMPLES = SPIKE / 'fixtures' / 'exif_samples'
EXIFTOOL = SPIKE / 'tools' / 'exiftool' / 'exiftool-13.67_64' / 'exiftool.exe'
CAT = 'Category:Taken with Canon EOS R6'


def api(params):
    time.sleep(1.0)
    url = API + '?' + urllib.parse.urlencode(params)
    r = subprocess.run(['curl', '-sS', '--fail', '-H', f'User-Agent: {UA}', url],
                       capture_output=True, check=True)
    return json.loads(r.stdout.decode('utf-8'))


def image_info(title):
    d = api({'action': 'query', 'titles': title, 'prop': 'imageinfo',
             'iiprop': 'url|size|mime|extmetadata', 'format': 'json'})
    for p in d.get('query', {}).get('pages', {}).values():
        for ii in p.get('imageinfo', []):
            md = ii.get('extmetadata', {})
            return {'url': ii['url'], 'size': ii.get('size'),
                    'width': ii.get('width'), 'height': ii.get('height'),
                    'mime': ii.get('mime'),
                    'license': md.get('LicenseShortName', {}).get('value', ''),
                    'artist': md.get('Artist', {}).get('value', ''),
                    'page': title}
    return None


def download(url, path):
    for attempt in range(3):
        r = subprocess.run(
            ['curl', '-sS', '-L', '-H', f'User-Agent: {UA}',
             '-o', str(path), '-w', '%{http_code}', url.split('?')[0]],
            capture_output=True, text=True)
        if r.stdout.strip() == '200':
            return
        wait = 90 * (attempt + 1)
        print(f'  下载 {r.stdout.strip()}，{wait}s 后重试')
        time.sleep(wait)
    raise RuntimeError('download failed')


def exif_has_real_datetimeoriginal(path):
    # 只认 ExifIFD 组的 DateTimeOriginal（排除 Composite 派生）
    r = subprocess.run([str(EXIFTOOL), '-G1', '-s', '-DateTimeOriginal'],
                       capture_output=True, text=True)
    # 传路径有引号问题，用 stdin? exiftool 不支持 stdin 传文件名。改用 -j + 检查源
    return None


def main():
    # 读取类目与已有 manifest
    manifest = json.loads((SAMPLES / 'manifest.json').read_text(encoding='utf-8'))
    old = [m for m in manifest if m['brand'] == 'canon'][0]
    print('旧样片:', old['file'])

    d = api({'action': 'query', 'list': 'categorymembers', 'cmtitle': CAT,
             'cmtype': 'file', 'cmlimit': 20, 'format': 'json'})
    titles = [m['title'] for m in d.get('query', {}).get('categorymembers', [])
              if m['title'].lower().endswith(('.jpg', '.jpeg'))
              and m['title'] != old['page']]

    for title in titles[:8]:
        info = image_info(title)
        if info is None or info['mime'] != 'image/jpeg':
            continue
        if not info['size'] or info['size'] > 40 * 1024 * 1024 or (info['width'] or 0) < 1024:
            continue
        fname = f"canon__{title.split(':', 1)[1]}"
        for ch in '\\/:*?"<>|':
            fname = fname.replace(ch, '_')
        path = SAMPLES / fname
        print(f'尝试: {title}')
        download(info['url'], path)

        # 真值条件 1：exiftool 在 ExifIFD 组读到 DateTimeOriginal（排除 Composite）
        r = subprocess.run(
            [str(EXIFTOOL), '-G1', '-s', '-ExifIFD:DateTimeOriginal', str(path)],
            capture_output=True, text=True, encoding='utf-8')
        line = r.stdout.strip()
        print(f'  ExifIFD:DateTimeOriginal -> {line!r}')
        if not line or 'DateTimeOriginal' not in line:
            path.unlink()
            print('  跳过（无真实 EXIF 日期）')
            time.sleep(30)
            continue

        # 真值条件 2：Make 存在
        with open(path, 'rb') as f:
            tags = exifread.process_file(f, details=False)
        if 'Image Make' not in tags:
            path.unlink()
            print('  跳过（无 Make）')
            time.sleep(30)
            continue

        # 替换 manifest 条目
        gt = {}
        gt_keys = [
            ('Make', ['Image Make']), ('Model', ['Image Model']),
            ('LensModel', ['EXIF LensModel']),
            ('FocalLengthIn35mmFormat', ['EXIF FocalLengthIn35mmFilm']),
            ('FNumber', ['EXIF FNumber']),
            ('ShutterSpeed', ['EXIF ShutterSpeedValue']),
            ('ExposureTime', ['EXIF ExposureTime']),
            ('ISO', ['EXIF ISOSpeedRatings']),
            ('DateTimeOriginal', ['EXIF DateTimeOriginal']),
            ('ImageWidth', ['EXIF ExifImageWidth', 'Image ImageWidth']),
            ('ImageHeight', ['EXIF ExifImageHeight', 'Image ImageHeight']),
            ('Orientation', ['Image Orientation']),
        ]
        for norm, cands in gt_keys:
            for c in cands:
                if c in tags and str(tags[c]).strip():
                    gt[norm] = str(tags[c]).strip()
                    break
        old_file = SAMPLES / old['file']
        if old_file.exists():
            old_file.unlink()
        old.update({
            'file': fname, 'page': info['page'], 'url': info['url'].split('?')[0],
            'license': info['license'], 'artist': info['artist'],
            'size_bytes': info['size'], 'width': info['width'],
            'height': info['height'], 'exif_tag_count': len(tags),
            'ground_truth': gt,
        })
        (SAMPLES / 'manifest.json').write_text(
            json.dumps(manifest, ensure_ascii=False, indent=2), encoding='utf-8')
        print(f'  替换成功: {fname} ({info["width"]}x{info["height"]}, '
              f'{info["license"]}, 标签 {len(tags)})')
        return
    print('!! 未找到合格替换')


if __name__ == '__main__':
    main()
