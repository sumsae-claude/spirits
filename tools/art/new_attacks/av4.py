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
def thorn(c,p,w0,al=1,seed=0,brown=0,lf=1):
    """가시덩굴: 밑동이 굵고 끝이 뾰족한 줄기 + 가시 + 잎"""
    n=len(p)
    if n<6 or al<=.01:return
    s=np.linspace(0,1,n);w=w0*(1-s)**.6+1.2;ink=[.13,.22,.08] if not brown else [.20,.12,.07];col=[.33,.56,.22] if not brown else [.47,.32,.19]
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
        s0=(k/n+f*.021)%1;ph=k*2.2+f*.62;t=np.linspace(0,np.pi*1.7,44)+ph;fr=np.sin(t)>0;s=np.clip(s0+np.linspace(-.05,.05,44),0,1);r=R*(.10+.90*s**1.25)
        p=np.stack([x+np.cos(t)*r+lean*s*s+np.sin(f*.23+s*4)*R*.12,y-s*h+np.sin(t)*r*.30],1);w=(1.5+h*.045*(.35+.65*s))*np.sin(np.linspace(.05,np.pi-.05,44))+.2;a=al*min(1,s0*7)*sm((1-s0)/.16)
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
def core(c,x,y,h,R,f,al):
    """시트에 그려진 회오리 그림을 위로 감아 올리며 계속 돌린다"""
    hh=int(max(8,h));ww=int(R*2.5)+8;yy,xx=np.mgrid[:hh,:ww].astype(np.float32);s=1-yy/hh;half=R*(.13+.87*s**1.15);cx=ww/2+np.sin(f*.23+s*4)*R*.10
    u=(xx-cx)/half;u=u+.10*np.sin(u*3+f*.9+s*9);out=0;ph=(f*.055)%1
    for o in(0,.5):
        pp=(ph+o)%1;sv=np.clip(s-(pp-.5)*.24,.02,.985);v=(1-sv)*(TH-1);wt=float(np.clip(1.5-abs(2*pp-1)*2+0,0,1));wt=1-abs(2*pp-1);vi=np.clip(v,0,TH-1).astype(int);out=out+cv2.remap(TW,(TC[vi]+u*TWD[vi]).astype(np.float32),v.astype(np.float32),cv2.INTER_LINEAR)*(1 if wt>.5 else wt*2)*(.62 if 1 else 1)
    out=out*np.clip((1-s)*9,0,1)[...,None];a=np.clip(out[...,3:],0,1);out=np.concatenate([np.minimum(out[...,:3],a),a],2)
    soft=np.clip((1-np.abs(u))*2.2,0,1)*np.clip((1-s)*5,0,1)*.55;soft=pm(np.float32([.60,.82,.92])*np.ones((hh,ww,1),np.float32),soft.astype(np.float32));D(c,soft,x,y,ww/2,hh,al=al);D(c,out,x,y,ww/2,hh,al=al)
