from pathlib import Path
import base64,json
keys=[f'{v}_{id}_{i}' for v in ['before','after'] for id in [36,29,43] for i in range(7 if id==43 else 5)]+['garage','inside','wheels36','connect','AP','HE']
data={k:base64.b64encode(Path(f'shots/{k}.webp').read_bytes()).decode() for k in keys}
html=Path('compare.tpl.html').read_text(encoding='utf-8')
t=Path('build/WhiteCorridor-2.3-Compare.html')
t.write_text(html.replace('__SHOTS__',json.dumps(data,separators=(',',':'))),encoding='utf-8')
print(len(data),t.stat().st_size)
