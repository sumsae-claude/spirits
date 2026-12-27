"""단색 배경 영상 → 프레임별 RGBA(0~1, 곱해진 색). 배경이 자주색이면 min(R,B)-G, 초록이면 G-max(R,B)로 투명도를 구한다."""
import cv2,numpy as np,os
SRC=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../../../art/attack_sources/higgsfield/')   # 힉스필드 원본
from scipy import ndimage as nd
def read(p):
    v,o=cv2.VideoCapture(SRC+p),[]
    while True:
        ok,f=v.read()
        if not ok:return o
        o.append(f[...,::-1].copy())
def key(f,body=False,lo=.06,hi=.80,bg=None):
    f=f.astype(np.float32)/255
    e=np.concatenate([f[:14].reshape(-1,3),f[-14:].reshape(-1,3)]);bg=np.median(e,0) if bg is None else bg;green=bg[1]>bg[0]
    c=(lambda q:q[...,1]-np.maximum(q[...,0],q[...,2])) if green else (lambda q:np.minimum(q[...,0],q[...,2])-q[...,1])
    r=c(f)/c(bg);a=np.clip(1-(r-lo)/(hi-lo),0,1)     # 배경에 가까우면 0
    if green:
        d=np.linalg.norm(f-bg,axis=-1);hsvdark=np.clip((d-.42)/.12,0,1);a=np.maximum(a,hsvdark)   # 초록 잎
    rgb=(f-(1-a[...,None])*bg)            # 곱해진 색
    rgb=np.clip(rgb,0,a[...,None])
    if body:
        m=nd.binary_opening(a>(.55 if green else .86),iterations=1);l,n=nd.label(m)
        if not n:return np.zeros((*a.shape,4),np.float32)
        s=nd.sum(m,l,range(1,n+1));k=nd.binary_dilation(l==1+int(np.argmax(s)),iterations=3);a=a*k;rgb=rgb*k[...,None]
        a=np.clip((a-.12)/.8,0,1)
    else:a=np.where(a<.05,0,a)
    # 가장자리 배경색 번짐 제거
    lim=(np.maximum(rgb[...,0],rgb[...,2]) if green else None)
    if green:
        t=np.clip((.42-np.linalg.norm(f-bg,axis=-1))/.1,0,1) if not body else 1
        rgb[...,1]=np.where(a<.98,np.minimum(rgb[...,1],lim+.04*a),rgb[...,1])
    else:
        x=np.minimum(rgb[...,0],rgb[...,2])-rgb[...,1];raw=x.copy();x=np.clip(x-(.0 if not body else .02),0,1)*(a<.995 if not body else 1);rgb[...,0]-=x*(1 if not body else .55);rgb[...,2]-=x*(1 if not body else 1.25);rgb=np.clip(rgb,0,1)
    if body and not green:   # 빠른 칸의 잔상에 섞인 자줏빛을 뿔 색으로
        gg=np.maximum(rgb[...,1],.02);p=(np.clip((rgb[...,2]/gg-.86)/.1,0,1)*np.clip((rgb[...,0]/gg-1.1)/.08,0,1))[...,None];l=rgb.mean(2,keepdims=True)
        rgb=rgb*(1-p)+l*np.float32([1.2,1.0,.76])*p
    return np.dstack([np.minimum(rgb,a[...,None]),a]).astype(np.float32)
def shade(q,f,bg=None):
    """배경과 색은 같고 어둡기만 한 곳(바닥 그림자)을 지운다."""
    g=f.astype(np.float32)/255;bg=np.median(g[:12].reshape(-1,3),0) if bg is None else bg;k=(g@bg)/(bg@bg);d=np.linalg.norm(g-k[...,None]*bg,axis=-1)
    return q*(1-np.clip((.16-d)/.06,0,1)*(k>.18))[...,None]
def glow(f,violet=(965,440)):
    """자주 배경의 초록 빛 효과: 반투명 빛에 섞인 자주를 빼고 연두로 되돌린다. violet=(x,y) 오른쪽 아래의 보랏빛 안개는 남긴다."""
    g=f.astype(np.float32)/255;e=np.concatenate([g[:10].reshape(-1,3),g[-10:].reshape(-1,3)]);bg=np.median(e,0);B=min(bg[0],bg[2])-bg[1]
    k=np.clip((np.minimum(g[...,0],g[...,2])-g[...,1])/B,0,1);a0=1-k;a=np.clip((a0-.14)/.8,0,1)[...,None]
    c=np.clip((g-k[...,None]*bg)/np.maximum(a0,.08)[...,None],0,1)
    x,y=np.arange(g.shape[1])[None],np.arange(g.shape[0])[:,None]
    vi=((c[...,2]>c[...,1]*1.02)&(c[...,2]>.35)&(x>violet[0])&(y>violet[1])).astype(np.float32);vi=cv2.GaussianBlur(vi,(11,11),0)[...,None]
    n=c.copy();n[...,0]=np.minimum(c[...,0],c[...,1]*.95);n[...,2]=np.minimum(c[...,2],c[...,1]*.72)
    t=np.clip((.96-a)/.4,0,1);n=n*(1-t)+np.maximum(n,np.float32([.66,.95,.38]))*t
    G=np.maximum(c[...,1],.05);h=(np.clip((c[...,2]/G-.55)/.25,0,1)*np.clip((c[...,0]/G-.78)/.14,0,1)*np.clip((.93-c[...,1])/.12,0,1))[...,None]   # 회갈색으로 흐려진 빛무리
    n=n*(1-h)+np.clip(G[...,None]*1.12,0,1)*np.float32([.68,1,.40])*h;a=a*(1-.35*h)
    w=np.clip((c.min(2)-.68)/.1,0,1)[...,None]*(a>.9);n=n*(1-w)+c*w
    n=n*(1-vi)+(c*.2+np.float32([.62,.40,.92])*.8)*vi;a=a*(1-.15*vi)
    return np.dstack([n*a,a]).astype(np.float32)
def over(b,q):return q[...,:3]+b*(1-q[...,3:])
if __name__=='__main__':
    F=read(sys.argv[1]);body=sys.argv[3]=='b';n=int(sys.argv[4]) if len(sys.argv)>4 else 12
    ids=np.linspace(0,len(F)-1,n).astype(int);T=[]
    for i in ids:
        q=cv2.resize(key(F[i],body),(480,270),interpolation=cv2.INTER_AREA);T.append(over(np.full((270,480,3),(.28,.48,.24),np.float32),q))
    R=[np.hstack(T[i:i+4]) for i in range(0,n,4)];cv2.imwrite(sys.argv[2],(np.vstack(R)[...,::-1]*255).clip(0,255))
