"""정령 크기·공격 제작 계획표. 게임 데이터를 읽어 docs/higgsfield_attack_plan.html과 docs/spirit_size_tiers.json을 만든다.
실행: python3 tools/art/attack_plan.py   (저장소 맨 위에서)"""
import json,base64,io,os,collections
from PIL import Image
J=lambda n:json.load(open(f'data/{n}.json'))
D,K,P=J('spirits'),J('skills'),J('spirit_previews');D=D.get('spirits',D)
IMG,VID=.75,4.0   # 2026-12-26 조회: 그림 1장, 영상 4초(seedance_2_0_mini 720p)
CLIP=IMG+VID
# ── 1. 크기 등급 (진화 순서대로)
TARGET={1:62,2:76,3:92,4:110}   # 전투창에서 몸이 차지하는 넓이의 제곱근(px)
TIER={'emberbean':(1,1,2),'ashfox':(2,2,3),'cindernewt':(1,2,4),'torchimp':(2,2,3),'glowfairy':(1,1,2),'matchkid':(1,2,2),
'dewdrop':(1,2,3),'mistwhale':(3,4,4),'jellykid':(1,2,3),'tadpole':(1,2,3),'gatoregg':(1,3,4),'minnow':(1,3,4),
'pebble':(1,1,3),'mossturtle':(1,2,4),'budling':(1,1,2),'rockling':(1,2,3),'mudball':(1,2,2),'leafkid':(2,3,4),
'breezebird':(1,2,3),'whirlmouse':(1,1,2),'cloudegg':(1,1,2),'fluffball':(2,3,3),'batling':(1,2,2),'babygriffin':(2,3,4),'dragonfly':(1,2,2)}
# 등급은 진화 단계가 아니라 생김새로 정한다(사용자 결정). 진화 전과 등급이 같으면 6%만 키운다.
def target(f,n):return round(TARGET[TIER[f][n]]*(1.06 if n and TIER[f][n]==TIER[f][n-1] else 1))
FN={'emberbean':'불씨콩','ashfox':'여우','cindernewt':'도롱뇽','torchimp':'깨비','glowfairy':'불나비','matchkid':'마법사','dewdrop':'물방울','mistwhale':'고래','jellykid':'해파리','tadpole':'개구리','gatoregg':'악어','minnow':'물고기·용',
'pebble':'새싹콩','leafkid':'사슴','mudball':'민들레','mossturtle':'참나무','budling':'꽃','rockling':'고슴도치','whirlmouse':'날다람쥐','breezebird':'매','batling':'박쥐','babygriffin':'그리폰','dragonfly':'고양이','fluffball':'구름양','cloudegg':'토끼'}
def fam(i):
    f=[i]
    while D[f[-1]].get('evolves_to'):f.append(D[f[-1]]['evolves_to'])
    return f
# ── 3·5. 남은 기술: (정령, 기술): (나누기, 묶음, 동작). 나누기 1=한 번에 2=몸/효과 3=출발·복귀·효과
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

