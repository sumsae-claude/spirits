"""신록의 파동: 발굽 자리에서 퍼지는 기운의 물결. 고리 그림을 펴서(각도×두께) 두께를 지킨 채 반지름만 계속 키운다."""
import cv2,numpy as np
from scipy import ndimage as nd
from keyer import glow,SRC
import vinefx
X0,Y0,FLAT,TX=150.,51.,.185,328.        # 발굽 자리, 땅, 눌린 정도, 상대
BX,BY,W,H=-60,-121,600,208              # 그림 칸이 덮는 게임 좌표
def strip():                            # 고리 그림을 펴서 (두께 48 × 각도 1440)
    q=glow(cv2.cvtColor(cv2.imread(SRC+'pulse.webp'),cv2.COLOR_BGR2RGB),(9999,9999));h,w=q.shape[:2];f=w/1280
    t=np.linspace(0,2*np.pi,1440,endpoint=False)[None];r=np.linspace(.60,1.06,48)[:,None]
    s=cv2.remap(q,((797+168*r*np.cos(t))*f).astype(np.float32),((541+66*r*np.sin(t))*f).astype(np.float32),cv2.INTER_LINEAR)
    a=np.sin(np.linspace(0,np.pi,48))[:,None,None]**.6
    c=s[...,:3]/np.maximum(s[...,3:],.05);m=np.median(c,1,keepdims=True);c=m+(c-m)*1.25     # 잎맥 무늬를 또렷하게
    return np.dstack([np.clip(c,0,1)*a,np.broadcast_to(a,(48,1440,1))]).astype(np.float32)
def ring(tex,R,op,D,k):
    x=np.arange(int(W*D))/D+BX-X0;y=(np.arange(int(H*D))/D+BY-Y0)[:,None]
    th=np.arctan2(y/FLAT,x);r=np.hypot(x,y/FLAT);w=np.minimum(30+.10*R,R*.8);v=(r-(R-w))/w
    u=((th/(2*np.pi))%1*1440+k*9)%1440
    q=cv2.remap(np.concatenate([tex,tex[:,:2]],1),u.astype(np.float32),(v*47).astype(np.float32),cv2.INTER_LINEAR,borderMode=cv2.BORDER_CONSTANT)
    # 바깥 선에서 위로 일렁이는 빛
    xx=np.clip(1-(x/R)**2,0,None);yo=FLAT*R*np.sqrt(xx)[None]
    n=.62+.2*np.sin(x*.13+k*.9)+.13*np.sin(x*.29-k*.7)+.05*np.sin(x*.55+k);ht=(15+R*.085)*n[None]*np.clip(xx*6,0,1)
    f=np.zeros(y.shape[:1]+x.shape,np.float32)
    for sg,g in((-1,.6),(1,.8)):
        d=(sg*yo-y)/np.maximum(ht,.5);f=np.maximum(f,g*np.clip(1-d,0,1)**1.4*np.clip(d*8+1,0,1)*(xx[None]>0))
    f=f[...,None];q=np.dstack([np.float32([.70,1,.40])*f,f]).astype(np.float32)*(1-q[...,3:])+q
    front=.30+.70*np.clip((x/R+.35)/.9,0,1)
    return q*(op*front[None,:,None]).astype(np.float32)
