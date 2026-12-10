# S4 · 抓取 7 品牌真实样片（Wikimedia Commons 原图，保留 EXIF，许可干净）
# 品牌类目（Commons 按 EXIF 型号自动归类）：
#   Canon EOS R6 / Nikon Z 6 / Sony ILCE-7M3 / Fujifilm X-T4 /
#   DJI FC6310 (Phantom 4 Pro) / iPhone 15 / Samsung Galaxy S23 Ultra（代表 Android）
# 运行：spike/.venv/Scripts/python spike/python/s4_fetch_samples.py
# 输出：spike/fixtures/exif_samples/<brand>__*.jpg + manifest.json（含许可与署名）
# 说明：全部 HTTP 走 curl 子进程（urllib 在本机触发注册表代理 403 与限流）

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
OUT_DIR = Path(__file__).resolve().parents[1] / 'fixtures' / 'exif_samples'

BRANDS = [
    ('canon', 'Category:Taken with Canon EOS R6', 'Canon'),
    ('nikon', 'Category:Taken with Nikon Z 6', 'Nikon'),
    ('sony', 'Category:Taken with Sony ILCE-7M3', 'Sony'),
    ('fujifilm', 'Category:Taken with Fujifilm X-T4', 'Fujifilm'),
    ('dji', 'Category:Taken with DJI FC6310', 'DJI'),
    ('apple', 'Category:Taken with iPhone 15', 'Apple'),
    ('android', 'Category:Taken with Samsung Galaxy S23 Ultra', 'Samsung'),
]

# exifread 键名 → 我们的归一化键（exiftool 风格）
GT_KEYS = [
    ('Make', ['Image Make']),
    ('Model', ['Image Model']),
    ('LensModel', ['EXIF LensModel']),
    ('FocalLengthIn35mmFormat', ['EXIF FocalLengthIn35mmFilm']),
    ('FNumber', ['EXIF FNumber']),
    ('ShutterSpeed', ['EXIF ShutterSpeedValue']),
    ('ExposureTime', ['EXIF ExposureTime']),
    ('ISO', ['EXIF ISOSpeedRatings', 'EXIF ISOSpeed', 'EXIF Sensitivity']),
    ('DateTimeOriginal', ['EXIF DateTimeOriginal']),
    ('ImageWidth', ['EXIF ExifImageWidth', 'Image ImageWidth']),
    ('ImageHeight', ['EXIF ExifImageHeight', 'Image ImageHeight']),
    ('Orientation', ['Image Orientation']),
]


def api(params):
    time.sleep(1.0)
    url = API + '?' + urllib.parse.urlencode(params)
    r = subprocess.run(
        ['curl', '-sS', '--fail', '-H', f'User-Agent: {UA}', url],
        capture_output=True, check=True)
    return json.loads(r.stdout.decode('utf-8'))


def category_files(cat, limit=20):
    d = api({'action': 'query', 'list': 'categorymembers',
             'cmtitle': cat, 'cmtype': 'file', 'cmlimit': limit,
             'format': 'json'})
    return [m['title'] for m in d.get('query', {}).get('categorymembers', [])
            if m['title'].lower().endswith(('.jpg', '.jpeg'))]


def image_info(title):
    d = api({'action': 'query', 'titles': title, 'prop': 'imageinfo',
             'iiprop': 'url|size|mime|extmetadata', 'format': 'json'})
    pages = d.get('query', {}).get('pages', {})
    for p in pages.values():
        for ii in p.get('imageinfo', []):
            md = ii.get('extmetadata', {})
            return {
                'url': ii['url'],
                'size': ii.get('size'),
                'width': ii.get('width'),
                'height': ii.get('height'),
                'mime': ii.get('mime'),
                'license': md.get('LicenseShortName', {}).get('value', ''),
                'artist': md.get('Artist', {}).get('value', ''),
                'page': title,
            }
    return None


