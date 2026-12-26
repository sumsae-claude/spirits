"""정령 크기 등급(docs/spirit_size_tiers.json)을 게임이 읽는 data/spirit_sizes.json으로 바꾼다. 원본 그림은 고치지 않는다.
실행: python3 tools/art/attack_plan.py && python3 tools/art/spirit_scale.py   (저장소 맨 위에서)

scale : 전투창 몸 크기 배율. 발밑(foot)을 고정하고 키우거나 줄인다.
map   : 지도 그림 배율. 칸을 크게 넘지 않게 등급 차이를 줄인다. map_foot = 그림 칸에서 발밑 높이(0~1).
ground: 발밑을 같은 땅 높이로 맞추는 세로 이동.
casts : 공격마다 칸별 보정. body = 앞으로 나간 거리(배율과 상관없이 같은 곳에 닿게 한다),
        drop = 높이 뛰는 칸에서 창 위로 잘리지 않게 내리는 거리, mesh = 몸과 효과가 한 그림일 때 효과 쪽만 덜 키우는 세로 띠,
        fx = [x, y, 가로 배율, 세로 배율]. 효과는 공격자 쪽에서는 몸 배율, 상대 쪽에서는 원래 크기다.
spirit_previews.json에 sized가 있는 공격은 건드리지 않는다. 그 정령의 등급을 바꾸면 new_attacks/higgsfield/build.py로 다시 뽑는다."""
import json,os
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
P=json.load(open('data/spirit_previews.json'));OLD=json.load(open('data/spirit_sizes.json'));Z=json.load(open('docs/spirit_size_tiers.json'))
Z=Z['정령']
REACH=328.0                             # 전투창에서 두 정령 사이 거리
MAP={1:58,2:65,3:73,4:82}               # 지도 칸(112px) 안에서 몸 넓이의 제곱근
WIDE={1:108,2:122,3:138,4:156}          # 지도에서 허용하는 가로·세로(112px 기준)
FLY={'batling','nightbat','shadowbat'}
GROUND,TOP=54,-118                      # 땅과 창 위쪽 끝 (기준점에서의 높이)
# 몸과 효과가 한 그림인 공격: (몸 오른쪽 끝, 효과가 시작되는 곳, 효과 배율, 몸에서 멀어지며 내려가는 거리, 고정할 높이)
WARP={('volcadrake','lava_breath'):(48,130,1.2,42,-30),('sunbean','solar_flare'):(40,90,.96,0,50),('lavanewt','lava_breath'):(45,120,1.2,8,10)}
D='assets/spirit_previews/'
def frames(p,w,h,n):
    a=np.asarray(Image.open(p).convert('RGBA'))[...,3]>60;w,h=int(w),int(h)
    for k in range(int(n)):
        f=a[k//5*h:k//5*h+h,k%5*w:k%5*w+w];x=np.flatnonzero(f.any(0));y=np.flatnonzero(f.any(1))
        yield (x[0],y[0],x[-1]+1,y[-1]+1,f.sum()**.5) if len(x) else None
def fill(v):                             # 빈 칸은 앞뒤 값으로 잇고 5칸 평균으로 떨림을 없앤다
    v=np.array([[np.nan]*5 if t is None else t for t in v],float);i=np.arange(len(v));ok=~np.isnan(v[:,0])
    if not ok.any():return None
    v=np.stack([np.interp(i,i[ok],v[ok,c]) for c in range(5)],1)
    q=np.pad(v,((2,2),(0,0)),'edge');return sum(q[k:k+len(v)] for k in range(5))/5
def sm(x):x=np.clip(x,0,1);return x*x*(3-2*x)
def one(i):
    z=Z[i];s=z['scale'];e=P[i];idle=e.get('duel_idle');p=f'{D}{i}/'
    if idle:m=Image.open(p+'duel_idle.webp').convert('RGBA');oy=idle['offset_y']
    else:
        q=p+'portrait.webp';m=Image.open(q if os.path.exists(q) else f'assets/portraits/{i}.png').convert('RGBA').resize((112,112),1);oy=-56
    foot=oy+m.split()[3].point(lambda v:255*(v>60)).getbbox()[3]
    r={'scale':s,'foot':round(float(foot),1)}
    G=float(GROUND-foot) if i not in FLY and abs(GROUND-foot)>=6 else 0.0
    if G:r['ground']=round(G,1)
    wm=Image.open(p+'walk.webp').convert('RGBA');h=wm.height
    b=[t for t in frames(p+'walk.webp',h,h,1) ][0] if wm.width==h else None
    al=np.asarray(wm)[...,3]>60;bb=[]
    for k in range(wm.width//h):
        f=al[:,k*h:k*h+h];x=np.flatnonzero(f.any(0));y=np.flatnonzero(f.any(1));bb.append((x[-1]-x[0]+1,y[-1]-y[0]+1,y[-1]+1,f.sum()**.5))
    bb=np.array(bb,float)*112/h;w,hh,bot,ar=bb.max(0)[0],bb.max(0)[1],bb.max(0)[2],bb[:,3].mean()
    bump=z['target']/{1:62,2:76,3:92,4:110}[z['tier']];c=WIDE[z['tier']]*(1.03 if bump>1.01 else 1)
    r['map']=round(min(MAP[z['tier']]*(1.03 if bump>1.01 else 1)/ar,c/w,c/hh),3);r['map_foot']=round(bot/112,3)
    r['casts']={};note=[]
    for k,c in e.get('casts',{}).items():
        if c.get('sized'):r['casts'][k]=OLD[i]['casts'][k];continue      # new_attacks/higgsfield/build.py가 자리까지 정한 공격
        v=fill(frames(p+k+'.webp',c['frame_width'],c['frame_height'],c['frames']));ox=c['offset_x']
        a0=v[0,4];cs=s
        left=v[:,0]-v[0,0];far=left.max();o={}
        if far>60:
            u=sm(left/far);o['body']=[round(float(t),1) for t in (1-s)*(v[:,2]+ox)*u]
        if (i,k) in WARP:
            x0,x1,k1,down,py=WARP[i,k];W=c['frame_width'];H=c['frame_height'];xs=np.linspace(0,W,33);t=sm((xs+ox-x0)/(x1-x0));kk=s+(k1-s)*t
            nx=np.concatenate([[0],np.cumsum((kk[1:]+kk[:-1])/2*np.diff(xs))])+ox*s
            y=lambda v:py*s+foot*(1-s)+G+(v-py)*kk+down*t
            o['mesh']=[[round(float(q),2) for q in l] for l in zip(xs/W,nx,y(c['offset_y']),y(c['offset_y']+H))]
        else:
            over=TOP-((v[:,1]+c['offset_y'])*s+foot*(1-s)+G)
            if over.max()>0 and s>1:
                q=np.pad(np.maximum(over,0),6,'edge');q=np.array([q[n:n+13].max() for n in range(len(over))]);q=np.pad(q,6,'edge');o['drop']=[round(float(q[n:n+13].mean()),1) for n in range(len(over))]
        f=c.get('effect')
        if f and os.path.exists(p+k+'_vfx.webp'):
            g=fill(frames(p+k+'_vfx.webp',f['frame_width'],f['frame_height'],f['frames']))
            if g is not None:
                a,b_=g[:,0]+f['offset_x'],g[:,2]+f['offset_x'];cy=(g[:,1]+g[:,3])/2+f['offset_y']
                S=lambda x:s+(1-s)*sm(x/REACH*1.1);X=lambda x:x*S(x)
                cx=(a+b_)/2;ky=S(cx);wd=np.maximum(b_-a,1)
                q=sm((wd/REACH-.35)/.4)                       # 몸에서 상대까지 이어진 효과는 양 끝을 따로 맞춘다
                kx=ky*(1-q)+(X(b_)-X(a))/wd*q;nx=X(cx)*(1-q)+(X(a)+X(b_))/2*q
                low=(g[:,3]+f['offset_y'])[f['impact_frame'] if f['impact_frame']<len(g) else -1]>70   # 상대 발밑에 깔리는 효과는 통째로 옮긴다
                y0=foot*(1-ky)+G*(1 if low else 1-sm(cx/REACH*1.1))
                over=TOP-((g[:,1]+f['offset_y'])*ky+y0)       # 창 위로 넘치는 만큼 내린다
                if over.max()>0 and (g[:,1]+f['offset_y']).min()>=-121:
                    q=np.pad(np.maximum(over,0),6,'edge');q=np.array([q[n:n+13].max() for n in range(len(over))]);q=np.pad(q,6,'edge');y0=y0+np.array([q[n:n+13].mean() for n in range(len(over))]);note.append(('효과 내림',k,round(float(over.max()))))
                o['fx']=[[round(float(t),3) for t in l] for l in zip(nx-kx*cx,y0,kx,ky)]
        r['casts'][k]=o;note.append((k,round(a0/z['now'],2),round(float(far))))
    return i,r,note
if __name__=='__main__':
    ids=[i for i in Z if i in P]
    with ProcessPoolExecutor(4) as x:R=list(x.map(one,ids))
    json.dump({i:r for i,r,_ in R},open('data/spirit_sizes.json','w'),ensure_ascii=False,separators=(',',':'))
    for i,r,n in R:print(Z[i]['name'],Z[i]['tier'],r['scale'],r['foot'],'지도',r['map'],n)
