import re, sys, html
src = open(sys.argv[1], encoding='utf-8').read()
def block(name):
    m = re.search(r'const %s = \[(.*?)\n    \];' % name, src, re.S)
    return re.findall(r"\{ id: '([^']+)', label: '([^']+)', paths: '([^']*)' \}", m.group(1))
def num(v): 
    f=float(v); return ('%g' % f)
def attrs(s): return dict(re.findall(r'([\w-]+)="([^"]*)"', s))
def rect(a):
    x,y,w,h=[float(a[k]) for k in ('x','y','width','height')]; r=float(a.get('rx',0))
    if not r: return f'M{num(x)} {num(y)}h{num(w)}v{num(h)}h{num(-w)}z'
    return (f'M{num(x+r)} {num(y)}H{num(x+w-r)}A{num(r)} {num(r)} 0 0 1 {num(x+w)} {num(y+r)}V{num(y+h-r)}'
            f'A{num(r)} {num(r)} 0 0 1 {num(x+w-r)} {num(y+h)}H{num(x+r)}A{num(r)} {num(r)} 0 0 1 {num(x)} {num(y+h-r)}'
            f'V{num(y+r)}A{num(r)} {num(r)} 0 0 1 {num(x+r)} {num(y)}z')
def circle(a):
    cx,cy,r=[float(a[k]) for k in ('cx','cy','r')]
    return f'M{num(cx-r)} {num(cy)}a{num(r)} {num(r)} 0 1 0 {num(2*r)} 0a{num(r)} {num(r)} 0 1 0 {num(-2*r)} 0z'
def pts(a,close):
    p=a['points'].replace(',',' ').split(); xy=[(p[i],p[i+1]) for i in range(0,len(p),2)]
    d='M'+' L'.join(f'{x} {y}' for x,y in xy)
    return d+('z' if close else '')
COL={'#F5A02B':'a','#0F1E4A':'i','none':'n'}
out=[]
for name in ('CATEGORY_ICONS','UI_ICONS'):
    for id_,label,paths in block(name):
        parts=[]
        for tag,body in re.findall(r'<(\w+)\s([^>]*?)/?>', paths):
            a=attrs(body)
            d={'rect':rect,'circle':circle,'line':lambda a:f"M{a['x1']} {a['y1']}L{a['x2']} {a['y2']}",
               'polyline':lambda a:pts(a,False),'polygon':lambda a:pts(a,True),'path':lambda a:a['d']}[tag](a)
            f=('k' if a.get('fill')=='#0F1E4A' and a.get('stroke')=='none' else COL[a.get('fill','none')]); s='k' if a.get('stroke')=='#0F1E4A' else COL[a.get('stroke','#0F1E4A')]
            w=float(a.get('stroke-width',1.75)); dash='stroke-dasharray' in a
            kind=f+s+('d' if dash else '')
            parts.append((d,kind,w))
        out.append((name,id_,label,parts))
lines=["/// Generated from the PayDay design-system spec (54 icons, 24-unit grid, 1.75 stroke).",
"/// Each part: SVG path, kind (fill then stroke: n none, i ink, a accent, k navy ink that stays dark on the accent; trailing d = dashed), stroke width.",
"/// Regenerate with `python3 tool/spec_icons/convert.py tool/spec_icons/design_system_spec.html > lib/spec_icon_data.dart`.",
"const paydaySpecIcons=<String,List<(String,String,double)>>{"]
for name,id_,label,parts in out:
    body=','.join(f"('{d}','{k}',{w:g})" for d,k,w in parts)
    lines.append(f" '{id_}':[{body}],")
lines.append("};")
lines.append("const paydaySpecIconLabels=<String,String>{")
for name,id_,label,parts in out: lines.append(f" '{id_}':'{label.replace(chr(39),chr(92)+chr(39))}',")
lines.append("};")
lines.append("const paydayCategorySpecIds=<String>["+','.join(f"'{i}'" for n,i,l,p in out if n=='CATEGORY_ICONS')+"];")
lines.append("const paydayUiSpecIds=<String>["+','.join(f"'{i}'" for n,i,l,p in out if n=='UI_ICONS')+"];")
print('\n'.join(lines))
print(len(out), file=sys.stderr)
