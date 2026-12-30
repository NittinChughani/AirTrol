"""Generate the actual Add device catalogue, retaining retired sets for existing users."""
from pathlib import Path
import gzip,json
from collections import Counter
root=Path('assets')
rows=json.loads((root/'remotes/index.json').read_text())
rows+=json.loads(gzip.decompress((root/'openir/index.gz').read_bytes()))
for id,brand,model,cmds in json.loads((root/'cameras.json').read_text()):
    rows.append([id,'Camera',brand,model,0,0,0,len(cmds)])
labels={'TV':'TV','Air conditioner':'Air conditioner','Fan':'Fan','Projector':'Projector','Streaming box':'Smart box','Set-top box':'Set-top box','Satellite receiver':'Satellite receiver','Receiver':'A/V receiver','DVD player':'DVD player','Camera':'Camera','Lighting':'Smart lighting'}
items=[('LG','TV','NEC 04 FB'),('LG','Air conditioner','28-bit cooling'),('Atomberg','Fan','00 F3'),('BenQ','Projector','W1070')]
items += [(b,t,m) for _,t,b,m,*_ in rows if t in labels]
print('IR',len(items),'brands',len(set(x[0] for x in items)),'retained',len(rows)-len(items)+4,'indexed commands',sum(x[-1] for x in rows))
with Path('docs/models.md').open('w') as f:
    print('# AirTrol infrared library\n',file=f)
    print(f'{len(items):,} selectable IR profiles across {len(set(x[0] for x in items))} brand labels. A profile may cover multiple models. Match by brand or select a model manually. Region, hardware and button support vary. These are candidate configurations. The counts exclude Wi-Fi, Bluetooth and retired categories.\n',file=f)
    print('| Category | Brands | Profiles |\n| --- | ---: | ---: |',file=f)
    for k,v in labels.items():
        group=[b for b,t,m in items if t==k]
        print(f'| {v} | {len(set(group))} | {len(group)} |',file=f)
    print('\n## Profiles\n\n| Brand | Category | Model or code family |\n| --- | --- | --- |',file=f)
    def clean(s):return s.replace('|',r'\|').replace('*',r'\*').replace('<','&lt;').replace('\n',' ')
    for b,t,m in sorted(items,key=lambda x:tuple(v.casefold() for v in x)):
        print(f'| {clean(b)} | {labels[t]} | {clean(m)} |',file=f)

# Validate compatibility reports against the same offline brand list.
allowed={k:sorted({b for b,t,_ in items if t==k}|{'Unknown'}) for k in labels}
Path('backend/compatibility/brands.json').write_text(json.dumps(allowed,indent=2,ensure_ascii=False)+'\n')
