"""방울 계열 기술 6개(1112x834 한 편에 두 정령을 위아래로 세워 몸과 스킬을 함께 찍은 영상) → 전투창 시트.
실행: python3 tools/art/new_attacks/higgsfield/bell.py . <출력 폴더> [ring1|pollen1|ring2|dance2|dance3|bloom3 ...]
  ring1·pollen1 = 방울링 딸랑 울림·꽃가루 구름 / ring2·dance2 = 초롱령 딸랑 울림·꽃바람 춤 / dance3·bloom3 = 백화선령 꽃바람 춤·백화 만발
그림이 전투 창 밖으로 잘리는지는 '잘림 검사'가 알려 준다(전부 '없음'이어야 한다)."""
import sys,json,os,cv2,numpy as np
import build as b
from concurrent.futures import ProcessPoolExecutor
from scipy import ndimage as nd
p=2.2;D=1.4;TOP=[0,424];H=410
def over(a,q):return a*(1-q[...,3:])+q[...,:3]
def row(f,r):return f[TOP[r]+(0 if r==0 else 2):TOP[r]+H]
def deep(c):
    """영상에서 옅어진 먹선과 색을 대기 그림만큼 진하게."""
    m=c.mean(-1,keepdims=True);c=m+(c-m)*1.05;return np.clip(.40+(c-.40)*1.10+.012,0,1)
def matte(f,bg,glowy,bx,cool=False):
    """몸(bx 상자 안)은 속을 꽉 채우고, 효과는 빛무리에 섞인 자주를 빼서 금빛으로 되돌린다."""
    x0,y0,x1,y1=bx
    if glowy is None:
        raw=f.astype(np.float32)/255;ex=np.minimum(raw[...,0],raw[...,2])-raw[...,1];eb=min(bg[0],bg[2])-bg[1]
        a=1-np.clip((ex-.17)/(eb-.17-.03),0,1);IN=np.zeros_like(a);IN[max(y0,0):max(y1,0),x0:x1]=1;IN=cv2.GaussianBlur(IN,(9,9),0);a=np.where(IN>.5,np.clip(a/.82,0,1),a)
        t=1-np.clip((ex-.10)/(eb-.10),0,1);t=np.where(a>=1,1,np.maximum(t,.05))[...,None]
        c=np.clip((raw-(1-t)*bg)/t,0,1);k=np.clip(np.minimum(c[...,0],c[...,2])-c[...,1]-.12,0,1)[...,None]*np.clip((.98-a)/.1,0,1)[...,None];c=c-k*np.float32([1,0,.8])
        a=np.where(a>=1,1,np.clip((a-.13)/.82,0,1));n_,lb,st,_=cv2.connectedComponentsWithStats((a>.08).astype(np.uint8));a=a*((st[:,4]>14)[lb]*(lb>0));a=a[...,None].astype(np.float32);c=deep(c);return np.dstack([c*a,a]).astype(np.float32)
    q=b.key(f,False,bg=bg);a=q[...,3:].copy();A=np.maximum(a,1e-3);c=np.clip(q[...,:3]/A,0,1)
    IN=np.zeros(a.shape[:2],np.float32);IN[max(y0,0):max(y1,0),x0:x1]=1;IN=cv2.GaussianBlur(IN,(9,9),0)[...,None]
    solid=nd.binary_erosion(nd.binary_fill_holes(a[...,0]>.5) if glowy is None else a[...,0]>.5,iterations=2)[...,None]
    ab=np.where(solid,1,np.clip((a-.10)/.85,0,1));raw=np.clip(f.astype(np.float32)/255,0,1);cb=deep(np.where(solid,raw,c))   # 몸: 분홍 꽃잎이 비치지 않게
    r,g,bl=c[...,:1],c[...,1:2],c[...,2:]
    if glowy is not None:
        ex=np.minimum(raw[...,0],raw[...,2])-raw[...,1];IN=IN*(1-cv2.GaussianBlur(np.clip((ex-.07)/.07,0,1),(5,5),0))[...,None]   # 몸 둘레라도 자주가 비친 빛은 효과로 다룬다
        vio=np.clip((bl-r+.02)/.06,0,1)                                                        # 보랏빛 꽃·청록 빛은 그대로
        pink=np.clip((r-g)/.10,0,1)*np.clip((bl/np.maximum(g,.05)-.62)/.12,0,1)*(1-vio)
        y=np.maximum(np.maximum(r,bl),.6)
        gold=np.concatenate([y,y*(.80+.20*np.clip((g-.72)/.26,0,1)),y*(.42+.55*np.clip((g-.80)/.2,0,1))],2)
        c=c*(1-pink)+(y*np.float32([.70,.82,1]) if cool else gold)*pink
        w=np.clip((.96-a)/.25,0,1)*(1-vio);y=c.max(2,keepdims=True)*.3+.7;c=c*(1-w)+np.minimum(y*np.float32(glowy),1)*w;ae=np.clip((a-.17)/.80,0,1)
    else:
        k=np.clip(np.minimum(r,bl)-g,0,1);ae=np.where(solid,1,np.clip((a-.12)/.82,0,1));c=np.where(solid,raw,c-np.clip((.97-a)/.2,0,1)*k*np.float32([.8,0,.6]))
    a=ab*IN+ae*(1-IN);c=np.clip(cb*IN+c*(1-IN),0,1);return np.dstack([c*a,a]).astype(np.float32)
