# Renders the pages with headless Chrome. First pass measures the page height and looks for
# text wider than its box; second pass takes the picture.
import os, re, subprocess, sys, tempfile
out = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CH = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
PROBE = """<script>addEventListener('load',async()=>{await document.fonts.ready;const bad=[];
document.querySelectorAll('p,dd,dt,b,span,h1,h2,h3,td,th,li,small').forEach(e=>{const r=e.getBoundingClientRect();if((e.scrollWidth>e.clientWidth+1&&getComputedStyle(e).display!=='inline')||r.right>innerWidth)bad.push(e.tagName+':'+e.textContent.slice(0,30))});
const f=[...document.fonts].map(x=>x.status);document.title='PROBE '+document.body.getBoundingClientRect().height+' '+f.filter(x=>x=='loaded').length+'/'+f.length+' '+JSON.stringify(bad)});</script>"""
def chrome(*a):
    with tempfile.TemporaryDirectory() as d:
        return subprocess.run([CH,'--headless=new','--disable-gpu','--hide-scrollbars','--allow-file-access-from-files','--no-first-run',f'--user-data-dir={d}','--virtual-time-budget=8000',*a],capture_output=True,text=True,timeout=120).stdout
jobs=[('store.html','store.png',1440,2),('privacy.html','privacy.png',1440,2)]+[(f'tools/frame-{i}.html',f'screenshot-{i}.png',1080,1) for i in (1,2,3)]
for src,dst,w,s in jobs:
    p=os.path.join(out,src)
    if not os.path.exists(p): continue
    h=1920
    q=p.replace('.html','.probe.html'); open(q,'w').write(open(p).read().replace('</body>',PROBE+'</body>'))
    dom=chrome(f'--window-size={w},{1920}','--dump-dom','file://'+q); os.remove(q)
    m=re.search(r'<title>(PROBE [^<]*)</title>',dom); info=m.group(1) if m else 'no probe'
    if m and 'frame' not in src: h=int(float(info.split()[1]))+1
    chrome(f'--window-size={w},{h}',f'--force-device-scale-factor={s}',f'--screenshot={os.path.join(out,dst)}','file://'+p)
    print(dst,f'{w}x{h}',info)
