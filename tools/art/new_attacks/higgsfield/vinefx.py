"""힉스필드로 찍은 '덩굴이 솟는' 영상(vine.mp4)을 상대 발밑에 놓을 칸으로 바꾼다."""
import cv2,numpy as np
from keyer import read
F=None;SC=.150;W0,H0=834,1112
def cell(n):
    """영상 n번째 칸 → 배경을 뺀 그림(곱해진 색)"""
    global F
    if F is None:F=read('vine.mp4')
    g=F[n].astype(np.float32)/255;H,W=g.shape[:2];x,y=np.arange(W)[None],np.arange(H)[:,None]
    e=np.concatenate([g[60:420,4:40].reshape(-1,3),g[60:420,-40:-4].reshape(-1,3)]);bg=np.median(e,0);B=min(bg[0],bg[2])-bg[1]
    k=np.clip((np.minimum(g[...,0],g[...,2])-g[...,1])/B,0,1);a0=1-k
    c=np.clip((g-k[...,None]*bg)/np.maximum(a0,.08)[...,None],0,1)
    # 보랏빛 안개: 아래쪽에서 초록보다 파랑이 센 곳. 명암은 살린다
    r_,g_,b_=g[...,0],g[...,1],g[...,2];on=np.clip((n-33)/6,0,1)      # 안개는 33번째 칸 뒤에만 있다
    vi=(np.clip((np.minimum(r_,b_)-g_-.045)/.05,0,1)*np.clip((r_-g_-.02)/.05,0,1)*np.clip((.62-(np.minimum(r_,b_)-g_)/B)/.12,0,1)*np.clip((y-640-270*np.clip((.52-np.abs(x-W/2)/(W/2))/.12,0,1))/60,0,1)).astype(np.float32)*float(on)
    vi=np.minimum(cv2.GaussianBlur(cv2.medianBlur((vi*255).astype(np.uint8),9).astype(np.float32)/255,(0,0),2),1)
    vi=np.clip(vi*1.25,0,1)[...,None]
    a=np.clip((a0-.25)/.65,0,1)[...,None]
    n_=c.copy();n_[...,0]=np.minimum(c[...,0],c[...,1]*.95);n_[...,2]=np.minimum(c[...,2],c[...,1]*.74)
    t=np.clip((.96-a)/.4,0,1);n_=n_*(1-t)+np.maximum(n_,np.float32([.62,.95,.38]))*t
    n_[...,0]=np.minimum(n_[...,0],n_[...,1]*.97);n_[...,2]=np.minimum(n_[...,2],n_[...,1]*.9)
    G=np.maximum(c[...,1],.05);h=(np.clip((c[...,0]/G-.72)/.12,0,1)*np.clip((c[...,2]/G-.5)/.2,0,1)*np.clip((.95-c[...,1])/.1,0,1))[...,None]      # 회갈색 빛무리는 연두로
    n_=n_*(1-h)+np.clip(G[...,None]*1.15,0,1)*np.float32([.66,1,.42])*h;a=a*(1-.25*h)
    w=np.clip((c.min(2)-.68)/.1,0,1)[...,None]*(a>.9);n_=n_*(1-w)+np.minimum(c,c[...,1:2])*w
    l=g.mean(2,keepdims=True);sm=np.clip(np.float32([.70,.34,1.12])*(.18+1.35*l),0,1);n_=n_*(1-vi)+sm*vi;a=a*(1-.30*vi)
    # 화면 끝에서 잘린 안개·밑동을 둥글게 흐린다
    u=np.abs(x-W/2)/(W/2);side=np.clip((1-u)/.24,0,1);floor=H-14-120*np.clip(u,0,1)**2.2;low=np.clip((floor-y)/46,0,1)
    m=np.where(vi[...,0]>.4,side,np.clip((1-u)/.06,0,1))*low;m=cv2.GaussianBlur(m.astype(np.float32),(0,0),5)
    a=a*m[...,None];return np.dstack([n_*a,a]).astype(np.float32)
def frame(n,D,op=1.,beam=1.):
    q=cell(n)
    if beam<1:                                          # 가늘게 남는 빛줄기는 지우고 안개와 잎만 둔다
        x=np.abs(np.arange(W0)-W0/2);q=q*(1-(1-beam)*np.clip((190-x)/60,0,1))[None,:,None].astype(np.float32)
    t=np.clip((np.arange(q.shape[0])-6)/(230 if n>=56 else 70),0,1)**1.3;q=q*t[:,None,None].astype(np.float32)      # 빛기둥과 덩굴 끝이 위에서 반듯하게 끊기지 않고 스러진다
    s=SC*D;return cv2.resize(q,None,fx=s,fy=s,interpolation=cv2.INTER_AREA)*float(op)
