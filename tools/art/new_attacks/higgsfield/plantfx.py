"""식물 재료(plant_sprites.webp: 초록 줄기·가시 고목 줄기·잎 10장·꽃 3송이)를 코드로 움직인다.
줄기는 끝 모양을 지킨 채 길을 따라 뻗어 나가고(밑동은 땅에서 밀려 나온다), 잎은 낱장으로 난다."""
import cv2,numpy as np
from petalfx import put as put0,sm,Y0,X1,Y1
X0=-100                                                  # 꽃사슴 몸 둘레까지 담는다
def put(*a):return put0(*a,x0=X0)
GY=53.;SS=2
def load(p):
    a=cv2.cvtColor(cv2.imread(p,cv2.IMREAD_UNCHANGED),cv2.COLOR_BGRA2RGBA).astype(np.float32)/255;a[...,:3]*=a[...,3:]
    z=np.zeros((72,72,4),np.float32);S=[cv2.resize(a[384:480,k*96:k*96+96],(72,72),interpolation=cv2.INTER_AREA) for k in range(13)]
    for k in range(13):
        q=S[k];S[k]=np.dstack([np.minimum(q[...,:3]*np.float32([1.32,1.30,1.12] if k<10 else [1,1,1])+q[...,3:]*(.05 if k<10 else 0),q[...,3:]),q[...,3]]).astype(np.float32)
    return a[0:72,:1240],a[76:316,:1240],S[:10],S[10:]
def blank(D):return np.zeros((int((Y1-Y0)*D),int((X1-X0)*D),4),np.float32)
def stalk(c,tex,P,W,D,mask=None,z=None,back=True):
    """P: 밑동→끝 점들(게임 좌표). W: 그림 높이가 게임에서 차지할 폭. z<0인 토막은 상대 몸(mask) 자리에서 가린다."""
    P=np.asarray(P,np.float32)
    if len(P)<3:return
    d=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))];L=d[-1]
    if L<4:return
    n=max(int(L/3.2),3);s=np.linspace(0,L,n+1);x,y=np.interp(s,d,P[:,0]),np.interp(s,d,P[:,1]);zz=np.interp(s,d,z) if z is not None else np.ones(n+1)
    tx,ty=np.gradient(x),np.gradient(y);r=np.hypot(tx,ty)+1e-6;nx,ny=-ty/r,tx/r;h,w=tex.shape[:2];k=h/W
    u=np.clip(w-(L-s)*k,-1e9,w);u=np.where(u<0,np.abs(((u+w*.6)%(w*1.2))-w*.6),u)   # 길면 앞쪽 무늬를 되풀이
    f=D*SS;H=np.stack([(x-nx*W/2-X0)*f,(y-ny*W/2-Y0)*f],1);B=np.stack([(x+nx*W/2-X0)*f,(y+ny*W/2-Y0)*f],1)
    order=range(n) if z is None else sorted(range(n),key=lambda i:zz[i]>0)
    for i in order:
        if (zz[i]>0)==back and z is not None:continue
        q=np.float32([H[i],H[i+1],B[i+1],B[i]]);a=np.floor(q.min(0)).astype(int)-1;b=np.ceil(q.max(0)).astype(int)+2
        a=np.maximum(a,0);b=np.minimum(b,[c.shape[1],c.shape[0]])
        if (b-a).min()<=0 or abs(u[i+1]-u[i])<.5:continue
        lo,hi=min(u[i],u[i+1]),max(u[i],u[i+1]);i0=int(max(lo-2,0));i1=int(min(hi+3,w));t=tex[:,i0:i1]
        M=cv2.getPerspectiveTransform(np.float32([[u[i]-i0,0],[u[i+1]-i0,0],[u[i+1]-i0,h],[u[i]-i0,h]]),q-a.astype(np.float32))
        g=cv2.warpPerspective(t,M,tuple(int(v) for v in b-a),flags=cv2.INTER_AREA if k>1 else 1,borderMode=cv2.BORDER_REPLICATE)
        m=np.zeros(g.shape[:2],np.uint8);cv2.fillConvexPoly(m,np.round((q-a)*16).astype(np.int32),255,shift=4);g=g*(m[...,None]>0)
        if z is not None and zz[i]<0:
            v=1-.22*min(-zz[i],1);g=g*np.float32([v,v,v,1])
            if mask is not None:g=g*mask[a[1]:b[1],a[0]:b[0]]
        R=c[a[1]:b[1],a[0]:b[0]];R[:]=g+R*(1-g[...,3:])
