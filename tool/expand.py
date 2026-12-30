"""Build the independent GPL v2 data pack from OpenInfrared 31929ce.
Each gzip member contains the original JSON plus a mapping of display labels to allowed keys.
Run with --export DIRECTORY to extract the included JSON sources.
"""
import gzip,json,re,sys,collections
from pathlib import Path
out=Path('assets/openir')
if sys.argv[1]=='--export':
    for row in json.loads(gzip.decompress((out/'index.gz').read_bytes())):
        key,_,_,_,n,i,size,_=row
        path=Path(sys.argv[2])/key
        path.parent.mkdir(parents=True,exist_ok=True)
        path.write_text(json.dumps(json.loads(gzip.decompress((out/f'{n}.gz').read_bytes()[i:i+size]))['source'],indent=2))
    sys.exit()
base=Path(sys.argv[1])
(out/'LICENSE.txt').write_bytes((base/'LICENSE.txt').read_bytes())
legacy=json.loads(Path('assets/remotes/index.json').read_text())
norm=lambda x:re.sub('[^a-z0-9]','',x.lower())
brands={norm(x[2]):x[2] for x in legacy}
labels={tuple(x[1:4]) for x in legacy}
types={'TV':'TV','Projector':'Projector','AV Receiver':'Receiver','DVD':'DVD player','Lighting':'Lighting','Cable Box':'Set-top box','Media Player':'Streaming box','Blu-ray':'DVD player'}
families=json.loads(Path('tool/families.json').read_text())
def category(t,b,m):
    if t=='Climate Control':
        if 'fan' in m.lower():return 'Fan'
        if re.search('air.?cond|(^|[_ -])AC([_ -]|$)',m,re.I):return 'Air conditioner'
    if t=='Other':
        if b in ('nikon','canon','olympus','minolta'):return 'Camera'
        if b in ('starsat','azbox','viewsat','xsat','technisat','allsat','sharpsat','satplus') or re.search('(^|[_. -])SAT[0-9]?($|[_. -])',m,re.I):return 'Satellite receiver'
    if t=='Cable Box':
        if b in ['xiaomi','apple','amazon','roku','mecool','bqeel','onn','mag','formuler']:return 'Streaming box'
        if re.search('dvb.s|satellite|freesat|_sat',m,re.I) or b in ['cool sat','technisat','starcom','fransat','canalsat','homecast','dream','echostar','dish network','directv','topfield','octagon','bell expressvu','dstv','cyfrowy_polsat']:return 'Satellite receiver'
    return types.get(t)
def valid(data):
    try:
        a=[int(i,16) for i in data.split()]
        # Some captures store a final unpaired mark after the declared pairs.
        size=4+2*(a[2]+a[3])
        odd=len(a)==size+1 and a[3]==0
        if a[0] or not a[1] or (len(a)!=size and not odd):return False
        tick=a[1]*0.241246
        pulses=[round(i*tick) for i in (a[4:] if odd else a[4:-1])]
        return 30000<=round(1e6/tick)<=56000 and 3<=len(pulses)<=2047 and min(pulses)>0 and max(pulses)<=150000 and sum(pulses)<1500000
    except (IndexError,ValueError,AttributeError):return False
def clean(name):
    name=' '.join(name.replace('_',' ').strip().split())
    if not name or len(name)>54 or re.search(r'factory|reset|service|erase|hotel|install|unlock|eject|delete|format|secret|test.mode|child.lock|safety.lock|pairing|calibration|hard.reset|password|parental|admin|firmware|initializ|upgrade|clear.all|debug|engineering|diagnostic|shipping|\block\b|\btest\b|\bpin\b|hidden',name,re.I):return
    plain=re.sub('[ .]','',name.lower())
    for a,b in [('vol','Volume'),('volume','Volume'),('ch','Channel'),('channel','Channel'),('temp','Temp')]:
        if plain in [a+'+',a+'up',a+'plus']:return b+' up'
        if plain in [a+'-',a+'down',a+'minus',a+'dn']:return b+' down'
    if plain in ['ok','enter','select','kpenter']:return 'OK'
    for a in ['up','down','left','right']:
        if plain in [a,a+'arrow','arrow'+a,'cursor'+a,'nav'+a]:return a.title()
    if plain.startswith('kp') and plain[2:].isdigit():return plain[2:]
    if plain in ['pwr','power','powertoggle','on/off','standby']:return 'Power'
    return name.capitalize() if name.isupper() or name.islower() else name
index=[];chunk=bytearray();number=0;seen=set()
def pack():
    global number
    (out/f'{number}.gz').write_bytes(chunk)
    chunk.clear();number+=1
for file in sorted(base.glob('*/*/*.json'), key=lambda p:(p.relative_to(base).as_posix() in families, p)):
    t,b,_=file.relative_to(base).parts
    kind=category(t,b.lower(),file.stem) or families.get(file.relative_to(base).as_posix())
    if not kind or norm(b) in ['generic','unknown','brandunknown','cisbox','universal','hotels','oneforall']:continue
    brand=b.replace('_',' ').strip()
    brand=brands.setdefault(norm(b),brand.title() if brand.islower() else brand)
    model=re.sub('^'+re.escape(b)+r'[ _-]+','',file.stem,flags=re.I).replace('_',' ').strip(' .') or 'Standard'
    if kind=='Projector' and re.search(r'screen(?!play)|lift',b+model,re.I):continue
    if re.search(r'laser.pointer|heater|fireplace|ceiling.lift|purifier|humidifier', b+model,re.I):continue
    source=json.loads(file.read_text())
    keys={}
    for k,v in source.items():
        name=clean(k)
        if not name or not valid(v):continue
        if file.stem=='CANON-RC1_RC5':name='Shutter' if k=='S' else 'Shutter delay'
        if b=='minolta' and k=='POWER':name='Shutter'
        if name in keys and source[keys[name]]!=v:name+=' (2)'
        keys.setdefault(name,k)
    signature=(kind,brand,tuple(sorted(set(source[k] for k in keys.values()))))
    if len(signature[-1])<(1 if kind=='Camera' else 2) or signature in seen:continue
    seen.add(signature)
    if (kind,brand,model) in labels:model+=' · Alternate'
    while (kind,brand,model) in labels:model+=' II'
    labels.add((kind,brand,model))
    data=gzip.compress(json.dumps(dict(source=source,keys=keys),separators=(',',':')).encode(),mtime=0)
    if len(chunk)+len(data)>380000:pack()
    index.append(['open/'+file.relative_to(base).as_posix(),kind,brand,model,number,len(chunk),len(data),len(keys)])
    chunk.extend(data)
if chunk:pack()
(out/'index.gz').write_bytes(gzip.compress(json.dumps(index).encode(),mtime=0))
print(len(index),sum(x[-1] for x in index),number)
for k in sorted(set(x[1] for x in index)):
    items=[x for x in index+legacy if x[1]==k]
    print(k,len(items),len(set(x[2] for x in items)))
