"""공격 시안: 꽃사슴 계열(꽃잎 날리기·덩굴 찌르기·신록의 파동), 날다람 계열(회오리 슝슝·칼바람 활공·천공의 대폭풍)"""
import cv2,numpy as np,subprocess,sys
from PIL import Image,ImageDraw
import av,av2
from av import LY,BD,L,D,comp,W,H,G,PX,FX,cl,sm,ease,Ft,S,burst,ring,foe
from av2 import pm,band,crescent,swirl,puff,tornado,LF,GR,BL
bg=av.bg;N=100
KF=[('grass_deer',0,'꽃사슴 · 꽃잎 날리기',.64),('grass_deer',1,'숲사슴 · 덩굴 찌르기',.64),('grass_deer',2,'신록사슴 · 신록의 파동',.62),('wind_glider',0,'꼬마날다람 · 회오리 슝슝',.66),('wind_glider',1,'질풍날다람 · 칼바람 활공',.66),('wind_glider',2,'천공수호람 · 천공의 대폭풍',.66)]
P=[dict(t=t,z=z,body=L(f'{S}atk/{n}_{r}_body.png'),fx=L(f'{S}atk/{n}_{r}_fx.png'),idle=L(f'{S}cut/clean/{n}_{r}.png')) for n,r,t,z in KF]
solid=[q for q in comp(P[0]['fx']) if q[...,3].mean()>.33 and max(q.shape[:2])<70]
petal=[q for q in solid if (q[...,0].sum()>q[...,1].sum()*1.12)] or solid;leaf=av.leaf;feat=av.feat
HITS=[[38,46,54],[46],[37],[42,53],[44],[40]];BACK=[60,66,62,56,78,74];A1=[20,20,24,20,22,24];AX=[125,190,200,135,215,210]
def glow(c,x,y,r,col,a):
    if a<=.01:return
    yy,xx=np.mgrid[:H,:W].astype(np.float32);d=np.hypot(xx-x,yy-y)/r;c+=(np.clip(1-d,0,1)**2*a)[...,None]*np.float32(col)
def bend(im,k,x0,x1=None):
    """x0보다 앞쪽(오른쪽)을 부드럽게 들거나(k<0) 숙인다"""
    h,w=im.shape[:2];x1=x1 or w;m=int(abs(k))+4;q=np.pad(im,((m,4),(0,0),(0,0)));yy,xx=np.mgrid[:q.shape[0],:w].astype(np.float32);t=np.clip((xx-x0)/(x1-x0),0,1);return cv2.remap(q,xx,yy-np.float32(k)*t*t*(3-2*t),cv2.INTER_LINEAR),m
def bez(p,n=40):
    t=np.linspace(0,1,n)[:,None];q=[np.float32(a)[None]*np.ones((n,1)) for a in p]
    while len(q)>1:q=[q[i]*(1-t)+q[i+1]*t for i in range(len(q)-1)]
    return q[0]
