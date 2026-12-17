from pathlib import Path
import json,base64,re
src=Path('white-corridor')
build=Path('build')
rows=[json.loads(s.strip().rstrip(',')) for s in (src/'game/catalog.gd').read_text(encoding='utf-8').splitlines() if s.lstrip().startswith('{"name":')]
assert len(rows)==35 and sum(i['estimated'] for i in rows)==13
for i in rows:assert min(i['armor']+i['tower']+i['ap']+i['he']+[i['aim'],i['spread'],i['scout']])>0
drive=json.loads(Path('shots/mobility.json').read_text(encoding='utf8'))
assert len(drive)==len(rows)
for i,seat in enumerate(rows): seat["drive"]=drive[i]
tpl=Path("focus.tpl.html").read_text(encoding="utf-8")
tagset=re.findall(r"\['(\w+)','[^']+','[^']+'\]",tpl.split('const groups=')[1].split('const el=')[0])
print(len(tagset),tagset)
assert len(tagset)==23
images={f:"data:image/webp;base64,"+base64.b64encode(Path('shots',f+'.webp').read_bytes()).decode('ascii') for f in tagset}
out=build/'WhiteCorridor-2.4.1-Preview.html'
out.write_text(tpl.replace('FRAMES_DATA',json.dumps(images)).replace('VEHICLES_DATA',json.dumps(rows,ensure_ascii=False)),encoding='utf-8')
print(out,out.stat().st_size)