# 효과는 무료로 그리고 몸만 힉스필드로 만드는 것: 잔 알갱이가 날아가거나, 몸으로 부딪쳐 타격 효과만 필요한 공격
FREE_FX={('mudball','mud_shower'),('mudlump','mud_splash'),('mossturtle','pebble_shot'),('oaktortoise','leaf_gale'),('budling','pollen_cloud'),('flowerfairy','seed_missile'),('rockshell','pebble_toss'),('rockshell','shell_slam'),('rockfort','shell_slam'),('boulder','quake'),('leafkid','leaf_storm'),
('mossturtle','moss_bash'),('rockling','pebble_toss'),('rockling','stone_skin'),('batling','bat_bite'),('nightbat','bat_bite'),('babygriffin','griffin_scratch'),('galegriffin','griffin_scratch'),('dragonfly','wing_buzz'),('kingdragonfly','wing_buzz'),('fluffball','fluff_puff'),('cloudfluff','fluff_puff'),('cloudfluff','cloud_bounce'),('cloudegg','egg_roll'),('thundercloud','egg_roll')}
PAT=[('달려들어 때리기·베기','몸을 낮춰 힘을 모음 → 돌진 → 닿는 순간 살짝 멈칫하고 타격 → 튕기듯 돌아와 착지','mud_hug moss_bash bat_bite griffin_scratch wing_buzz needle_tail storm_wings fluff_puff egg_roll zap_kick griffin_talon'),
('날아서 스치기·내리꽂기','솟구침 → 빠르게 활공하거나 급강하 → 지나가며 타격 → 뒤에서 날아 돌아와 착지','gale_glide griffin_swoop'),
('굴러서 부딪치기','몸을 말아 제자리에서 돌기 → 굴러감 → 부딪쳐 튕김 → 되굴러 와 몸을 폄','cloud_bounce rockling:pebble_toss stone_skin'),
('바람에 실어 날리기','뒤로 젖혀 힘을 모음 → 크게 휘두름 → 물결치듯 번지며 날아감 → 상대를 휩쓸고 흩어짐','leaf_cut mud_splash leaf_gale worldtree_shell petal_blade quake storm_lamp'),
('쏘기·던지기','겨눔 → 던지거나 쏨 → 돌면서 날아감 → 맞고 튀거나 부서짐','pebble_shot rockshell:pebble_toss shell_slam air_blade'),
('소리·빛·땅 물결','숨을 들이쉼 → 울거나 구름 → 고리나 물결이 점점 커지며 나아감 → 상대를 흔들고 사라짐','seed_missile sonic_cry night_wing griffin_cry compound_eye thorn_lance'),
('덩굴과 꽃이 솟기','땅이나 지팡이에 힘을 넣음 → 상대 쪽에서 자라남 → 휘감거나 후려침 → 시들며 사라짐','leaf_shield rock_slam garden_bloom'),
('위에서 떨어지기','하늘로 힘을 올림 → 상대 위에 모임 → 떨어짐 → 바닥에서 퍼짐','mud_shower shadow_dive sky_fluff_wind thunder_crack'),
('회오리·감싸기','몸을 돌리거나 두 손을 모음 → 회오리나 구름이 상대를 감쌈 → 조이거나 띄움 → 터지며 풀림','typhoon_tail leaf_storm tail_cyclone mudslide fortress_quake pollen_cloud cotton_wrap')]
def pat(k):
    for n,(_,_,l) in enumerate(PAT):
        l=l.split()
        if k[1] in l or ':'.join(k) in l:return n
    raise SystemExit(k)