def gen(out,vid,r,sid,sk,start,hit,idx,foot,burst,glowy=None,hov=0,fade=None,pr=None,box=None,cool=False,shift=None,up=None,tidy=None,after=None,edge=40,small=None,D=D,p=p,push=0):
    A0=b.read(vid);F=[row(f,r) for f in A0];bg=np.median(np.concatenate([f[:12].reshape(-1,3) for f in F[:1]]),0).astype(np.float32)/255
    cx,gy=foot;gy-=TOP[r]+(0 if r==0 else 2);S=1/p;x0,(bx,by)=burst[0],burst[1];tx=cx+328*p;ty=gy-(b.G-0-(-6))*p+0  # 상대 몸 가운데(y=-6)
    kx=(tx-x0)/(bx-x0);by-=TOP[r]+(0 if r==0 else 2);ty0=0
    if up:                                                                                # 막대 위로 튄 꽃도 살린다: 위칸 아래쪽 54px를 붙이고 막대는 지운다
        Hh=54;gy+=Hh;ty+=Hh;by+=Hh
        for n in range(len(F)):
            U=np.empty((Hh,F[n].shape[1],3),np.uint8);U[:]=(bg*255).astype(np.uint8)
            if n>=up:
                z=A0[n][426-Hh:426].copy();dk=cv2.dilate(((z.max(2)<95)|((z.max(2)<200)&(z[...,1]<50))).astype(np.uint8),np.ones((3,3)))>0;dk[:Hh-18]=0;z[dk]=(bg*255).astype(np.uint8);U[:,430:]=z[:,430:]
            F[n]=np.vstack([U,F[n]])
    HH=F[0].shape[0];dy=ty-by;W=int(x0+(1112-x0)*kx)+2;W=max(W,int(1290*p/2.2)) if after else W
    X,Y=np.meshgrid(np.arange(W,dtype=np.float32),np.arange(HH+60,dtype=np.float32));X2=np.where(X<=x0,X,x0+(X-x0)/kx);u=np.clip((X-x0)/(tx-x0),0,1);u=u*u*(3-2*u);Y2=Y-20-dy*u
    if shift:                                                                             # 늘이지 않고 xs 오른쪽만 옮긴다
        xs,sh=shift;kx=1;X2=np.where(X<xs,X,np.where(X<xs+sh,-99,X-sh))
    if small:                                                                             # 1단계: 지팡이 끝은 그대로 두고 상대 쪽으로 갈수록 작게
        sm,ytip=small;ytip+=20;yt=ty+20;D0=tx-x0;d=np.clip(tx-X,0,D0);ds=d/sm-(1/sm-1)*d*d/D0;Xv=np.where(X<=x0,X,np.where(X<tx,tx-ds,tx+(X-tx)/sm))
        u2=np.clip((X-x0)/(D0*.55),0,1);u2=u2*u2*(3-2*u2);yc=ytip*(1-u)+yt*u;Yv=yc+(Y-yc)/(1-(1-sm)*u2)
        X2=np.where(Xv<=x0,Xv,x0+(Xv-x0)/kx);uv=np.clip((Xv-x0)/(tx-x0),0,1);uv=uv*uv*(3-2*uv);Y2=Yv-20-dy*uv
    print(sid,sk,'가로 배율',round(kx,3),'내림',round(dy/p,1))
    B,E=[],[]
    for n in idx:
        q=matte(F[n],bg,glowy,(cx+box[0],int(gy)+box[1],cx+box[2],int(gy)+box[3]),cool)
        if n>=start:
            if tidy:q=tidy(n,q)
            e=np.clip((np.arange(q.shape[1])[::-1])/edge,0,1)*np.clip(np.arange(q.shape[1])/12,0,1);v=np.clip(np.arange(q.shape[0])/10,0,1)*np.clip(np.arange(q.shape[0])[::-1]/8,0,1);q=q*(e[None]*v[:,None]).astype(np.float32)[...,None]
            if shift:
                xs=452 if n<=39 else shift[0];X2=np.where(X<xs,X,np.where(X<xs+shift[1],-99,X-shift[1]))
            q=cv2.remap(q,X2.astype(np.float32),Y2.astype(np.float32),cv2.INTER_LINEAR,borderValue=0)
            if after:q=after(n,q,tx-push)
            if push:                                                                      # 몸을 대기 크기에 맞추며 가까워진 꽃밭을 상대 자리로 다시 민다
                w1=q.shape[1]+push;xx=np.arange(w1,dtype=np.float32);v=np.clip((xx-340)/(550+push-340),0,1);q=cv2.remap(q,np.tile((xx-push*v)[None],(q.shape[0],1)).astype(np.float32),np.tile(np.arange(q.shape[0],dtype=np.float32)[:,None],(1,w1)),cv2.INTER_LINEAR,borderValue=0)
            if after:q=(q*np.clip(np.arange(q.shape[0])[::-1]/26,0,1)[:,None,None]*np.clip(np.arange(q.shape[1])[::-1]/20,0,1)[None,:,None]).astype(np.float32)
            if fade and n>fade[0]:q=q*float(np.clip(1-(n-fade[0])/(fade[1]-fade[0]),0,1)) if 0 else q
            E.append(q);m=np.zeros((HH,1112,4),np.float32);m[int(gy)-60:int(gy)-40,int(cx)-8:int(cx)+8]=.021;B.append(m)
        else:B.append(q);E.append(None)
    # 잘림 검사: 전투 창(위 -121, 아래 +87, 왼쪽 -166, 오른쪽 +494) 가장자리에 또렷한 그림이 걸리는지, 원본 영상 끝에 닿는지
    yt,yb=(-121-(b.G-hov))*p+gy+20,(87-(b.G-hov))*p+gy+20;xl,xr=cx-166*p,cx+494*p;bad={}
    # 창 맞춤: 창 위·아래로 넘치는 만큼만 가장자리 구간을 부드럽게 눌러 담고, 그래도 남는 것은 창 끝에서 옅어지게 한다
    ex=[np.where((e[...,3]>.25).sum(1)>2)[0] for e in E if e is not None];ex=[v for v in ex if len(v)];lo,hi=min(v.min() for v in ex),max(v.max() for v in ex);Zt,Zb=yt+70,yb-46;hh,ww=[e for e in E if e is not None][0].shape[:2];yy=np.arange(hh,dtype=np.float32);ys=yy.copy()
    if lo<yt+3:kt=min((Zt-lo)/(Zt-yt-3),1.45);v=np.clip((Zt-yy)/(Zt-yt),0,None);ys=np.where(yy<Zt,Zt-(Zt-yy)*(1+(kt-1)*np.minimum(v*1.6,1)),ys)
    if hi>yb-3:kb=min((hi-Zb)/(yb-3-Zb),1.6);v=np.clip((yy-Zb)/(yb-Zb),0,None);ys=np.where(yy>Zb,Zb+(yy-Zb)*(1+(kb-1)*np.minimum(v*1.6,1)),ys)
    if lo<yt+3 or hi>yb-3 or xr<ww:
        mx,my=np.meshgrid(np.arange(ww,dtype=np.float32),ys.astype(np.float32));fd=np.clip((yy-yt-1)/9,0,1)*np.clip((yb-1-yy)/7,0,1);fx_=np.clip((xr-1-np.arange(ww))/12,0,1)*np.clip((np.arange(ww)-xl-1)/8+(xl<0),0,1);print('창 맞춤',sk,'위',round(yt-lo),'아래',round(hi-yb))
        E=[None if e is None else (cv2.remap(e,mx,my,cv2.INTER_LINEAR,borderValue=0)*(fd[:,None]*fx_[None])[...,None]).astype(np.float32) for e in E]
    for n,e in zip(idx,E):
        if e is None:continue
        a=e[...,3];hh,ww=a.shape
        for nm,v in(('위',a[int(max(yt,0))]),('아래',a[int(min(yb,hh-1))]),('왼쪽',a[:,int(max(xl,0))]),('오른쪽',a[:,int(min(xr,ww-1))])):
            if (v>.35).sum()>4:bad.setdefault(nm,[]).append((n,int((v>.35).sum())))
    print('잘림 검사',sid,sk,{k:f'{len(v)}칸 {v[0][0]}~{v[-1][0]} 최대 {max(x[1] for x in v)}px' for k,v in bad.items()} or '없음')
    rel=next(k for k,e in enumerate(E) if e is not None);h=min(range(len(idx)),key=lambda k:abs(idx[k]-hit))
    os.makedirs(out+'/'+sid,exist_ok=True);P=f'{out}/{sid}/{sk}'
    c,f=b.body([(q,S,(cx,gy),(0,b.G-hov)) for q in B],D,P+'.webp');g,m=b.fx(E[rel:],S,D,((cx,gy+20),(0,b.G-hov)),P+'_vfx.webp')
    n=c['frames'];c.update(seconds=n/20,release=round(rel/n,4),impact=round(h/n,4),sync_hit=True,sized=True,effect=dict(g,start_frame=rel,impact_frame=h-rel,keep_on_miss=True),presentation=pr or dict(field_flash=.14,shake=5.0,shake_time=.22))
    json.dump([c,dict(f,fx=m)],open(P+'.json','w'),default=lambda o:o.item());print('발사',rel,'명중',h,'/',n)
    V=[];sel=np.linspace(max(rel-2,0),len(idx)-1,20).astype(int)
    for k in sel:
        q=E[k] if E[k] is not None else np.pad(B[k],((20,40),(0,max(W-1112,0)),(0,0)))[:HH+60,:W];o=over(np.full((*q.shape[:2],3),(.27,.46,.24),np.float32),q);cv2.circle(o,(int(tx),int(ty+20)),6,(1,.2,.1),2);V.append(cv2.resize(o,(460,220),interpolation=cv2.INTER_AREA))
    cv2.imwrite(P+'_see.png',(np.vstack([np.hstack(V[i:i+4]) for i in range(0,20,4)])[...,::-1]*255).clip(0,255).astype(np.uint8))
