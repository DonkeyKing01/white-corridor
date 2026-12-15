"""Build compact offline CJK fonts from the unmodified Noto Sans SC OFL source."""
from pathlib import Path
from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
root=Path(__file__).resolve().parents[1]
text=''.join(f.read_text(encoding='utf-8') for f in (root/'game').glob('*.gd'))
text+='→←·°×−＋。，？、【】〔〕“”▲▼◆—★︱／：％'
(root/'checks/font_source').mkdir(parents=True,exist_ok=True)
for name,weight in [('FieldBook',520),('FieldBold',850)]:
    src=TTFont(root/'engine/noto.ttf')
    sub=subset.Subsetter()
    sub.populate(text=text,unicodes=range(32,127))
    sub.subset(src)
    dst=instantiateVariableFont(src,{'wght':weight},inplace=True)
    table=dst['name']
    for entry in table.names:
        if entry.nameID in (1,3,4,6,16):
            entry.string=name.encode(entry.getEncoding())
    dst.save(root/f'checks/font_source/{name}.ttf')