def download(url, path):
    clean = url.split('?')[0]
    for attempt in range(3):
        r = subprocess.run(
            ['curl', '-sS', '-L', '-H', f'User-Agent: {UA}',
             '-o', str(path), '-w', '%{http_code}', clean],
            capture_output=True, text=True)
        code = r.stdout.strip()
        if code == '200':
            return
        # 限流退避：一次长等待比多次短重试更有效（实测短重试会加剧限流）
        wait = 90 * (attempt + 1)
        print(f'    下载返回 {code}，{wait}s 后重试 ({attempt + 1}/3)')
        time.sleep(wait)
    raise RuntimeError(f'download failed: {code} {clean}')


def ground_truth(path):
    with open(path, 'rb') as f:
        tags = exifread.process_file(f, details=False)
    out = {}
    for norm, candidates in GT_KEYS:
        for c in candidates:
            if c in tags and str(tags[c]).strip():
                out[norm] = str(tags[c]).strip()
                break
    return out, len(tags)


def save_manifest(manifest):
    (OUT_DIR / 'manifest.json').write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2), encoding='utf-8')


def main():
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    manifest_path = OUT_DIR / 'manifest.json'
    manifest = []
    if manifest_path.exists():
        manifest = json.loads(manifest_path.read_text(encoding='utf-8'))

    for brand, cat, label in BRANDS:
        done = any(m['brand'] == brand for m in manifest) and \
            any(OUT_DIR.glob(f'{brand}__*.jpg'))
        if done:
            print(f'[{brand}] 已存在，跳过')
            continue

        titles = category_files(cat)
        print(f'[{brand}] {cat}: {len(titles)} jpg 候选')
        picked = None
        for title in titles[:10]:
            info = image_info(title)
            if info is None or info['mime'] != 'image/jpeg':
                continue
            if not info['size'] or info['size'] > 40 * 1024 * 1024:
                continue
            if not info['width'] or info['width'] < 1024:
                continue
            fname = f'{brand}__{title.split(":", 1)[1]}'
            for ch in '\\/:*?"<>|':
                fname = fname.replace(ch, '_')
            path = OUT_DIR / fname
            download(info['url'], path)
            gt, tag_count = ground_truth(path)
            if 'Make' not in gt:
                print(f'    跳过（EXIF 被剥离）: {title}')
                path.unlink()
                continue
            picked = (fname, info, gt, tag_count)
            print(f'    选中: {title}')
            print(f'      {info["width"]}x{info["height"]} '
                  f'{info["size"] // 1024}KB '
                  f'许可={info["license"] or "?"} 标签数={tag_count}')
            break
        if picked is None:
            print(f'    !! {brand} 未找到合格样片')
            continue

        # 品牌间隔节流（原图连下易触发 IP 限流）
        time.sleep(30)

        fname, info, gt, tag_count = picked
        manifest.append({
            'brand': brand,
            'label': label,
            'file': fname,
            'page': info['page'],
            'url': info['url'].split('?')[0],
            'license': info['license'],
            'artist': info['artist'],
            'size_bytes': info['size'],
            'width': info['width'],
            'height': info['height'],
            'exif_tag_count': tag_count,
            'ground_truth': gt,
        })
        save_manifest(manifest)

    print('----')
    print(f'samples: {len(manifest)} -> {OUT_DIR}')

    fields = [k for k, _ in GT_KEYS]
    print('\n可用性矩阵（exifread 真值, √=字段存在于文件）:')
    print(f'{"brand":10} ' + ' '.join(f'{f[:9]:>10}' for f in fields))
    for m in manifest:
        row = f'{m["brand"]:10} '
        for f in fields:
            row += f'{"√" if f in m["ground_truth"] else "-":>10} '
        print(row)
    print('\nMake 值: ' + ', '.join(
        f'{m["brand"]}={m["ground_truth"]["Make"]}' for m in manifest))


if __name__ == '__main__':
    main()