def beam(n,q):
    """초롱령: 곧은 빛줄기와 십자 섬광은 지팡이 끝의 작은 빛으로 줄이고, 방울꽃과 보드라운 바람결만 남긴다."""
    a=q[...,3:];c=q[...,:3]/np.maximum(a,1e-3);h,w=a.shape[:2];X=np.arange(w,dtype=np.float32)[None,:,None];Y=np.arange(h,dtype=np.float32)[:,None,None]
    g=np.minimum(c[...,1:2],.92*c[...,2:]+.02);v=np.clip((.95-a)/.15,0,1);c=c.copy();c[...,1:2]=c[...,1:2]*(1-v)+g*v                 # 빛 가장자리의 푸른 기
    if not 33<=n<=60:return np.dstack([c*a,a]).astype(np.float32)
    D=np.maximum(X-386,0);off=np.abs(Y-(285-.04*D-.00032*D*D));band=np.clip((34+.02*D-off)/14,0,1)*np.clip((X-345)/30,0,1)
    hot=np.clip((c.min(2,keepdims=True)-.62)/.12,0,1)*(a>.05);hot=cv2.GaussianBlur(cv2.dilate(hot.astype(np.float32),np.ones((9,9))),(15,15),0)[...,None]*band
    soft=np.clip(1-off/(30+.03*D),0,1)**.7*(.46+.30*np.clip((X-400)/300,0,1))*np.clip((a+.2),0,1)
    A=a*(1-hot)+np.minimum(a,soft)*hot;c=c*(1-hot)+np.float32([.70,.71,1])*hot                                               # 바람결: 옅은 보라, 가운데가 진하고 가장자리로 풀린다
    if n<46:
        wh=np.clip((c.min(2,keepdims=True)-.70)/.1,0,1);wh=cv2.GaussianBlur(cv2.dilate(wh.astype(np.float32),np.ones((5,5))),(5,5),0)[...,None]
        ray=np.clip((off-np.minimum(20+.12*D,40))/14,0,1)*np.maximum(np.clip((.62-a)/.2,0,1),wh)*np.clip((X-285)/45,0,1);star=np.clip((30-np.abs(X-386))/12,0,1)*np.clip((np.abs(Y-285)-34)/18,0,1);A=A*(1-ray)*(1-star)
        t=np.exp(-((X-386)**2+(Y-285)**2)/(2*17.**2))*np.clip((46-n)/9,0,1);A=A+(1-A)*t;c=c*(1-t)+np.float32([.95,.96,1])*t
    return np.dstack([c*A,A]).astype(np.float32)
def flash(n,q):
    """꽃바람 춤: 위칸에서 번진 빛을 지우고, 터지는 순간의 뿌연 테두리를 따뜻한 빛으로 바꾼다."""
    a=q[...,3:].copy();c=q[...,:3]/np.maximum(a,1e-3);h=a.shape[0]
    if n<66:a[:80]*=np.clip((a[:80]-.5)/.2,0,1)
    if 65<=n<=71:w=np.clip((.9-a)/.4,0,1);c=c*(1-w)+np.float32([1,.95,.80])*w;a=np.where(a<.9,np.clip((a-.16)/.74,0,1)*.9,a)
    return np.dstack([c*a,a]).astype(np.float32)
def cut(q,lo,hi,x0,rect=.42):
    """따로 떨어진 꽃을 한 송이씩 오린다."""
    L=[];h,w=q.shape[:2];k,lb,st,_=cv2.connectedComponentsWithStats((q[...,3]>.45).astype(np.uint8))
    for j in range(1,k):
        x,y,a,c,ar=st[j]
        if x>x0 and lo<ar<hi and .55<a/c<1.8 and x+a<w-24 and y>5 and y+c<h-6 and ar/(a*c)>rect:
            z=q[y-3:y+c+3,x-3:x+a+3]*(cv2.dilate((lb[y-3:y+c+3,x-3:x+a+3]==j).astype(np.uint8),np.ones((3,3))))[...,None];m=max(z.shape[:2])+16;o=np.zeros((m,m,4),np.float32);p,r=(m-z.shape[0])//2,(m-z.shape[1])//2;o[p:p+z.shape[0],r:r+z.shape[1]]=z;L.append(o)
    return L
ART={}
def art():
    """세 영상에서 재료를 꺼낸다: 방울꽃(초롱령), 색색 꽃(백화선령), 보랏빛 회오리(백화 만발)."""
    if ART:return ART
    A=b.read('bell3.mp4');g=lambda r:np.median(row(A[0],r)[:12].reshape(-1,3),0).astype(np.float32)/255;ART['bell']=sum([cut(beam(n,matte(row(A[n],0),g(0),(.86,.93,1),(98,188,300,398),True)),1500,4600,520) for n in(44,48,52)],[])
    W=[]
    for n in range(70,80):
        q=matte(row(A[n],1),g(1),None,(0,0,1,1));Y=np.arange(q.shape[0])[:,None,None];X=np.arange(q.shape[1])[None,:,None];W.append((q*np.clip((330-Y)/26,0,1)*np.clip((X-436)/20,0,1)*np.clip((1108-X)/40,0,1)).astype(np.float32)[:345,430:])
    ART['wind']=W;B=b.read('bell2.mp4');bg=np.median(row(B[0],1)[:12].reshape(-1,3),0).astype(np.float32)/255;ART['bloom']=sum([cut(matte(row(B[n],1),bg,None,(0,0,1,1)),900,5200,470) for n in(71,74)],[]);print('방울꽃',len(ART['bell']),'색색 꽃',len(ART['bloom']))
    return ART
def stamp(o,z,x,y,sc,ang,al):
    m=z.shape[0];r=int(m*sc*.75)+2;x0,y0=int(x)-r,int(y)-r;M=cv2.getRotationMatrix2D((m/2,m/2),ang,sc);M[0,2]+=r+(x-int(x))-m/2;M[1,2]+=r+(y-int(y))-m/2
    k=cv2.warpAffine(z,M,(2*r,2*r),flags=cv2.INTER_LINEAR)*al;H_,W_=o.shape[:2];a,c=max(x0,0),max(y0,0);e,f=min(x0+2*r,W_),min(y0+2*r,H_)
    if e<=a or f<=c:return
    k=k[c-y0:f-y0,a-x0:e-x0];o[c:f,a:e]=k+o[c:f,a:e]*(1-k[...,3:])
