#!/usr/bin/env python3
"""Bundle update for the app-download fix (Trisha's subagent, 2026-12-10).
Copies corrected edition files into the app bundle so the new APK ships
the repaired text for every day. Backs up each replaced bundle file first
(suffix .bak-2026-12-10-appfix). Nov 7-13 left as-is (no corrected version).
Dec 10 already copied (12-word version) — verified, not re-copied.
Index.json copied from the engine (Dec 10 words 12).
"""
import json, shutil
from pathlib import Path

STAGE = Path('/home/hatch/workspace/sections-fix-repair/staging')
BUNDLE = Path('/home/hatch/workspace/sarangsho-plus/app/assets/editions')
ENGINE_INDEX = Path('/home/hatch/workspace/nirjas-engine-next/editions/index.json')
BAK = '.bak-2026-12-10-appfix'

DATES = ([f'2026-11-{d:02d}' for d in range(1, 7)] +
         [f'2026-11-{d:02d}' for d in range(14, 31)] +
         [f'2026-12-{d:02d}' for d in range(1, 10)])

copied = 0
backed = 0
for date in DATES:
    for kind in ('data', 'bn'):
        src = STAGE / date / f'{kind}-{date}.json'
        dst = BUNDLE / f'{kind}-{date}.json'
        # validate source parses and has stories
        d = json.loads(src.read_text(encoding='utf-8'))
        stories = d.get('stories')
        n = len(stories) if isinstance(stories, list) else len(stories or {})
        if n == 0:
            raise SystemExit(f'{src}: no stories!')
        bak = dst.with_name(dst.name + BAK)
        if not bak.exists():
            shutil.copy2(dst, bak)
            backed += 1
        shutil.copy2(src, dst)
        copied += 1
        print(f'{kind}-{date}.json  stories={n}')

# index.json
dst = BUNDLE / 'index.json'
bak = dst.with_name(dst.name + BAK)
if not bak.exists():
    shutil.copy2(dst, bak)
    backed += 1
shutil.copy2(ENGINE_INDEX, dst)
idx = json.loads(dst.read_text(encoding='utf-8'))
print('index.json copied: editions =', len(idx['editions']),
      '| Dec10 words =', [x for x in idx['editions'] if x['edition_date'] == '2026-12-10'][0]['words'])
print(f'DONE: copied {copied} files, backed up {backed}')
