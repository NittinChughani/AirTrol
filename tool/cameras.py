"""Run with Flipper-IRDB commit 677dcea60a8bcfb4071062bbb6bf518768505628 as argument."""
from pathlib import Path
import json,re,sys
cameras=[]
for b, pattern in [('Hayear','HY-5200*'), ('Eakins','Eakins*')]:
    path=next((Path(sys.argv[1])/'Cameras'/b).glob(pattern))
    keys={}
    for block in re.split(r'(?m)^name: ',path.read_text())[1:]:
        label=block.splitlines()[0].replace('_',' ').capitalize()
        if b=='Eakins':label={'Zoom up':'Zoom in','Zoom down':'Zoom out'}.get(label,label)
        if re.search('delete|format|reset|erase',label,re.I):continue
        if 'type: raw' in block:
            pulses=re.search(r'data: (.+)',block)[1].split()
        else:
            if 'protocol: NEC\n' not in block:continue
            a,c=(int(re.search(s+r': (\w+)',block)[1],16) for s in ('address','command'))
            pulses=[9000,4500]
            for byte in [a,255-a,c,255-c]:
                for bit in range(8):pulses.extend([560,1690 if byte&(1<<bit) else 560])
            pulses.append(560)
        keys[label]='r38000,'+','.join(map(str,pulses))
    cameras.append(['camera/'+path.name,b,path.stem.replace('_',' '),keys])
# Sony SIRC20 shutter measurements and Pentax six-bit protocol. See README for references.
def sony(word):
    frame=[2400,600]
    for bit in range(19,-1,-1):
        frame.extend([1200 if word&(1<<bit) else 600,600])
    frame[-1]+=45000-sum(frame)
    return 'r40000,'+','.join(map(str,(frame*3)[:-1]))
cameras.append(['camera/sony-sirc20','Sony','SIRC20 camera',{'Shutter':sony(0xB4B8F),'Shutter delay':sony(0xECB8F)}])
cameras.append(['camera/pentax','Pentax','Remote F',{'Shutter':'r38000,13000,3000,'+','.join(['1000']*13)}])
Path('assets/cameras.json').write_text(json.dumps(cameras,indent=1)+'\n')