# ── 2. 기본 공격 시안 (진화 순서대로). 제자리 짧은 동작 + 작은 효과
BASIC={
'emberbean':('폴짝 뛰며 머리 불꽃을 튕겨 불똥 하나를 톡','주먹을 내질러 주먹만 한 불덩이','날개를 한 번 털어 햇살 깃 두 개'),
'cindernewt':('꼬리 끝을 탁 쳐서 불씨 하나','턱을 딱 부딪쳐 용암 방울 두 개','앞발로 내리쳐 작은 용암 튐'),
'glowfairy':('엉덩이 불빛을 깜빡여 빛 방울 하나','날개를 한 번 접었다 펴 불꽃 가루 한 줌','한 바퀴 돌아 불꽃 깃 세 개'),
'matchkid':('성냥으로 콕 찔러 작은 불꽃','지팡이를 톡 쳐서 불꽃 별 하나','손짓으로 작은 불 구슬 두 개'),
'pebble':('머리 새싹을 앞으로 까딱해 찰싹','짧은 덩굴손으로 한 번 찰싹','뿌리 주먹을 내질러 잎이 튐'),
'mossturtle':('모자를 콩 들이밀기','가지 지팡이로 한 번 휘둘러 잎이 튐','굵은 가지 팔로 묵직하게 내려치기'),
'budling':('꽃 방울로 콩 두드리며 딸랑','방울꽃 지팡이로 톡 쳐서 꽃잎 몇 장','꽃 지팡이를 휘둘러 작은 꽃송이 하나'),
'rockling':('코를 킁 하고 등 가시로 콕','앞발로 할퀴며 잎 가시 튐','갑옷 앞발로 묵직하게 할퀴기'),
'mudball':('통통 튀며 배로 밀어 홀씨 두세 개','민들레 지팡이로 톡 쳐서 홀씨 퐁','지팡이를 돌려 쳐서 금빛 꽃잎 튐'),
'leafkid':('앞발로 콩 차기','뿔로 한 번 받기','큰 뿔로 쳐올려 신록 잎이 튐'),
'breezebird':('부리로 콕 쪼기','날개로 한 번 후려치기','발톱으로 할퀴며 깃털 튐'),
'whirlmouse':('꼬리로 찰싹','앞발로 두 번 할퀴기','꼬리를 크게 돌려 쳐서 바람 튐'),
'cloudegg':('앞발로 콩 치기','뒷발로 한 번 차기','귀 끝으로 튕겨 바람 한 줄기 뭉치'),
'fluffball':('머리로 콩 밀기','뿔로 한 번 받기','앞발을 굴러 작은 구름 퐁'),
'batling':('날개 끝으로 톡','송곳니로 콱 물기','날개로 후려쳐 정전기 파직'),
'babygriffin':('부리로 콕 쪼기','앞발로 한 번 할퀴기','부리로 찍고 깃털 튐'),
'dragonfly':('코로 콩 부딪치기','꼬리로 찰싹','앞발로 한 번 할퀴어 바람 조각 튐')}
# ── 4. 이미 있는 공격 중 그림체를 맞출 것: (정령, 기술): (영상 수, 까닭)
REDO={('boulder','rock_slam'):(2,'덩굴이 가는 선 하나로 보인다'),('stormhawk','gale_rend'):(3,'바람 칼날이 가늘다'),('thundereagle','gale_rend'):(3,'질풍매와 효과가 같아 진화한 느낌이 없다'),
('cindernewt','magma_tail'):(1,'몸을 비틀지 않고 효과만 돈다'),('heavenfox','heaven_descent'):(1,'곧은 빛줄기 하나로 보인다'),('tidesprite','water_lance'):(1,'물이 가는 막대처럼 보인다'),
('abysswhale','tidal_crash'):(1,'파도가 색종이처럼 평평하다'),('oceanwhale','tidal_crash'):(1,'파도가 평평하고 물마루가 떨어져 있다'),('mistwhale','mist_breath'):(1,'안개가 뿌옇게 번져 형태가 없다'),
('babygator','current_slash'):(1,'네온색 외곽선이 튄다'),('swampgator','swamp_crush'):(1,'네온색 외곽선이 튄다')}
KEEP=[('froggeneral','frog_slash'),('froggeneral','lance_charge'),('abysswhale','water_lance'),('minnow','scale_flash')]
FREE=[('pebble','sprout_spin'),('boulder','rock_slam'),('earthgiant','earth_rumble'),('breezebird','feather_whirl'),('stormhawk','gale_rend'),('thundereagle','gale_rend'),('thundereagle','thunder_dive'),('whirlmouse','gust')]
GW=[i for i in FN if D[i]['element'] in('grass','wind')]
ORDER=[i for e in('grass','wind','fire','water') for i in FN if D[i]['element']==e]
sk=lambda i:[e['id'] for e in D[i]['skills']]+([D[i]['hidden_skill']] if D[i].get('hidden_skill') else [])
need={(i,s) for f in ORDER for i in fam(f) for s in sk(i) if s not in P.get(i,{}).get('casts',{})}
mine={('leafkid','leaf_cut'),('leafwarrior','leaf_cut'),('leafwarrior','leaf_shield'),('thornknight','leaf_shield'),('galemouse','gale_glide'),('typhoonmouse','gale_glide')}
assert need|mine==set(R),(need|mine)^set(R)
nob={i for f in ORDER for i in fam(f) if 'basic' not in P.get(i,{}).get('casts',{})}
assert nob=={i for f in BASIC for i in fam(f)}
assert set(FREE_FX)<=set(R) and all(R[k][0]>1 for k in FREE_FX)
clips=lambda k:R[k][0]-(k in FREE_FX)
c=lambda x:f'{x:g}'
r0=lambda x:int(x+.5)
nm=lambda k:K[k[1]]['name']
pf=lambda i,g:f'assets/spirit_previews/{i}/{g}.webp'
def area(m):return sum(m.split()[3].point(lambda v:v>60 and 1).histogram()[1:2])**.5
def cur(i):
    if os.path.exists(pf(i,'duel_idle')):m=Image.open(pf(i,'duel_idle')).convert('RGBA')
    else:m=Image.open(pf(i,'portrait') if os.path.exists(pf(i,'portrait')) else f'assets/portraits/{i}.png').convert('RGBA').resize((112,112),1)   # 게임과 같은 우선순위
    return m.crop(m.split()[3].point(lambda v:255*(v>60)).getbbox())
