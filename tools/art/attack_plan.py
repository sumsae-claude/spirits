"""풀·바람 정령 공격 제작 계획표. 게임 데이터(spirits·skills·spirit_previews)를 읽어 docs/higgsfield_attack_plan.html을 만든다.
실행: python3 tools/art/attack_plan.py   (저장소 맨 위에서)"""
import json,base64,io
from PIL import Image
J=lambda n:json.load(open(f'data/{n}.json'))
D,K,P=J('spirits'),J('skills'),J('spirit_previews');D=D.get('spirits',D)
IMG,VID=.75,4.0   # 2026-12-26 조회: 그림 1장, 영상 4초(seedance_2_0_mini 720p)
COST={n:n*(IMG+VID) for n in(1,2,3)}
# 나누기: 1=한 번에(제자리 몸+가까운 효과) 2=몸/효과 따로 3=출발·복귀·효과 따로
R={  # (정령, 기술): (나누기, 묶음, 동작)
('leafkid','leaf_cut'):(2,0,'고개를 흔들어 벚꽃잎을 흩날린다. 꽃잎이 한 장씩 뒤집히며 팔랑인다.'),
('galemouse','gale_glide'):(3,0,'뛰어올라 날개막을 펴고 활공해 스치며 벤다. 뒤에서 날아 돌아와 착지.'),
('thornknight','thorn_lance'):(2,0,'뿔에 신록의 빛을 모아 앞발로 땅을 구르면 초록 물결이 땅을 타고 번진다.'),
('leafwarrior','leaf_cut'):(2,1,'뿔을 크게 휘둘러 꽃보라를 일으키고, 꽃 회오리가 상대를 감싸 터진다.'),
('leafwarrior','leaf_shield'):(2,1,'뿔을 땅에 박으면 끝이 말린 굵은 덩굴 다발이 상대 발밑에서 솟아 휘감는다.'),
('thornknight','leaf_shield'):(2,1,'숲사슴보다 굵은 고목 덩굴과 가시 줄기가 상대를 에워싼다.'),
('typhoonmouse','gale_glide'):(3,1,'망토를 날개처럼 펴고 낮게 돌진해 큰 바람 칼날로 벤다. 벤 자리에 회오리.'),
('typhoonmouse','typhoon_tail'):(2,1,'두 손을 모아 내밀면 거대한 회오리가 상대를 띄워 돌리고 떨어뜨린다.'),
('leafkid','leaf_storm'):(2,1,'제자리에서 빙글 돌며 잎사귀 소용돌이를 일으킨다.'),
('galemouse','air_blade'):(2,1,'꼬리와 팔을 휘둘러 두꺼운 바람 칼날 두 장을 엇갈려 보낸다.'),
('whirlmouse','tail_cyclone'):(1,1,'꼬리를 풍차처럼 돌려 작은 회오리를 일으킨다.'),
('mudball','mud_splash'):(1,2,'볼을 부풀렸다가 후 불어 홀씨를 퍼뜨린다.'),
('mudball','mud_shower'):(2,2,'몸을 부르르 털어 띄운 홀씨가 상대 위에서 비처럼 내린다.'),
('mudlump','mud_splash'):(2,2,'민들레 지팡이를 휘둘러 홀씨 바람을 세차게 불어 보낸다.'),
('mudlump','mud_hug'):(3,2,'바람을 타고 달려들어 지팡이로 크게 한 바퀴 벤다.'),
('mudgiant','mud_hug'):(3,2,'망토를 휘날리며 돌진해 두 번 베고 홀씨가 폭발한다.'),
('mudgiant','mudslide'):(2,2,'지팡이를 내밀어 황금 꽃잎과 홀씨가 섞인 큰 회오리를 쏟아 낸다.'),
('mossturtle','pebble_shot'):(2,2,'뒤로 젖혔다가 도토리를 힘껏 던진다. 맞고 통통 튄다.'),
('mossturtle','moss_bash'):(3,2,'모자를 눌러쓰고 달려가 머리로 들이받고 튕겨 돌아온다.'),
('oaktortoise','rock_slam'):(2,2,'가지 지팡이에서 덩굴이 자라 채찍처럼 크게 후려친다.'),
('oaktortoise','leaf_gale'):(2,2,'지팡이를 휘둘러 낙엽 바람을 휘몰아 보낸다.'),
('worldtortoise','leaf_gale'):(2,2,'수관을 크게 흔들어 숲 전체의 낙엽이 몰아친다.'),
('worldtortoise','worldtree_shell'):(2,2,'가지 팔을 뻗어 초록 숨결을 내뿜고, 상대 둘레에 꽃과 나무가 자란다.'),
('budling','seed_missile'):(1,2,'꽃 방울을 흔들어 음표와 꽃잎이 섞인 소리 물결을 보낸다.'),
('budling','pollen_cloud'):(2,2,'방울을 톡 털어 노란 꽃가루 구름이 상대를 감싼다.'),
('flowerfairy','seed_missile'):(2,2,'방울꽃 지팡이를 울려 소리 물결이 겹겹이 퍼진다.'),
('flowerfairy','petal_blade'):(2,2,'춤추듯 한 바퀴 돌아 보랏빛 꽃바람을 날린다.'),
('gardenqueen','petal_blade'):(2,2,'날개를 펴고 두 바퀴 돌아 여러 색 꽃바람을 크게 휘감아 보낸다.'),
('gardenqueen','garden_bloom'):(2,2,'지팡이를 들면 상대 발밑에 꽃밭이 피어나고 한꺼번에 만개한다.'),
('rockling','pebble_toss'):(3,2,'공처럼 몸을 말아 굴러가 콕콕 찌르고 돌아온다.'),
('rockling','stone_skin'):(3,2,'가시를 세우고 단단히 말아 튀어 올라 내리찍는다.'),
('rockshell','pebble_toss'):(2,2,'등을 튕겨 잎 가시 여러 개를 빠르게 쏜다.'),
('rockshell','shell_slam'):(2,2,'앞발을 내지르며 굵은 가시를 부채꼴로 쏜다.'),
('rockfort','shell_slam'):(2,2,'갑옷을 번쩍이며 은빛 가시를 연달아 쏜다.'),
('rockfort','fortress_quake'):(2,2,'땅을 구르며 포효하면 흰 가시 폭풍이 사방에서 몰아쳐 꽂힌다.'),
('boulder','quake'):(2,2,'두 팔을 돌려 꽃잎을 휘몰아 올린다.'),
('earthgiant','quake'):(2,2,'머리 위 나무를 흔들어 꽃잎 폭풍이 창 전체를 휩쓴다.'),
('batling','bat_bite'):(3,3,'날개를 접고 곤두박질쳐 이마로 받고 비틀거리며 돌아온다.'),
('batling','sonic_cry'):(1,3,'입을 크게 벌려 작은 소리 고리를 낸다.'),
('nightbat','bat_bite'):(3,3,'잔상을 남기며 빠르게 두 번 들이받는다.'),
('nightbat','night_wing'):(2,3,'날개를 펴고 울부짖어 보랏빛 소리 고리가 번개와 함께 커져 간다.'),
('shadowbat','night_wing'):(2,3,'금빛 날개로 큰 소리 고리를 세 겹 연달아 보낸다.'),
('shadowbat','shadow_dive'):(2,3,'날개를 치켜들면 먹구름이 모이고 굵은 번개가 상대에게 떨어진다.'),
('babygriffin','griffin_scratch'):(3,3,'폴짝 달려들어 앞발로 할퀴고 뛰어 돌아온다.'),
('babygriffin','griffin_cry'):(1,3,'가슴을 펴고 날카롭게 울어 바람 물결을 낸다.'),
('galegriffin','griffin_scratch'):(3,3,'날아들어 양발로 엇갈려 할퀸다.'),
('galegriffin','griffin_swoop'):(3,3,'하늘로 솟았다가 창 위에서 내리꽂힌다.'),
('stormgriffin','griffin_swoop'):(3,3,'폭풍을 두르고 내리꽂혀 땅에서 바람이 터진다.'),
('stormgriffin','griffin_talon'):(3,3,'날아올라 폭풍 두른 발톱으로 덮치고, 상대 자리에 회오리가 솟는다.'),
('dragonfly','wing_buzz'):(3,3,'폴짝 뛰어가 앞발로 톡톡 두드린다. 발바닥 무늬와 별.'),
('dragonfly','compound_eye'):(1,3,'몸을 낮추고 눈을 번쩍 빛내 빛 고리로 상대를 굳힌다.'),
('kingdragonfly','wing_buzz'):(3,3,'바람을 타고 달려들어 앞발로 빠르게 연타한다.'),
('kingdragonfly','needle_tail'):(3,3,'공중에서 빙글 돌며 발톱으로 청록 바람을 그린다.'),
('stormdragonfly','needle_tail'):(3,3,'구름을 박차고 세 번 돌며 벤다.'),
('stormdragonfly','storm_wings'):(3,3,'빛나는 발톱으로 크게 할퀴고, 벤 자리에서 회오리가 솟는다.'),
('fluffball','fluff_puff'):(3,3,'통통 뛰어가 솜털째 부딪치고 튕겨 돌아온다.'),
('fluffball','cotton_wrap'):(2,3,'솜털을 부풀려 날리고, 솜이 상대를 포근히 감싼다.'),
('cloudfluff','fluff_puff'):(3,3,'발을 구르다 뿔을 앞세워 돌진한다.'),
('cloudfluff','cloud_bounce'):(3,3,'몸을 말아 구름 공이 되어 굴러가 부딪친다.'),
('skyfluff','cloud_bounce'):(3,3,'더 큰 구름 공이 되어 튀어 올라 짓누른다.'),
('skyfluff','sky_fluff_wind'):(2,3,'앞발을 들어 올리면 거대한 구름이 상대 위로 떨어져 퍼진다.'),
('cloudegg','egg_roll'):(3,3,'깡충 뛰어가 긴 귀로 찰싹 때린다.'),
('cloudegg','thunder_crack'):(2,3,'높이 뛰어올라 귀를 돌려 돌개바람을 떨어뜨린다.'),
('thundercloud','egg_roll'):(3,3,'빠르게 달려들어 두 귀로 연달아 때린다.'),
('thundercloud','zap_kick'):(3,3,'공중에서 몸을 뒤집어 회오리를 두른 발로 찬다.'),
('stormdjinn','zap_kick'):(3,3,'구름을 밟고 솟아 연속으로 차고 마지막에 바람이 터진다.'),
('stormdjinn','storm_lamp'):(2,3,'커다란 귀를 휘둘러 꽃잎과 리본 섞인 큰 바람을 일으킨다.'),
('stormhawk','air_blade'):(2,3,'날개를 크게 휘둘러 두꺼운 바람 칼날을 보낸다.'),
}
FREE=[('pebble','sprout_spin'),('boulder','rock_slam'),('earthgiant','earth_rumble'),('breezebird','feather_whirl'),('stormhawk','gale_rend'),('thundereagle','gale_rend'),('thundereagle','thunder_dive'),('whirlmouse','gust')]
FN={'pebble':'콩','leafkid':'사슴','mudball':'민들레','mossturtle':'참나무','budling':'꽃','rockling':'고슴도치','whirlmouse':'날다람쥐','breezebird':'매','batling':'박쥐','babygriffin':'그리폰','dragonfly':'고양이','fluffball':'구름양','cloudegg':'토끼'}
FAM=[]
for i in FN:
    f=[i]
    while D[f[-1]].get('evolves_to'):f.append(D[f[-1]]['evolves_to'])
    FAM.append(f)
