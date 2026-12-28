"""바람 재료(wind_sprites.webp: 바람 띠·폭풍 띠·초승달 칼날 2·바람 뭉치 3·깃털 4·반짝임 2)를 코드로 움직인다.
회오리는 띠 여러 가닥이 저마다 다른 높이에서 깔때기 둘레를 돌게 해 만든다(그림 한 장을 키우거나 줄이지 않는다)."""
import cv2,numpy as np
from plantfx import put,sm,X0,Y0,X1,Y1,SS,GY,blank,body_mask
MINT=(1,1,1);AQUA=(.80,.96,.97);TEAL=(.60,.87,.89);DEEP=(.46,.74,.82)
def load(p):
    a=cv2.cvtColor(cv2.imread(p,cv2.IMREAD_UNCHANGED),cv2.COLOR_BGRA2RGBA).astype(np.float32)/255;a[...,:3]*=a[...,3:]
    r=lambda x,y,b:cv2.resize(a[y:y+b,x:x+b],(72,72),interpolation=cv2.INTER_AREA)
    s=[r(384+k%6*96,288+k//6*96,96) for k in range(9)];return a[0:112,:1050],[a[288:480,:192],a[288:480,192:384]],s[:3],s[3:7],s[7:]
def tint(t,c):return t*np.float32([*c,1])
def quad(c,t,q,sh=1.,al=1.,mask=None):
    """t 조각을 네 점 q(그림 화소)에 붙인다"""
    q=np.float32(q);a=np.maximum(np.floor(q.min(0)).astype(int)-1,0);b=np.minimum(np.ceil(q.max(0)).astype(int)+2,[c.shape[1],c.shape[0]])
    if (b-a).min()<=0:return
    h,w=t.shape[:2];M=cv2.getPerspectiveTransform(np.float32([[1,0],[w-2,0],[w-2,h],[1,h]]),q-a.astype(np.float32));g=cv2.warpPerspective(t,M,tuple(int(v) for v in b-a),flags=cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)
    m=np.zeros(g.shape[:2],np.uint8);cv2.fillConvexPoly(m,np.round((q-a)*16).astype(np.int32),255,shift=4);g=g*(m[...,None]>0)*np.float32([sh*al,sh*al,sh*al,al])
    if mask is not None:g=g*mask[a[1]:b[1],a[0]:b[0]]
    R=c[a[1]:b[1],a[0]:b[0]];R[:]=g+R*(1-g[...,3:])
def strip(c,tex,x,y,W,D,z=None,back=None,mask=None,vert=True,u0=0.,u1=1.,al=1.):
    """x,y를 따라 띠를 붙인다. vert: 띠 폭을 늘 위아래로 둔다(통을 두른 띠처럼 옆으로 돌아갈 때 저절로 좁아진다)"""
    n=len(x)-1;h,w=tex.shape[:2];f=D*SS;W=np.broadcast_to(np.asarray(W,np.float32),(n+1,));u=(u0+(u1-u0)*np.linspace(0,1,n+1))*(w-6)
    if vert:nx,ny=np.zeros(n+1),np.ones(n+1)
    else:
        tx,ty=np.gradient(x),np.gradient(y);r=np.hypot(tx,ty)+1e-6;nx,ny=-ty/r,tx/r
    H=np.stack([(x-nx*W/2-X0)*f,(y-ny*W/2-Y0)*f],1);B=np.stack([(x+nx*W/2-X0)*f,(y+ny*W/2-Y0)*f],1)
    for i in range(n):
        if back is not None and (z[i]>0)==back:continue
        a,b=int(u[i]),int(u[i+1])+4;t=tex[:,max(a-1,0):min(b,w)]
        if t.shape[1]<4:continue
        zz=z[i] if z is not None else 1;quad(c,t,[H[i],H[i+1],B[i+1],B[i]],1-.30*max(-zz,0),al,mask if zz<0 else None)
class Twister:
    """n가닥 띠가 도는 회오리. at(t)로 그 순간의 띠들을 돌려준다"""
    def __init__(s,tex,cols,n,h,r0,r1,W,om,seed=1,ell=.27,lean=6.,pw=1.25,flare=.75):
        R=np.random.default_rng(seed);s.p=[dict(a=(j+.5)/n+R.uniform(-.25,.25)/n,th=R.uniform(0,6.28),om=om*R.uniform(.85,1.2),len=R.uniform(.62,1.0)*2*np.pi,W=W*R.uniform(.8,1.2),pitch=R.uniform(.10,.17),t=tint(tex,cols[j%len(cols)]),ph=R.uniform(0,6),up=R.uniform(.10,.2)) for j in range(n)];s.h,s.r0,s.r1,s.ell,s.lean,s.pw,s.fl=h,r0,r1,ell,lean,pw,flare
    def draw(s,c,D,t,X,grow,wide,fade,back,mask,sway=1.):
        """grow: 아래에서 위로 자란 만큼. wide: 옆으로 벌어진 배수. fade: 0이면 온전, 1이면 띠가 다 풀림"""
        L=sorted(s.p,key=lambda p:p['a'])
        for p in L:
            a=(p['a']+p['up']*t)%1.;edge=min(sm(a,0,.10),1-sm(a,.88,1.));g=float(np.clip((grow-a)*4,0,1))*edge
            le=p['len']*g*(1-fade)
            if le<.35:continue
            n=max(int(le/.17),4);b=np.linspace(0,1,n+1);th=p['th']+p['om']*t+le*b;hh=a+p['pitch']*(b-.5)*g;r=(s.r0+(s.r1-s.r0)*np.clip(hh,0,1.1)**s.pw)*wide*(1+.05*np.sin(t*11+p['ph']))
            x=X+r*np.cos(th)+sway*s.lean*np.sin(t*5.5+a*3.4)*a;y=GY-5-s.h*hh+r*s.ell*np.sin(th);W=p['W']*(1.3-s.fl+s.fl*a)*min(g*1.4,1)*(1-fade*.6)*np.sin(np.pi*np.clip(b,.03,.97))**.35
            strip(c,p['t'],x,y,W,D,np.sin(th),back,mask)
def ring(L,PF,X,t,r,size,n,om,g,seed=0):              # 회오리 밑동을 도는 바람 뭉치
    for k in range(n):
        th=k/n*6.283+om*t+seed;z=np.sin(th);L.append((z,PF[k%3],X+r*np.cos(th),GY+r*.26*z-4,size*(1+.2*z)*g,.12*np.sin(t*9+k),0. if np.sin(th)>0 else np.pi,1.,max(-z,0)*.2))
def flush(c,L,D):
    for z,s,x,y,sz,ro,fl,al,dm in sorted(L,key=lambda v:v[0]):
        if sz>1.5 and al>.02:put(c,s,x,y,sz,ro,fl,D,al,dm)
def down(c):return cv2.resize(c,None,fx=1/SS,fy=1/SS,interpolation=cv2.INTER_AREA)
def close(c,D):yy=Y0+np.arange(c.shape[0])/D;c*=np.clip((86-yy)/12,0,1).astype(np.float32)[:,None,None];return c
def big(D):return np.repeat(np.repeat(blank(D),SS,0),SS,1)
def scatter(R,PF,FE,ST,n,lo,hi,y=(-60,40),st=0.,k=1.):
    o=[]
    for _ in range(n):
        u=R.random();kind=2 if u<st else(1 if u<.70 else 0);o.append(dict(s=(PF,FE,ST)[kind][R.integers((3,4,2)[kind])],k=kind,a=R.uniform(0,6.283),d=R.uniform(lo,hi),size=(R.uniform(20,32),R.uniform(15,23),R.uniform(12,20))[kind]*k,x=R.uniform(-22,22),y=R.uniform(*y),ro=R.uniform(-.5,.5) if kind!=1 else R.uniform(0,6),vr=R.uniform(-7,7) if kind==1 else R.uniform(-1.5,1.5),vf=R.uniform(4,9) if kind==1 else 0,h=R.uniform(.28,.62),ph=R.uniform(0,6)))
    return o
def fly(c,S,X,w,D):
    for q in S:
        al=1-sm(w,q['h'],q['h']+.22)
        if al<=.02:continue
        e=1-np.exp(-5.5*w);a=q['a']+w*1.6;put(c,q['s'],X+q['x']+np.cos(a)*q['d']*e+6*np.sin(w*7+q['ph']),q['y']*.8-6+np.sin(a)*q['d']*.55*e+(40*w*w if q['k']==1 else -14*w),q['size']*min(w/.06,1)*(1 if q['k']==1 else 1-.35*w),q['ro']+q['vr']*w,q['vf']*w,D,al)
def tail_twister(p,D,fps,X=328.,seed=4):
    """꼬마날다람 꼬리 회오리: 도는 꼬리 둘레에서 바람이 말려 올라 작은 회오리가 되고, 비틀거리며 달려가 상대를 휘감는다"""
    RB,CR,PF,FE,ST=load(p);R=np.random.default_rng(seed);T=Twister(RB,(MINT,AQUA,MINT,TEAL),8,108,17,46,25,11.5,seed);t0,t1,hit,end=.50,1.12,1.50,2.12;O=[]
    S=scatter(R,PF,FE,ST,30,40,125);fe=[dict(s=FE[k%4],th=k*1.3,om=R.uniform(8,11),h=R.uniform(.15,.95),size=R.uniform(14,20),vf=R.uniform(4,8)) for k in range(9)];mk={0.:body_mask(D,0,cy=6,rx=24,ry=46),X:body_mask(D,X)}
    for k in range(int(round(end*fps))):
        t=k/fps;u=np.clip((t-t0)/(t1-t0),0,1);x=X*u**1.25+10*np.sin(u*np.pi*3)*(1-u)*u*2;c=big(D);w=max(t-hit,0);g=sm(t,0,.42)*1.2;wd=(.80+.2*sm(t,.1,.6))*(1-.22*sm(t,hit-.18,hit))*(1+2.2*w);fd=sm(w,.02,.40);L=[]
        m=mk[0.] if u<=0 else(mk[X] if u>=.92 else None)
        T.draw(c,D,t,x,g,wd,fd,True,m);T.draw(c,D,t,x,g,wd,fd,False,None);c=down(c);ring(L,PF,x,t,24*wd,24,5,9,sm(t,.1,.35)*(1-fd))
        for q in fe:
            th=q['th']+q['om']*t;r=(24+30*q['h'])*wd;z=np.sin(th)
            if z>-.3 or m is None:L.append((z,q['s'],x+r*np.cos(th),GY-10-q['h']*100+r*.27*z,q['size']*sm(t,.12,.4)*(1-fd),th,q['vf']*t,1.,max(-z,0)*.2))
        flush(c,L,D)
        if w>0 or abs(t-hit)<1e-6:fly(c,S,X,w+.5/fps,D)
        O.append(close(c,D))
    return O,int(round(hit*fps))
def air_blades(p,D,fps,gap,X=328.,seed=6):
    """질풍날다람 바람칼날: 두 번 베어 낸 두꺼운 바람 칼날이 위아래에서 엇갈려 날아가 상대에게 X자로 꽂힌다. gap=두 번째 베기까지 초"""
    RB,CR,PF,FE,ST=load(p);R=np.random.default_rng(seed);fl=.34;B=[(0.,1,MINT,CR[0]),(gap,-1,TEAL,CR[1])];hit=gap+fl;end=hit+.78;O=[];S=[scatter(R,PF,FE,ST,16,35,95),scatter(R,PF,FE,ST,34,60,170)]
    way=lambda sg,u:(34+(X-6-34)*u,-10-sg*46*np.sin(np.pi*u**.9)*(1-.25*u)-sg*4)
    tr=[[dict(u=R.uniform(.05,.9),dy=R.uniform(-16,16),s=(PF+FE)[R.integers(7)],size=R.uniform(15,24),ro=R.uniform(-1,1),vr=R.uniform(-5,5)) for _ in range(11)] for _ in B]
    for k in range(int(round(end*fps))):
        t=k/fps;c=big(D);E=[]
        for j,(t0,sg,col,cr) in enumerate(B):
            u=(t-t0)/fl
            if u<0:continue
            tex=tint(RB,col)
            # 칼날이 지나간 길: 앞은 칼날을 따라가고 꼬리는 뒤늦게 따라온다
            hd=min(u,1.);tl=np.clip((u-.42)/.95,0,1)**1.1
            if hd-tl>.05:
                for off,W,cc in((-17,20,tint(RB,AQUA)),(15,22,tint(RB,col)),(0,30,tex)):
                    q=np.linspace(tl,max(hd-.05,tl+.03),26);P=np.array([way(sg,v) for v in q]);op=np.sin(np.pi*np.linspace(0,1,26))*3*np.sin(t*20+off);strip(c,cc,P[:,0],P[:,1]+off*(.35+.65*np.linspace(0,1,26))+op,W*np.linspace(.35,1,26)*np.clip((1-np.linspace(0,1,26))/.22,.12,1)**.6,D,vert=False)
            for q in tr[j]:
                w=(u-q['u'])*fl
                if 0<=w<.36:x,y=way(sg,q['u']);E.append((q['s'],x+26*w,y+q['dy']*(1+3*w),q['size']*sm(w,0,.06)*(1-sm(w,.18,.36)),q['ro']+q['vr']*w,0.,1.))
            if u<=1.02:
                x,y=way(sg,min(u,1));x2,y2=way(sg,min(u,1)+.02);d=np.arctan2(y2-y,x2-x);ro=d+sg*(1.25-2.1*u)            # 휘두르듯 돌며 난다
                h=112*(.62+.38*min(u*3,1));w=h*(.86+.12*np.sin(t*34));f=D*SS;C,Sn=np.cos(ro),np.sin(ro);q=[((x+a*C-b*Sn-X0)*f,(y+a*Sn+b*C-Y0)*f) for a,b in((w/2,-h/2),(-w/2,-h/2),(-w/2,h/2),(w/2,h/2))];quad(c,cr,q)     # 좌우를 뒤집어 볼록한 날이 앞을 본다
        for j,t0,sg in((0,0.,1),(2,gap,1),(1,gap+.04,-1)):        # 상대 몸을 가르는 자국: 처음엔 한 줄, 두 번째에는 X자
            w=t-t0-fl
            if w<-1e-6:continue
            A=.72*sg;Lh=(92 if j else 66);a=np.clip(w/.09,0,1);b=np.clip((w-.12)/.24,0,1)**1.3
            if b<.97:q=np.linspace(-1+2*b,-1+2*max(a,.35),22);bow=(1-q**2)*16*sg;x=X+np.cos(A)*Lh*q-np.sin(A)*bow*.4;y=-4+np.sin(A)*Lh*q-np.cos(A)*bow*.6;strip(c,tint(RB,MINT if not j else AQUA),x,y,(50 if j else 36)*np.sqrt(np.clip(1-q**2,.03,1))*(1-.5*b),D,vert=False)
        c=down(c)
        for s,x,y,z,ro,f,al in E:
            if z>1.5:put(c,s,x,y,z,ro,f,D,al)
        for j,(t0,_,_,_) in enumerate(B):
            if t-t0-fl>=-1e-6:fly(c,S[j],X,t-t0-fl+.5/fps,D)
        O.append(close(c,D))
    return O,int(round(hit*fps))
def sky_storm(p,D,fps,X=328.,seed=9):
    """천공수호람 천공의 대폭풍: 두 손에서 쏟아진 돌개바람이 상대 발밑에 박혀 창을 가득 채우는 회오리로 솟구치고, 세차게 조였다 터진다"""
    RB,CR,PF,FE,ST=load(p);R=np.random.default_rng(seed);T=Twister(RB,(MINT,TEAL,AQUA,DEEP,MINT,AQUA),24,140,15,98,23,10.5,seed,ell=.21,lean=9.,pw=1.75,flare=.45);T2=Twister(RB,(DEEP,TEAL),8,126,10,72,20,-8,seed+1,ell=.21,lean=7.,pw=1.6,flare=.45);TR=Twister(RB,(MINT,AQUA,TEAL,MINT),7,1,98,100,17,9.,seed+2,ell=.21,lean=9.,flare=0.);t1,hit,end=.30,1.06,2.10;O=[]
    S=scatter(R,PF,FE,ST,58,80,215,(-95,45),.22,1.25);fe=[dict(s=(FE+ST+PF)[k%9],th=k*2.4,om=R.uniform(7,11),h=R.uniform(.05,1),size=R.uniform(15,25),vf=R.uniform(4,8) if k%9<4 else 0.) for k in range(26)];mk=body_mask(D,X)
    for k in range(int(round(end*fps))):
        t=k/fps;c=big(D);w=max(t-hit-.30,0);L=[];ho=sm(t,t1+.35,t1+.7)*0
        for j in range(5):                                      # 손끝에서 꼬이며 나가는 바람줄기
            hd=np.clip((t-.035*j)/.30,0,1);tl=np.clip((t-.38-.03*j)/.36,0,1)
            if hd-tl>.04:q=np.linspace(tl,hd,34);am=(6+20*np.sin(np.pi*np.clip(q,0,1)*.62))*(1-.35*q);ph=q*10-t*19+j*1.257;x=46+(X-46)*q;y=-14+46*q**2.2+am*np.sin(ph);strip(c,tint(RB,(MINT,TEAL,AQUA,MINT,DEEP)[j]),x,y,(21+9*(j%2))*np.sin(np.pi*np.clip(np.linspace(0,1,34),.03,.97))**.5,D,np.cos(ph),None,None,False)
        g=1.25*sm(t,t1-.06,t1+.52);sq=1-.26*sm(t,hit-.16,hit)+.20*sm(t,hit+.02,hit+.2);wd=sq*(1+1.9*w);fd=sm(w,.0,.44);tt=t+.5*sm(t,t1+.3,hit)*(t-t1)
        if t>=t1-.06:
            T.draw(c,D,tt,X,g,wd,fd,True,mk);T2.draw(c,D,tt,X,g,wd,fd,True,mk);T2.draw(c,D,tt,X,g,wd*.9,fd,False,None);T.draw(c,D,tt,X,g,wd,fd,False,None)
            rg=sm(g,.95,1.2)*(1-fd)
            for j in range(6):                                  # 밑동을 도는 띠: 구름과 깔때기 사이가 비지 않게
                th=TR.p[j]['th']+12.*tt+np.linspace(0,5.2,22);hh=.03+.045*j;r=(15+83*hh**1.75)*wd;x=X+r*np.cos(th);y=GY-5-140*hh+r*.21*np.sin(th);bg=sm(g,hh,hh+.2)*(1-fd)
                if bg>.05:strip(c,TR.p[j]['t'],x,y,17*bg*np.sin(np.pi*np.linspace(.03,.97,22))**.35,D,np.sin(th),False,None)
            for j in range(7):                                  # 깔때기 입구를 도는 띠: 위가 잘리지 않고 둥글게 닫혀 보인다
                p=TR.p[j];th=p['th']+9.*tt+np.linspace(0,p['len']*1.05,30);hh=.93+.035*(j%3);r=(15+83*hh**1.75)*wd*(1+.03*np.sin(t*11+j));x=X+r*np.cos(th)+9*np.sin(tt*5.5+hh*3.4)*hh;y=GY-5-140*hh+r*.21*np.sin(th)
                if rg>.05:strip(c,p['t'],x,y,17*rg*np.sin(np.pi*np.linspace(.03,.97,30))**.35,D,np.sin(th),False,None)
        c=down(c)
        if t>=t1:
            gg=sm(t,t1,t1+.25)*(1-fd);ring(L,PF,X,t,40*wd,36,7,8,gg);ring(L,PF,X,t,66*wd,27,6,-6,gg*sm(t,t1+.2,t1+.5),.4)
            for q in fe:
                th=q['th']+q['om']*tt;r=(24+74*q['h']**1.6)*wd;z=np.sin(th)
                if z>-.35:L.append((z,q['s'],X+r*np.cos(th),GY-10-q['h']*120+r*.20*z,q['size']*sm(g,q['h'],q['h']+.2)*(1-fd),th if q['vf'] else .1*np.sin(th),q['vf']*t,1.,max(-z,0)*.2))
        flush(c,L,D)
        if t>=hit-1e-6:fly(c,S,X,t-hit+.5/fps,D)
        O.append(close(c,D))
    return O,int(round(hit*fps))