def cut(P,l):
    P=np.asarray(P,np.float32);d=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))];n=int(np.searchsorted(d,min(l,d[-1])));return max(n,1),d
def body_mask(D,X,cy=2,rx=25,ry=52):
    f=D*SS;H,W=int((Y1-Y0)*D)*SS,int((X1-X0)*D)*SS;y,x=np.mgrid[:H,:W].astype(np.float32);r=np.hypot((x/f+X0-X)/rx,(y/f+Y0-cy)/ry);return np.clip((r-.92)/.16,0,1)[...,None]
def arch(x,w,h):                                             # 땅에서 솟아 넘어가 다시 땅으로 들어가는 길
    t=np.linspace(0,1,40);return np.stack([x-w/2+w*t+np.sin(t*np.pi)*w*.10,GY-h*np.sin(np.pi*t)**.8],1)
def helix(X,r0,r1,h,turns,th0,sg,t,sq,grow_out=14):
    a=np.linspace(0,1,120);th=th0+sg*2*np.pi*turns*a;r=(r0+(r1-r0)*a)*(1-sq);r=r+grow_out*np.clip((a-.86)/.14,0,1)**1.5
    x=X+r*np.cos(th)+3.5*np.sin(t*5+a*7)*a;y=GY-3-h*a**.92*(1-.10*sq)+r*.30*np.sin(th);return np.stack([x,y],1),np.sin(th)
def curl(x,sg,h,lean,t,rad=19.,turn=1.45):                   # 옆에서 휘어 솟아 끝이 돌돌 말리는 줄기(고사리 순처럼). sg: 말리는 쪽
    a=np.linspace(0,1,46);sw=np.sin(t*5+x*.1);bx=-sg*lean*h*np.sin(a*np.pi*.62)+sg*a**2.2*(lean*h*.75+5*sw);S=np.stack([x+bx,GY-h*a],1)
    d=S[-1]-S[-3];th=np.arctan2(d[1],d[0]);k=np.linspace(0,1,60)[1:];ang=th+sg*2*np.pi*(turn+.10*sw)*k;r=rad*(1-.66*k)
    st=r*2*np.pi*turn/59;return np.concatenate([S,S[-1]+np.cumsum(np.stack([np.cos(ang)*st,np.sin(ang)*st],1),0)])
def tuft(L,S,x,y,g,size,seed,t):                             # 줄기 밑동을 덮는 잎 무더기
    R=np.random.default_rng(seed)
    for j in range(6):
        a=-np.pi/2+(j-2.5)*.44+R.uniform(-.12,.12)+.05*np.sin(t*9+j);z=size*R.uniform(.8,1.15)*g;L.append((S[R.integers(10)],x+np.cos(a)*z*.42+R.uniform(-2,2),y+np.sin(a)*z*.36+2,z,a+np.pi/2-.45,.35*np.sin(j*2.)))