def dots(o,C,t,N,sp,cols,seed,life=11.):
    """동그란 꽃가루 빛이 퍼지며 떠오른다."""
    if t<0 or t>life+4:return
    R=np.random.default_rng(seed);m=np.zeros((*o.shape[:2],4),np.float32)
    for _ in range(N):
        th=R.uniform(0,2*np.pi);v=R.uniform(.35,1.)*sp;d=R.uniform(0,3);r=R.uniform(2.8,8.);c=cols[R.integers(len(cols))];k=t-d
        if k<0:continue
        e=1-np.exp(-k/3.);x=C[0]+np.cos(th)*v*e;y=C[1]+np.sin(th)*v*.72*e-2.2*k;al=float(np.clip(1-(k-3)/(life-3),0,1))*(.75+.25*np.sin(k*1.7+th*5))
        if al<=0 or not(12<x<o.shape[1]-12 and 12<y<o.shape[0]-12):continue
        g=int(r*3)+2;a=np.hypot(np.arange(2*g+1)[None]-g-(x-int(x)),np.arange(2*g+1)[:,None]-g-(y-int(y)));w=(np.clip(r-a+.5,0,1)+.38*np.exp(-(a/(r*1.5))**2)).clip(0,1)*al;core=np.clip(1-a/(r*.8),0,1)[...,None]
        x0,y0=int(x)-g,int(y)-g;A,B_=max(0,x0),max(0,y0);E_,F_=min(o.shape[1],x0+2*g+1),min(o.shape[0],y0+2*g+1);col=(np.float32(c)*(1-core)+core)*w[...,None];k4=np.dstack([col,w]).astype(np.float32)[B_-y0:F_-y0,A-x0:E_-x0];o[B_:F_,A:E_]=k4+o[B_:F_,A:E_]*(1-k4[...,3:])
def ring(o,C,Z,t,T,N,seed,R0=105,H=98,rate=11.,sc0=(.62,1.),fly=1.,life=7.,front=.25,w0=58):
    """꽃들이 상대를 휘감아 돌다가 T에 한꺼번에 흩어진다. t: 게임 칸."""
    R=np.random.default_rng(seed);BK,FR=[],[]
    for j in range(N):
        h=((j*7)%N)/(N-1)*2-1;ph=j*2.39996+R.uniform(-.3,.3);sc=R.uniform(*sc0);sp=R.uniform(-14,14);z=Z[j%len(Z)];t0=R.uniform(0,3.2);v=R.uniform(.8,1.25)*fly;a0=R.uniform(0,360)
        if t<t0:continue
        s=t-t0;th=ph-2*np.pi*min(s,T-t0)/rate;gr=min(1,s/5);rr=R0*(1.42-.42*gr)*(.74+.30*abs(h))*(1+.10*np.sin(j));x=C[0]+rr*np.cos(th);y=C[1]+h*H+.25*R0*np.sin(th);al=min(1,s/2.5);dp=np.sin(th)
        if t>T:
            k=t-T;e=1-np.exp(-k/3.4);x+=np.cos(th)*150*v*e;y+=(h*95+np.sin(th)*50-34)*v*e+.55*k*k;al*=float(np.clip(1-(k-life*.55)/(life*.75),0,1));sc*=1+.15*e
        (BK if dp<0 else FR).append((z,x,y,sc*(1+.12*dp),a0+sp*s*1.6,al*(1 if dp>=0 or abs(x-C[0])>w0 or t>T else front)))
    for f in BK+FR:stamp(o,*f)
def pop(o,C,k,r,col,a=.75):
    if not 0<=k<=3:return o
    d=np.hypot(np.arange(o.shape[1])[None]-C[0],np.arange(o.shape[0])[:,None]-C[1]);m=(np.exp(-(d/(r*(1+.4*k)))**2)*(a-.24*k)).clip(0,1).astype(np.float32)[...,None];return np.dstack([m*np.float32(col),m])+o*(1-m)
def finale(n,q,tx,T0,hit,C,fly,N,seed,R0=130,H=105):
    """백화선령(3단계): 색색 꽃송이가 휘돌다 터지고 금빛 꽃가루가 두 번 퍼진다."""
    if n<T0:return q
    A=art();o=q.copy();t=(n-T0)/2.;T=(hit-T0)/2.;ring(o,C,A['bloom'],t,T,N,seed,R0=R0,H=H,sc0=(.6,1.25),fly=fly,life=10.,front=.8);gold=((1,.86,.38),(1,.95,.70),(1,.70,.80),(.80,.72,1))
    dots(o,C,t-T,34,270,gold,seed+1,13.);dots(o,C,t-T-3,26,330,gold,seed+2,13.);return pop(o,C,t-T,95,(1,.95,.80),.85).astype(np.float32)
def garden2(n,q,tx):return finale(n,garden(n,q,tx),tx,66,74,(tx,250.),1.3,30,11)
def dance3(n,q,tx):return finale(n,q,tx,60,68,(tx,300.),1.3,12,21,R0=140,H=110) if n>=66 else q
def star(n,q):
    """백화 만발: 위칸 섬광이 막대를 넘어온 줄과 꽃밭 둘레의 뿌연 기운을 지운다."""
    h,w=q.shape[:2];X=np.arange(w)[None,:];Y=np.arange(h)[:,None]
    if n<66:
        a=q[...,3];f=np.where(X>452,np.clip((a-.30)/.6,0,1)/np.maximum(a,1e-3),1);q=q*np.minimum(f,1/np.maximum(a,1e-3))[...,None].astype(np.float32)
    if 33<=n<=46:
        k=np.clip((26-np.abs(X-386))/8,0,1)*np.clip((165-Y)/20,0,1);k=k*np.where((np.abs(X-386)<26)&(Y>95)&(n<38),np.clip((130-Y)/20,0,1),1);q=q*(1-k[...,None]).astype(np.float32)
    return q
def garden(n,q,tx):
    """백화 만발: 오른쪽 끝에서 잘린 흰 꽃은 제 꽃잎을 72도 돌려 채우고, 꽃밭 끝은 왼쪽 가장자리를 뒤집어 잇는다. 아래 끝은 둥글게."""
    h,w=q.shape[:2];o=np.zeros((h,1320,4),np.float32);o[:,:min(w,1320)]=q[:,:1320];sh=GX[1];cut=1112+sh;X=np.arange(1320);Y=np.arange(h)[:,None]
    e0=(424 if n>39 else 452)+sh
    if n<84:
        L=o[:,e0-6:e0+172][:,::-1].copy();o[:,cut-3:]=0
        if 50<=n<=66:
            c0=np.float32([1180,176 if n>=52 else 179]);sy=1.0 if n>=52 else .85
            T=np.float32([[1,0],[0,sy]]);th=np.deg2rad(TURN);R=T@np.float32([[np.cos(th),-np.sin(th)],[np.sin(th),np.cos(th)]])@np.linalg.inv(T);M=np.hstack([R,(c0-R@c0)[:,None]])
            K=o.copy();r=np.hypot(X[None]-c0[0],(Y-c0[1])/sy);K=K*np.clip((82-r)/4,0,1)[...,None].astype(np.float32);K=cv2.warpAffine(K,M,(1320,h),flags=cv2.INTER_CUBIC).clip(0,1)
            z=np.clip((X-(cut-22))/14,0,1)[None,:,None].astype(np.float32)*(Y[...,None]<267);o=o*(1-z)+K*z
        g=np.clip((X-(cut-26))/20,0,1)[None]*np.clip((Y-267)/12,0,1) if n<=66 else np.clip((X-(cut-110))/100,0,1)[None]**1.5*np.ones((h,1));o=o*(1-g[...,None]).astype(np.float32)   # 아래쪽 잎은 새 끝자락 뒤에서 옅어진다
        if n>66:L[:h-130]=0;L[h-130:h-110]*=np.linspace(0,1,20,dtype=np.float32)[:,None,None]
        x1=1309;x0=x1-L.shape[1];L=L*np.clip(np.arange(L.shape[1])/12,0,1)[None,:,None].astype(np.float32);o[:,x0:x1]=L+o[:,x0:x1]*(1-L[...,3:])
    d=np.clip((X-929)/380,-1,1);lim=(20+408-2)-30*d**2;m=np.where(X[None]>e0-14,np.clip((lim[None]-Y)/5,0,1),1);return (o*m[...,None]).astype(np.float32)
