"""몸과 스킬을 한 영상에 함께 찍은 바람칼날(galefx_mini): 폭발을 상대 자리로 옮기고, 큰 칼날 뒤에 가린 몸은 앞으로 꺼낸다(가린 동안은 같은 동작의 mouse3 몸)."""
import cv2,numpy as np
from scipy import ndimage as nd
import build as b
F=b.read('galefx_mini.mp4');st=cv2.cvtColor(cv2.imread(b.SRC+'gale1fx_start.png'),cv2.COLOR_BGR2RGB)
T=b.Third('mouse3.mp4','mouse3_start.png',432,848);bg=np.median(F[0][:12].reshape(-1,3),0).astype(np.float32)/255
still=b.key(st,True,bg=np.float32([1,0,1]));S=66/b.rootsq(still);cx,gy,W,D=210,612,1480,1.4
sm=lambda x,a,c:(lambda u:u*u*(3-2*u))(np.clip((x-a)/(c-a),0,1))
k3=66/b.rootsq(T[-1])/S                                   # mouse3 몸을 이 영상 크기로
def raw(n):
    q=b.key(F[n],False,bg=bg);q[q[...,3]<.10]=0;return q*np.clip((1279-np.arange(1280))/45,0,1).astype(np.float32)[None,:,None]
def mint(q,strong=1.):                                    # 효과: 반투명 가장자리와 잿빛 연기를 옅은 민트로
    A=np.maximum(q[...,3:],1e-3);c=q[...,:3]/A;w=np.clip((.93-q[...,3:])/.35,0,1)*strong;y=c.max(2,keepdims=True)*.35+.62
    c=c*(1-w)+np.minimum(y*np.float32([.80,1.,.93]),1)*w;c[...,1]=np.maximum(c[...,1],np.minimum(np.maximum(c[...,0],c[...,2])*1.04,1));return np.dstack([c*q[...,3:],q[...,3]]).astype(np.float32)
def solo(n):                                              # 몸만(오른쪽 효과는 배경으로 덮고 찾는다)
    f=F[n].copy();f[:,430:]=bg*255;f[:430 if 50<=n<=72 else 360]=bg*255;q=b.lift(b.key(f,True,bg=bg),.76);return q*np.clip((429-np.arange(1280))/7,0,1).astype(np.float32)[None,:,None]
def swap(n):                                              # mouse3의 같은 동작
    q=b.lift(T[n],.76);return cv2.warpAffine(q,np.float32([[k3,0,cx-(610-432)*k3],[0,k3,gy-614*k3]]),(1280,720),flags=cv2.INTER_AREA if k3<1 else 1)
POSE=solo(54)
def cut(q,m):return q*(1-m)[...,None]
def grow(m,r):return cv2.GaussianBlur(cv2.dilate((m>.3).astype(np.float32),np.ones((2*r+1,2*r+1))),(5,5),0)
def frame(n):
    """→ (몸, 효과) 원본 좌표. 떼어 낼 수 없는 첫 베기(18~36)는 통째로 효과에 담는다."""
    if n<=17:return solo(n),None
    if n<=38:
        q=raw(n);a=np.maximum(q[...,3:],1e-3);c=q[...,:3]/a;bd=np.zeros(q.shape[:2],np.float32);bd[430:640,:345]=1;wm=np.clip((c[...,1]-np.maximum(c[...,2],c[...,0]*.985)-.02)/.05,0,1);bd=cv2.GaussianBlur(bd*(1-wm),(3,3),0)[...,None]
        return None,b.lift(q,.76)*bd+mint(q)*(1-bd)
    if n<50:
        q=raw(n);a=np.maximum(q[...,3:],1e-3);c=q[...,:3]/a;m=np.zeros(q.shape[:2],bool);RS=[(slice(400,640),slice(0,330))] if n<41 else [(slice(490,640),slice(60,245))]+([(slice(415,520),slice(260,385))] if n>46 else [])
        ok=(c[...,1]>=c[...,2]+.015)&(c[...,1]>=c[...,0]-.004)&(q[...,3]>.35);ok=nd.binary_opening(ok,iterations=4);l,k=nd.label(ok)
        if k:ok=l==1+int(np.argmax(nd.sum(ok,l,range(1,k+1))))
        ok=nd.binary_dilation(ok,iterations=9)
        stub=nd.binary_dilation(nd.binary_opening((q[...,3]>.8)&~ok,iterations=1),iterations=8)&~ok
        for R in RS:m[R]=stub[R] if n>=41 else ~ok[R]
        return swap(n),mint(cut(q,cv2.GaussianBlur(m.astype(np.float32),(5,5),0)))
    if n<=54:p=POSE
    elif n<=86:p=solo(n)
    else:p=solo(n) if n<97 else still
    q=raw(n);h=np.zeros(q.shape[:2],np.float32);h[430 if n<74 else 370:,:440]=1;
    x,y=np.arange(1280,dtype=np.float32)[None],np.arange(720,dtype=np.float32)[:,None];r=np.clip((x-432-.35*np.abs(y-525))/70,0,1);taper=(np.where((x<520)&(y>455)&(y<600),r,1) if n<50 else 1-(1-np.clip((x-(432-.35*np.abs(y-525)))/130,0,1))*np.clip((y-330)/110,0,1)*np.clip((760-y)/110,0,1)*(x<760)) if n<78 else 1   # 손을 떠난 칼날의 끝을 뾰족하게
    if 50<=n<=56:taper=taper*(1-(1-np.clip((428-y)/75,0,1))*np.clip((330-x)/70,0,1))          # 몸 뒤로 사라지는 칼날 꼬리는 스러지듯 끝난다
    return p,mint(cut(q,np.maximum(grow(p[...,3],7)*h,0))*(np.ones((720,1280),np.float32)*taper)[...,None].astype(np.float32))
