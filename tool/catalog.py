"""Build the on-device catalogue. Pass SmartIR, Flipper-IRDB and cutoff roots."""
from pathlib import Path
from xiaomi import decode_xiaomi
from collections import Counter
import base64, gzip, json, re, sys, hashlib
smart, new, cutoff = map(Path,sys.argv[1:])
out = Path("assets/remotes")
index, brands = [], {}
# SmartIR groups televisions, players and audio devices in one folder.
media = {
 'TV': {1000,1001,1002,1003,1020,1040,1042,1043,1060,1061,1062,1063,1064,1065,1080,1100,1180,1181,1240,1260,1300,1340,1440,1600,1620,1640,7020,7060},
 'Receiver': {1120,1121,1122,1123,1500,1520,1660,8100},
 'Soundbar': {1124,1280,1420,1421},
 'Speaker': {1160,1161,1162,1460,1461,1480,1580},
 'Projector': {1360,1540},
 'Set-top box': {1200,1220,1320},
 'Streaming box': {1380,7460},
}
names={'Previouschannel':'Channel down','Nextchannel':'Channel up','Volumeup':'Volume up','Volumedown':'Volume down','Fastforward':'Fast forward','Playpause':'Play / pause','Bassup':'Bass up','Bassdown':'Bass down','Trebleup':'Treble up','Trebledown':'Treble down'}

chunk=bytearray()
number=0
def pack():
    global number
    (out/f"{number}.gz").write_bytes(chunk)
    chunk.clear()
    number+=1
def add(key, kind, brand, model, commands):
    brand=' '.join(brand.replace('_',' ').strip().split())
    brand={'Dalkin':'Daikin','Ggeneral Electric':'General Electric','Grunding':'Grundig','Hyndai':'Hyundai','Fossi Audio':'Fosi Audio','Kanto YU':'Kanto','Mitsubishi Electric Starmex':'Mitsubishi Electric','Mitsubishi Heavy':'Mitsubishi Heavy Industries','Senville (F-native, RG66A2/BGEFU1)':'Senville'}.get(brand,brand)
    if model.lower() in ['unknown','generic','n/a']:model='Code set '+key.split('/')[-1]
    brand=brands.setdefault(re.sub(r'[^a-z0-9]','',brand.lower()),brand)
    if not brand or not model or len(set(commands.values()))<2: return
    raw=json.dumps(commands,ensure_ascii=False,separators=(',',':')).encode()
    data=gzip.compress(raw,mtime=0)
    if len(chunk)+len(data)>480000 and chunk:pack()
    index.append([key,kind,brand,model,number,len(chunk),len(data),len(commands)])
    chunk.extend(data)
def valid(hz,pulses):
    return 30000<=hz<=56000 and 7<=len(pulses)<=2047 and min(pulses)>0 and max(pulses)<=150000 and sum(pulses)<1500000
def broadlink(code):
    b=base64.b64decode(code.strip()+'===')
    if len(b)<8 or b[0]!=38 or b[1]>5:return
    n=int.from_bytes(b[2:4],'little')
    if n>len(b)-4:return
    pos=4
    v=[]
    while pos<4+n:
        ticks=b[pos];pos+=1
        if ticks==0:
            ticks=int.from_bytes(b[pos:pos+2],'big');pos+=2
        v.append(round(ticks*8192/269))
    if len(v)%2==0:v.pop()
    if b[1]:v=(v+[30000])*b[1]+v
    if valid(38000,v):return 'b'+base64.b64encode(b).decode()
def raw(hz,v):
    if valid(hz,v):return 'r'+str(hz)+','+','.join(map(str,v))
def walk(obj,keys=()):
    if isinstance(obj,dict):
        for k,v in obj.items():yield from walk(v,keys+(k,))
    else:yield keys,obj
for file in sorted((smart/'codes').glob('*/*.json')):
    try:obj=json.loads(re.sub(r',\s*([}\]])',r'\1',file.read_text(encoding='utf-8-sig')))
    except ValueError:continue
    kind={'media_player':'Other audio','climate':'Air conditioner','fan':'Fan','light':'Lighting'}[file.parent.name]
    if file.parent.name=='media_player':
        kind=next((category for category,ids in media.items() if int(file.stem) in ids),kind)
    commands={}
    for keys,v in walk(obj.get('commands',{})):
        label=' · '.join(k.replace('_',' ').strip().capitalize() for k in keys if k not in ('default','sources'))
        if label in ('','Reset','?','...','Lock'):continue
        label=names.get(label,label)
        try:
            if obj['commandsEncoding']=='Base64' and isinstance(v,str):data=broadlink(v)
            elif obj['commandsEncoding']=='Raw' and obj.get('supportedController')=='Xiaomi':
                data=raw(38000,decode_xiaomi(v))
            elif obj['commandsEncoding']=='Raw' and isinstance(v,(list,str)):
                data=raw(38000,[abs(int(i)) for i in (v if isinstance(v,list) else re.findall(r'-?\d+',v))])
            else:continue
        except (ValueError,IndexError,TypeError):continue
        if data:commands[label]=data
    models=', '.join(str(x).strip() for x in obj['supportedModels'] if str(x).strip())
    add('s/'+file.parent.name+'/'+file.stem,kind,obj['manufacturer'],models,commands)