def uri(m,q=80):b=io.BytesIO();m.save(b,'WEBP',quality=q);return 'data:image/webp;base64,'+base64.b64encode(b.getvalue()).decode()
def row(l,Z,H):
    l=[m.resize((max(1,int(m.width*Z)),max(1,int(m.height*Z))),1) for m in l];W=680
    gap=(W-sum(m.width for m in l))/4;o=Image.new('RGBA',(W,H));x=gap
    for m in l:o.alpha_composite(m,(int(x),H-m.height-6));x+=m.width+gap
    return o
sizes={}
for f in ORDER:
    for n,i in enumerate(fam(f)):
        m=cur(i);a=area(m);t=TIER[f][n];sizes[i]={'name':D[i]['name'],'tier':t,'now':r0(a),'target':target(f,n),'scale':round(target(f,n)/a,2),'_m':m}
bad=[f for f in ORDER if any(sizes[b]['now']<sizes[a]['now']-1 for a,b in zip(fam(f),fam(f)[1:]))]
json.dump({'기준':'전투창에서 몸이 차지하는 넓이의 제곱근(px)','등급 목표':TARGET,'정령':{i:{k:v for k,v in s.items() if k!='_m'} for i,s in sizes.items()}},open('docs/spirit_size_tiers.json','w'),ensure_ascii=False,indent='\t')
cA=sum(clips(k) for k in R)*CLIP;cB=len(BASIC)*CLIP;cC=sum(v[0] for v in REDO.values())*CLIP;T=cA+cB+cC
full=sum(R[k][0] for k in R)*CLIP
o=[];w=o.append
w("""<!doctype html><html lang="ko"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>정령 크기와 공격 제작 계획</title><style>
:root{--bg:#f6f4ee;--fg:#23261f;--mut:#676b60;--card:#fff;--ln:#dcd8cc;--h:#8a5a00;--f:#1f7a4d;--st:#dfe5d6}
@media(prefers-color-scheme:dark){:root{--bg:#181b17;--fg:#eceee6;--mut:#a3a99a;--card:#22261f;--ln:#3a4035;--h:#efb95a;--f:#6fd39c;--st:#3a4437}}
*{box-sizing:border-box}body{margin:0 auto;max-width:900px;padding:20px 14px 60px;background:var(--bg);color:var(--fg);font:15px/1.55 system-ui,"Noto Sans KR",sans-serif;word-break:keep-all}
h1{font-size:24px;margin:0 0 6px}h2{font-size:20px;margin:36px 0 8px}h3{font-size:16px;margin:0}p{margin:6px 0}small,.m{color:var(--mut)}
table{width:100%;border-collapse:collapse;margin:10px 0}th,td{padding:7px 4px;border-bottom:1px solid var(--ln);text-align:left;vertical-align:top}.n{text-align:right;white-space:nowrap;font-variant-numeric:tabular-nums}
section{background:var(--card);border:1px solid var(--ln);border-radius:12px;padding:12px;margin:0 0 12px}.st{background:var(--st);border-radius:8px;margin:6px 0 2px}.st img{display:block;width:100%;max-width:440px;margin:0 auto}
.g{display:grid;grid-template-columns:repeat(3,1fr);text-align:center;font-size:13px;line-height:1.4;max-width:440px;margin:0 auto}.g b{display:block}.h{color:var(--h)}.f{color:var(--f)}.k{font-size:13px;font-weight:600;white-space:nowrap}ul{padding-left:18px;margin:6px 0}li{margin:5px 0}</style>""")
w(f'<h1>정령 크기와 공격 제작 계획</h1><p>모두 만들면 <b>{c(T)}크레딧</b>, 다시 만드는 몫 30%를 더하면 약 <b>{r0(T*1.3)}크레딧</b>입니다. 2026-12-26 잔액은 1,057입니다.</p><p class="m">진화하는 25계열 75종 기준. 게임은 아직 바꾸지 않았고 크레딧도 쓰지 않았습니다.</p>')
w(f'<h2>1. 정령 크기</h2><p><b>2026-12-26 게임에 적용했습니다.</b> 적용 전에는 모든 그림이 같은 칸에 꽉 차게 들어가 있어, 25계열 중 <b>{len(bad)}계열</b>에 진화하면 오히려 작아지는 단계가 있었습니다. 등급은 진화 단계가 아니라 생김새로 정했습니다. 1단계도 클 수 있고 3단계도 작을 수 있습니다. 진화 전과 등급이 같으면 조금만(6%) 커집니다.</p><table><tr><th>등급</th><th class="n">기준</th><th>해당 정령</th></tr>')
for t,l in((1,'작음'),(2,'보통'),(3,'큼'),(4,'아주 큼')):
    q=[s['name'] for s in sizes.values() if s['tier']==t];w(f'<tr><td style="white-space:nowrap"><b>{t}</b> {l}</td><td class="n">{TARGET[t]}</td><td>{len(q)}종<br><small>{", ".join(q)}</small></td></tr>')