slots={(i,s) for f in FAM for i in f for s in [e['id'] for e in D[i]['skills']]+([D[i]['hidden_skill']] if D[i].get('hidden_skill') else [])}
assert slots==set(R)|set(FREE),(slots-set(R)-set(FREE),(set(R)|set(FREE))-slots)
fire=[i for i,x in D.items() if x['element']=='fire' and i in P and P[i].get('casts') and 'basic' not in P[i]['casts']]
B=[('시험','그림체 기준 정하기. 여기서 통과한 화풍을 뒤 묶음 전부에 쓴다'),('1차','사슴·날다람쥐 나머지'),('2차','풀 정령: 민들레·참나무·꽃·고슴도치·콩'),('3차','바람 정령: 박쥐·그리폰·고양이·구름양·토끼·매')]
c=lambda x:f'{x:g}'
def th(i):
    m=Image.open(f'assets/portraits/{i}.png').convert('RGBA');m.thumbnail((84,84));b=io.BytesIO();m.save(b,'WEBP',quality=80);return base64.b64encode(b.getvalue()).decode()
def sm(q):q=list(q);return len(q),sum(COST[R[k][0]] for k in q),sum(R[k][0] for k in q)
o=[]
w=o.append
tot=sm(R);n_free=len(FREE);basic=39+len(fire)
free_c=sum(COST[n] for n in(2,2,2,1,3,3,3,2));one=COST[1]
cnt={n:sum(1 for k in R if R[k][0]==n) for n in(1,2,3)}
w('''<!doctype html><html lang="ko"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>풀·바람 공격 제작 계획</title><style>
:root{--bg:#f6f4ee;--fg:#23261f;--mut:#676b60;--card:#fff;--ln:#dcd8cc;--c1:#1f7a4d;--c2:#8a5a00;--c3:#b3372b}
@media(prefers-color-scheme:dark){:root{--bg:#181b17;--fg:#eceee6;--mut:#a3a99a;--card:#22261f;--ln:#3a4035;--c1:#6fd39c;--c2:#efb95a;--c3:#ff9184}}
*{box-sizing:border-box}body{margin:0 auto;max-width:900px;padding:20px 14px 60px;background:var(--bg);color:var(--fg);font:15px/1.55 system-ui,"Noto Sans KR",sans-serif;word-break:keep-all}
h1{font-size:24px;margin:0 0 6px}h2{font-size:20px;margin:34px 0 8px}h3{font-size:16px;margin:0}p{margin:6px 0}small,.m{color:var(--mut)}
table{width:100%;border-collapse:collapse;margin:10px 0}th,td{padding:7px 4px;border-bottom:1px solid var(--ln);text-align:left;vertical-align:top}.n{text-align:right;white-space:nowrap;font-variant-numeric:tabular-nums}
section{background:var(--card);border:1px solid var(--ln);border-radius:12px;padding:12px;margin:0 0 12px}.s{display:grid;grid-template-columns:52px 1fr;gap:10px;padding:10px 0;border-top:1px solid var(--ln)}.s img{width:52px;height:52px;object-fit:contain}
.a{margin:0 0 8px}.a b{margin-right:6px}.t{font-size:12px;font-weight:600;white-space:nowrap}.t1{color:var(--c1)}.t2{color:var(--c2)}.t3{color:var(--c3)}.a div{font-size:14px}li{margin:4px 0}ul,ol{padding-left:20px;margin:6px 0}</style>''')
w(f'<h1>풀·바람 공격 제작 계획</h1><p>남은 기술 공격은 <b>{tot[0]}개</b>, 재시도 없이 <b>{c(tot[1])}크레딧</b>입니다. 다시 만드는 몫 30%를 더하면 약 {round(tot[1]*1.3)}크레딧입니다.</p><p class="m">2026-12-26 조회: 잔액 1,057 · 그림 1장 {IMG} · 영상 4초 {c(VID)}. 만들기 직전에 다시 조회하고, 묶음마다 승인을 받은 뒤 시작합니다.</p>')
w('<h2>만드는 순서</h2><table><tr><th>묶음</th><th class="n">공격</th><th class="n">크레딧</th><th class="n">30% 포함</th></tr>')
for b,(n,t) in enumerate(B):
    q=sm(k for k in R if R[k][1]==b);w(f'<tr><td><b>{n}</b><br><small>{t}</small></td><td class="n">{q[0]}</td><td class="n">{c(q[1])}</td><td class="n">{round(q[1]*1.3)}</td></tr>')