TURN=72
BABY={}
def baby():
    """방울링(1단계) 재료: 금방울·음표·노란 꽃잎·꽃가루 뭉치·터지는 고리를 새 영상에서 오린다."""
    if BABY:return BABY
    A=b.read('bell4.mp4');g=[np.median(row(A[0],r)[:12].reshape(-1,3),0).astype(np.float32)/255 for r in(0,1)];M=lambda n,r:matte(row(A[n],r),g[r],None,(0,0,1,1))
    Q=[M(n,0) for n in(30,36,42)];BABY['bell']=sum([cut(q,2000,6500,330) for q in Q],[]);BABY['note']=sum([[z for z in cut(q,150,900,330,.2) if z[...,:3].sum()/max(z[...,3].sum(),1)<1.9] for q in Q],[]);BABY['petal']=sum([cut(M(n,0),130,1500,560,.3) for n in(64,66,68)],[]);BABY['puff']=sum([cut(M(n,1),6000,16000,330) for n in(62,66,70)],[])
    R=[]
    for n in range(74,92,2):
        q=M(n,1)[244-160:244+160,905-160:905+160];y,x=np.mgrid[:q.shape[0],:320];R.append((q*np.clip((158-np.hypot(x-160,(y-160)))/14,0,1)[...,None]).astype(np.float32))
    BABY['bell']=[warm(z,.42,.72,.3,.6) for z in BABY['bell']];BABY['petal']=[warm(z,.70,.55,.3,.6) for z in BABY['petal'] if z[...,3].sum()>330];BABY['puff']=[warm(z,.74,.70,.62,.33) for z in BABY['puff']];BABY['pop']=[warm(z,.74,.70,.5,.4) for z in R];print({k:len(v) for k,v in BABY.items()});return BABY
def warm(z,gr,bl,lo,wd):
    """금빛 재료 가장자리에 묻은 자주를 따뜻한 색으로 되돌리고 뿌연 테두리를 걷는다."""
    a=z[...,3:];c=z[...,:3]/np.maximum(a,1e-3);r,g,b_=c[...,:1],c[...,1:2],c[...,2:];g=np.maximum(g,r*gr);b_=np.minimum(b_,g*bl);a=np.clip((a-lo)/wd,0,1);return np.dstack([np.concatenate([r,g,b_],2)*a,a]).astype(np.float32)
RAW={}
def solo(n,q,r=1):
    """몸만 남긴다. 원본에서 방울·꽃가루가 꽃가지를 가리는 칸은 같은 자세의 깨끗한 칸을 쓴다."""
    s={14:28,16:30,18:32,20:34,22:36,24:34,26:32}.get(n) if r==0 else ({48:62,50:63,52:64,54:65,56:66,58:67,60:68,62:69}.get(n))
    if s:
        if not RAW:RAW['A']=b.read('bell4.mp4')
        A=RAW['A'];bg=np.median(row(A[0],r)[:12].reshape(-1,3),0).astype(np.float32)/255;q=matte(row(A[s],r),bg,None,(63,175,268,396),False)
    a=q[...,3];k,lb,st,_=cv2.connectedComponentsWithStats(cv2.dilate((a>.3).astype(np.uint8),np.ones((3,3))));o=np.zeros_like(a);m=1+int(np.argmax(st[1:,4]))
    for j in range(1,k):
        x,y,w,h,ar=st[j]
        if j==m or(ar>60 and x<150 and y<330):o[lb==j]=1
    o[:,372:]=0;q=q*cv2.GaussianBlur(o,(3,3),0)[...,None];a=q[...,3:];c=q[...,:3]/np.maximum(a,1e-3)
    e=np.clip(np.minimum(c[...,0],c[...,2])-c[...,1]-.03,0,1)*np.clip((.62-c.max(2))/.15,0,1);c=c.copy();c[...,0]-=e;c[...,2]-=e;return np.dstack([c*a,a]).astype(np.float32)
def sway(q,sh,sq,cx=170,gy=396):
    """발은 땅에 둔 채 몸을 앞뒤로 기울이고(sh) 살짝 눌렀다 편다(sq)."""
    M=np.float32([[1+sq*.5,sh,cx-(1+sq*.5)*cx-sh*gy],[0,1-sq,gy*sq]]);return cv2.warpAffine(q,M,(q.shape[1],q.shape[0]))
def put(o,z,x,y,sx,sy,ang,al=1.):
    m=z.shape[0];r=int(m*max(sx,sy)*.75)+3;x0,y0=int(x)-r,int(y)-r;R=cv2.getRotationMatrix2D((m/2,m/2),ang,1.);M=np.vstack([R,[0,0,1]]);S_=np.float32([[sx,0,r+(x-int(x))-m/2*sx],[0,sy,r+(y-int(y))-m/2*sy],[0,0,1]]);k=cv2.warpAffine(z,(S_@M)[:2],(2*r,2*r),flags=cv2.INTER_LINEAR if min(sx,sy)>.6 else cv2.INTER_AREA)*al
    H_,W_=o.shape[:2];a,c=max(x0,0),max(y0,0);e,f=min(x0+2*r,W_),min(y0+2*r,H_)
    if e>a and f>c:k=k[c-y0:f-y0,a-x0:e-x0];o[c:f,a:e]=k+o[c:f,a:e]*(1-k[...,3:])
B1=[0,3,6,8]+list(range(10,46,2))+list(range(80,97))
B2=[0,4,8,12,18,26,34,40,43]+list(range(46,80,2))+list(range(80,97))
def hop1(n,q):
    """폴짝 뛰며 방울을 흔든다: 영상에서는 공중에 떠 있어 발을 제 높이로 옮긴다."""
    q=solo(n,q,0);k=B1.index(n);ys=np.where((q[:,60:260,3]>.5).sum(1)>6)[0].max();j=lambda a,c,h:h*4*max(0,(k-a)*(c-k))/((c-a)**2) if a<k<c else 0
    want=391-j(4,10,44)-j(10,15,26);d=want-ys if 10<=n<46 else 0;w=np.sin(np.pi*(k-6)/2.6)*np.clip(min((k-5)/2,(22-k)/3),0,1);return sway(cv2.warpAffine(q,np.float32([[1,0,0],[0,1,d]]),(q.shape[1],q.shape[0])),.07*w,.03*w)
def blow2(n,q):
    """후, 후, 후: 뭉치를 하나 불 때마다 몸을 뒤로 젖혔다가 앞으로 내민다."""
    q=solo(n,q);k=B2.index(n);w=sum(np.exp(-((k-11.6-i*2.8)/.85)**2)-.75*np.exp(-((k-10.1-i*2.8)/.8)**2) for i in range(3)) if k>7 else 0;return sway(q,-.085*w,.045*w)
