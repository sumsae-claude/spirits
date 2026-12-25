"""정령 기술표를 데이터에서 뽑아 docs/skill_table.html로 만든다. 실행: python3 tools/skill_table.py"""
import json,re,html
from collections import Counter
load=lambda n:(lambda d:d.get(n,d))(json.load(open(f'data/{n}.json',encoding='utf-8')))
SP,SK=load('spirits'),load('skills');PV=json.load(open('data/spirit_previews.json',encoding='utf-8'))
GAP=int(re.search(r'HIDDEN_SKILL_GAP\s*:?=\s*(\d+)',open('scripts/core/spirit.gd',encoding='utf-8').read())[1])
DRAFT={('leafkid','leaf_cut'),('leafwarrior','leaf_shield'),('thornknight','thorn_lance'),('whirlmouse','gust'),('galemouse','gale_glide'),('typhoonmouse','typhoon_tail')}  # 시안만 있고 게임 미적용
EL={'fire':'불','water':'물','grass':'풀','wind':'바람'};ST={'slow':'느려짐','poison':'독','petrify':'석화','confusion':'혼란','sleep':'수면'}
TXT={'ok':'전용 동작','draft':'시안 있음','old':'만들어야 함','none':'기술 없음'};cnt={e:Counter() for e in EL};noskill=[]
def state(i,a):return 'ok' if a in PV.get(i,{}).get('casts',{}) else 'draft' if (i,a) in DRAFT else 'old'
def cell(e,i,a,lv,hid=False):
    if a is None:cnt[e]['none']+=1;return '<div class="c none"><b>비어 있음</b><i>기술 없음</i></div>'
    s=state(i,a);cnt[e][s]+=1
    if a=='basic':return f'<div class="c {s}"><b>기본 공격</b><small>처음부터</small><i>{TXT[s]}</i></div>'
    k=SK[a];r=f"{k['range_min']}~{k['range_max']}칸" if k['range_min']!=k['range_max'] else f"{k['range_max']}칸";x=k.get('status')
    return f'<div class="c {s}"><b>{html.escape(k["name"])}</b><small>{"히든 " if hid else ""}Lv{lv} · 위력 {k["power"]} · MP {k["mp"]} · {r}{" · "+ST[x["type"]]+" "+str(x["chance"])+"%" if x else ""}</small><i>{TXT[s]}</i></div>'
tgt={s.get('evolves_to') for s in SP.values()};body={e:['',''] for e in EL}
for i,s in SP.items():
    if i in tgt:continue
    fam=[i]
    while SP[fam[-1]].get('evolves_to') in SP:fam.append(SP[fam[-1]]['evolves_to'])
    h=''
    for j in fam:
        q=SP[j];e=q['element'];A=[(x['id'],x['level'],False) for x in q['skills']]
        if q.get('hidden_skill'):A.append((q['hidden_skill'],q['evolve_level']+GAP,True))
        if len(A)<2:noskill.append(q['name']);A.insert(0,(None,0,False))
        assert len(A)==2,j
        h+=f'<div class="s"><h3>{html.escape(q["name"])}'+(f'<span>Lv{q["evolve_level"]}에 진화</span>' if q.get('evolves_to') else '')+'</h3><div class="g">'+cell(e,j,'basic',1)+''.join(cell(e,j,*a) for a in A)+'</div></div>'
    body[s['element']][len(fam)==1]+=f'<section>{h}</section>'
tot=sum(cnt.values(),Counter());row=lambda n,c:f'<tr><th>{n}</th><td>{c["ok"]}</td><td>{c["draft"]}</td><td>{c["old"]}</td><td>{c["none"]}</td></tr>'
out='''<!doctype html><html lang="ko"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>정령 기술표</title><style>
:root{--bg:#f6f4ee;--fg:#23261f;--mut:#676b60;--card:#fff;--ln:#dcd8cc;--ok:#1f7a4d;--dr:#8a5a00;--old:#b3372b}
@media(prefers-color-scheme:dark){:root{--bg:#181b17;--fg:#eceee6;--mut:#a3a99a;--card:#22261f;--ln:#3a4035;--ok:#6fd39c;--dr:#efb95a;--old:#ff9184}}
*{box-sizing:border-box}body{margin:0 auto;max-width:900px;padding:20px 14px 60px;background:var(--bg);color:var(--fg);font:15px/1.5 system-ui,"Noto Sans KR",sans-serif;word-break:keep-all}
h1{font-size:24px;margin:0 0 6px}h2{font-size:20px;margin:34px 0 10px}h4{margin:18px 0 8px;font-size:15px;color:var(--mut)}p{margin:6px 0}
nav{position:sticky;top:0;background:var(--bg);display:flex;gap:8px;padding:10px 0;z-index:1}nav a{flex:1;text-align:center;padding:9px 0;border:1px solid var(--ln);border-radius:8px;color:var(--fg);text-decoration:none;background:var(--card)}
table{width:100%;border-collapse:collapse;margin:12px 0}th,td{padding:7px 4px;border-bottom:1px solid var(--ln);text-align:right;font-variant-numeric:tabular-nums}th:first-child{text-align:left}thead th{font-size:13px;color:var(--mut)}
section{background:var(--card);border:1px solid var(--ln);border-radius:12px;padding:4px 12px 12px;margin:0 0 12px}.s+.s{border-top:1px solid var(--ln);margin-top:12px}h3{font-size:16px;margin:10px 0 7px}h3 span{font-size:12px;font-weight:400;color:var(--mut);margin-left:8px}
.g{display:grid;grid-template-columns:.8fr 1.1fr 1.1fr;gap:10px}.c b{display:block;font-size:14px;line-height:1.35}.c small{display:block;color:var(--mut);font-size:12px;line-height:1.45}.c i{font-style:normal;font-size:12px;font-weight:600}
.ok i{color:var(--ok)}.draft i{color:var(--dr)}.old i,.none i{color:var(--old)}h2{scroll-margin-top:60px}</style>
<h1>정령 기술표</h1><p>정령마다 공격은 <b>기본 공격 1개 + 기술 최대 2개</b>입니다.</p>'''
out+='<table><thead><tr><th>속성</th><th>전용 동작</th><th>시안 있음</th><th>만들어야 함</th><th>기술 없음</th></tr></thead>'+''.join(row(EL[e],cnt[e]) for e in EL)+row('합계',tot)+'</table>'
out+=f'<p><b>만들어야 함</b>은 기술은 있지만 여러 정령이 함께 쓰는 옛 공통 연출로 나오는 것입니다.</p><p><b>히든</b>은 진화 레벨보다 {GAP} 높아질 때까지 진화시키지 않으면 배우는 기술입니다.</p><p><b>기술 없음</b>: {", ".join(noskill)}</p>'
out+='<nav>'+''.join(f'<a href="#{e}">{EL[e]}</a>' for e in EL)+'</nav>'
for e in EL:out+=f'<h2 id="{e}">{EL[e]}</h2><h4>진화하는 정령</h4>{body[e][0]}<h4>진화하지 않는 정령·수호령·동료</h4>{body[e][1]}'
open('docs/skill_table.html','w',encoding='utf-8').write(out+'</html>\n');print({EL[e]:dict(cnt[e]) for e in EL},dict(tot),noskill,GAP)
