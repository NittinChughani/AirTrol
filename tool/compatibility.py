"""Index related configurations offline. No approximate carrier substitutions."""
from collections import defaultdict
from itertools import combinations
from pathlib import Path
import base64, gzip, json, re

def pulses(data):
    if data.startswith('r'):
        return list(map(int, data[1:].split(',')))
    if data.startswith('b'):
        buf = base64.b64decode(data[1:])
        values, i = [], 4
        while i < 4 + int.from_bytes(buf[2:4], 'little'):
            ticks = buf[i]
            i += 1
            if not ticks:
                ticks = int.from_bytes(buf[i:i+2], 'big')
                i += 2
            values.append(round(ticks*8192/269))
        if not len(values)%2:
            values.pop()
        return [38000] + (values+[30000])*buf[1] + values
    words = [int(x,16) for x in data.split()]
    tick = words[1]*.241246
    hz = round(1e6/tick)
    return [38000 if abs(hz-38000)<350 else hz] + [
        round(x*tick) for x in words[4:len(words) if len(words)%2 else -1]]

def rows():
    for directory in ['remotes','openir']:
        path = Path('assets',directory)
        index = json.loads(gzip.decompress((path/'index.gz').read_bytes())
            if directory=='openir' else (path/'index.json').read_bytes())
        chunks = {}
        for uid, kind, brand, _, number, i, size, _ in index:
            if number not in chunks:
                chunks[number]=(path/f'{number}.gz').read_bytes()
            data = json.loads(gzip.decompress(chunks[number][i:i+size]))
            if directory=='openir':
                data={k:data['source'][v] for k,v in data['keys'].items()}
            yield uid,kind,brand,data
    for uid,brand,_,data in json.loads(Path('assets/cameras.json').read_text()):
        yield uid,'Camera',brand,data

def build():
    groups = defaultdict(list)
    for uid,kind,brand,data in rows():
        actions = set()
        for key,signal in data.items():
            key=re.sub(r'[ ._-]+','',key.lower())
            if key not in ('volumeup','vol+','volup','volumedown','voldown','mute',
                           'menu','home','back','ok','power','on','off','up','left',
                           'down','right','1','2','speed','light','tempup','mode',
                           'channelup','info','play','pause','zoom','shutter','source'):
                continue
            key={'vol+':'volumeup','volup':'volumeup','voldown':'volumedown'}.get(key,key)
            hz,*v=pulses(signal)
            actions.add((key,hz,tuple(round(x/100) for x in v)))
        if len(actions)>1:
            groups[kind].append((uid,brand,actions))
    related=defaultdict(dict)
    for kind, candidates in groups.items():
        for (a,b,first),(x,y,second) in combinations(candidates,2):
            if b==y:continue
            common=first & second
            count=len({item[1:] for item in common})
            if count<2:continue
            for brand,uid in [(b,x),(y,a)]:
                scores=related[kind+'|'+brand]
                scores[uid]=max(count,scores.get(uid,0))
    output={k:sorted(scores,key=lambda uid:(-scores[uid],uid)) for k,scores in related.items()}
    Path('assets/remotes/related.json').write_text(json.dumps(output,separators=(',',':'))+'\n')
    print(len(output),'brand groups with overlapping commands')
if __name__=='__main__':build()