def bells1(n,q,tx):
    """딸랑 울림(1단계): 작은 금방울 셋이 통통 튀어 가서 노란 꽃잎으로 톡톡 터진다."""
    A=baby();o=q.copy();k=B1.index(n);R=np.random.default_rng(4);X0,Y0=300.,262.;ty=275.
    for i in range(3):
        s0=7+i*2.6;L=13.;u=(k-s0)/L;yo=(-26,20,-4)[i];xo=(-26,22,4)[i]
        if 0<=u<1:
            x=X0+(tx+xo-X0)*u;h=abs(np.sin(np.pi*u*2.5));base=Y0+(ty+yo+22-Y0)*u;y=base-70*h*(1-.25*u)+18;c=np.exp(-(h/.22)**2)*min(1,u*8);z=A['bell'][(i*4)%len(A['bell'])];g=min(1,.45+u*6)*.74;put(o,z,x,y,g*(1+.16*c),g*(1-.16*c),26*np.sin(np.pi*u*5+i)-14)
            if 2<k-s0<L-1 and i!=1:v=u-.13;xx=X0+(tx+xo-X0)*v;put(o,A['note'][i%len(A['note'])],xx,Y0-52-14*np.sin(v*17+i),.95,.95,14*np.sin(v*15),float(np.clip(min(v*9,(.9-v)*9),0,1)))
        p=k-s0-L
        if 0<=p<11:
            C=(tx+xo,ty+yo)
            for j in range(8):
                th=2*np.pi*(j+R.uniform(-.2,.2))/8;v=R.uniform(48,92);e=1-np.exp(-(p+.6)/2.4);z=A['petal'][(i*5+j*3)%len(A['petal'])];put(o,z,C[0]+np.cos(th)*v*e,C[1]+np.sin(th)*v*.85*e+.75*p*p*.6,.95,.95,np.degrees(-th)+p*13*(1 if j%2 else -1),float(np.clip((11-p)/5,0,1)))
        else:[R.uniform() for _ in range(16)]
    return o.astype(np.float32)
def puffs1(n,q,tx):
    """꽃가루 구름(1단계): 보송한 꽃가루 뭉치 셋이 구르며 날아가 폭폭 터지고 작은 알갱이로 흩어진다."""
    A=baby();o=q.copy();k=B2.index(n);X0,Y0=318.,276.;ty=270.;P=A['puff']
    for i in range(3):
        R=np.random.default_rng(20+i);s0=11+i*2.8;L=12.;u=(k-s0)/L;yo=(24,-30,0)[i];xo=(-24,20,4)[i];sc=(.56,.62,.72)[i];pos=lambda v:(X0+(tx+xo-X0)*v**.85,Y0+(ty+yo-Y0)*v-34*np.sin(np.pi*v)+15*np.sin(v*13+i*2))
        if 0<=u<1:
            for j in range(5):
                v=u-.06*(j+1)-.02
                if v>0:x,y=pos(v);put(o,P[j%len(P)],x,y+(9 if j%2 else -9)+30*(u-v),*(2*[.17*(1-j/6.5)]),v*400)
            x,y=pos(u);w=.10*np.sin(u*19+i);g=sc*min(1,.30+u*3.2);put(o,P[i%len(P)],x,y,g*(1+w),g*(1-w),-300*u+i*50)
        p=k-s0-L
        if -.0<=p<12:
            C=(tx+xo,ty+yo);N=(9,9,12)[i]
            if p<1.6:put(o,A['pop'][int(p)],C[0],C[1],sc*.9,sc*.9,i*40)
            for j in range(N):
                th=2*np.pi*(j+R.uniform(-.25,.25))/N;v=R.uniform(46,96)*(1,1,1.2)[i];z0=R.uniform(.16,.36);e=1-np.exp(-(p+.9)/2.6);g=z0*np.clip((12-p)/9,0,1)**.8*(1.15 if p<1 else 1)
                if g>.03:put(o,P[(i+j)%len(P)],C[0]+np.cos(th)*v*e,C[1]+np.sin(th)*v*.85*e+.35*p*p-1.5*p,g,g,p*20*(1 if j%2 else -1),float(np.clip((12-p)/5,0,1)))
    return o.astype(np.float32)
TURN=72
GX=(424,119)
F5={}
def raw5(n,r,mode):
    """새 구도 영상(bell5)의 한 칸을 배경 빼고 돌려준다."""
    if (n,r,mode)not in F5:
        if 'A' not in F5:F5['A']=b.read('bell5.mp4')
        A=F5['A'];bg=np.median(row(A[0],r)[:12].reshape(-1,3),0).astype(np.float32)/255;F5[n,r,mode]=matte(row(A[n],r),bg,mode,(210,175,325,330),False)
    return F5[n,r,mode].copy()
SONG=(1,.95,.70);KIT={}
def kit():
    """터질 때 쓰는 재료: 큰 꽃·금방울·음표·잎(새 영상)과 방울꽃(앞서 찍은 초롱령)."""
    if 'big' in KIT:return KIT
    a=art();y=baby();L=[z for n in(74,78) for z in cut(raw5(n,1,None),90,2600,560,.25)];big=[z for z in L if z[...,3].sum()>650];sm=[z for z in L if z[...,3].sum()<=650]
    leaf=[z for z in sm if (z[...,1].sum()>1.15*z[...,2].sum())and(z[...,1].sum()>1.1*z[...,0].sum())];KIT.update(big=big,leaf=leaf or sm,bell=a['bell'],gold=y['bell'],note=y['note']);return KIT
def orbit(C,t,T,Z,N,seed,R0,H,rate,sc0,flat=.28,fly=1.,life=9.,grow=3.,drop=.25,cone=0.):
    """꽃과 방울이 C를 입체로 돌다가 T에 흩어진다. (뒤쪽 그림, 앞쪽 그림) 목록."""
    R=np.random.default_rng(seed);BK,FR=[],[]
    for j in range(N):
        h=((j*7)%N)/max(N-1,1)*2-1;ph=j*2.39996+R.uniform(-.3,.3);sc=R.uniform(*sc0);sp=R.uniform(-14,14);z=Z[j%len(Z)];t0=R.uniform(0,grow);v=R.uniform(.8,1.2)*fly;a0=R.uniform(-30,30)
        if t<t0:continue
        s=t-t0;th=ph-2*np.pi*min(s,T-t0)/rate;rr=R0*(.82+.22*abs(h))*(1-cone*h);x=C[0]+rr*np.cos(th);y=C[1]+h*H+flat*rr*np.sin(th);al=min(1,(s+.6)/2.5);dp=np.sin(th)
        if t>T:
            k=t-T;e=1-np.exp(-k/3.);x+=np.cos(th)*78*v*e;y+=(h*44+np.sin(th)*30-12)*v*e+drop*k*k*.6;al*=float(np.clip(1-(k-life*.55)/(life*.6),0,1))
        (BK if dp<0 else FR).append((z,x,y,sc*(1+.14*dp),a0+sp*s*1.3,al))
    return BK,FR
def over2(q,BK,FR):
    o=np.zeros_like(q)
    for f in BK:stamp(o,*f)
    o=q+o*(1-q[...,3:])
    for f in FR:stamp(o,*f)
    return o.astype(np.float32)