w('</table><p class="m">기준 숫자는 전투창에서 몸이 차지하는 넓이로 잰 크기입니다. 날개나 꼬리가 긴 정령도 몸집끼리 비교됩니다. 지도에서는 칸을 넘지 않게 등급 차이를 줄여 적용합니다.</p>')
EL={'grass':'풀','wind':'바람','fire':'불','water':'물'}
for f in ORDER:
    F=fam(f);A=[sizes[i]['_m'] for i in F];B=[m.resize((int(m.width*sizes[i]['scale']),int(m.height*sizes[i]['scale'])),1) for i,m in zip(F,A)]
    Z=min(1.1,640/max(sum(m.width for m in l) for l in(A,B)));H=int(max(m.height for m in A+B)*Z)+14;a,b=row(A,Z,H),row(B,Z,H)
    w(f'<section><h3>{EL[D[f]["element"]]} · {FN[f]} 계열</h3><small>적용 전</small><div class="st"><img alt="지금 크기" src="{uri(a)}"></div><small>적용 후</small><div class="st"><img alt="정리 후 크기" src="{uri(b)}"></div><div class="g">'+''.join(f'<span><b>{sizes[i]["name"]}</b>{sizes[i]["tier"]}등급<br><small>{sizes[i]["now"]} → {sizes[i]["target"]}</small></span>' for i in F)+'</div></section>')
w(f'<h2>2. 기본 공격 시안 {len(nob)}개</h2><p>제자리에서 짧게 움직이고, 효과는 기술보다 작게 합니다. 가까운 상대에게는 타격 효과만 붙입니다. 한 계열 3종을 한 영상에 나란히 담아 비용을 줄입니다.</p>')
for f in [x for x in ORDER if x in BASIC]:
    w(f'<section><h3>{FN[f]} 계열</h3><ul>'+''.join(f'<li><b>{D[i]["name"]}</b> {t}</li>' for i,t in zip(fam(f),BASIC[f]))+'</ul></section>')
