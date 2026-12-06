#!/usr/bin/env python3
"""contrast check of the final visual spec tokens (WCAG 2.x, sRGB). built-in brand uses the fixed values of SpojBuiltIn;
navyOrange and the user themes use a PYTHON MIRROR of deriveSpojColors (Spoj.kt) - if Kotlin changes, change this too.
run: python3 docs/contrast_clanek.py   (writes docs/contrast-clanek-results.txt)"""
import json, re, sys, os
def hx(s): s=s.lstrip('#'); return tuple(int(s[i:i+2],16)/255 for i in (0,2,4))
def lum(c):
    f=lambda v: v/12.92 if v<=0.03928 else ((v+0.055)/1.055)**2.4
    return 0.2126*f(c[0])+0.7152*f(c[1])+0.0722*f(c[2])
def cr(a,b):
    x,y=lum(a),lum(b); return (max(x,y)+0.05)/(min(x,y)+0.05)
def lerp(a,b,t): return tuple(a[i]+(b[i]-a[i])*t for i in range(3))
BLK=(0,0,0); WHT=(1,1,1)
def dk(c,f): return lerp(c,BLK,f)
def over(c,a,b): return lerp(b,c,a)
def best(a,b,on): return a if cr(a,on)>=cr(b,on) else b
BUILT={
 'dark':dict(bg='111A2E',inset='0C1424',card='1D2A44',raised='263655',raisedHigh='31456B',text='F1F5F9',text2='BFCADD',text3='9AA8C0',outline='35496E',outlineStrong='62759A',outlineControl='7083A3',accent='22C55E',accentUi='22C55E',accentPressed='16A34A',accentEdge='15803D',onAccent='052E16',accentText='86EFAC',accentContainer='1B3B33',accentContainerActive='24503F',plate='0C1424',onPlate='22C55E',track='7083A3',thumbOn='052E16',thumbOnIcon='22C55E',focusRing='86EFAC',info='60A5FA',warning='FBBF24',error='F87171',errorContainer='40222F',errorOutline='5B2A38',destructiveFill='DC2626',destructivePressed='B91C1C',destructiveEdge='991B1B',onDestructive='FFFFFF',disabledFill='31456B',disabledText='8D9BB3'),
 'light':dict(bg='F4F7FB',inset='F1F5F9',card='FFFFFF',raised='EAF0F8',raisedHigh='DCE5F1',text='111827',text2='475569',text3='5B6B82',outline='D5DEEA',outlineStrong='7A8AA5',outlineControl='7788A2',accent='22C55E',accentUi='139A43',accentPressed='16A34A',accentEdge='15803D',onAccent='052E16',accentText='166534',accentContainer='DCFCE7',accentContainerActive='BBF7D0',plate='111827',onPlate='22C55E',track='7788A2',thumbOn='052E16',thumbOnIcon='22C55E',focusRing='166534',info='1D4ED8',warning='B45309',error='B91C1C',errorContainer='FEE2E2',errorOutline='FCA5A5',destructiveFill='DC2626',destructivePressed='B91C1C',destructiveEdge='991B1B',onDestructive='FFFFFF',disabledFill='E2E8F0',disabledText='94A3B8')}
def built(m): return {k:hx(v) for k,v in BUILT[m].items()}
def derive(bg,inset,card,raised,rh,text,text2,outline,oc,accent,error,dark):
    base=built('dark' if dark else 'light')
    t3=lerp(text2,card,.25); k=0
    while (cr(t3,raised)<4.5 or cr(t3,card)<4.5) and k<20: t3=lerp(t3,text2,.25); k+=1
    os_=lerp(oc,text2,.15); k=0
    while (cr(os_,bg)<3 or cr(os_,card)<3) and k<20: os_=lerp(os_,text,.12); k+=1
    au=accent; k=0
    while cr(au,card)<3 and k<30: au=dk(au,.06); k+=1
    onA=best(hx('052E16'),WHT,accent)
    ctn=over(accent,.16,card); at=accent; k=0
    while (cr(at,card)<4.5 or cr(at,ctn)<4.5) and k<40: at=lerp(at,WHT,.08) if dark else dk(at,.08); k+=1
    plate=inset if dark else text
    onp=accent if cr(accent,plate)>=3 else at
    if cr(onp,plate)<3: onp=bg
    tio=at if cr(at,onA)>=3 else text
    df=error; od=best(WHT,hx('111827'),df); k=0
    while cr(od,df)<4.5 and k<30: df=dk(df,.06); od=best(WHT,hx('111827'),df); k+=1
    dfill=rh
    pf=.12
    while pf>0 and cr(onA,accent)>=4.5 and cr(onA,dk(accent,pf))<4.5: pf-=.02
    ea=.16
    while ea>.06 and cr(error,over(error,ea,card))<4.5: ea-=.02
    return dict(bg=bg,inset=inset,card=card,raised=raised,raisedHigh=rh,text=text,text2=text2,text3=t3,outline=outline,outlineStrong=os_,outlineControl=oc,accent=accent,accentUi=au,accentPressed=dk(accent,max(pf,0)),accentEdge=dk(accent,.28),onAccent=onA,accentText=at,accentContainer=over(accent,.16,card),accentContainerActive=over(accent,.22,card),plate=plate,onPlate=onp,track=oc,thumbOn=onA,thumbOnIcon=tio,focusRing=at,info=base['info'],warning=base['warning'],error=error,errorContainer=over(error,ea,card),errorOutline=over(error,.32,card),destructiveFill=df,destructivePressed=dk(df,.12),destructiveEdge=dk(df,.28),onDestructive=od,disabledFill=dfill,disabledText=lerp(dfill,t3,.55))