def spot(q,r):
    """영상에 찍힌 목표점 표시(작은 마름모)를 지울 자리."""
    X=np.arange(q.shape[1])[None,:,None];Y=np.arange(q.shape[0])[:,None,None];return np.clip((r-np.hypot(X-817,Y-209))/6,0,1).astype(np.float32)
def waves(n,q):
    """가는 한 줄이던 소리 물결을, 서로 엇갈려 흐르는 금빛·민트·보랏빛 여러 겹으로 넓힌다."""
    a=q[...,3];c=q[...,:3]/np.maximum(a[...,None],1e-3);h,w=a.shape;M=(np.clip((a-.5)/.25,0,1)*np.clip((c[...,1]-.74)/.1,0,1)*np.clip((c.max(2)-.86)/.06,0,1)).astype(np.float32);M[:,:60]=0;M=cv2.GaussianBlur(M,(0,0),1.6)
    X,Y=np.meshgrid(np.arange(w,dtype=np.float32),np.arange(h,dtype=np.float32));u=np.zeros_like(q)
    for j,(col,A,f,al) in enumerate((((.55,.93,.78),25,56.,.80),((1,.82,.38),19,43.,.80),((.74,.64,1),31,70.,.72),((1,.97,.80),11,34.,.70))):
        dy=A*np.sin(X/f-n*.42+j*1.9);dx=.6*A*np.sin(Y/f+n*.33+j*1.3);m=cv2.remap(M,X-dx,Y-dy,cv2.INTER_LINEAR,borderValue=0);m=np.clip(cv2.GaussianBlur(m,(0,0),1.2)*1.25,0,1)*al*(.72+.28*np.sin(X/29-n*.6+j));k=np.dstack([m[...,None]*np.float32(col),m]).astype(np.float32);u=k+u*(1-k[...,3:])
    return (q+u*(1-q[...,3:])).astype(np.float32)
def song36():
    if 's36' not in KIT:KIT['s36']=None;KIT['s36']=song5(36,raw5(36,0,SONG),False)
    return KIT['s36']
def song5(n,q,wv=True):
    """딸랑 울림(2단계): 오른쪽은 빛살이 없는 물결만 남긴다. 64칸 뒤로 오른쪽에 섞인 아래칸 그림도 버린다."""
    X=np.arange(q.shape[1])[None,:,None];k=np.clip((X-425)/22,0,1).astype(np.float32)
    z=raw5(n,0,None);a=q[...,3:];c=q[...,:3]/np.maximum(a,1e-3);az=z[...,3:];cz=z[...,:3]/np.maximum(az,1e-3);sol=np.clip((az-.62)/.25,0,1);cz=cz.copy();d=np.clip(np.minimum(cz[...,0],cz[...,2])-cz[...,1]-.03,0,1)*np.clip((.62-cz.max(2))/.15,0,1);cz[...,0]-=d;cz[...,2]-=d
    pk=np.clip((np.minimum(cz[...,0],cz[...,2])-cz[...,1]+.02)/.05,0,1)*np.clip((cz[...,0]-cz[...,2]+.10)/.08,0,1)*np.clip((cz.mean(2)-.42)/.12,0,1);w=cv2.GaussianBlur((sol[...,0]*(1-pk)).astype(np.float32),(3,3),0)[...,None];soft=cv2.GaussianBlur(np.dstack([c*a,a]).astype(np.float32),(3,3),0);q=(soft*(1-w)+np.dstack([cz*np.maximum(az,a),np.maximum(az,a)])*w).astype(np.float32)
    if 38<=n<=50:q=q*(1-k)+song36()*k
    elif 52<=n<=62:
        a=q[...,3];_,lb,st,_=cv2.connectedComponentsWithStats((a>.28).astype(np.uint8));L=[(st[j,4],j) for j in range(1,len(st)) if st[j,0]+st[j,2]>640 and st[j,2]>60];o=np.zeros_like(a)
        if L:o[lb==max(L)[1]]=1
        o=cv2.GaussianBlur(cv2.dilate(o,np.ones((5,5))),(5,5),0)[...,None];q=q*(1-k)+q*o*k
    elif n>62:q=q*(1-k)
    if n<26:q=q*(1-spot(q,34))
    if n==26 or n==28:q=q*(1-spot(q,10))
    return waves(n,q) if n<=62 and wv else q.astype(np.float32)
def song5b(n,q,tx):
    """방울꽃과 금방울이 물결 끝에서 상대를 두 바퀴 돌고, 꽃잎·음표·잎으로 터진다."""
    K=kit();C=(tx,236.);t=(n-26)/2.;T=7.;hit=40;o=q
    if n>=26:
        BK,FR=orbit(C,t,T,[K['bell'][0],K['gold'][0],K['bell'][3%len(K['bell'])],K['gold'][3],K['bell'][5%len(K['bell'])]],13,5,72,52,7.5,(.50,.74));o=over2(o,BK,FR)
    if n>=hit:
        k=(n-hit)/2.;BK,FR=orbit(C,k+20,20,[K['note'][0],K['leaf'][0],K['big'][1%len(K['big'])],K['note'][1],K['leaf'][1%len(K['leaf'])],K['big'][4%len(K['big'])]],16,9,34,24,9.,(.55,.85),fly=1.25,life=11.);w=min(1,.35+k*.35);o=over2(o,[],[(z,x,y,s_*w,a_,l_) for z,x,y,s_,a_,l_ in BK+FR])
        dots(o,C,k,16,150,((1,.90,.50),(.66,.96,.84),(1,.98,.85)),31,10.);o=pop(o,C,k,58,(1,.97,.82),.85)
    return o.astype(np.float32)
def airy(q,yb,low=0):
    """찰흙처럼 뭉친 바람을 띠로 바꾼다: 둘레보다 밝은 결은 살리고 골은 옅게, 어두운 속과 바닥 그림자는 비운다. 몸(초록·살색과 yb 위쪽)은 그대로."""
    a=q[...,3];c=q[...,:3]/np.maximum(a[...,None],1e-3);l=cv2.GaussianBlur(c.mean(2).astype(np.float32),(0,0),.9);vio=np.clip((c[...,2]-c[...,1]-.03)/.06,0,1);h,w=a.shape;Y=np.arange(h)[:,None];X=np.arange(w)[None]
    m=(vio*np.where(X<430,np.clip((Y-yb)/8,0,1),1)).astype(np.float32);m=cv2.GaussianBlur(m,(3,3),0);ma=m*(l>.42)*a;B=cv2.GaussianBlur(l*ma,(0,0),9.)/np.maximum(cv2.GaussianBlur(ma,(0,0),9.),1e-3)
    t=np.clip((l-B+.035)/.09,0,1);t=(.30+.62*t)*np.clip((l-.45)/.10,0,1);c2=np.clip(c+(1-c)*(.30*m*t)[...,None],0,1);A=a*(1-m*(1-t))
    dk=np.clip((.40-l)/.08,0,1)*np.clip((c[...,0]-c[...,1]+.06)/.05,0,1)*np.where((X<205)|(X>345)|(Y>336),1,0)*np.clip((Y-240)/20,0,1);A=A*(1-cv2.GaussianBlur(cv2.dilate(dk.astype(np.float32),np.ones((3,3))),(3,3),0));return np.dstack([c2*A[...,None],A]).astype(np.float32)