w(f'<h2>3. 기술 공격 패턴</h2><p>아직 없거나 다시 만들기로 한 {len(R)}개를 {len(PAT)}가지 움직임으로 묶었습니다. 같은 묶음은 같은 순서로 움직이고, 정령마다 몸짓과 효과를 다르게 합니다.</p>')
for n,(t,d,_) in enumerate(PAT):
    q=[k for f in ORDER for i in fam(f) for k in [(i,s) for s in sk(i)] if k in R and pat(k)==n]
    w(f'<section><h3>{t} <small>{len(q)}개</small></h3><p>{d}</p><ul>'+''.join(f'<li><b>{D[k[0]]["name"]} · {nm(k)}</b><br>{R[k][2]}</li>' for k in q)+'</ul></section>')
w("""<h2>4. 그림체 기준</h2><ul><li><b>정령</b> 시트 원화 그대로. 갈색의 또렷한 외곽선과 부드러운 손그림 채색.</li><li><b>효과</b> 정령과 같은 붓질로 부피 있게. 가는 선, 네온색 외곽선, 곧은 빛줄기, 뿌연 연기는 쓰지 않는다.</li><li><b>색</b> 풀은 연두와 진초록에 꽃색, 바람은 하늘색과 청록에 흰색, 불은 주황과 노랑, 물은 파랑과 청록에 흰 거품. 정령 고유색은 하나만 더한다.</li><li><b>타격 효과</b> 속성마다 한 가지 모양을 정해 모든 정령이 함께 쓰고, 등급에 따라 크기만 바꾼다.</li><li><b>움직임</b> 몸 전체가 움직이고, 투사체는 날면서 모양이 바뀐다. 만든 동작은 자르거나 끌지 않는다.</li></ul>
<table><tr><th>진화</th><th>효과 크기</th><th>타격</th></tr><tr><td>1단계</td><td>자기 몸보다 작다</td><td>한 번 톡</td></tr><tr><td>2단계</td><td>자기 몸만 하다</td><td>두세 번 이어서</td></tr><tr><td>3단계</td><td>전투창 높이를 채운다</td><td>크게 맞고 한 번 더 터진다</td></tr></table><p>기본 공격은 어느 단계든 자기 몸보다 작게 하고, 숨은 기술은 2단계 세기로 합니다.</p>""")
w(f'<h3 style="margin-top:20px">이미 있는 공격 중 맞춰야 할 {len(REDO)}개</h3><p class="m">지금 게임에 있는 공격 108개를 비교해 고른 추천입니다.</p><table>'+''.join(f'<tr><td><b>{D[k[0]]["name"]}</b><br>{nm(k)}</td><td>{v[1]}</td></tr>' for k,v in REDO.items())+'</table>')
w('<p>아래는 그림체가 조금 다르지만 <b>전에 유지하기로 정하신 것</b>이라 넣지 않았습니다: '+', '.join(f'{D[k[0]]["name"]} {nm(k)}' for k in KEEP)+', 악어알·새끼악어·늪악어왕·물빛용 기본 공격.</p>')
bx=lambda n,t:f'<tr><td>{t}</td><td class="n">{n[0]}</td><td class="n">{n[1]}</td><td class="n">{c(n[1]*CLIP)}</td></tr>'
g=collections.OrderedDict([('기술: 몸과 효과 모두 힉스필드',[k for k in R if k not in FREE_FX]),('기술: 몸만 힉스필드, 효과는 무료',[k for k in R if k in FREE_FX])])
w('<h2>5. 힉스필드 사용과 크레딧</h2><table><tr><th>구분</th><th class="n">공격</th><th class="n">영상</th><th class="n">크레딧</th></tr>'+''.join(bx((len(v),sum(map(clips,v))),t) for t,v in g.items())+bx((len(nob),len(BASIC)),'기본 공격: 몸은 힉스필드, 타격은 무료')+bx((len(REDO),sum(v[0] for v in REDO.values())),'이미 있는 공격의 그림체 맞추기')+f'<tr><td><b>합계</b></td><td class="n">{len(R)+len(nob)+len(REDO)}</td><td class="n">{r0(T/CLIP)}</td><td class="n"><b>{c(T)}</b></td></tr><tr><td>30% 여유 포함</td><td></td><td></td><td class="n">{r0(T*1.3)}</td></tr></table>')
w(f'<p>영상 1편은 시작 그림 {IMG}와 4초 영상 {c(VID)}을 더해 {c(CLIP)}크레딧입니다. 크기 맞추기와 속성별 타격 효과는 무료입니다. 크게 키우는 정령은 흐려질 수 있어 원본에서 다시 뽑습니다.</p><p>영상 수가 2~3인 공격은 <b>몸 동작 → 돌아오기 → 효과</b> 순으로 나눠 만들고, 앞 단계를 확인받은 뒤 다음으로 넘어갑니다.</p>')
B=['시험','1차','2차','3차']
w('<h3 style="margin-top:20px">만드는 순서</h3><table><tr><th>묶음</th><th class="n">공격</th><th class="n">크레딧</th></tr>')
for b,t in enumerate(('꽃잎 날리기(꽃사슴), 칼바람 활공(질풍날다람), 신록의 파동','사슴·날다람쥐 나머지 기술','나머지 풀 정령 기술','나머지 바람 정령 기술')):
    q=[k for k in R if R[k][1]==b];w(f'<tr><td><b>{B[b]}</b><br><small>{t}</small></td><td class="n">{len(q)}</td><td class="n">{c(sum(map(clips,q))*CLIP)}</td></tr>')