def user(c,dark):  # mirror of CustomThemes.scheme (schema 1)
    bg=hx(c['background']); s=hx(c['surface']); t=hx(c['text']); a=hx(c['accent']); b=hx(c['border']); ic=hx(c['icons'])
    err=max([hx('F87171'),hx('B91C1C')],key=lambda e:cr(e,s))
    return derive(bg,bg,s,lerp(s,t,.06),lerp(s,t,.10),t,ic,lerp(s,b,.5),b,a,err,dark)
PAIRS=[('text','bg',4.5),('text','card',4.5),('text','raised',4.5),('text2','card',4.5),('text2','raised',4.5),('text3','card',4.5),('text3','raised',4.5),('text3','inset',4.5),('accentText','card',4.5),('accentText','accentContainer',4.5),('text','accentContainerActive',4.5),('accentText','accentContainerActive',3),('onAccent','accent',4.5),('onAccent','accentPressed',4.5),('onDestructive','destructiveFill',4.5),('onDestructive','destructivePressed',4.5),('error','card',4.5),('error','errorContainer',4.5),('info','card',4.5),('warning','card',4.5),('onPlate','plate',3),('onAccent','accentUi',3),('thumbOn','accentUi',3),('thumbOnIcon','thumbOn',3),('outlineControl','card',3),('outlineControl','bg',3),('outlineControl','inset',3),('outlineStrong','card',3),('outlineStrong','bg',3),('track','card',3),('accentUi','card',3),('accentUi','bg',3),('focusRing','card',3),('focusRing','bg',3),('accentText','bg',4.5),('accentText','raised',4.5),('accentUi','inset',3),('disabledText','disabledFill',3)]
def run(name,tok,out):
    fails=[]
    for a,b,need in PAIRS:
        v=cr(tok[a],tok[b]); ok=v>=need
        if not ok: fails.append((a,b,v,need))
        out.append(f"  {a:<22}{b:<24}{v:6.2f}  need {need}  {'ok' if ok else 'FAIL'}")
    out.append(f"  => {name}: {len(PAIRS)-len(fails)}/{len(PAIRS)} ok" + ("" if not fails else "; fails: "+", ".join(f"{a} on {b} {v:.2f}<{n}" for a,b,v,n in fails)))
    return fails
out=[]; summary=[]
here=os.path.dirname(os.path.abspath(__file__))
sets=[('brand dark (built-in values)',built('dark')),('brand light (built-in values)',built('light'))]
# navyOrange: parsed from Palette.kt, derived like any non-brand theme
pal=open(os.path.join(here,'..','proxylink-android/app/src/main/java/dev/proxylink/ui/theme/Palette.kt'),encoding='utf-8').read()
i=pal.index('val navyOrange'); body=pal[i:]
def sc(block):
    g=lambda n: hx(re.search(n+r' = Color\(0xFF([0-9A-Fa-f]{6})\)',block).group(1))
    return g
parts=re.split(r'scheme = (darkColorScheme|lightColorScheme)\(',body)
for kind,blk in ((parts[1],parts[2]),(parts[3],parts[4])):
    g=sc(blk.split('inverseSurface')[0]); dark=kind=='darkColorScheme'
    sets.append((f"navyOrange {'dark' if dark else 'light'} (derived, mirror)",derive(g('background'),g('surfaceContainerLowest'),g('surfaceContainer'),g('surfaceContainerHigh'),g('surfaceContainerHighest'),g('onSurface'),g('onSurfaceVariant'),g('outlineVariant'),g('outline'),g('primary'),g('error'),dark)))
for f in ('sample-theme.json','sample-theme-2.json'):
    j=json.load(open(os.path.join(here,f),encoding='utf-8'))
    if j.get('schema') in (1,2) and 'dark' in j:
        for m in ('dark','light'):
            if m in j: sets.append((f"{f} {m} (derived, mirror)",user(j[m],m=='dark')))
total=0
for name,tok in sets:
    out.append(name); total+=len(run(name,tok,out))
txt="\n".join(out); open(os.path.join(here,'contrast-clanek-results.txt'),'w',encoding='utf-8').write(txt+"\n"); print(txt)