kinds={'ACs':'Air conditioner','TVs':'TV','Fans':'Fan','Projectors':'Projector','SoundBars':'Soundbar','Speakers':'Speaker','Air_Purifiers':'Air purifier','Audio_and_Video_Receivers':'Receiver','LED_Lighting':'Lighting','Monitors':'Monitor','CD_Players':'CD player','DVD_Players':'DVD player','Blu-Ray':'Blu-ray','DVB-T':'Set-top box','Streaming_Devices':'Streaming box','Vacuum_Cleaners':'Vacuum','Humidifiers':'Humidifier','TV_Tuner':'Set-top box','VCR':'VCR','MiniDisc':'MiniDisc','Picture_Frames':'Photo frame','Clocks':'Clock','Cable_Boxes':'Set-top box','Touchscreen_Displays':'Monitor'}
def parse(c):
    if c.get('type')=='raw':return raw(int(c['frequency']),list(map(int,c['data'].split())))
    a=int.from_bytes(bytes.fromhex(c['address']),'little')
    b=int.from_bytes(bytes.fromhex(c['command']),'little')
    p=c['protocol']
    if p in ['NEC','NECext','Samsung32']:
        if p=='NECext':
            seq=[a&255,a>>8,b&255,b>>8]
        else:seq=[a,a if p=='Samsung32' else a^255,b,b^255]
        if max(seq)>255:return
        v=[4500 if p=='Samsung32' else 9000,4500]
        for byte in seq:
            for bit in range(8):v.extend([560,1690 if byte&(1<<bit) else 560])
        return raw(38000,v+[560])
    if p in ['SIRC','SIRC15','SIRC20']:
        bits={'SIRC':12,'SIRC15':15,'SIRC20':20}[p]
        word=(a<<7)|b
        v=[2400,600]
        for i in range(bits):v.extend([1200 if word&(1<<i) else 600,600])
        v[-1]+=max(1000,45000-sum(v))
        return raw(40000,(v*3)[:-1])
    if p=='RC5' and a<32 and b<64:
        word=0x3000|(a<<6)|b
        levels=[]
        for i in reversed(range(14)):levels.extend([0,1] if word&(1<<i) else [1,0])
        v=[]
        for mark in levels[1:]:
            if len(v)%2==mark:v[-1]+=889
            else:v.append(889)
        return raw(36000,v)
# Exclude pre-licence captures, including renamed copies and converted collections.
def digest(f):return hashlib.sha256(f.read_bytes().replace(b'\r',b'')).digest()
old={digest(f) for f in cutoff.rglob('*.ir') if '_Converted_' not in f.parts}
for f in sorted(new.rglob('*.ir')):
    path=f.relative_to(new)
    if path.parts[:3]==('Projectors','Sony','Sony RM-PJ30') and len(path.parts)==4:
        category,brand=path.parts[:2]
    elif len(path.parts)==3:
        category,brand,_=path.parts
    else:continue
    if path.parts[0] not in kinds or (cutoff/path).exists() or digest(f) in old:continue
    if brand in ('Hotels','Unknown','Generic','DIY'):continue
    commands={}
    for block in re.split(r'(?m)^name:\s*',f.read_text(errors='replace'))[1:]:
        label=block.splitlines()[0].replace('_',' ').strip()
        if label.lower() in ('','lock','?','...') or re.search('factory|reset|service|erase|hotel|install|unlock|eject|delete|format|secret|test.mode',label,re.I):continue
        try:data=parse(dict(re.findall(r'(?m)^(\w+):[ \t]*(.*)$',block)))
        except (KeyError,ValueError,IndexError):continue
        if data:commands[label]=data
    model=re.sub('^'+re.escape(brand)+r'[ _-]+','',f.stem,flags=re.I).replace('_',' ').strip(' .')
    add('f/'+path.as_posix(),kinds[category],brand,model,commands)
if chunk:pack()
duplicates=Counter(tuple(row[1:4]) for row in index)
for row in index:
    if duplicates[tuple(row[1:4])]>1:
        row[3]+=' · Set '+row[0].split('/')[-1]

(out/'index.json').write_text(json.dumps(index,ensure_ascii=False,separators=(',',':'))+'\n')
print(len(index),len(set(x[2] for x in index)),sum(x[-1] for x in index),number,Counter(x[1] for x in index))

# A searchable list for people checking their model before installing.
builtins=[
    ('Sony','TV','BRAVIA IRCC-IP (Wi-Fi)'),
    ('LG','TV','NEC 04 FB'),
    ('LG','Air conditioner','28-bit cooling'),
    ('Atomberg','Fan','00 F3'),
    ('BenQ','Projector','W1070'),
]
items=builtins+[(b,t,m) for _,t,b,m,*_ in index]
with Path('docs/models.md').open('w',encoding='utf-8') as f:
    print('# AirTrol remote library\n', file=f)
    print('Search by brand, appliance or original remote number. Each row is a candidate profile. Check your model with a test command before saving. Only the BRAVIA IRCC-IP row uses Wi-Fi. The others require an Android infrared emitter.\n',file=f)
    print('| Brand | Category | Model or code family |\n| --- | --- | --- |',file=f)
    for b,t,m in sorted(items,key=lambda x:tuple(v.casefold() for v in x)):
        m=m.replace('|',r'\|').replace('*',r'\*').replace('\n',' ')
        print(f'| {b} | {t} | {m} |',file=f)