def dance5(n,q,raw_=0):
    """꽃바람 춤(2단계): 몸을 감싼 바람과 회오리를 속이 비치는 띠로. 64·66칸은 회오리가 부풀며 풀린다."""
    X=np.arange(q.shape[1])[None,:,None];h=q.shape[0];Y=np.arange(h)[:,None,None];k=np.clip((X-(440 if n<64 else 480))/20,0,1).astype(np.float32)
    if n>=48:                                                                              # 몸 아래 그림자
        q=q*(1-np.clip((Y-(300 if n<72 else 322))/3,0,1)*(1-k)).astype(np.float32)
    if n in(64,66,68):
        z=raw5(62 if n==66 else 60,1,None);s_={64:1.10,66:1.24,68:1.42}[n];M=np.float32([[s_,0,833*(1-s_)],[0,1+.35*(s_-1),217*(-.35)*(s_-1)]]);z=airy(cv2.warpAffine(z,M,(q.shape[1],h)),0)*{64:.85,66:.6,68:.3}[n]
        if n<68:q=q*(1-k)+z*k
        else:q=q+(z*k)*(1-q[...,3:])
    elif n<64:
        q=airy(q,248 if n<38 else 250)
    if n<40:q=q*(1-spot(q,95 if n<36 else 40))
    if n>=68:                                                                              # 터질 때 가운데 흰빛과 가로세로 빛줄기
        a=q[...,3:];w=1;f=np.where((X>440),np.clip((a-.45)/.4,0,1)/np.maximum(a,1e-3),1);q=q*np.minimum(f,1/np.maximum(a,1e-3)).astype(np.float32);r=np.hypot(X-817,Y-209);q=q*(1-np.clip((24-r)/6,0,1)*(r<40)).astype(np.float32)
        if n>72:q=q*(1-k)+dance5(72,raw5(72,1,None),1)*k
        if raw_:return q.astype(np.float32)
        g=q*k;ys=np.where((g[...,3]>.4).sum(1)>5)[0];rr=max(209-ys.min(),ys.max()-209) if len(ys) else 1;s_=min(.86,136/rr)*(1+.014*max(n-72,0));th=np.deg2rad(1.6*max(n-72,0));cs,sn=s_*np.cos(th),s_*np.sin(th);g=cv2.warpAffine(g,np.float32([[cs,-sn,833-817*cs+209*sn],[sn,cs,217-817*sn-209*cs]]),(q.shape[1],h),flags=cv2.INTER_AREA);q=(q*(1-k)+g*float(np.clip(1-(n-76)/14,0,1))).astype(np.float32)
    if 40<=n<=54:q=q*np.where(X>440,np.clip((Y-14)/12,0,1),1).astype(np.float32)            # 위칸에서 넘어온 빛살
    return q.astype(np.float32)
def dance5b(n,q,tx):
    """방울꽃이 춤추는 몸을 돌다가 회오리를 따라가 상대를 휘감고, 꽃송이로 터진다."""
    K=kit();o=q;Z=[K['bell'][0],K['big'][0],K['bell'][2%len(K['bell'])],K['bell'][4%len(K['bell'])],K['big'][3%len(K['big'])]]
    if 8<=n<=44:
        u=np.clip((n-36)/10,0,1);u=u*u*(3-2*u);C=(280+(tx-280)*u,278-26*u);BK,FR=orbit(C,(n-8)/2.,99,Z,11,41,92-6*u,20+30*u,9.,(.46,.72));o=over2(o,BK,FR)
    if n>=42:
        C=(tx,240.);BK,FR=orbit(C,(n-42)/2.,13,Z,17,42,88,80,6.5,(.50,.84),grow=1.5,fly=1.15,life=9.,cone=.42);o=over2(o,BK,FR)
    if n>=68:
        k=(n-68)/2.;dots(o,C,k,16,150,((.84,.80,1),(1,.96,.85),(.74,.90,1)),44,10.);o=pop(o,C,k,64,(.95,.92,1),.62)
    return o.astype(np.float32)
def make(k):
    O=b.OUT.rstrip('/')
    if k=='ring1':gen(O,'bell4.mp4',0,'budling','seed_missile',8,B1[21],B1,(170,396),(400,(912,262)),None,hov=4,p=p/.96,box=(-107,-215,98,10),tidy=hop1,after=bells1,pr=dict(field_flash=.08,shake=3.0,shake_time=.16))
    P5=1112/660
    if k=='ring2':gen(O,'bell5.mp4',0,'flowerfairy','seed_missile',4,40,list(range(0,74,2))+[76,80,88,96],(280,320),(400,(280+328*P5,320-61*P5)),SONG,hov=2,p=P5,D=1.27,box=(-70,-150,45,10),edge=16,tidy=song5,after=song5b,pr=dict(field_flash=.17,shake=6.5,shake_time=.26))
    if k=='pollen1':gen(O,'bell4.mp4',1,'budling','pollen_cloud',40,B2[24],B2,(170,816),(400,(912,682)),None,hov=7,p=p/.96,box=(-107,-215,98,10),tidy=blow2,after=puffs1,pr=dict(field_flash=.08,shake=3.0,shake_time=.16))
    if k=='dance3':gen(O,'bell2.mp4',1,'gardenqueen','petal_blade',27,66,[0,5,8]+list(range(10,92,2))+[96],(197,803),(400,(850,628)),None,box=(-137,-220,133,20),hov=4,p=p/.96,up=67,edge=30,D=1.38,tidy=flash,after=dance3,pr=dict(field_flash=.24,shake=9.0,shake_time=.36))
    if k=='dance2':gen(O,'bell5.mp4',1,'flowerfairy','petal_blade',6,68,[0,3]+list(range(6,92,2))+[96],(280,742),(400,(280+328*P5,742-61*P5)),None,hov=4,p=P5,D=1.3,box=(-70,-150,45,10),edge=16,tidy=dance5,after=dance5b,pr=dict(field_flash=.17,shake=6.5,shake_time=.26))
    if k=='bloom3':gen(O,'bell3.mp4',1,'gardenqueen','garden_bloom',3,74,list(range(0,50,2))+[51,53,55,57,60,63]+list(range(65,97,2))+[96],(199,803),(400,(800,689.2)),None,box=(-139,-230,216,20),hov=5,p=p/.96,push=30,shift=GX,D=1.38,tidy=star,after=garden2,edge=1,pr=dict(field_flash=.28,shake=10.5,shake_time=.42))
AT=dict(ring1=('budling','seed_missile'),pollen1=('budling','pollen_cloud'),ring2=('flowerfairy','seed_missile'),dance2=('flowerfairy','petal_blade'),dance3=('gardenqueen','petal_blade'),bloom3=('gardenqueen','garden_bloom'))
if __name__=='__main__':
    K=sys.argv[3:] or list(AT)
    with ProcessPoolExecutor(3) as x:list(x.map(make,K))
    P,Z=[json.load(open(b.REPO+'data/'+f)) for f in('spirit_previews.json','spirit_sizes.json')]
    for k in K:
        i,s=AT[k];c,f=json.load(open(b.OUT+f'{i}/{s}.json'));P[i].setdefault('casts',{})[s]=c;Z[i].setdefault('casts',{})[s]=f
    open(b.OUT+'spirit_previews.json','w').write(json.dumps(P,ensure_ascii=False,indent='\t')+'\n');json.dump(Z,open(b.OUT+'spirit_sizes.json','w'),ensure_ascii=False,separators=(',',':'))
