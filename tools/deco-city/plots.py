# Plots and streets of a city out of its map data, in metres from the middle:  zcat godot/cities/stuttgart.osm.gz | python3 plots.py
import sys,xml.etree.ElementTree as E,math,json,os
la,lo=48.778625,9.17824; kx=111320*math.cos(math.radians(la))
r=E.fromstring(sys.stdin.buffer.read()); N={n.get('id'):((float(n.get('lon'))-lo)*kx,(float(n.get('lat'))-la)*110574) for n in r.iter('node')}; B=[];R=[];W={}
tags=lambda q:{x.get('k'):x.get('v') for x in q.iter('tag')}; some=lambda t:{k:t[k] for k in t if k.startswith('building') or k in('height','name')}
for w in r.iter('way'):
    t=tags(w); n=W[w.get('id')]=[x.get('ref') for x in w.iter('nd') if x.get('ref') in N]; p=[N[i] for i in n]
    if 'building' in t and len(p)>3: B.append(dict(id=int(w.get('id')),p=p[:-1],t=some(t)))
    if p and t.get('area')!='yes' and t.get('highway') in('primary','secondary','tertiary','residential','pedestrian','unclassified','living_street','trunk'): R.append(dict(p=p,k=t['highway'],n=t.get('name'),t=t.get('tunnel')))
for q in r.iter('relation'):
    t=tags(q)
    for m in q.iter('member') if 'building' in t else ():
        n=W.get(m.get('ref'))
        if m.get('role')=='outer' and n and len(n)>3 and n[0]==n[-1]: B.append(dict(id=int(q.get('id')),p=[N[i] for i in n[:-1]],t=some(t)))
json.dump(dict(b=B,r=R),open(os.environ['DECO']+'/st.json','w'))