def thorn(c,p,w0,al=1,seed=0,brown=0,lf=1,wv=None):
    """가시덩굴: 밑동이 굵고 끝이 뾰족한 줄기 + 가시 + 잎"""
    n=len(p)
    if n<6 or al<=.01:return
    s=np.linspace(0,1,n);w=(w0*(1-s)**.6+1.2) if wv is None else wv;ink=[.13,.22,.08] if not brown else [.20,.12,.07];col=[.33,.56,.22] if not brown else [.47,.32,.19]
    d=np.gradient(p,axis=0);d/=np.maximum(np.linalg.norm(d,axis=1),.01)[:,None];nr=np.stack([-d[:,1],d[:,0]],1)
    if not brown:
        for i in range(4+seed%3,n-3,5):
            sd=1 if (i//6)%2 else -1;b=p[i]+nr[i]*sd*w[i]*.6;t=b+nr[i]*sd*(w0*.62+7)*(1-.5*s[i])+d[i]*6;tr=np.stack([b,(b+t)/2,t]);band(c,tr,[5.4*(1-.5*s[i]),3.2*(1-.5*s[i]),.4],al,col,ink)
    band(c,p,w,al,col,ink);band(c,p+nr*(-w*.25)[:,None],w*.2,al*.8,[.62,.84,.42] if not brown else [.72,.55,.36])
    if lf:
        for j,i in enumerate(range(8+seed%4,n-4,13)):sd=1 if j%2 else -1;D(c,LF,p[i,0]+nr[i,0]*sd*w[i],p[i,1]+nr[i,1]*sd*w[i],3,15,s=.62,rot=float(np.rad2deg(np.arctan2(d[i,1],d[i,0])))+60*sd,al=al)
def twister(c,x,y,h,R,f,al,front,lean=0,n=6):
    """바닥에 선 회오리: 위로 갈수록 넓어지는 고리 띠가 계속 돈다. front=False면 뒤쪽 절반"""
    for k in range(n):
        s0=(k/n+f*.034)%1;ph=k*2.2+f*.86;t=np.linspace(0,np.pi*1.7,44)+ph;fr=np.sin(t)>0;s=np.clip(s0+np.linspace(-.05,.05,44),0,1);r=R*(.10+.90*s**1.25)
        p=np.stack([x+np.cos(t)*r+lean*s*s+np.sin(f*.55+s*4.5)*R*.17,y-s*h+np.sin(t)*r*.30],1);w=(1.5+h*.045*(.35+.65*s))*np.sin(np.linspace(.05,np.pi-.05,44))+.2;a=al*min(1,s0*7)*sm((1-s0)/.16)
        idx=np.nonzero(fr==front)[0]
        for g in np.split(idx,np.nonzero(np.diff(idx)>1)[0]+1):
            if len(g)<5:continue
            e=np.clip(np.minimum(np.arange(len(g)),len(g)-1-np.arange(len(g)))/4,.12,1)
            if front:band(c,p[g],w[g]*e,a*.85,[.70,.89,.96],[.32,.55,.72]);band(c,p[g]-[0,1]*w[g][:,None]*.3,w[g]*e*.3,a*.9,[.97,1,1])
            else:band(c,p[g],w[g]*e,a*.7,[.47,.69,.82],[.30,.50,.66])
TW=comp(P[3]['fx'])[0];TH,TWW=TW.shape[:2]
def _prof():
    a=TW[...,3];x=np.arange(TWW);ce=[];hw=[]
    for y in range(TH):
        q=np.nonzero(a[y]>.3)[0];ce.append((q.min()+q.max())/2 if len(q)>1 else np.nan);hw.append((q.max()-q.min())/2+2 if len(q)>1 else np.nan)
    ok=~np.isnan(ce);yy=np.arange(TH);ce=np.interp(yy,yy[ok],np.array(ce)[ok]);hw=np.interp(yy,yy[ok],np.array(hw)[ok]);g=lambda v:cv2.GaussianBlur(np.float32(v)[:,None],(1,0) if 0 else (1,61),14)[:,0];return g(ce),g(hw)
TC,TWD=_prof()
def core(c,x,y,h,R,f,al,lean=0):
    """시트에 그려진 회오리 그림을 위로 감아 올리며 계속 돌린다"""
    hh=int(max(8,h));ww=int(R*2.9+abs(lean)*2)+8;yy,xx=np.mgrid[:hh,:ww].astype(np.float32);s=1-yy/hh;half=R*(.13+.87*s**1.15);cx=ww/2+np.sin(f*.55+s*4.5)*R*.17+lean*s**1.6
    u=(xx-cx)/half;u=u+.10*np.sin(u*3+f*.9+s*9);out=0;ph=(f*.105)%1
    for o in(0,.5):
        pp=(ph+o)%1;sv=np.clip(s-(pp-.5)*.24,.02,.985);v=(1-sv)*(TH-1);wt=float(np.clip(1.5-abs(2*pp-1)*2+0,0,1));wt=1-abs(2*pp-1);vi=np.clip(v,0,TH-1).astype(int);out=out+cv2.remap(TW,(TC[vi]+u*TWD[vi]).astype(np.float32),v.astype(np.float32),cv2.INTER_LINEAR)*(1 if wt>.5 else wt*2)*(.62 if 1 else 1)
    out=out*np.clip((1-s)*9,0,1)[...,None];a=np.clip(out[...,3:],0,1);out=np.concatenate([np.minimum(out[...,:3],a),a],2)
    soft=np.clip((1-np.abs(u))*2.2,0,1)*np.clip((1-s)*5,0,1)*.55;soft=pm(np.float32([.60,.82,.92])*np.ones((hh,ww,1),np.float32),soft.astype(np.float32));D(c,soft,x,y,ww/2,hh,al=al);D(c,out,x,y,ww/2,hh,al=al)
def _petal(k):
    """벚꽃잎: 끝이 살짝 갈라지고 안쪽으로 갈수록 진한 분홍"""
    n=96;yy,xx=np.mgrid[:n,:n].astype(np.float32);v=(90-yy)/84;u=(xx-48-k*6*np.sin(v*3))/34;hw=np.clip(np.sin(np.pi*np.clip(v,0,1)**1.35),0,1)**.62;d=hw-np.abs(u);d=np.minimum(d,(1-v)*2.4-np.clip(.30-np.abs(u),0,1)*.9)
    a=np.clip(d*14,0,1)*((v>0)&(v<1));t=np.clip(v,0,1)[...,None];rgb=np.float32([.95,.50,.64])*(1-t)+np.float32([1,.88,.93])*t;rgb=rgb-np.exp(-(u*7)**2)[...,None]*.06*np.float32([.3,1,.7]);e=np.clip(1-d*9,0,1)[...,None]*.75;rgb=rgb*(1-e)+np.float32([.80,.38,.53])*e
    return cv2.resize(pm(rgb.astype(np.float32),a.astype(np.float32)),(32,32),interpolation=cv2.INTER_AREA)
SK=[_petal(k) for k in(-1,0,1)]
def flutter(c,x,y,ph,s,al,seed=0):
    """한 장이 앞뒤로 뒤집히며 좌우로 흔들린다. 뒤집힌 면은 조금 어둡다"""
    k=np.cos(ph);l=SK[seed%3]
    if k<0:l=l*np.float32([.90,.80,.86,1])
    D(c,l,x+13*np.sin(ph*.5+seed),y+6*np.cos(ph),16,16,s=s,sx=1,sy=max(.16,abs(k)),rot=38*np.sin(ph*.5+seed)+seed*47,al=al)
def curl(bx,by,Ln,lean,cu,f,seed,n=54):
    """땅에서 자라 끝이 고사리처럼 말리는 줄기의 길"""
    q=np.linspace(0,1,n);th=np.deg2rad(-90+lean+22*np.sin(q*5+seed)*(1-q)+cu*q**3.4+10*np.sin(f*.42+seed*1.7+q*3)*q);st=Ln/n*(1-.45*q);return np.stack([bx+np.cumsum(np.cos(th)*st),by+np.cumsum(np.sin(th)*st)],1)
def limb(im,HS,P0=80):
    """그림 한 장을 관절별로 휜다. HS: (관절x,y, 끝x,y, 폭, 각도) — 관절에서 끝으로 갈수록 더 돌아간다. (넓힌 그림, 넓힌 폭)을 돌려준다"""
    q=np.pad(im,((P0,P0),(P0,P0),(0,0)));hh,ww=q.shape[:2];Y0,X0=np.mgrid[0:hh+2:3,0:ww+2:3].astype(np.float32);A=[]
    for px,py,tx,ty,wd,an in HS:
        ax,ay=tx-px,ty-py;ln=np.hypot(ax,ay);A.append((px+P0,py+P0,ax/ln,ay/ln,ln,wd,np.deg2rad(an)))
    def push(x,y):   # 원본의 점이 옮겨 가는 거리
        dx=np.zeros_like(x);dy=np.zeros_like(x)
        for px,py,ax,ay,ln,wd,an in A:
            X,Y=x-px,y-py;pr=np.clip((X*ax+Y*ay)/(ln*.9),0,1);w=pr*pr*(3-2*pr)*np.exp(-((X*ay-Y*ax)/wd)**4)*an;c,s=np.cos(w),np.sin(w);dx+=X*c-Y*s-X;dy+=X*s+Y*c-Y
        return dx,dy
    mx,my=X0.copy(),Y0.copy()
    for _ in range(26):dx,dy=push(mx,my);mx+=.55*(X0-dx-mx);my+=.55*(Y0-dy-my)   # 원본 기준으로 풀어야 다른 부위가 복제되지 않는다
    dx,dy=push(mx,my);bad=np.hypot(mx+dx-X0,my+dy-Y0)>4;ok=1-cv2.dilate(bad.astype(np.float32),np.ones((3,3)))
    M=lambda v:cv2.warpAffine(v.astype(np.float32),np.float32([[3,0,0],[0,3,0]]),(ww,hh),flags=cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)
    return cv2.remap(q,M(mx),M(my),cv2.INTER_LINEAR)*np.clip(M(ok),0,1)[...,None],P0
def _clean():   # 천공수호람 공격 자세의 발밑 땅바닥 조각을 지운다
    a=P[5]['body'];yy,xx=np.mgrid[:a.shape[0],:a.shape[1]];m=(yy>296)&(xx>200)&(xx<312);m|=(yy>300)&(xx>300)&(xx<335)&((a[...,0]-a[...,2])<.22);b=a.copy();b[m]=0;return b
FLY=_clean()
WHO={}   # 기술 번호 → 그 기술을 쓰는 다른 정령(진화형) 번호
def frame(m,f):
    who=WHO.get(m,m);E=who!=m;p=P[who];c=bg.copy();hs=HITS[m];h=hs[0];z=p['z'];a0,a1,back=8,A1[m],BACK[m];u=f-a1;dx=dy=rot=0;sx=sy=1;pose='idle';flip=0;bd=0;wk=[.45,1.1,1.3,.6,1.0,1.2][m]
    k=-1
    for q in hs:
        if f>=q:k=f-q
    kn=sh=lift=spin=0
    if k>=0:kn=34*wk*(ease(k/4) if k<4 else 1-sm((k-4)/14));sh=np.sin(k*2.4)*7*wk*max(0,1-k/12)
    if m==1 and k>=0:lift=12*np.sin(np.pi*cl(k/16))
    if m==2 and k>=0:lift=26*np.sin(np.pi*cl(k/14));kn*=1.35
    if m==5 and k>=0:
        e=sm(k/9)*(1-sm((k-24)/8));lift=92*e;spin=360*3*sm(k/32);sh=0;kn=np.sin(k*.55)*30*e if k<33 else 0
    # ---- 시전자
    if f<a0:sy=1+.015*np.sin(f*.5)
    elif f<a1:v=sm((f-a0)/(a1-a0));sx,sy=1+.09*v,1-.13*v;dx=-18*v;rot=-6*v
    elif f<back:
        pose='body';v=np.exp(-u*.22)*np.cos(u*.75);sx,sy=1+.12*v,1-.08*v;o=1-sm((f-back+10)/10);dx=12*ease(u/4)*o
        if m==0:bd=13*np.sin(u*.62)*o-4;dy=-abs(np.sin(u*.31))*9*o   # 고개를 살랑살랑 흔들며 꽃잎을 날린다
        if m==1:bd=22*(sm(u/4)*(1-sm((f-h)/5))-.9*sm((f-h)/4)*o);dx=16*sm(u/4)*o   # 뿔을 땅에 박듯 숙였다가 쳐올린다
        if m==2:dy=-34*np.sin(np.pi*cl(u/20))*(1 if u<20 else 0);rot=-10*np.sin(np.pi*cl(u/14))+5*sm((u-8)/6)*o;dx=44*sm(u/12)*o
        if m==3:
            e=cl(u/12);rot=-360*ease(e) if u<12 else -8*np.sin((u-12)*.5)*o;dy=-58*np.sin(np.pi*cl(u/30))-8*o
        if m==5:dx=10*o+2*np.sin(f*1.7)*o;sx,sy=1+.12*v,1-.08*v
    else:v=np.exp(-(f-back)*.3)*np.cos((f-back)*.8);sx,sy=1-.07*v,1+.07*v
    X,Y=PX+dx,G+dy;al=1
    if m==2 and a0<=f<a1:bd=0;rot=-4*sm((f-a0)/8)
    if m==4 and u>=0 and f<back:   # 뛰어올라 활강 → 상대를 스치고 → 크게 돌아 뒤로 돌아온다
        T=np.float32([0,8,14,h-a1,h-a1+9,h-a1+9.01,back-a1-9,back-a1]);xs=np.float32([PX,PX-46,PX-34,FX-70,W+190,-230,PX-95,PX]);lo=.62 if who==5 else 1;ys=np.float32([G,G-62*lo,G-74*lo,G-26,G-96*lo,G-104*lo,G-52*lo,G])   # 상대를 베고 지나가 화면 밖으로 나갔다가 뒤에서 활공해 돌아온다
        def cat(v,t):
            i=int(np.clip(np.searchsorted(T,t,side='right')-1,0,len(T)-2));a,b=T[i],T[i+1];q=(t-a)/(b-a);g=lambda j:(v[min(j+1,len(v)-1)]-v[max(j-1,0)])/(T[min(j+1,len(v)-1)]-T[max(j-1,0)])*(b-a)
            return float((2*q**3-3*q**2+1)*v[i]+(q**3-2*q*q+q)*g(i)+(-2*q**3+3*q*q)*v[i+1]+(q**3-q*q)*g(i+1))
        def pos(t):
            i=int(np.clip(np.searchsorted(T,t,side='right')-1,0,len(T)-2))
            if 2<=i<=6:   # 돌진·이탈·귀환은 구간마다 곧게 이어 되튀지 않게 한다
                q=cl((t-T[i])/(T[i+1]-T[i]));e={2:q**1.7,3:q,4:q,5:ease(q)*.6+q*.4,6:sm(q)}[i];return float(xs[i]+(xs[i+1]-xs[i])*e),float(ys[i]+(ys[i+1]-ys[i])*(e if i!=3 else q*q)+(-14*np.sin(np.pi*q*2) if i==5 else 0))
            return cat(xs,t),cat(ys,t)
        X,Y=pos(u);x2,y2=pos(u+.8);rot=float(np.clip(np.rad2deg(np.arctan2(y2-Y,abs(x2-X)+6)),-26,26));sx=sy=1;hh=h-a1
        land=sm((f-back+8)/8);rot*=1-land
    if not LY['on']:
        for x,r in((X,72*(1-min(.5,(G-Y)/260))),(FX,72-lift*.3)):
            e=np.zeros((H,W),np.float32);cv2.ellipse(e,(int(x),G),(int(r),13),0,0,360,.35,-1);c*=1-cv2.GaussianBlur(e,(0,0),4)[...,None]
    fo=foe[:,::-1];fz=175/foe.shape[0];fi=fo
    if 0<=k<6:w=.75*(1-k/6)*min(1,wk+.05);fi=fo.copy();fi[...,:3]=fi[...,:3]*(1-w)+fi[...,3:]*w
    MID=0
    def enemy():LY['on'] or D(c,fi,FX+kn+sh,G-85-lift,fo.shape[1]/2,fo.shape[0]-85/fz,s=fz,rot=kn*.25*(m!=5)+spin)
    im=p['body'] if pose=='body' else p['idle'];ax=AX[WHO.get(m,m)] if pose=='body' else im.shape[1]/2;base=im.shape[0]
    if m==3 and pose=='body':base-=0
    if m==4 and pose=='body':   # 날갯짓: 솟을 때 크게, 활강은 빠른 떨림, 베는 순간 힘껏 내리치고, 돌아올 때 느리게 젓다가 날개를 세워 멈춘다
        hh=h-a1;beat=lambda per,o=0:np.sin(u*2*np.pi/per+o)
        if u<14:fl=30*np.cos(u*2*np.pi/7);tl=20*beat(9);lg=-14+12*beat(7,1)
        elif u<hh-2:v=sm((u-14)/3);fl=-24*v+7*beat(2.6);tl=-22*v+9*beat(4);lg=24*v+5*beat(3)
        elif u<hh+9:v=ease((u-hh+2)/4);fl=-24+64*v-22*sm((u-hh-3)/6);tl=-22+44*v+8*beat(4);lg=24-34*v
        else:v=sm((f-back+8)/6);fl=(24*np.cos(u*2*np.pi/9))*(1-v)-34*v;tl=16*beat(10)*(1-v)+20*v;lg=14*beat(9,1)*(1-v)-16*v
        if who==4:im,mm=limb(p['body'],[(222,140,130,30,95,-fl),(330,118,425,95,62,fl*.8),(195,225,15,175,70,tl),(95,262,15,170,60,tl*1.1),(170,185,105,220,34,lg),(245,205,258,255,34,-lg*.8),(290,120,305,30,80,-fl*.16)])
        else:   # 서 있는 그림이라 몸을 앞으로 눕히고 팔은 앞으로, 다리는 뒤로 뻗게 한다
            lie=min(1,max(0,sm(u/7)-sm((f-back+7)/7)));im,mm=limb(FLY,[(290,165,420,140,62,-30*lie+fl*.65),(215,150,95,215,60,-fl*.9+10*lie),(140,245,40,110,95,tl-22*lie),(60,190,60,60,70,tl*.9),(205,260,178,325,58,26*lie+lg*.9),(315,262,350,322,52,30*lie-lg*.9),(285,150,285,20,95,-24*lie-fl*.12)]);rot+=40*lie
        ax+=mm;base+=2*mm*.5;MID=mm+(im.shape[0]-2*mm)*.5
    if E and m==0 and pose=='body':   # 숲사슴: 숙였던 뿔을 크게 휘둘러 올린다
        v=np.sin(u*.52);im,mm=limb(im,[(235,120,320,60,150,-20+22*v),(70,75,55,10,40,18*np.sin(u*.8))],60);ax+=mm;base+=mm;bd=0
    if bd:im,mm=bend(im,bd,im.shape[1]*(.45 if m<2 else .5));base=base+mm
    if m==5 and pose=='body':   # 꼬리가 크게 물결친다
        yy,xx=np.mgrid[:im.shape[0],:im.shape[1]].astype(np.float32);t=np.clip((165-xx)/165,0,1)*np.clip((250-yy)/150,0,1);im=cv2.remap(im,xx+np.float32(9*np.sin(f*.55))*t,yy+np.float32(12*np.sin(f*.55+1))*t,cv2.INTER_LINEAR)
    if flip:im=im[:,::-1];ax=im.shape[1]-ax;rot=-rot
    def cast(a=1,ox=0,oy=0,layer=None):
        # 공중 회전은 몸 가운데를 축으로 돈다
        if m in(3,4) and pose=='body':D(BD(c) if layer is None else c,im,X+ox,Y-(MID-80 if m==4 else base*.5)*z+oy,ax,MID if m==4 else base*.5,s=z,sx=sx,sy=sy,rot=rot,al=a)
        else:D(BD(c) if layer is None else c,im,X+ox,Y+oy,ax,base,s=z,sx=sx,sy=sy,rot=rot,al=a)
    col=GR if m<3 else BL
    if a0<=f<a1+4:
        v=(f-a0)/(a1+4-a0);o=np.zeros((H,W),np.float32);cv2.ellipse(o,(int(PX),G),(int(105*(1-v*.5)),int(24*(1-v*.5))),0,0,360,1,3,cv2.LINE_AA);c+=cv2.GaussianBlur(o,(0,0),2)[...,None]*col*np.sin(np.pi*cl(v))*.9
    if m==0:
        enemy();cast()
        if E:   # 숲사슴: 꽃보라가 소용돌이로 밀려가 상대를 꽃 회오리로 감싸 올리고 크게 터진다
            hx,hy=X+92,G-118;glow(c,hx,hy,120,[1,.62,.78],.75*cl(u/4)*(1-sm((f-56)/8)));glow(c,FX,G-105,220,[1,.60,.76],.55*sm((f-36)/6)*(1-sm((f-66)/14)))
            for j in range(4):   # 소용돌이를 그리는 분홍 바람 띠
                q=(f-a1-1-j*5)/20
                if 0<q<1.15:t=np.linspace(max(0,q-.42),min(q,1),40);an=t*13-f*.5+j*1.57;rr=10+62*t;pt=np.stack([hx+(FX-hx)*t,hy+(G-104-hy)*t+np.sin(an)*rr],1);band(c,pt,(4+9*t)*np.sin(np.linspace(.08,3.06,40)),.62*(1-sm((q-.95)/.2)),[1,.80,.88])
            gg=np.random.RandomState(9)
            for j in range(120):   # 나선으로 돌며 밀려가는 꽃잎 → 상대 둘레를 돌며 솟는 회오리 → 폭발
                t0=a1+j*.24;T=gg.uniform(12,16);q=(f-t0)/T;p0=gg.uniform(0,6.28);sz=gg.uniform(.8,1.5);k1=gg.uniform(.6,1.1);ph=f*gg.uniform(.45,.75)+j
                if q<=0:continue
                if q<1:an=p0+q*8+f*.12;rr=(12+66*q)*k1;x=hx+(FX-hx)*q+np.cos(an)*rr*.35;y=hy+(G-104-hy)*q+np.sin(an)*rr;a=min(1,q*7)*(1 if np.cos(an)>-.2 else .6)
                else:
                    w=min(f,62)-t0-T;v=(w*.032+k1*.5)%1;an=p0+w*.46;rr=(46+62*v)*k1;x=FX+np.cos(an)*rr;y=G-8-v*250+np.sin(an)*rr*.28;a=(1 if np.sin(an)>-.2 else .55)*min(1,(1-v)*6);ex=f-62
                    if ex>0:e=ease(ex/20);dn=gg.uniform(.7,1.6);x+=np.cos(p0)*190*e*k1;y+=np.sin(p0)*70*e+ex*ex*.055*dn;a*=1-sm((ex-16)/16)
                if y<G+8:flutter(c,x,y,ph,sz,a,j)
            for j in range(16):   # 통꽃
                q=(f-a1-3-j*1.6)/17;an=j*2.4+f*.2
                if 0<q<1:x=hx+(FX-hx)*q;y=hy+(G-104-hy)*q+np.sin(an)*(14+50*q);a=min(1,q*6)*(1-sm((q-.86)/.14))
                elif 1<=q and f<84:e=ease((f-46-j*.5)/22) if f>46+j*.5 else 0;x=FX+np.cos(j*2.4)*(30+150*e);y=G-104+np.sin(j*2.4)*(24+95*e)+60*e*e;a=1-sm((f-66)/16)
                else:continue
                for g5 in range(5):t=np.deg2rad(g5*72+f*7+j*30);D(c,SK[1],x+np.sin(t)*10,y-np.cos(t)*10,16,16,s=.78,rot=np.rad2deg(t),al=a)
                D(c,LF*0+np.float32([1,.90,.45,1])*LF[...,3:],x,y,LF.shape[1]/2,LF.shape[0]/2,s=.2,al=a)
            for q in(46,62):burst(c,(f-q)/22,SK,q,22,215,1.5);ring(c,(f-q)/13,np.float32([1,.70,.82])*.9)
        g=np.random.RandomState(4)
        for j in range(0 if E else 74):   # 벚꽃잎이 저마다 다른 빠르기로 팔랑이며 날아가 상대를 감싸 돌고, 흩날리며 내려앉는다
            t0=a1+j*.36+g.uniform(-1,1);T=g.uniform(14,22);q=(f-t0)/T;ph=f*g.uniform(.42,.72)+j*1.9;sz=g.uniform(.62,1.18);hh=g.uniform(-52,40);arc=g.uniform(-34,16);pp=g.uniform(0,6.28);dr=g.uniform(-165,120)
            if q<=0:continue
            if q<1:x=PX+74+(FX-PX-74)*(q*(.72+.28*q));y=G-104+hh*sm(q*1.6)+arc*np.sin(np.pi*q)+9*np.sin(q*8+pp);a=min(1,q*8)
            else:
                w=f-t0-T;o=sm(w/14);R=44+20*np.sin(pp);x=FX+np.sin(w*.33)*R*(1-o)+dr*o*1.2;y=G-104+hh*.9-10*np.sin(w*.33+pp)*(1-o)+max(0,w-4)*g.uniform(1.6,4.2);a=1-sm((w-22)/12)
                if y>G+6:y=G+6
            flutter(c,x,y,ph,sz,a,j)
        for j,q in enumerate(hs):burst(c,(f-q)/20,SK,8+j,9,105,1.0);glow(c,FX,G-92,95,[1,.62,.76],.5*np.exp(-(f-q)*.3) if f>=q else 0)
    if m==1:
        def clump(i,front):   # 굵기와 방향이 다른 덩굴 다발이 땅을 뚫고 솟아 앞으로 덮치고 다시 들어간다
            x=PX+128+i*56;t0=a1+1+i*4.6;v=f-t0;r=ease(v/7)*(1-sm((v-12)/8))
            if r<=.02:return
            for j,(ox,le,cu,ln,w0) in enumerate(((-20,-20,-260,165,14),(24,24,290,185,16),(0,-4,250,250,22))):
                if (j==2)!=front:continue
                lash=30*sm((v-5)/5)-12;thorn(c,curl(x+ox,G+3+3*j,(ln+13*i)*r*(1.24 if E else 1),le+lash+(i%2)*8,cu*(1.5-.6*ease(v/9)),f,i*3+j),w0*(.55+.45*r)*(1.28 if E else 1),1,i+j,brown=(j==0 and i%2==0),lf=1)
        def coil(front):   # 상대를 아래에서 위로 휘감아 조인다
            al=1-sm((f-h-20)/8)
            for j,(o,d) in enumerate(((0,1),(2.6,-1),(4.4,1))[:3 if E else 2]):
                gr=ease((f-h+4-j*2)/11)
                if gr<=.03 or al<=0:continue
                q=np.linspace(0,gr,int(20+90*gr));an=o+d*q*9.6;R=(74-20*sm((f-h-6)/6)+4*np.sin(f*.8))*(1-.25*q);p=np.stack([FX+kn*.7+np.cos(an)*R,G+2-lift*.6-q*168+np.sin(an)*R*.30],1);wd=(20 if E else 17)*(1-q/gr*.8)**.7+1.5
                idx=np.nonzero((np.sin(an)>-.12) if front else (np.sin(an)<=.12))[0]
                if LY['on'] and not front:idx=idx[np.abs(np.cos(an[idx]))>.70]   # 게임에서는 이펙트가 상대 앞에 그려지므로 몸 뒤로 도는 부분을 뺀다
                for g in np.split(idx,np.nonzero(np.diff(idx)>1)[0]+1):
                    if len(g)>6:thorn(c,p[g],15,al*(1 if front else .85),j,wv=wd[g])
        def spikes():   # 신록사슴: 휘감은 뒤 굵은 가시 줄기가 상대 둘레로 솟구친다
            al=1-sm((f-h-20)/8)
            for i,(ox,an,ln) in enumerate(((-96,-58,215),(-50,-80,285),(62,-98,290),(108,-124,220))):
                rr=ease((f-h-2-i*1.5)/5)
                if rr>0 and al>0:a=np.deg2rad(an);b=np.float32([FX+ox,G+5]);t=b+np.float32([np.cos(a),np.sin(a)])*ln*rr;s1=(-1)**i;thorn(c,bez([b,b+(t-b)*.4+[26*s1,0],b+(t-b)*.75-[22*s1,0],t],int(8+30*rr)),25,al,i+2,brown=i%2)
        if E:
            glow(c,PX+128+224*cl(u/22),G-60,170,[.5,1,.35],.55*cl(u/4)*(1-sm((f-h)/8)));glow(c,FX,G-95,210,[.55,1,.4],.8*np.exp(-abs(f-h-4)*.13) if f>h-4 else 0);spikes();burst(c,(f-h-3)/28,[LF]+leaf,31,22,225,.95);ring(c,(f-h-5)/14,GR*1.2)
        for i in range(5):clump(i,False)
        coil(False);enemy();cast()
        for i in range(5):clump(i,True)
        coil(True)
        for i in range(5):t0=a1+1+i*4.6;puff(c,(f-t0)/15,PX+128+i*56,40+i,6)
        burst(c,(f-h)/24,[LF]+leaf[:3],6,15,165,.75);ring(c,(f-h)/12,GR);puff(c,(f-h)/18,FX,3,10)
    if m==2:
        hx,hy=X+92,Y-150
        if a0<=f<a1+3:   # 뿔에 빛이 모인다
            v=(f-a0)/(a1-a0);hx,hy=X+18,Y-172;glow(c,hx,hy,75+30*v,[.6,1,.45],.75*cl(v));g=np.random.RandomState(2)
            for j in range(16):q=(v*1.6+g.uniform(0,1))%1;an=g.uniform(0,6.28);l=[LF]+leaf[:2];l=l[j%3];r=150*(1-q);D(c,l,hx+np.cos(an+q*1.5)*r,hy+np.sin(an+q*1.5)*r*.75,l.shape[1]/2,l.shape[0]/2,s=.5,rot=j*40+f*9,al=np.sin(np.pi*q)*cl(v*3))
        if 0<=u<34:
            glow(c,hx,hy,150,[.65,1,.5],.9*np.exp(-u*.13));glow(c,FX,G-90,170,[.55,1,.4],.75*np.exp(-abs(f-h-2)*.2))
            for i in range(7):   # 파동이 지나는 자리마다 뿌리가 솟는다
                t0=a1+3+i*1.7;r=ease((f-t0)/4)*(1-sm((f-t0-15)/8))
                if r>.02:x=PX+190+(FX+40-PX-190)*i/6;s1=(-1)**i;ln=(95+15*i)*r;b=np.float32([x,G+5]);t=b+[34+8*s1,-ln];thorn(c,bez([b,b+[-10,-ln*.55],b+[24+14*s1,-ln*.6],t],22),20+i,1,i,brown=i%2==0,lf=i%2)
        enemy()
        for j in range(3):   # 세 겹의 초록 파동
            q=(f-a1-1-j*5)/13
            if 0<q<1.35:
                x=hx-10+(FX+30-hx)*q;y=hy+(G-92-hy)*cl(q);R=62+70*ease(q);a=min(1,q*5)*(1-sm((q-.95)/.4))
                e=np.zeros((H,W,3),np.float32);crescent(e,x-14,y,R,1,58,0,(.45,1,.35),76);c+=cv2.GaussianBlur(e,(0,0),13)*np.float32([.5,1,.4])*.8*a
                crescent2(c,x,y,R,a,25-3*j)
        cast()
        burst(c,(f-h)/28,[LF]+leaf,12,20,200,.85);ring(c,(f-h)/13,GR*1.2);ring(c,(f-h-5)/13,GR);puff(c,(f-h)/18,FX,9,10)
        for i in range(4):puff(c,(f-a1-3-i*3)/15,PX+210+i*120,60+i,5)
    if m in(3,5):
        big=m==5;tw=[]
        if m==3:
            for j in(0,1):
                q=(f-(a1+5+j*11))/17
                if 0<q<1.75:
                    e=min(q,1);e=e*(.45+.55*e);A=min(1,q*4)*(1-sm((q-1.2)/.5))
                    for gh in(2,1,0):   # 지나온 자리에 흐린 잔상
                        e2=min(max(q-gh*.075,0),1);e2=e2*(.45+.55*e2);x=PX+90+(FX-PX-90)*e2+max(0,q-1)*34+np.sin(f*.7+j*2)*10;tw.append((x,(96+50*e+j*20)*(1+.10*np.sin(f*.9+j)),(44+22*e+j*9)*(1-.12*np.sin(f*.9+j)),A*(1,.30,.14)[gh],(46*(1-sm((q-.85)/.3))+16*np.sin(f*.6+j),gh)))
        else:
            q=ease((u-1)/12) if u>0 else 0;al=(1-sm((f-h-2)/9))*cl(u/3);bx,by=X+165*z*1.05+22,Y-118
            if a0+3<=f<a1+2:v=cl((f-a0-3)/(a1-a0-3));[swirl(c,X+95,Y-105,20+34*v+6*j,-f*.6+j*2.1,.8*v,4,1.1) for j in range(3)]
            grow=sm((f-h+4)/9);fade=1-sm((f-h-27)/9)
            if grow>0 and fade>0:tw.append((FX+np.sin(f*.45)*14,300*grow*(1+.04*np.sin(f*.8)),128*(.35+.65*grow)*(1-.06*np.sin(f*.8)),fade*grow,(20*np.sin(f*.4),0)))
        for x,hh,R,a,(ln,gh) in tw:
            core(c,x,G+2,hh,R,f,a,ln)
            if gh==0:twister(c,x,G,hh,R*1.1,f,a*.8,False,ln,n=5 if big else 3)
        if m==5 and al>0 and u>0:
            ex,ey=bx+(FX-10-bx)*q,by+(G-95-by)*q;R=92*(.35+.65*q);tornado(c,bx,by,ex,ey,R,f,al,False,1)
            fx=p['fx'];hh,w=fx.shape[:2];yy,xx=np.mgrid[:hh,:w].astype(np.float32);t=0;cy=hh*.52
            for o in(0,.5):
                pp=(f*.11+o)%1;kk=.62+.80*pp;t=t+cv2.remap(fx,((xx-14)/kk+14+6*np.sin(yy*.08+f*1.1)*xx/w).astype(np.float32),((yy-cy)/kk**.35+cy+8*np.sin(xx*.05-f*1.1)*xx/w).astype(np.float32),cv2.INTER_LINEAR)*(1-abs(2*pp-1))
            t=np.clip(t*1.15,0,1)*(np.clip((w-xx)/(w*.16),0,1)*np.clip(np.minimum(yy,hh-yy)/10,0,1))[...,None];D(c,t,bx,by,14,hh*.52,s=1,sx=max(.05,np.hypot(ex-bx,ey-by)*1.05/w),sy=(.25+.45*q)*(1+.05*np.sin(f*1.4)),rot=np.rad2deg(np.arctan2(ey-by,max(1,ex-bx))),al=al*.95)
        enemy()
        for x,hh,R,a,(ln,gh) in tw:
            if gh:continue
            twister(c,x,G,hh,R*1.1,f,a*.9,True,ln,n=5 if big else 3)
            for j in range(12 if big else 7):
                s=(j/(12 if big else 7)+f*.035)%1;an=j*2.1+f*.7;r=R*(.25+1.0*s);l=feat[j%len(feat)] if j%3 else LF;D(c,l,x+ln*s*s+np.cos(an)*r,G-s*hh+np.sin(an)*r*.3,l.shape[1]/2,l.shape[0]/2,s=(.45 if big else .36),rot=f*20+j*40,al=a*(1 if np.sin(an)>0 else .4))
            for j in range(2):puff(c,((f+j*7)%14)/14,x,30+j+(f+j*7)//14,5 if big else 3)
        if m==5 and al>0 and u>0:
            tornado(c,bx,by,ex,ey,R,f*1.5,al,True,1)
            for j in range(14):   # 바람에 실려 날아가는 깃털과 잎
                v=(j/14+f*.075)%1;an=j*2.4+f*.6;l=feat[j%len(feat)] if j%4 else LF
                if v<q:D(c,l,bx+(ex-bx)*v,by+(ey-by)*v+np.sin(an)*(14+62*v),l.shape[1]/2,l.shape[0]/2,s=.5,rot=f*24+j*50,al=al*min(1,v*6)*(1 if np.cos(an)>-.3 else .45))
        cast()
        for q in hs:burst(c,(f-q)/20,feat,9,6 if m==3 else 10,95 if m==3 else 170,.6);ring(c,(f-q)/11,BL*(.6 if m==3 else 1))
        if big:burst(c,(f-h-31)/20,feat,10,16,200,.95);ring(c,(f-h-32)/14,BL);puff(c,(f-h-32)/18,FX,8,11)
    if m==4:
        enemy();fly=0<=u and f<back
        if fly and 12<u<h-a1+7:
            for g in(3,2,1):
                xx,yy=pos(u-g*1.1);cast(.17*(4-g)/2+.04,xx-X,yy-Y,1)
        cast()
        if fly:
            for j in range(12):   # 지나온 자리에 남아 돌며 사라지는 바람 소용돌이와 깃털
                t0=9+j*3.2;v=(u-t0)/11
                if 0<v<1 and (t0<h-a1+9 or t0>h-a1+13) and t0<back-a1-6:x,y=pos(t0);y-=88+22*(-1)**j+26*v*np.sin(j);x-=62*ease(v);swirl(c,x,y,20+34*ease(v),-f*.8+j,.85*(1-v),7.5*(1-v)+1.5,1.15);l=feat[j%len(feat)];D(c,l,x+16*(-1)**j,y+30*v*(-1)**j+20*v,l.shape[1]/2,l.shape[0]/2,s=.5,rot=f*14+j*60,al=1-v)
            q=(u-13)/(h-a1-13)
            if 0<q<1.25:   # 몸 앞에 앞세운 커다란 바람 칼날
                a=min(1,q*3)*(1-sm((q-1.0)/.25));w1=np.sin(f*1.5);crescent(c,X+112+16*q+5*w1,Y-84,(70+48*q)*(1.22 if E else 1),a,(20+10*q)*(1.35 if E else 1)+4*w1,12+10*w1,(.74,.94,1),72)
                for j in range(3):v=(f*.17+j/3)%1;crescent(c,X+112-92*v,Y-84+10*np.sin(f+j*2),(64+40*q)*(1-.35*v),a*.75*(1-v)*min(1,v*5),12*(1-v)+2,12-14*w1+(-1)**j*12)
                for j in range(9):v=(f*.14+j*.37)%1;yy=Y-84+(j-4)*19*(1+.3*v);band(c,np.stack([np.linspace(X+100-150*v,X+100-150*v-46,14),yy+5*np.sin(np.linspace(0,3,14)+f)],1),4*np.sin(np.linspace(.1,3.04,14)),a*.55*np.sin(np.pi*v),[.86,.98,1])
        if E:   # 천공수호람: 벤 자리에 회오리가 솟고 칼날이 다섯 겹
            kk=f-h;gr=sm((kk+1)/6)*(1-sm((kk-20)/9))
            if gr>.02:core(c,FX+8*np.sin(f*.5),G+2,250*gr,104*(.4+.6*gr),f,gr*.9,16*np.sin(f*.45));twister(c,FX+8*np.sin(f*.5),G,250*gr,112*(.4+.6*gr),f,gr,True,16*np.sin(f*.45),n=5)
            burst(c,(f-h-8)/26,feat+[LF],21,16,215,1.0);ring(c,(f-h-5)/13,BL*1.2)
        for g,(tl,o,R) in enumerate(((-34,0,130),(30,3,125),(-4,6,140))+(((-62,8,165),(58,10,165)) if E else ())):
            kk=cl((f-h-o)/11)
            if 0<kk<1:crescent(c,FX+58,G-90,R,(1-kk),(36 if E else 27)*(1-kk)+2,tl,(.93,1,1),72)
        burst(c,(f-h)/26,feat+[LF],6,14,185,.9);ring(c,(f-h)/12,BL);puff(c,(f-h)/18,FX-20,4,10);puff(c,(f-back)/14,PX,12,7)
    if LY['on']:return c
    if m in(1,2,4) and 0<=f-h<5:c=np.roll(c,int([8,-6,4,-3,0][f-h]),0)
    if m in(2,4) and 0<=f-h<3:c=c+.10*(1-(f-h)/3)
    im=Image.fromarray((np.clip(c,0,1)*255).astype(np.uint8));d=ImageDraw.Draw(im);d.text((18,12),p['t'],font=Ft,fill='#fff3c0',stroke_width=3,stroke_fill='#10251a');d.rectangle((0,H-3,W,H),fill='#c9a85a');return np.array(im)
def crescent2(c,x,y,R,al,wd):
    half=76;t=np.deg2rad(np.linspace(-half,half,44));p=np.stack([x-R+np.cos(t)*R,y+np.sin(t)*R*1.05],1);w=wd*np.cos(np.linspace(-np.pi/2,np.pi/2,44))**.8+.3
    band(c,p,w,al*.95,[.66,.98,.50],[.22,.55,.20]);band(c,p+[2,0],w*.34,al,[.97,1,.90])
def fw(a,f):
    WHO.clear();WHO[a[0]]=a[1];return frame(a[0],f)
if __name__=='__main__':
    from multiprocessing import Pool
    test=sys.argv[1:]==['t'];FS=[[14,24,30,36,42,48,56,64],[14,24,32,40,45,48,54,62],[16,22,27,31,35,39,45,54],[15,25,31,37,43,49,56,64],[16,26,34,41,45,50,56,66],[18,24,30,36,42,50,60,72]]
    J=[(0,1),(1,2),(4,4),(4,5)];FE=[24,30,36,41,46,54,62,70];FG=[25,29,33,37,41,44,47,50,64,68,72,76]
    ks=[(a,f) for a in J for f in ((FG if a[0]==4 else FE) if test else range(N))]
    with Pool(4) as q:R=dict(zip(ks,q.starmap(fw,ks,chunksize=4)))
    if test:
        for n,g,F in(('a',J[:2],FE),('b',J[2:],FG)):Image.fromarray(np.vstack([np.hstack([cv2.resize(R[(a,f)],(560,235),interpolation=cv2.INTER_AREA) for f in F[k:k+4]]) for a in g for k in range(0,len(F),4)])).save(S+f'out/e_{n}.png')