YT,YB=gy+(-121-b.G)/S,gy+(87-b.G)/S                       # 전투 창 위·아래 끝(원본 좌표)
def fit(n,e):
    """효과를 전투 창 안에 담는다. 칼날은 몸(y 400 아래)은 그대로 두고 위쪽만 눌러 담고, 터짐과 회오리는 상대 자리에서 통째로 줄인다."""
    h,w=e.shape[:2];x,y=np.meshgrid(np.arange(w,dtype=np.float32),np.arange(h,dtype=np.float32));y0,r,k=400.,120.,.70
    o=y0-y;q=r*(1+k)/2;d=np.where(o<=0,o,np.where(o<q,(1-np.sqrt(np.maximum(1-2*np.clip(o,0,q)*(1-k)/r,0)))*r/(1-k),r+(o-q)/k))
    y1=y0-d;t=sm(n,40,51);z,cy=.75,426.;v=sm(x,430,800)*t
    x2=1062+(x-1062)/z;y2=402+(y-cy)/z;mx=x+(x2-x)*v;my=y1+(y2-y1)*v
    g=cv2.remap(e,mx.astype(np.float32),my.astype(np.float32),cv2.INTER_LINEAR,borderValue=0)
    return g*(np.clip((y-YT-2)/22,0,1)*np.clip((YB-2-y)/16,0,1)).astype(np.float32)[...,None]
def gale():
    idx=list(range(0,93,2));bodyn=[n if n<=84 else {86:6,88:4,90:2,92:0}[n] for n in idx];hit=idx.index(52);B,E=[],[]
    for n,m in zip(idx,bodyn):
        p,e=frame(n);dx,dy=195*sm(n,37,52),42*sm(n,37,52)      # 영상은 상대보다 조금 앞 위에서 터진다: 두 번째 칼날이 나는 동안 옮긴다
        if m!=n:p=solo(m)
        if e is not None:
            e=cv2.warpAffine(e,np.float32([[1,0,dx],[0,1,dy]]),(W,780));e=e*(np.clip((np.arange(780)-dy-3)/34,0,1)*np.clip((717+dy-np.arange(780))/40,0,1)).astype(np.float32)[:,None,None] if n>=50 else e;e=fit(n,e)      # 원본 위 끝에서 잘린 빛은 옅게 풀고 창 안에 담는다
            if p is not None and n>38:e[:720,:1280]*=1-cv2.erode(p[...,3],np.ones((3,3)))[...,None]        # 몸이 칼날보다 앞
        if p is None:p=np.zeros((720,1280,4),np.float32);p[gy-60:gy-40,cx-10:cx+10]=.021             # 이 칸의 몸은 효과 시트에 함께 있다
        B.append(p);E.append(e)
    rel=next(k for k,e in enumerate(E) if e is not None);o=b.OUT+'galemouse/air_blade'
    c,f=b.body([(q,S,(cx,gy),(0,b.G)) for q in B],D,o+'.webp',b.tone('galemouse',still));g,m=b.fx(E[rel:],S,D,((cx,gy),(0,b.G)),o+'_vfx.webp')
    return 'galemouse','air_blade',c,f,dict(g,keep_on_miss=True),m,rel,hit-rel,c['frames']/20,dict(field_flash=.2,shake=8.0,shake_time=.3)