def frame(m,f):
    p=P[m];c=bg.copy();hs=HITS[m];h=hs[0];z=p['z'];a0,a1,back=8,A1[m],BACK[m];u=f-a1;dx=dy=rot=0;sx=sy=1;pose='idle';flip=0;bd=0;wk=[.45,1.1,1.3,.6,1.0,1.2][m]
    k=-1
    for q in hs:
        if f>=q:k=f-q
    kn=sh=lift=spin=0
    if k>=0:kn=34*wk*(ease(k/4) if k<4 else 1-sm((k-4)/14));sh=np.sin(k*2.4)*7*wk*max(0,1-k/12)
    if m==1 and k>=0:lift=34*np.sin(np.pi*cl(k/16))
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
        T=np.float32([0,8,14,h-a1,h-a1+5,h-a1+12,back-a1-9,back-a1]);xs=np.float32([PX,PX-46,PX-34,FX-70,FX+95,FX+20,PX+70,PX]);ys=np.float32([G,G-62,G-70,G-26,G-48,G-108,G-66,G])
        def cat(v,t):
            i=int(np.clip(np.searchsorted(T,t,side='right')-1,0,len(T)-2));a,b=T[i],T[i+1];q=(t-a)/(b-a);g=lambda j:(v[min(j+1,len(v)-1)]-v[max(j-1,0)])/(T[min(j+1,len(v)-1)]-T[max(j-1,0)])*(b-a)
            return float((2*q**3-3*q**2+1)*v[i]+(q**3-2*q*q+q)*g(i)+(-2*q**3+3*q*q)*v[i+1]+(q**3-q*q)*g(i+1))
        pos=lambda t:(cat(xs,t),cat(ys,t));X,Y=pos(u);x2,y2=pos(u+.8);flip=x2<X-1 and u>h-a1+4;rot=float(np.clip(np.rad2deg(np.arctan2(y2-Y,abs(x2-X)+4)),-32,28))+(6 if not flip else 0)
        turn=u-(h-a1+6.2)
        sx=max(.25,abs(turn)/3.2) if abs(turn)<3.2 else 1;sy=1
        if f>=back-4:rot*=(back-f)/4
    if not LY['on']:
        for x,r in((X,72*(1-min(.5,(G-Y)/260))),(FX,72-lift*.3)):
            e=np.zeros((H,W),np.float32);cv2.ellipse(e,(int(x),G),(int(r),13),0,0,360,.35,-1);c*=1-cv2.GaussianBlur(e,(0,0),4)[...,None]
    fo=foe[:,::-1];fz=175/foe.shape[0];fi=fo
    if 0<=k<6:w=.75*(1-k/6)*min(1,wk+.05);fi=fo.copy();fi[...,:3]=fi[...,:3]*(1-w)+fi[...,3:]*w
    def enemy():LY['on'] or D(c,fi,FX+kn+sh,G-85-lift,fo.shape[1]/2,fo.shape[0]-85/fz,s=fz,rot=kn*.25*(m!=5)+spin)
    im=p['body'] if pose=='body' else p['idle'];ax=AX[m] if pose=='body' else im.shape[1]/2;base=im.shape[0]
    if m==3 and pose=='body':base-=0
    if bd:im,mm=bend(im,bd,im.shape[1]*(.45 if m<2 else .5));base=base+mm
    if m==5 and pose=='body':   # 꼬리가 크게 물결친다
        yy,xx=np.mgrid[:im.shape[0],:im.shape[1]].astype(np.float32);t=np.clip((165-xx)/165,0,1)*np.clip((250-yy)/150,0,1);im=cv2.remap(im,xx+np.float32(9*np.sin(f*.55))*t,yy+np.float32(12*np.sin(f*.55+1))*t,cv2.INTER_LINEAR)
    if flip:im=im[:,::-1];ax=im.shape[1]-ax;rot=-rot
    def cast(a=1,ox=0,oy=0,layer=None):
        # 공중 회전은 몸 가운데를 축으로 돈다
        if m in(3,4) and pose=='body':D(BD(c) if layer is None else c,im,X+ox,Y-base*z*.5+oy,ax,base*.5,s=z,sx=sx,sy=sy,rot=rot,al=a)
        else:D(BD(c) if layer is None else c,im,X+ox,Y+oy,ax,base,s=z,sx=sx,sy=sy,rot=rot,al=a)
    col=GR if m<3 else BL
    if a0<=f<a1+4:
        v=(f-a0)/(a1+4-a0);o=np.zeros((H,W),np.float32);cv2.ellipse(o,(int(PX),G),(int(105*(1-v*.5)),int(24*(1-v*.5))),0,0,360,1,3,cv2.LINE_AA);c+=cv2.GaussianBlur(o,(0,0),2)[...,None]*col*np.sin(np.pi*cl(v))*.9
    if m==0:
        enemy();cast()
        g=np.random.RandomState(4)
        for j in range(34):   # 꽃잎 바람: 나선을 그리며 날아가 상대를 감싸고 흩어진다
            t0=a1+j*.75;q=(f-t0)/17;ph=g.uniform(0,6.28);sz=g.uniform(.75,1.1);l=solid[j%len(solid)]
            if 0<q<1.9:
                e=min(q,1);r=(10+26*np.sin(np.pi*e*.5));x=PX+82+(FX-PX-82)*e**.92;y=G-98+np.sin(ph+q*7)*r-14*np.sin(np.pi*e);a=min(1,q*7)
                if q>1:w=q-1;r=30+52*w;x=FX+np.cos(ph+w*8)*r*1.15;y=G-92+np.sin(ph+w*8)*r*.85+w*22;a=1-sm((w-.45)/.45)
                D(c,l,x,y,l.shape[1]/2,l.shape[0]/2,s=sz,rot=f*13+j*50,sx=.55+.45*abs(np.sin(f*.33+j)),al=a)
        for j in range(3):   # 바람결은 짧고 부드러운 물결 띠
            q=(f-a1-2-j*8)/17
            if 0<q<1.05:t=np.linspace(0,1,30);x0=PX+90+(FX-PX-130)*q;band(c,np.stack([x0-75*t,G-92+np.sin(t*4+f*.4+j*2)*13+(j-1)*16],1),6*np.sin(np.pi*(t*.94+.03)),.5*min(1,q*5)*(1-sm((q-.85)/.2)),[.90,1,.80])
        for j,q in enumerate(hs):burst(c,(f-q)/18,petal,8+j,5,85,.6);ring(c,(f-q)/9,np.float32([1,.72,.8])*.45)
    if m==1:
        gx,xg=PX+110,FX-105;al=1-sm((f-h-12)/9);q=cl(u/(h-a1-9));e=sm(q)
        def path(j):   # 발밑에서 뻗어 상대 앞까지 엇갈려 기어간다
            x=np.linspace(gx-20,gx+(xg-gx)*e,int(12+56*e));tt=(x-gx)/(xg-gx);return np.stack([x,G-10-abs(np.sin(tt*8.4+j*1.57+.2))*30*np.clip(tt*5,0,1)*np.clip(e*(1.15)-tt+.1,.0,1)**.3],1)
        if u>0 and al>0:
            glow(c,gx+(xg-gx)*e,G-10,70,GR,.5*(1-sm((f-h)/6)))
            rear=sm((u-(h-a1-10))/6);stab=ease((f-h+3)/3) if f>h-3 else 0
            for j in(0,1):
                a=path(j)
                if rear>0:   # 끝이 뱀처럼 고개를 들었다가 내리꽂는다
                    o=a[-1];tip=np.float32([xg-50+j*26,G-10-(150-26*j)*rear])*(1-stab)+np.float32([FX+(26 if j else 4),G-(120 if j else 74)])*stab;mid=np.float32([xg+42-j*20,G-(120-10*j)*rear])*(1-stab)+np.float32([xg-14,G-(170 if j else 128)])*stab;a=np.concatenate([a[:-1],bez([o,o+[34*rear,-10*rear],mid,tip],34)])
                thorn(c,a,17-2*j,al,j*3)
        enemy();cast()
        for i,(ox,an,ln) in enumerate(((-52,-68,150),(6,-96,190),(56,-118,150))):   # 땅에서 솟는 마무리 가시
            r=ease((f-h-1-i)/5)
            if r>0 and al>0:a=np.deg2rad(an);b=np.float32([FX+ox,G+4]);t=b+np.float32([np.cos(a),np.sin(a)])*ln*r;s1=(-1)**i;thorn(c,bez([b,b+(t-b)*.4+[24*s1,0],b+(t-b)*.75-[20*s1,0],t],int(8+26*r)),19,al,i+2)
        for i in range(5):puff(c,(f-a1-2-i*4)/14,gx+(xg-gx)*i/4,40+i,4)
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
                q=(f-(a1+7+j*11))/15
                if 0<q<1.75:e=min(q,1);x=PX+95+(FX-PX-95)*e+max(0,q-1)*38;tw.append((x+np.sin(f*.4+j)*7,(92+44*e+j*18),(42+20*e+j*9),min(1,q*4)*(1-sm((q-1.2)/.5))))
        else:
            q=ease((u-1)/12) if u>0 else 0;al=(1-sm((f-h-2)/9))*cl(u/3);bx,by=X+165*z*1.05+22,Y-118
            if a0+3<=f<a1+2:v=cl((f-a0-3)/(a1-a0-3));[swirl(c,X+95,Y-105,20+34*v+6*j,-f*.6+j*2.1,.8*v,4,1.1) for j in range(3)]
            grow=sm((f-h+4)/9);fade=1-sm((f-h-27)/9)
            if grow>0 and fade>0:tw.append((FX+np.sin(f*.3)*9,300*grow,128*(.35+.65*grow),fade*grow))
        for x,hh,R,a in tw:core(c,x,G+2,hh,R,f,a);twister(c,x,G,hh,R*1.1,f,a*.8,False,n=5 if big else 3)
        if m==5 and al>0 and u>0:
            ex,ey=bx+(FX-10-bx)*q,by+(G-95-by)*q;R=92*(.35+.65*q);tornado(c,bx,by,ex,ey,R,f,al,False,1)
            fx=p['fx'];hh,w=fx.shape[:2];yy,xx=np.mgrid[:hh,:w].astype(np.float32);t=cv2.remap(fx,xx+5*np.sin(yy*.08+f*1.1)*xx/w,yy+5*np.sin(xx*.05-f*.9)*xx/w,cv2.INTER_LINEAR);D(c,t,bx,by,14,hh*.52,s=1,sx=max(.05,np.hypot(ex-bx,ey-by)*1.05/w),sy=(.25+.45*q)*(1+.05*np.sin(f*1.4)),rot=np.rad2deg(np.arctan2(ey-by,max(1,ex-bx))),al=al*.95)
        enemy()
        for x,hh,R,a in tw:
            twister(c,x,G,hh,R*1.1,f,a*.9,True,n=5 if big else 3)
            for j in range(12 if big else 4):
                s=(j/(12 if big else 4)+f*.02)%1;an=j*2.1+f*.5;r=R*(.25+1.0*s);l=feat[j%len(feat)] if j%3 else LF;D(c,l,x+np.cos(an)*r,G-s*hh+np.sin(an)*r*.3,l.shape[1]/2,l.shape[0]/2,s=(.45 if big else .36),rot=f*20+j*40,al=a*(1 if np.sin(an)>0 else .4))
            for j in range(2):puff(c,((f+j*7)%14)/14,x,30+j+(f+j*7)//14,5 if big else 3)
        if m==5 and al>0 and u>0:tornado(c,bx,by,ex,ey,R,f,al,True,1)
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
                if 0<v<1 and t0<back-a1-6:x,y=pos(t0);y-=88+22*(-1)**j;x-=0;swirl(c,x,y,20+34*ease(v),-f*.45+j,.85*(1-v),7.5*(1-v)+1.5,1.15);l=feat[j%len(feat)];D(c,l,x+16*(-1)**j,y+30*v*(-1)**j+20*v,l.shape[1]/2,l.shape[0]/2,s=.5,rot=f*14+j*60,al=1-v)
            q=(u-13)/(h-a1-13)
            if 0<q<1.25:   # 몸 앞에 앞세운 커다란 바람 칼날
                a=min(1,q*3)*(1-sm((q-1.0)/.25));crescent(c,X+118,Y-84,70+44*q,a,20+10*q,12,(.74,.94,1),72);crescent(c,X+84,Y-84,56+34*q,a*.5,11,12)
        for g,(tl,o,R) in enumerate(((-34,0,130),(30,3,125),(-4,6,140))):
            kk=cl((f-h-o)/11)
            if 0<kk<1:crescent(c,FX+58,G-90,R,(1-kk),27*(1-kk)+2,tl,(.93,1,1),72)
        burst(c,(f-h)/26,feat+[LF],6,14,185,.9);ring(c,(f-h)/12,BL);puff(c,(f-h)/18,FX-20,4,10);puff(c,(f-back)/14,PX,12,7)
    if LY['on']:return c
    if m in(1,2,4) and 0<=f-h<5:c=np.roll(c,int([8,-6,4,-3,0][f-h]),0)
    if m in(2,4) and 0<=f-h<3:c=c+.10*(1-(f-h)/3)
    im=Image.fromarray((np.clip(c,0,1)*255).astype(np.uint8));d=ImageDraw.Draw(im);d.text((18,12),p['t'],font=Ft,fill='#fff3c0',stroke_width=3,stroke_fill='#10251a');d.rectangle((0,H-3,W,H),fill='#c9a85a');return np.array(im)
def crescent2(c,x,y,R,al,wd):
    half=76;t=np.deg2rad(np.linspace(-half,half,44));p=np.stack([x-R+np.cos(t)*R,y+np.sin(t)*R*1.05],1);w=wd*np.cos(np.linspace(-np.pi/2,np.pi/2,44))**.8+.3
    band(c,p,w,al*.95,[.66,.98,.50],[.22,.55,.20]);band(c,p+[2,0],w*.34,al,[.97,1,.90])
if __name__=='__main__':
    from multiprocessing import Pool
    test=sys.argv[1:]==['t'];FS=[[14,24,30,36,42,48,56,64],[14,24,32,40,45,48,54,62],[16,22,27,31,35,39,45,54],[15,25,31,37,43,49,56,64],[16,26,34,41,45,50,56,66],[18,24,30,36,42,50,60,72]]
    ks=[(m,f) for m in range(6) for f in (FS[m] if test else range(N))]
    with Pool(4) as q:R=dict(zip(ks,q.starmap(frame,ks,chunksize=4)))
    for g in range(2):Image.fromarray(np.vstack([np.hstack([cv2.resize(R[(g*3+j,f)],(560,235),interpolation=cv2.INTER_AREA) for f in FS[g*3+j][a:a+4]]) for j in range(3) for a in(0,4)])).save(S+f'out/d_{g}.png')
    if test:sys.exit()
    ff=subprocess.Popen(['ffmpeg','-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H*3}','-r','30','-i','-','-c:v','libx264','-crf','19','-pix_fmt','yuv420p','-movflags','+faststart',S+'out/attack_deer_glider.mp4'],stdin=subprocess.PIPE)
    for g in range(2):
        for rep in(1,1,2):
            for f in range(N):
                x=np.vstack([R[(g*3+j,f)] for j in range(3)]).tobytes()
                for _ in range(rep):ff.stdin.write(x)
    ff.stdin.close();ff.wait()