w(f'<tr><td><b>합계</b></td><td class="n">{tot[0]}</td><td class="n">{c(tot[1])}</td><td class="n">{round(tot[1]*1.3)}</td></tr></table>')
w(f'<p>아래 두 가지는 합계에 넣지 않았습니다. 위 묶음을 마친 뒤 정하면 됩니다.</p><table><tr><td><b>기본 공격</b><br><small>전용 동작이 없는 풀·바람 39종과 불 {len(fire)}종. 기술보다 작은 효과로 한 번에 만든다</small></td><td class="n">{basic}개</td><td class="n">약 {round(basic*one)}</td></tr><tr><td><b>이미 넣은 무료 공격 다시 만들기</b><br><small>{", ".join(dict.fromkeys(K[s]["name"] for _,s in FREE))}. 새 그림체와 나란히 보고 어긋나면 교체</small></td><td class="n">{n_free}개</td><td class="n">약 {round(free_c)}</td></tr></table>')
w(f'''<h2>나눠서 만드는 방법</h2><table><tr><th>방식</th><th>쓰는 경우</th><th class="n">공격</th><th class="n">1개당</th></tr>
<tr><td class="t t1">한 번에</td><td>제자리에서 가까운 효과만 낸다.<br><small>① 몸과 효과를 함께</small></td><td class="n">{cnt[1]}</td><td class="n">{COST[1]}</td></tr>
<tr><td class="t t2">2단계</td><td>제자리에서 쏘거나 상대 자리에 큰 효과가 생긴다.<br><small>① 몸 동작 → ② 날아가는 효과와 타격</small></td><td class="n">{cnt[2]}</td><td class="n">{COST[2]}</td></tr>
<tr><td class="t t3">3단계</td><td>상대에게 달려들거나 날아간다.<br><small>① 출발과 타격 자세 → ② 돌아와 착지 → ③ 타격 효과</small></td><td class="n">{cnt[3]}</td><td class="n">{COST[3]}</td></tr></table>
<p>각 단계는 시작 그림 1장과 4초 영상 1개입니다. 앞 단계를 확인받고 다음으로 넘어가면, 마음에 안 드는 동작에 뒤 단계 비용을 쓰지 않습니다.</p>
<h2>그림체 기준</h2><ul><li>정령 시트의 그림을 그대로 기준 그림으로 쓴다. 갈색의 또렷한 외곽선, 부드러운 손그림 채색.</li><li>효과도 같은 붓질로 부피 있게 그린다. 가는 선, 네온 빛줄기, 사진 같은 연기는 쓰지 않는다.</li><li>색: 풀은 연두와 진초록에 꽃색, 바람은 옅은 하늘색과 청록에 흰색. 정령 고유색은 하나만 더한다.</li><li>화면은 가로로 긴 21:9, 옆모습, 오른쪽을 본다. 카메라 고정, 단색 배경, 글자와 그림자 없음.</li><li>투사체가 멈춘 그림처럼 보이면 안 된다. 날면서 모양이 바뀌어야 한다.</li><li>몸 전체가 움직여야 한다. 만든 동작은 자르거나 끌지 않고 그대로 쓴다.</li></ul>
<h2>진화 단계별 세기</h2><table><tr><th>단계</th><th>효과 크기</th><th>몸짓과 타격</th></tr><tr><td>1단계</td><td>자기 몸보다 작다</td><td>귀엽고 서툴다. 한 번 톡 맞는다</td></tr><tr><td>2단계</td><td>자기 몸만 하다</td><td>빠르고 정확하다. 두세 번 이어서 맞는다</td></tr><tr><td>3단계</td><td>전투창 높이를 채운다</td><td>기를 모았다가 크게. 상대 자리에서 한 번 더 터진다</td></tr></table><p>같은 기술을 진화형이 이어 쓰면 효과를 새로 만듭니다. 그림만 바꿔 쓰지 않습니다. 숨은 기술은 1단계 정령이 써도 2단계 세기로 만듭니다.</p>
<h2>정령별 동작</h2><p class="m">동작 설명은 시트의 공격 그림과 기술 설명을 바탕으로 한 제안입니다.</p>''')
TN={1:'한 번에',2:'2단계',3:'3단계'}
for f in FAM:
    q=sm(k for k in R if k[0] in f)
    w(f'<section><h3>{FN[f[0]]} 계열 <small>· 남은 공격 {q[0]}개 · {c(q[1])}크레딧</small></h3>')
    for i in f:
        w(f'<div class="s"><img alt="" src="data:image/webp;base64,{th(i)}"><div><p style="margin:0 0 6px"><b>{D[i]["name"]}</b></p>')
        h=D[i].get('hidden_skill')
        for s in [e['id'] for e in D[i]['skills']]+([h] if h else []):
            nm=K[s]['name']+(' <small>숨은 기술</small>' if s==h else '')
            if (i,s) in R:
                n,b,t=R[(i,s)];w(f'<div class="a"><b>{nm}</b><span class="t t{n}">{TN[n]} · {COST[n]}크레딧</span> <small>{B[b][0]}</small><div>{t}</div></div>')
            else:w(f'<div class="a"><b>{nm}</b><small>무료로 만든 동작이 게임에 있음</small></div>')
        w('</div></div>')
    w('</section>')
w('</html>')
open('docs/higgsfield_attack_plan.html','w').write('\n'.join(o))
print(tot,cnt,[sm(k for k in R if R[k][1]==b) for b in range(4)],basic,len(fire),free_c)
