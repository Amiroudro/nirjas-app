import re, subprocess, time, unicodedata
from xml.etree import ElementTree
def adb(*args):
    return subprocess.check_output(['adb', *map(str,args)]).decode().strip()
apk='release/app-release.apk'
print(adb('install',apk))
print(adb('shell','am','start','-W','-n','com.nirjas.app/.MainActivity'))
def norm(s):
    return unicodedata.normalize('NFC',s)
def view():
    adb('shell','uiautomator','dump','/sdcard/release.xml')
    xml=adb('exec-out','cat','/sdcard/release.xml')
    return [(norm(e.get('text','')),list(map(int,re.findall(r'\d+',e.get('bounds'))))) for e in ElementTree.fromstring(xml).iter('node') if e.get('text')]
def tap(text):
    for attempt in range(7):
        time.sleep(1)
        rows=view()
        for label, (x,y,r,b) in rows:
            if norm(text) in label and b>y:
                print("Visible",text)
                adb('shell','input','tap',(x+r)//2,(y+b)//2)
                return
        if attempt>=1:
            adb('shell','input','swipe',510,1480,510,410,480)
    raise ValueError('missing '+text+' found '+str([s[:30] for s,_ in rows][:14]))
for label in ('আমার প্রস্তুতি সাজাই','বিষয় বেছে নিন','আমার ব্রিফিং দেখুন'):
    tap(label)
time.sleep(10)
rows=view()
for label,_ in rows:
    if 'প্রশ্ন' in label or '2026-12-18' in label:
        print('Card',label[:85])
tap('দৈনিক সংস্করণ')
tap('English')
time.sleep(6)
rows=view()
print('Reader', [s[:12] for s,_ in rows][:8])
assert any('2026-12-18' in s for s,_ in rows)
assert any('Quiz' in s for s,_ in rows)
assert not any('Offline' in s for s,_ in rows), 'No successful feed refresh'
print('Signed release opened live reader')
tap('Quiz')
time.sleep(1)
assert any('Correct' in s for s,_ in view())
print('Signed release opened practice')
