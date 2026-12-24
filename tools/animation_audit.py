"""Pillow + NumPy atlas preflight. Run from repo root. Frame numbers start at 1.
Default stdout: per-sheet metrics. --frames writes per-frame JSONL.
Edge contact, motion and shape heuristics are review signals, never automatic cuts.
"""
import argparse
import json
import math
import statistics
import sys
from collections import Counter
from hashlib import sha256
from pathlib import Path

import numpy as np
from PIL import Image


def sheets():
    base = Path('assets/spirit_previews')
    previews = json.loads(Path('data/spirit_previews.json').read_text())
    covered = set()
    for cid, preview in previews.items():
        for key, cast in preview['casts'].items():
            parts = [('cast', key, cast)]
            if 'effect' in cast:
                parts.append(('effect', key + '_vfx', cast['effect']))
            for kind, name, meta in parts:
                path = base / cid / (name + '.webp')
                covered.add(path)
                yield path, kind, meta
    for path in sorted(set(base.glob('*/*.webp')) - covered):
        kind = path.stem if path.stem in ('walk', 'hit', 'portrait', 'duel_idle') else 'unknown'
        yield path, kind, {}
    for path in sorted(Path('art/water_walk').glob('*/walk.webp')):
        yield path, 'walk', {}
    for path in sorted(Path('assets/sprites/summoner_walk').glob('*.png')):
        yield path, 'walk', {}
    yield Path('assets/battle/vfx/fire_v3_sheet.png'), 'shared', {}


def cells(image, kind, meta):
    width, height = image.size
    if meta:
        w, h, n = (meta[k] for k in ('frame_width', 'frame_height', 'frames'))
        if min(w, h, n) <= 0 or (width, height) != (5*w, math.ceil(n/5)*h):
            raise ValueError(f'grid {w}x{h} * {n}, image {width}x{height}')
        for i in range(n):
            x, y = (i % 5)*w, (i // 5)*h
            yield image.crop((x, y, x+w, y+h))
    elif kind == 'walk':
        if width % height or width <= height:
            raise ValueError('invalid walk strip')
        for x in range(0, width, height):
            yield image.crop((x, 0, x+height, height))
    elif kind == 'shared':
        # duel_sequence.gd uses fractional 4x4 cells. Approximate to nearest pixel.
        if height != width:
            raise ValueError('non-square V3')
        edges = [round(i*width/4) for i in range(5)]
        for y, bottom in zip(edges, edges[1:]):
            for x, right in zip(edges, edges[1:]):
                yield image.crop((x, y, right, bottom))
    elif kind == 'unknown':
        raise ValueError('no atlas metadata')
    else:
        yield image


def analyze(image, kind, meta):
    seen = {}
    result = []
    boundaries = []
    for i, frame in enumerate(cells(image, kind, meta), 1):
        pixels = np.asarray(frame)
        a = pixels[:, :, 3]
        # Visible-pixel bounding boxes ignore near-transparent encoding noise.
        mask = a >= 16
        y, x = np.nonzero(mask)
        rec = dict(frame=i, peak=int(a.max()), area=len(x), partial=int(((a > 0) & (a < 255)).sum()))
        rec['edges_LRTB'] = [int(side.sum()) for side in (mask[:, 0], mask[:, -1], mask[0], mask[-1])]
        # Shared alpha on both sides of an atlas seam merits manual inspection.
        if meta:
            if (i-1) % 5:
                rec['shared_left'] = int((mask[:, 0] & boundaries[-1][0]).sum())
            if i > 5:
                rec['shared_top'] = int((mask[0] & boundaries[-5][1]).sum())
            boundaries.append((mask[:, -1].copy(), mask[-1].copy()))
        if len(x):
            rec['bbox'] = list(map(int, (x.min(), y.min(), x.max(), y.max())))
            rec['center'] = [round(float(v.mean()), 2) for v in (x, y)]
            rec['bottom'] = int(y.max())
            digest = sha256(pixels.tobytes()).digest()
            if digest in seen:
                rec['repeat_of'] = seen[digest]
            seen[digest] = i
        if kind == 'walk':
            visible = pixels[:, :, :3].astype(np.float32) * (a[:, :, None]/255)
            if i == 1:
                start = visible
            else:
                rec['delta'] = round(float(np.abs(visible-last).mean()), 4)
            last = visible
        result.append(rec)
    if kind == 'walk':
        result[0]['delta'] = round(float(np.abs(start-last).mean()), 4)
    for i, rec in enumerate(result):
        if (not i and kind != 'walk') or kind == 'shared':
            continue
        prev = result[i-1]
        if rec['area'] and prev['area']:
            rec['step'] = round(math.dist(rec['center'], prev['center']), 2)
            rec['bottom_step'] = abs(rec['bottom']-prev['bottom'])
            rec['area_ratio'] = round(rec['area']/prev['area'], 3)
            if 'step' in prev:
                rec['speed_change'] = round(abs(rec['step']-prev['step']), 2)
    return result


def summary(rows, kind):
    stats = {'frames': len(rows)}
    for key in ('step', 'bottom_step', 'speed_change'):
        high = max(rows, key=lambda row: row.get(key, -1))
        if key in high:
            stats[key] = [high['frame'], high[key]]
    for key, predicate in {
        'empty': lambda r: not r['peak'],
        'edge': lambda r: max(r['edges_LRTB']) >= 4,
        'seam': lambda r: max(r.get('shared_left', 0), r.get('shared_top', 0)) >= 4,
        'repeat': lambda r: 'repeat_of' in r,
        'resize': lambda r: not .67 <= r.get('area_ratio', 1) <= 1.5,
    }.items():
        hits = [r['frame'] for r in rows if predicate(r)]
        if hits:
            stats[key] = hits
    if kind == 'walk':
        typical = statistics.median(r['delta'] for r in rows[1:])
        stats['wrap_ratio'] = round(rows[0]['delta']/typical, 2) if typical else None
        stats['wrap_step'] = rows[0].get('step')
    return stats


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--frames', type=argparse.FileType('w'))
    parser.add_argument('--baseline', type=argparse.FileType('r'))
    args = parser.parse_args()
    report = {}
    failures = []
    totals = Counter()
    for path, kind, meta in sheets():
        key = str(path)
        try:
            with Image.open(path) as image:
                rows = analyze(image.convert('RGBA'), kind, meta)
            report[key] = dict(kind=kind, **summary(rows, kind))
            totals[kind] += len(rows)
            if kind in ('cast', 'walk') and 'empty' in report[key]:
                failures.append(key)
            if args.frames:
                for row in rows:
                    print(json.dumps(dict(path=key, **row)), file=args.frames)
        except (OSError, ValueError, KeyError) as err:
            report[key] = {'error': str(err)}
            failures.append(key)
    if args.baseline:
        old = json.load(args.baseline)
        failures.extend(sorted(k for k in old.keys() | report.keys() if old.get(k) != report.get(k)))
    print(json.dumps(report, indent=2))
    print(len(report), 'files', totals, 'failed or changed:', sorted(set(failures)), file=sys.stderr)
    return int(bool(failures))


if __name__ == '__main__':
    raise SystemExit(main())