def vines(p,D,fps,thorn=False,X=328.,start=100.,seed=3):
    """돌려주는 값: 칸들, 조이는(명중) 칸"""
    G,T,LV,FL=load(p);R=np.random.default_rng(seed);big=1.38 if thorn else 1.
    arcs=[dict(x=start+i*(66 if thorn else 54)*1.,w=(62 if thorn else 46),h=(66,84)[i%2]*(1.05 if thorn else .74),t=i*(.10 if thorn else .085)) for i in range(3 if thorn else 4)]
    t1=.33;hit=t1+(.62 if thorn else .56);out=hit+(.62 if thorn else .50);end=out+.52
    sprigs=[dict(v=R.integers(2),a=R.uniform(.12,.92),s=LV[R.integers(10)],size=R.uniform(14,21),ro=R.uniform(-.7,.7),sd=(-1)**k) for k in range(15)]
    fly=[dict(s=LV[R.integers(10)] if R.random()<.84 else FL[R.integers(3)],a=R.uniform(0,6.28),d=R.uniform(40,(170 if thorn else 135)),size=R.uniform(11,18)*(1.1 if thorn else 1),ro=R.uniform(0,6),vr=R.uniform(-8,8),fl=R.uniform(0,6),vf=R.uniform(5,11),h=R.uniform(.35,.75),x=R.uniform(-26,26),y=R.uniform(-60,40)) for _ in range(66 if thorn else 44)]
    mask=body_mask(D,X);O=[];N=int(round(end*fps));e3=lambda u:1-(1-np.clip(u,0,1))**2.2
    for k in range(N):
        t=k/fps;c=np.repeat(np.repeat(blank(D),SS,0),SS,1);back=1-sm(t,out,out+.34);E=[];Q=[]
        # 땅속으로 다가가는 줄기 등
        for i,a in enumerate(arcs):
            u=(t-a['t'])/.20;v=(t-a['t']-.30)/.24
            if u<=0 or v>=1:continue
            P=arch(a['x'],a['w'],a['h']);d=np.linspace(0,1,40);hi=e3(u);lo=max(v,0)**1.4;m=(d<=hi)&(d>=lo)
            if m.sum()>3:stalk(c,T if thorn else G,P[m],48 if thorn else 21,D)
            g=min(u*2,1)*min(1-max(v,0),1);tuft(E,LV,a['x']-a['w']/2,GY,g,15*big,i,t);tuft(E,LV,a['x']+a['w']/2+4,GY,g*float(np.clip(u*2-1,0,1)),14*big,i+20,t)
        # 상대를 감는 줄기
        sq=.34*sm(t,hit-.10,hit+.03)*(1-.35*sm(t,hit+.03,hit+.18)*(.5+.5*np.cos((t-hit)*26)))
        if t>=t1:
            V=[];spin=2.1*(t-t1)+1.6*sm(t,hit-.12,hit+.05)          # 감은 뒤에도 계속 돌며 조인다
            for j,(th,sg) in enumerate(((2.6,1),(-.5,-1)) if thorn else ((2.6,1),(-.4,1))):
                P,z=helix(X,46*(1.08 if thorn else .86),38*(1.05 if thorn else .92),(150 if thorn else 122),(1.45 if thorn else 1.75),th+sg*spin,sg,t,sq);V.append((P,z,e3((t-t1-.05*j)/(.50 if thorn else .46))*back))
            C=[(curl(X+sx*w,sg,h,ln,t,30. if thorn else 22.),e3((t-t1-dl)/.42)*back) for sx,w,sg,h,ln,dl in(((-1,78,1,118,.30,.10),(1,80,-1,108,.32,.16)) if thorn else ((-1,58,1,70,.30,.10),(1,60,-1,80,.30,.15)))]
            for bk in(True,False):
                if not bk:                                  # 옆 줄기는 앞줄기보다 먼저
                    for P,g in C:
                        n,d=cut(P,g*1e9 if g>=1 else g*np.hypot(*np.diff(P,axis=0).T).sum());stalk(c,T if thorn else G,P[:n+1],(42 if thorn else 19),D)
                for j,(P,z,g) in enumerate(V):
                    n,d=cut(P,g*np.hypot(*np.diff(P,axis=0).T).sum());stalk(c,(T if thorn else G),P[:n+1],(47 if thorn else 21),D,mask,z[:n+1],back=bk)
            if thorn:                                       # 고목 사이로 가는 초록 덩굴이 한 줄 더 감긴다
                P,z=helix(X,43,34,138,2.1,1.2+spin,1,t+1,sq);g=e3((t-t1-.18)/.42)*back;n,d=cut(P,g*np.hypot(*np.diff(P,axis=0).T).sum())
                for bk in(True,False):stalk(c,G,P[:n+1],15,D,mask,z[:n+1],back=bk)
            for q in sprigs:
                P,z,g=V[q['v']] if not thorn else (P,z,g)
                n=int(q['a']*(len(P)-1));gg=np.clip((g-q['a'])*9,0,1)
                if gg>0 and z[n]>-.15:dx,dy=P[min(n+2,len(P)-1)]-P[max(n-2,0)];an=np.arctan2(dy,dx)+q['sd']*1.0;Q.append((q['s'],P[n][0]+np.cos(an)*q['size']*.42,P[n][1]+np.sin(an)*q['size']*.42,q['size']*gg,an+np.pi/2-.45+.15*np.sin(t*8+n),0.))
            if thorn:
                for m,s in enumerate(FL*2):                  # 숲의 왕: 감긴 덩굴에 꽃이 핀다
                    n=int((.2+.12*m)*(len(V[0][0])-1));p0,zz=V[m%2][0][n],V[m%2][1][n];gg=sm(t,hit+.04+m*.03,hit+.2+m*.03)*back
                    if zz>-.2:Q.append((s,p0[0],p0[1]-3,19*gg,.2*np.sin(m+t*5),0.))
            for j,(P,g) in enumerate(C):tuft(E,LV,P[0][0],GY,min(g*4,1),16*big,40+j,t)
            for j,dx in enumerate((-30,30) if thorn else (-24,22)):tuft(E,LV,X+dx*big*(1-sq*.5),GY+4,min(V[0][2]*4,1),17*big,60+j,t)
        c=cv2.resize(c,None,fx=1/SS,fy=1/SS,interpolation=cv2.INTER_AREA)
        for s,x,y,z,ro,fl in Q+E:
            if z>1.5:put(c,s,x,y,z,ro,fl,D)
        if t>=hit:
            w=t-hit+.5/fps
            for q in fly:
                al=1-sm(w,q['h'],q['h']+.25)
                if al>.02:e=1-np.exp(-5*w);put(c,q['s'],X+q['x']+np.cos(q['a'])*q['d']*e+7*np.sin(w*6+q['ro']),q['y']*.8-8+np.sin(q['a'])*q['d']*.6*e+46*w*w,q['size']*min(w/.08,1),q['ro']+q['vr']*w,q['fl']+q['vf']*w,D,al)
        yy=Y0+np.arange(c.shape[0])/D;c*=np.clip((86-yy)/12,0,1).astype(np.float32)[:,None,None];O.append(c)
    return O,int(round(hit*fps))