def plants():                       # 고리가 사라진 뒤 남은 새싹·꽃 가운데 키가 큰 것
    q=glow(cv2.cvtColor(cv2.imread(SRC+'pulse_sprouts.png'),cv2.COLOR_BGR2RGB));q[:,830:]=0;l,n=nd.label(q[...,3]>.35);o=[]
    for i,s in enumerate(nd.find_objects(l),1):
        s=tuple(slice(max(t.start-2,0),t.stop+2) for t in s);p=q[s]*nd.binary_dilation(l[s]==i,iterations=2)[...,None];hh,ww=p.shape[:2]
        if ww>95:                                       # 긴 풀띠에서는 위로 솟은 40칸씩만
            c=(p[...,3]>.35);x=int(np.argmin(np.where(c.any(0),c.argmax(0),999)));p=p[:,max(x-26,0):x+26];y=int(c[:,x].argmax());p=p[y:y+44];e=np.clip(np.minimum(np.arange(p.shape[1])+1,p.shape[1]-np.arange(p.shape[1]))/8,0,1)[None]*np.clip((p.shape[0]-np.arange(p.shape[0]))/10,0,1)[:,None];p=p*e[...,None].astype(np.float32);hh=p.shape[0]
        if hh>=20 and (p[...,3]>.4).sum()>110:o.append(p)
    o=[np.dstack([np.minimum(p[...,:3]*1.3,p[...,3:]),p[...,3]]).astype(np.float32) for p in o]
    return sorted(o,key=lambda p:-p.shape[0])[:4]
def over(a,b):return b+a*(1-b[...,3:])
def make(D):
    tex=strip();P=plants();print('풀 덩어리',len(P));rng=np.random.default_rng(4)
    V=13.;GAP=6;R0=16.;arrive=int(np.ceil((TX-14-X0-R0)/V))
    SEQ=[*np.arange(11,34,1.7),*np.arange(34,57,2.4),58,58,*np.arange(62,73.5,1.2)];TAIL=8;N=arrive+len(SEQ)+TAIL;L=[]
    spots=[(170+i*19+rng.uniform(-5,5),(-1)**i*rng.uniform(5,20),i%max(len(P),1)) for i in range(9)]
    for k in range(N):
        im=np.zeros((int(H*D),int(W*D),4),np.float32)
        for j in range(3):
            t=k-j*GAP
            if t<0:continue
            R=R0+V*t;op=np.clip(t/1.5+.4,0,1)*np.clip((300-R)/95,0,1)*(1-.08*j)
            if op>0:im=over(im,ring(tex,R,op,D,k+j*17))
        for x,dy,i in sorted(spots,key=lambda s:s[1]):
            t=k-(x-X0-R0)/V
            g=np.clip(t/3,0,1)*(1+.25*np.sin(np.clip(t/5,0,1)*np.pi))*np.clip((N-6-k+(x-250)/40)/7,0,1)
            if g<=.03 or not P:continue
            p=P[i];s=.62*D;b=cv2.warpAffine(p,np.float32([[s,.10*np.sin(k*.5+x)*s,(x-BX)*D-p.shape[1]*s/2],[0,s*g,(Y0+dy-BY)*D-p.shape[0]*s*g]]),(im.shape[1],im.shape[0]),flags=cv2.INTER_AREA);im=over(im,b)
        if k>=arrive:
            t=k-arrive                                                 # 힉스필드 영상: 줄기 끝이 튀어나와 감아 오르고 → 꽉 조이며 빛기둥이 터진다
            if t<len(SEQ):q=vinefx.frame(int(round(SEQ[t])),D)
            else:
                z=(t-len(SEQ)+1)/TAIL;q=vinefx.frame(73,D,1,0)*(1-z)+vinefx.frame(int(75+z*14),D,1,0)*z*(1-z);g=vinefx.frame(73,D)*max(0,1-z*2.6);q=q*(1-max(0,1-z*2.6))+g
            s=vinefx.SC;x0=int(round((TX-BX-vinefx.W0*s/2)*D));y0=int(round((Y0+6-BY-vinefx.H0*s)*D))
            b=np.zeros_like(im);sy=max(-y0,0);t=q[sy:,:];yy=max(y0,0);h=min(t.shape[0],im.shape[0]-yy);w=min(t.shape[1],im.shape[1]-x0);b[yy:yy+h,x0:x0+w]=t[:h,:w];im=over(im,b)
        y=np.arange(im.shape[0])/D+BY;im*=np.clip((86-y)/12,0,1).astype(np.float32)[:,None,None];L.append(im)
    return L,arrive+4