w(f'<tr><td><b>4차</b><br><small>기본 공격</small></td><td class="n">{len(nob)}</td><td class="n">{c(cB)}</td></tr><tr><td><b>5차</b><br><small>이미 있는 공격의 그림체 맞추기</small></td><td class="n">{len(REDO)}</td><td class="n">{c(cC)}</td></tr></table><h3 style="margin-top:20px">공격마다</h3>')
for f in ORDER:
    rows='';tot=0
    for i in fam(f):
        for s in sk(i):
            k=(i,s);a=f'{D[i]["name"]}<br><small>{nm(k)}</small>'
            if k in R:n=clips(k);u='<span class="k h">몸만 사용</span>' if k in FREE_FX else '<span class="k h">사용</span>'
            elif k in REDO:n=REDO[k][0];u='<span class="k h">사용</span> <small>그림체</small>'
            else:continue
            tot+=n;rows+=f'<tr><td>{a}</td><td>{u}</td><td class="n">{n}편</td><td class="n">{c(n*CLIP)}</td></tr>'
    if f in BASIC:tot+=1;rows+=f'<tr><td>3종 기본 공격</td><td><span class="k h">몸만 사용</span></td><td class="n">1편</td><td class="n">{c(CLIP)}</td></tr>'
    if rows:w(f'<section><h3>{FN[f]} 계열 <small>{c(tot*CLIP)}크레딧</small></h3><table>{rows}</table></section>')
w('<p class="m">표에 없는 공격은 지금 게임에 있는 것을 그대로 씁니다(무료).</p></html>')
open('docs/higgsfield_attack_plan.html','w').write('\n'.join(o))
print('합계',T,r0(T*1.3),'기술',cA,'(전부 유료면',full,') 기본',cB,'그림체',cC,'작아지는 계열',len(bad),[FN[f] for f in bad]);print(collections.Counter(s['tier'] for s in sizes.values()),collections.Counter(pat(k) for k in R),max((s['scale'],s['name']) for s in sizes.values()),min((s['scale'],s['name']) for s in sizes.values()))
print({n+1:dict(sorted(collections.Counter(v[n] for v in TIER.values()).items())) for n in range(3)})