def whirl(p,D,fps,X=328.,seed=8,n=128,air=24.):
    """꽃사슴 잎새 폭풍: 도는 몸을 감싼 잎 회오리가 상대에게 옮겨 가 휘감고 흩어진다."""
    _,_,LV,FL=load(p);R=np.random.default_rng(seed);t0,t1,hit,end=.52,1.02,1.40,2.30;O=[]
    cx=lambda t:X*np.clip((t-t0)/(t1-t0),0,1)**1.35 if t>t0 else 0.
    P=[dict(te=.42*k/n,s=FL[R.integers(3)] if R.random()<.09 else LV[R.integers(10)],size=R.uniform(13,22),th=R.uniform(0,6.28),om=R.uniform(10,14.5),h=R.uniform(0,1),ri=R.uniform(-.55,-.2),rr=R.uniform(.78,1.2),lag=abs(R.normal(0,.075)),
        ro=R.uniform(0,6),vr=R.uniform(-7,7),fl=R.uniform(0,6),vf=R.uniform(5,12),a=R.uniform(0,6.28),d=R.uniform(45,165),hg=R.uniform(.35,.68),ph=R.uniform(0,6)) for k in range(n)]
    def at(q,t):
        h=(q['h']+q['ri']*t)%1.;g=sm(t,hit-.16,hit);r=(20+34*(1-h))*q['rr']*sm(t,q['te'],q['te']+.22)*(1-.35*g);a=q['th']+q['om']*t;c=cx(t-q['lag'])
        up=1-sm(t,t0-.1,t0+.3);return c+r*np.cos(a)+6*np.sin(t*6+h*4),48-(1-h)*128+r*.28*np.sin(a)-up*air*.35,np.sin(a),c
    for k in range(int(round(end*fps))):
        t=k/fps;c=blank(D);L=[]
        for q in P:
            if t<q['te']:continue
            if t<hit:
                x,y,z,cc=at(q,t);al=1.
                if z<0:al=float(np.clip((np.hypot((x-cc)/24,(y-0)/50)-.85)/.25,0,1)) if (cc<25 or cc>X-25) else 1.
                L.append((z,q,x,y,q['size']*(1+.22*z),al,max(-z,0)*.15,t))
            else:
                x,y,z,_=at(q,hit);w=t-hit+.5/fps;e=1-np.exp(-5*w);L.append((z,q,x+np.cos(q['a'])*q['d']*e+8*np.sin(w*6+q['ph'])*min(w*3,1),y+np.sin(q['a'])*q['d']*.62*e+48*w*w,q['size']*(1+.15*z),1-sm(w,q['hg'],q['hg']+.2),0,hit+w*.8))
        for z,q,x,y,s,al,dm,tt in sorted(L,key=lambda v:v[0]):
            if al>.02:put(c,q['s'],x,y,s,q['ro']+q['vr']*tt,q['fl']+q['vf']*tt,D,al,dm)
        yy=Y0+np.arange(c.shape[0])/D;c*=np.clip((86-yy)/12,0,1).astype(np.float32)[:,None,None];O.append(c)
    return O,int(round(hit*fps))
